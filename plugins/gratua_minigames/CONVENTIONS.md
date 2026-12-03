# Gra'tua Minigames — architecture & authoring conventions

The Reclamator minigame suite. A minigame is a self-contained device screen drawn
on the `ix.gratua` UI toolkit, hosted by a shared shell. The framework is built on
**composition** (no panel inheritance) and a **config metaobject**, so a new game
is a config entry + a panel that draws itself — and the whole backend is verified
headless even though Garry's Mod can't boot in CI.

## Layout

```
libs/sh_minigame.lua          the ix.minigame engine (registry, scoring lib, sessions, hooks)
meta/sh_minigame.lua          ix.meta.minigame — the per-game config metaobject
meta/sh_player.lua            Player:StartMiniGame / HasMiniGame / WinMiniGame / FailMiniGame
games/sh_catalogue.lua        the suite catalogue (one Register entry per game)
derma/cl_minigame_device.lua  ixGCMGDevice — the shell that hosts a game
derma/cl_minigame_<name>.lua  a game panel
cl_hooks.lua / sv_hooks.lua   wire receivers + the `gratua_minigame` preview command
sh_plugin.lua                 boot: IncludeDir(meta) → IncludeDir(games) → hooks
```

**Load order (important — this is a real trap).** Helix auto-includes a plugin's
`libs/`, `derma/` and `entities/` *before* the boot file (`sh_plugin.lua`) runs,
and it **never** auto-includes `meta/` or `games/` — those load only because the
boot calls `IncludeDir` on them. The registry binds the config metaobject at
**registration time** (`Register` → `setmetatable(data, ix.meta.minigame)`), so the
metatable must exist *before any game registers*. We guarantee that the way
`gratua_charclasses` / `gratua_travel` do — **drive the catalogue
from the boot, after the meta include**:

```lua
ix.util.IncludeDir(PLUGIN.folder .. "/meta", true)   -- defines ix.meta.minigame
ix.util.IncludeDir(PLUGIN.folder .. "/games", true)  -- registers each game via it
```

The engine in `libs/` auto-loads first, but that is safe because it only *touches*
`ix.meta.minigame` inside `Register` (call time), never at its own load. Putting the
catalogue in `libs/` instead would auto-load it before `meta/`, and since
`setmetatable(t, nil)` silently succeeds, every game would end up **metatable-less**
— the exact bug that produced in-game `GetTimeRestriction (a nil value)` /
`GetAccent (a nil value)` crashes. The headless test loads in the real Helix order
(engine → meta → player → catalogue), so that regression now fails CI too. Because
games are independent `EditablePanel`s created by the shell at runtime, **derma load
order never matters** — there is no base class to register first.

## How a game runs (composition)

1. Something calls `client:StartMiniGame(id, onSuccess, onFail, context)` (server).
   `context` is an optional, small table; the server nets it to the client (it is a
   **display payload only — no authority**), so a game can show the real stakes.
2. The server opens a **session** (`ix.minigame:Start`) and nets the client to
   `ix.minigame:Open(id, context)`, which creates `ixGCMGDevice` directly — so the
   shell's `Init` always runs.
3. The shell reads the game's config off `ix.minigame:Get(id)`, creates the game
   panel inside its screen, **injects** the host context onto it and drives the
   build:
   - `self.device`  — the shell
   - `self.pal`     — the resolved palette `{main, hot, mid, dim, line, ghost, glow, tx}`
   - `self.content` — where the game docks its children (the game panel itself)
   - `self.mData`   — the config metaobject
   - `self.context` — the optional start payload (or `nil`); display only, never trusted
   - `self:Success(payload)` / `self:Fail()` / `self:Close()` / `self:ShowResult(data)`
   - then calls `self:OnBuild()` (under `pcall`, so a broken build is contained)
4. On completion the game calls `self:Success({quality = q})`; the client nets the
   server, which `Resolve`s the session and runs `onSuccess(client, result)`. The
   only client-trusted value is `quality`. To keep the result honest the **shell**
   (not each game) headlines the real payout: when a game was opened with a salvage
   `context`, `ShowResult` overrides `bigValue` with `score.Haul(quality, richness,
   mult, floor)` — the same deterministic formula and inputs the bank uses (see *Node
   integration*). A game just reports `quality`; display==output is guaranteed
   centrally for ANY game a node runs. Standalone/preview runs (no `context`) keep the
   game's own headline.

## Authoring a new game

1. **Panel** — `derma/cl_minigame_<name>.lua`:
   ```lua
   local GC = ix.gratua
   local PANEL = {}
   function PANEL:OnBuild()
       -- build children into self.content; read colours from self.pal
       -- play with input on a child "scope" panel (mouse) / OnKeyCodePressed (keys)
   end
   -- on completion:
   --   self:Success({quality = q})      q in 0..1
   --   self:ShowResult({ title=, sub=, cap=, bigValue=, bigLabel=, rows={{k=,v=,cls=}}, button={label=, onClick=} })
   vgui.Register("ixGCMG_<Name>", PANEL, "EditablePanel")
   ```
   Register as a plain `EditablePanel` (the shell hosts it). Don't set presentation
   on the panel — that lives in the config. The shell owns the popup + Esc and
   forwards other keys to `self:OnKeyCodePressed`.

2. **Config** — add one entry to `games/sh_catalogue.lua`:
   ```lua
   ix.minigame:Register("ixGCMG_<Name>", {
       name = "ИМЯ", timeRestriction = 60, accent = "green", showTimer = false,
       barLeft = "...", barRight = "...",
   })
   ```
   Every knob has a default (see `ix.meta.minigame` in `meta/sh_minigame.lua`): `name`, `timeRestriction`,
   `showTimer`, `accent` (`green`/`red`/`cyan`/`amber` presets, or a `palette` data
   override), `deviceW`/`deviceH`, `barLeft`/`barRight`/`footRight`, `showBar`/
   `showFoot`, `panelClass`, `soundSuccess`/`soundFail`, `backdropAlpha`,
   `vignette`, `minDuration`.

3. **Recommended: keep logic testable.** A game's gameplay (state machine, scoring)
   should be expressible without Derma so it can be unit-tested. Use the shared
   scoring library and quality convention below so reward shaping stays in one
   tested place.

## Scoring conventions (`ix.minigame.score`, pure)

- `Clamp01(v)` — clamp to 0..1 (non-numeric → 0).
- `RewardScale(quality, floor)` — map a 0..1 result to a reward multiplier with a
  guaranteed floor (a completed run never yields nothing).
- `Accuracy(coverage, avgDev, tol, weight)` — the trace/paint accuracy curve
  (coverage penalised by drift), shared by trace-style games.
- `Haul(quality, richness, mult, floor)` — the **deterministic** integer scrap a cut
  of `quality` extracts from a node of `richness` units (× `mult`, `floor` defaults
  `0.35`). It is `floor(richness * mult * RewardScale(quality, floor) + 0.5)`. Because
  it is deterministic, the server (which banks it) and the shell's result screen
  (which shows it) call it with the same inputs and get the same number — **the result
  the player sees is the resource they receive.** The node rolls `richness` *and*
  `mult` once in `ENT:BuildSalvageGame` and passes them both to the bank
  (`ix.crew:Deconstruct`) and to the client via the minigame `context`.

Every game reports a single `quality` (0..1) on success; callers scale rewards from
it, so a game never needs to know about credits/materials — and never needs to render
the payout itself: the shell shows it from `context` (step 4), so display and payout
cannot drift apart no matter which game a node runs.

## Node / multitool integration

A salvage node (`ix_resource_base`, spawnable `ix_raw_crate`) is worked two ways, both
through one server descriptor `ENT:BuildSalvageGame`:

- **E-to-Use** → `client:StartMiniGame` (fullscreen, or 3D2D if the player is holding
  the multitool).
- **Multitool** (`gc_multitool`) aimed at the node → the 3D2D path.

`BuildSalvageGame` rolls `richness` + `mult` **once**, picks the node's
`ENT.minigameType` (override per node class; falls back to Mining Cut if unset/unknown),
and returns `{id, context = {richness, mult, floor}, onSuccess, onFail}`. `onSuccess`
banks via `ix.crew:Deconstruct` with the same rolled values, and the shell shows the
haul from `context` — so display==output holds for whatever game the node runs. It also
sets `bDeconstructing` to one-shot-guard the node; callers pre-check `HasMiniGame`
before building so a no-op start can't brick the node.

**Hooks live in the `PLUGIN` structure**, not as loose `hook.Add`:
- `PLUGIN:GetMultitoolMinigame(client, target, weapon)` (crew) maps a target → its
  `BuildSalvageGame` descriptor; the multitool calls `hook.Run("GetMultitoolMinigame")`.
- The multitool's session input (movement freeze, key-forward, Shift-to-exit) is
  `PLUGIN:CreateMove` / `PlayerButtonDown` / `PlayerButtonUp` in `cl_hooks`, gated on
  the local player's active multitool — no per-session `hook.Add`/`hook.Remove`.
- `PLUGIN:ShouldHide3D2DHUD` hides the world-space player HUD while a minigame is open.

### Tools (`gc_tool_base`) + 3D2D hosting

Tools that open a minigame in the world derive **`gc_tool_base`** (a SWEP base, in
`entities/weapons/`). The base owns all behaviour — target acquisition, 3D2D hosting,
camera, cursor, the forced body sequence and the session lifecycle. A concrete tool
(`gc_multitool`) is a thin config: `SWEP.Base = "gc_tool_base"`, its `WElements` (incl.
the screen-bearing model named by `SWEP.ScreenElement`), and overrides of the tuning
**fields on the shared table** (`RANGE`, `SCREEN_POS/ANG/RES`, `CAM_*`, `SCREEN_SMOOTH`/
`MAXSPEED*`, `BLEND`, `CAM_ID`, `MinigameHook`, `FallbackGame`, `ForceSequence`). No
file-local tuning vars — everything is a `SWEP.` field so a tool tweaks per model.
(`gc_tool_base` derives the stock `weapon_base` because gratua_minigames loads before
gratua_weaponbase; GMod resolves `SWEP.Base` lazily at spawn, so folder order is fine.)

The shell runs in the world via `PresentHosted(host)` + `Render3D2D(pos, ang, res)` (the
host paints it each frame at the screen model's pose). The DPI bypass `GC.static3D2D` is
set **only** around the shell's build (`LoadGame`), each `Render3D2D` draw and `ShowResult`,
then restored — never held for the session — so the panel is authored at raw reference px
(the 3D2D `res` does the world scaling) without mis-scaling other on-screen UI.

**Forced body sequence.** A tool may set `SWEP.ForceSequence` (a sequence name) so the
owner is forced into a "using it" animation while a game is open. The base enters it on
`OnMinigameStarted` and leaves on `OnMinigameWon`/`Failed` (via `PLUGIN` hooks in
`sv_hooks`, gated on the active weapon being a tool — so it covers both the primary-fire
and E-to-Use paths), and the tool also leaves on holster/removal so it can't stick. Entry
is skipped if the sequence isn't a string or doesn't exist on the current player model
(`LookupSequence`), and uses Helix `Player:ForceSequence` / `:LeaveSequence`.

## Lifecycle hooks

The server fires, on every game:

- `OnMinigameStarted(client, id)`
- `OnMinigameWon(client, id, result)`
- `OnMinigameFailed(client, id)`

Other systems integrate through these rather than patching the framework.

## Server-authoritative sessions + anti-cheat

`ix.minigame:Start` records a session (id, start time, callbacks) and arms the
soft-fail timeout; `ix.minigame:Resolve` is the single win/fail path (tears the
session down once, fires the callback + hook, tells the client to close on fail).
The only client-trusted value is `quality`, clamped by `:SanitizeResult`. Setting
`minDuration` on a game's config downgrades a win that arrives implausibly fast to
a fail (default `0` = off).

## Verification

`tools/minigame_runtime_test.lua` drives the real registry, config metaobject,
scoring library, validator/conformance, result sanitiser and the full server
session lifecycle (start / win / fail / timeout / anti-cheat / hooks) over a
stubbed surface — no GMod needed. Run it with the rest:

```
bash .agents/skills/gratua-dev/verify.sh minigame
```

It also runs in CI (`.github/workflows/glualint.yml` → minigame-tests) alongside a
`glualint` lint of the plugin. The Derma views can't run headless, so keep view
logic thin and the testable logic in pure helpers.
