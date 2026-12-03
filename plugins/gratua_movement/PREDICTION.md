# Movement Prediction — a field guide for `gratua_movement`

This plugin drives the local player's movement from custom `SetupMove`/`Move` code.
That code runs inside Garry's Mod's **client-side prediction**, and almost every
"jitter", "rubber-band" or "stutter" bug we've hit is a prediction mistake. This
document is the reference: how prediction actually works (verified against the GMod
wiki, the Valve wiki and the Source SDK 2013 C++), what breaks it, the fix patterns we
use, and the tools that catch it (the offline harness + the engine's `cl_showerror`).

If you only read one thing, read **§3 (the one rule)** and **§5 (the re-apply guard)**.

---

## 1. Why the local player is special

The server is authoritative. It simulates every player from the `CUserCmd`s they send
and periodically broadcasts snapshots. For **other** players and entities, your client
just **interpolates** between the snapshots it has received — it renders them ~100 ms in
the past (`cl_interp`), so their motion is smooth but late. You never predict them; you
don't have their input.

Your **own** player is different. Waiting a full round-trip to see your own movement
would feel terrible, so the client **predicts** it: it runs the *same* movement code the
server runs, immediately, locally. The server stays authoritative — when its snapshot
arrives, the client checks whether its prediction was right and corrects if not. A wrong
prediction that gets corrected **is** the jitter you see.

---

## 2. The prediction loop (what actually happens each frame)

Confirmed from Source SDK 2013 `game/client/prediction.cpp` (`CPrediction::Update` →
`_Update` → `PerformPrediction` → `RunSimulation` → `RunCommand`):

Every **rendered frame**, for the local player:

1. **Roll back.** Restore the player to the last state the server acknowledged
   (`RestoreOriginalEntityState()` copies from the pristine networked snapshot).
2. **Replay.** Re-run *every* command the server hasn't acknowledged yet, in order,
   through `StartCommand → SetupMove → ProcessMovement (engine move) → FinishMove`.
   Up to `MULTIPLAYER_BACKUP = 90` commands.
3. The **newest** command is being simulated for the first time; all the older ones are
   being **re-simulated** (replayed) — possibly for the Nth frame in a row, until the
   server finally acknowledges them.

So a single command whose result matters gets run **once authoritatively on the server**
and **many times on the client** (once when new, then re-predicted every frame until
acked). The whole point:

> Replaying the same command must always produce the same result. If the first run and
> the replays disagree, the client's on-screen position diverges from the server's — and
> the correction, applied when the snapshot lands, is the visible jitter.

### `IsFirstTimePredicted()`

`m_bFirstTimePredicted = !cmd->hasbeenpredicted`, set at the top of the replay loop
(`prediction.cpp`). Therefore:

- **`true`** exactly once per command — the first (newest) time it is predicted.
- **`false`** on every replay of an already-seen command.
- **Always `true` on the server** (the server never replays for smoothing).
- It **is** valid in `GM:SetupMove` — `RunCommand` sets the flag for the *entire*
  command (`SetupMove`, the engine move, and `FinishMove` all see it). The old wiki note
  to the contrary is stale; the engine sets `move->m_bFirstRunOfFunctions =
  IsFirstTimePredicted()` right inside `SetupMove`/`Move`. (Empirically true here too — it
  correctly gates the jump pack's server-only EMP sound to the authoritative pass.)

Use it to gate **one-shot side effects only** (see §4). Never gate predicted movement
*state* on it.

### The synced clock

Predicted time is **not** wall-clock. Inside prediction,
`gpGlobals->curtime = m_nTickBase * TICK_INTERVAL` and `frametime = TICK_INTERVAL`
(`= engine.TickInterval()`, ~0.015 s / 66 tick). `m_nTickBase` is both networked and
predicted, so client and server agree on it. In GLua:

- `CurTime()` and `engine.TickInterval()` / `FrameTime()` are **prediction-safe** — the
  same command yields the same values on client (first pass and every replay) and server.
- `RealTime()`, `SysTime()`, `RealFrameTime()`, `os.*` are **not** — they advance with
  the wall clock / framerate and differ across the replays. Only use `RealFrameTime()`
  for pure client-side visuals (HUD fades, camera lerps), never for movement.

---

## 3. The one rule: what is rolled back, and what is NOT

The engine restores (rolls back) a **fixed list** of fields before each replay: the ones
declared in the player's prediction datamap (`BEGIN_PREDICTION_DATA(C_BasePlayer)` in
`c_baseplayer.cpp`, via `DEFINE_PRED_FIELD` / `DEFINE_FIELD`). That list includes:

- **position** (`m_vecNetworkOrigin`), **velocity** (`m_vecVelocity`),
- **`m_nButtons`**, **movetype**, **ground entity/flags**, **`m_flMaxspeed`**,
  **`m_nTickBase`**, base velocity, view offset, etc.

Everything you touch through the **move-data** (`mv:SetVelocity`, `mv:SetOrigin`,
`mv:SetButtons`, speeds) and through predicted engine fields is rolled back for you.

> **Anything else you set is NOT rolled back.** In particular, every **plain Lua field
> you put on the player** (`client.ixFoo = ...`) keeps whatever value the last replay
> left it at. The server never corrects it. This single fact is behind almost every
> jitter bug in this plugin.

Corollaries you must internalise:

- A Lua flag set on the first prediction is **still set** during the replays.
- A Lua accumulator decremented each call is decremented **once per replay per frame**,
  not once per command.
- A Lua timestamp you write is visible to later commands but is *not* rewound if the
  server disagrees.

### NetVar / LocalVar are NOT predicted either

Helix's `SetNetVar`/`GetNetVar` and `SetLocalVar`/`GetLocalVar` are **plain net messages**
(`gamemode/core/libs/sv_networking.lua` → `ixNetVarSet`/`ixLocalVarSet`), cached in a Lua
table on the client. They are **not** part of GMod's predicted-var system and are **not
rolled back**. During a prediction pass the value is constant (so it won't jitter *per
tick*), but it **lags the server by ~1 RTT** and pops when the message finally arrives.

**Consequence for this plugin:** movement decisions that must predict read the **plain
Lua field** (`client.ixSliding`, `client.ixWallRunning`, `client.ixTraversal`, …), which
is set during prediction on both realms. The matching **NetVar** (`SetNetVar("ixSliding",
…)`) exists **only** to drive cosmetics on *other* clients (the lean camera, the anim
layer, the SFX). Keep it that way: **predict off Lua fields, replicate off NetVars.**
Never gate a velocity write on `GetNetVar`.

**Stamina used to be exactly this trap and no longer is.** Helix keeps it in
`GetLocalVar("stm")`, written by a 0.5s server timer — a plain net message, so the value
lagged a full RTT and only moved twice a second, and a move gating on it really could
start on one realm and not the other right at the threshold. It now lives on a rolled-back
DTVar owned by `movement/sh_stamina.lua` and is read through `ix.stamina.*`; `stm` survives
only as a server-pushed **mirror** for non-predicted readers (HUDs, the melee base, the
scope). Predict off `ix.stamina.Get`; never gate a predicted decision on the LocalVar.

### DataTable NetworkVars ARE predicted — the primary fix

There **is** a Lua-reachable storage the engine rolls back: an entity's **DataTable
NetworkVars**, declared in `SetupDataTables` via `Entity:NetworkVar`. Saved before a prediction
pass and **restored on any prediction error** — exactly like `m_vecVelocity`. (Predicted SWEPs
already use this for charge state; see `gratua_weaponbase/.../gc_base/shared.lua`.) So a move's
state kept on a NetworkVar re-predicts correctly with **no re-apply guard** (§5): on a
re-predicted firing command the flag rolls back to "not fired", the trigger re-detects, and the
impulse re-runs naturally.

> **THE CORRECTED MODEL — player DT vars are a NETWORKED store, not a predicted one.** The
> investigation's conclusion, with sources:
> 1. GMod players have **no save/compare/restore pipeline for the `m_GMOD_*` block**. A clientside
>    write to a player NetworkVar free-runs against the server and is only stomped back to the
>    server's value on a boundary event like a ground-entity change
>    ([garrysmod-issues #2553](https://github.com/Facepunch/garrysmod-issues/issues/2553)). There is
>    no per-command rollback on players — design as if every DT write must be made identically on
>    both realms, because nothing will reconcile a divergence promptly.
> 2. **Never call `SetPredictable(true)` on the local player** to "enable" that rollback. It is for
>    use-entities (vehicles), it "resets the datatable variables everytime it's called", and the mark
>    silently drops on any full packet update
>    ([SetPredictable](https://wiki.facepunch.com/gmod/Entity:SetPredictable)). On the player it
>    switched ON the engine's per-ack DT error check against a saved copy that is never populated for
>    players: `cl_pdump` showed the whole `m_GMOD_*` block "differs, networked" with zero/false
>    values while velocity/origin carried live data, and moving one var between type arrays moved the
>    red with it. Every nonzero DT var then fired a **Full latch reset** (the interpolation-history
>    flush used on PVS entry) **every tick** — the permanent rubber-band.
> 3. What player DT vars ARE good for: **server→client networking with a local-player-writable copy**
>    — the display channel (anim/lean/rope state read on any player), and shared state that both
>    realms write identically per command. What they are NOT: a predicted store the engine rolls
>    back. **The offline harness cannot verify any engine-side behavior** — it models rollback by
>    snapshot/restore regardless — so a green harness proves module logic only; the in-game checks
>    are `cl_pdump` and `cl_showerror 2`.

> **What may NOT go on a DT var — the mismatch rules.** The engine compares every DT var
> predicted-vs-networked on each ack; **any** slot that differs fires a *Full latch reset* (interp
> history discarded = a felt hitch), and one reset per tick is permanent rubber-banding. So:
> 1. **No server-only writes** (`if (SERVER) then PSet ...`, `math.random`, timers, spawn hooks) —
>    the client can't have predicted them; each is a guaranteed error. Derive shared randomness with
>    `util.SharedRandom` and write on both realms inside the predicted code.
> 2. **No one-shot CAPTURES taken at a trace/boundary event** (attach time, entry velocity, landing
>    stamps). The realms can cross such a boundary one command apart, and then the captured value
>    differs for the capture's whole lifetime → a latch reset EVERY tick until it clears (this was the
>    wall-run's `WallRunStart`/`WRInitialVert`). Keep captures on plain fields; DT vars are for state
>    that is command-driven (both realms compute it from the same command) or re-derived/convergent.
> 3. **Never `!=`-compare a DT Float against a plain Lua number.** DT floats are stored float32; a
>    CurTime double stored and read back never equals the original double again (this made the
>    jump pack refill re-run every tick). Store exact quantities (tick indexes) in an **Int**.

A movement declares its predicted vars on the metaobject; the file already runs with
`MOVEMENT` set during `ix.movement:Register`:

```lua
MOVEMENT:NetworkVar("Vector", "DodgeDir")   -- meta/sh_movement.lua adds this method
MOVEMENT:NetworkVar("Float",  "DodgeStart")
```

One central `FindMetaTable("Player"):SetupDataTables` in `meta/sh_player.lua` walks the
**id-sorted** movement list and gives each var a real per-type slot (identical on client and
server — mandatory), namespaced `ixMove_<id>_<name>`. Read/write with the metaobject helpers
`self:PGet(client, name[, default])` / `self:PSet(client, name, value)`.

**Two constraints shape what you migrate:**

1. **32 slots per type** on an entity (bool / int / float / vector each), shared with the
   base player and every other plugin. So do NOT migrate everything — migrate the
   *active-move state and the per-tick payloads that drive predicted velocity/origin*; leave
   cooldowns and start-gates as plain Lua fields (a leaked cooldown only blocks a command that
   wasn't going to fire the move anyway). **Exception: a cooldown stamped BY the command that
   fires the move gates that command's own replays** — as a plain field it blocks the re-predicted
   firing command, and the replayed chain loses the whole move (the slide's `SlideNext`, once
   `ixNextSlide`, cost every slide start under latency; the shuffle's arm stamp was the same shape
   and fired phantom hops instead). Such a stamp must ride a DTVar, or the fire must carry a
   §5a re-apply guard.
2. **Clientside, `SetupDataTables` runs only for the LocalPlayer** (Facepunch
   garrysmod-issues #892). A NetworkVar is readable on the predicted local player and on every
   player *server*-side, but **not** on a *remote* player on the client. So anything a client
   reads off another player (the lean camera, the anim layer picking a body sequence) stays on
   a **NetVar**, not a NetworkVar. Several modules keep the old plain field as a **mirror** for
   exactly this — `ixDodge`, `ixSliding`, `ixTraversal`, `ixGrappleAnchor` are written
   alongside their predicted DTVar so remote-facing readers still work. **Predict off the
   DTVar; display-on-others off the NetVar/mirror.**
3. **An unregistered accessor makes `PSet` a SILENT no-op.** `PGet`/`PSet` resolve through
   `Get<name>`/`Set<name>`, which the central `SetupDataTables` installs; with no accessor the
   write vanishes with no error, the module keeps running, and only one realm's state changes —
   a desync with no stack trace. `ix.movement.RefreshVars` is stamped on a **count**
   (`client.ixMoveVars`), so adding a var invalidates the stamp — but it only ever fired from
   `OnEntityCreated`, which never reaches players who were **already connected**. Since this
   schema refreshes plugins in a live session, that was a real hole: measured live at **55
   declared vs 34 registered**, i.e. every var this migration added was dead on the running
   server. `sh_plugin.lua` now calls **`ix.movement.RefreshAllVars()`** once the module set is
   final (a no-op at boot, the whole fix on a refresh). Pinned by the `dtvar registration`
   section of the `prediction` suite; verify live with `ix_movement_varcheck`.

**THE STATE CONTRACT (2026-07, after the full migration):** every predicted DECISION reads
only (a) move-data (`mv:Get*`, `cmd:Key*`), (b) the synced clock (`CurTime()`, tick indexes),
and (c) rolled-back DTVars — including cross-module yields, which go through
`ix.movement.State(client, id, name, default)` instead of plain mirrors. Plain `client.ix*`
fields are **write-only display/server state**: the camera, animations, external plugins and
server-only cosmetics may read them, a predicted branch may not. Timestamps ride **Int tick
indexes** (`ix.movement.Tick()` / `TickAt(seconds)` in `meta/sh_movement.lua`) — CurTime inside
prediction is `m_nTickBase * interval`, so the integer is exact on both realms and immune to the
float32 trap below. The two deliberate exceptions: the wall-run's attach captures
(`ixWallRunStart`, `ixWRInitialVert` — see the boundary-capture rule above; migrating them was
tried and caused the per-tick latch resets), and command-time-keyed one-shot gates
(`ixWallJumpTime == CurTime()`, `ixWallBounceTick`), which are idempotent per command by
construction.

Migrated: **every module** — dodge, slide (+`SlideNext`/`SlideLockTick`), shuffle
(`ShufArmTick`/`ShufNextTick`/`ShufWindowTick`), mantle (arc payload `TravStart`/`TravEnd`/
`TravTime`/`TravDurMs`), wall-climb, air-dash, slam (`SlamArmTick`), wall-bounce, wall-run,
jump pack (`ThrustArmTick`), **jump-assist** (`LastGroundTick`/`CoyoteUsed`/`BufferUntil`/
`DoBufferedJump` — its re-apply stash is deleted; the impulses re-derive from rolled-back
state), **double-jump** (`DJSpentTick`), **levitation** (`LevEndTick`/`LevSavedVel` — seeds in
SetupMove off `mv:GetVelocity()` now, exit is guard-free), **grapple** (`Anchor` is the source
of truth and the flag other modules yield to; `Target`/`Tether`/`Rope`/`FireTick`/`LandTick`/
`NextTick` all roll back, so the throw, the attach and the arrival pop are each guard-free —
the firing command re-runs its own cone scan on replay) and **sprint** (`SprintHoldTick`).

**Slot budget after the migration** (of 32 per type, shared with any future plugin):
Bool 10, Int 17, Float 20, Vector 8. Prefer Int tick stamps for new windows — Float is the
tightest column.

---

## 4. One-shot side effects must be gated on first-time-predicted

`RunSimulation` calls `IPredictionSystem::SuppressEvents(!IsFirstTimePredicted())`, so the
engine auto-suppresses *its* predicted events on replays. `Entity:EmitSound`,
`Weapon:SendWeaponAnim`, `Entity:FireBullets` self-gate. **But manual effects do not** —
`ParticleEffect`, `util.Effect`, `CreateParticleSystem`, raw `sound.Play`, and any
`math.random`-driven visual will fire **once per replay per frame** unless you guard them:

```lua
if (CLIENT and IsFirstTimePredicted()) then
    ParticleEffect("gael_dirt_land", client:GetPos(), angle_zero)
end
```

(See `sh_bulletjump.lua` / `sh_dodge.lua` for the pattern in place.) Sounds and gestures
in this plugin are almost all `if (SERVER)`, which sidesteps the issue on the client
entirely.

Randomness: `math.random` is **not** shared between client and server, so never let it
affect predicted movement. It's fine inside `if (SERVER)` sound code (where we use it). If
you ever need predicted randomness, use `util.SharedRandom(name, …)` — it's seeded from
`cmd`'s shared random seed so both realms agree.

---

## 5. The re-apply guard — the legacy fix for impulse eats

> **Prefer the predicted-DataTable pattern (§3) for new work.** Keeping the move's state on a
> `MOVEMENT:NetworkVar` makes the engine roll it back, so the firing command re-detects and
> re-fires the impulse on its own — no stash, no time-match. The re-apply guard below is the
> older hand-rolled substitute for that rollback; it is still correct and still in place on
> **levitation** (which seeds its momentum in `StartCommand`, a callback the SetupMove/Move replay
> does not re-run), so understand it — but reach for a DTVar first.

**The bug (impulse eaten on re-prediction):** a move applies a one-shot velocity and
gates it behind a persistent Lua flag/cooldown:

```lua
-- WRONG: eaten on replay
if (client.ixDidDash) then return end
if (not mv:KeyPressed(IN_JUMP)) then return end
mv:SetVelocity(dashVel)
client.ixDidDash = true          -- flag persists; replay sees it set -> skips the impulse
```

First prediction sets `dashVel`; every replay sees `ixDidDash` set, skips the write, and
leaves the rolled-back velocity in place. The client's latest guess has no dash; the
server's does; snap.

(Since the 2026-07 migration no shipped module needs this any more — the last holdout,
levitation, seeds from SetupMove onto rolled-back DTVars now. The pattern remains documented
because it is the correct fallback when state genuinely cannot ride a DTVar.)

**The fix:** store the impulse and re-apply it on the replays of the *firing command
only*, keyed on the synced clock. Two shapes, both used throughout this plugin:

**(a) store-and-reapply** — for a move whose trigger isn't a simple move-data condition,
or that also touches origin. Store the resulting velocity + `CurTime()`, and re-apply at
the top of `SetupMove` when `CurTime()` matches:

```lua
-- top of SetupMove
if (client.ixDashTime and math.abs(CurTime() - client.ixDashTime) < 0.001
    and isvector(client.ixDashVel)) then
    mv:SetVelocity(client.ixDashVel)
    return
end
-- ... on fire:
mv:SetVelocity(dashVel)
client.ixDashVel  = dashVel
client.ixDashTime = CurTime()
```

`CurTime()` is identical across all replays of one command, so this matches *exactly* the
firing command and nothing else. Used by: airdash, wallbounce, wallclimb, bulletjump,
slam, shuffle (additive — stores the **result** so replays don't re-add), slide-leap,
wall-jump, dodge-launch, mantle/vault exit, levitation exit.

**(b) strictly-greater timestamp gate** — for a move that recomputes deterministically
from move-data. Don't store the velocity; just let the firing command re-run its whole
computation while later commands stay blocked:

```lua
-- spent until we land, but the FIRING command (CurTime == the stamp) re-fires
if (client.ixDoubleJumpTime and CurTime() > client.ixDoubleJumpTime) then return end
-- ... on fire, recomputed from mv keys (deterministic), so replays reproduce it:
client.ixDoubleJumpTime = CurTime()
mv:SetVelocity(direction * 500 + Vector(0, 0, client:GetJumpPower() * 1.25))
```

Used by: double jump. Works because the impulse is a pure function of the (rolled-back)
move-data, so re-running it on the firing command gives the identical vector.

**(c) self-healing sustained move** — a move that *re-drives* velocity every tick from a
timestamp doesn't need a guard: the maintain branch recomputes the same velocity on every
replay. Slide (the boost decays as `SLIDE_BOOST * sqrt(timeLeft)` off `CurTime`), the
wall-run hold, the jump pack climb, and the traversal *arc* all self-heal this way. The
only ticks that needed guarding were the **transition** ticks that clear the state flag
(slide-leap, mantle exit, levitation exit), because once the flag is cleared the maintain
branch stops running on the replays.

**Rule of thumb:** if a tick writes velocity/origin **and** flips a persistent flag so the
next tick behaves differently, that tick needs a guard (a or b). If a tick re-derives its
velocity from the synced clock every time, it doesn't.

### Per-tick accumulators — avoid them for anything that must match across realms

`x = x - engine.TickInterval()` on a Lua field over-drains: `SetupMove`/`Move` re-run for
every unacked command each frame, so an ungated decrement runs several times per real
tick. Gating it to the authoritative pass fixes the *rate*:

```lua
if (IsFirstTimePredicted()) then
    client.ixSomeFuel = math.max(0, client.ixSomeFuel - engine.TickInterval())
end
```

…but an `IsFirstTimePredicted()`-gated accumulator on a **plain** Lua field is still
non-rolled-back: under packet loss the client and server advance it over DIFFERENT command sets,
so the totals drift and any cutoff read off it mispredicts. The jump pack's fuel (`sh_jumppack.lua`)
sidesteps this two ways at once. It is a **session bank**, not a per-tick decrement: while a
session is open the remaining is `ThrustFuel - (CurTime - ThrustSession)` — a synced deadline that
can't drift mid-session — and the bank is debited only once, when the session closes. And the bank,
the session and the per-window refill tracker all live on **rolled-back DTVars** (`ThrustFuel` /
`ThrustSession` / `ThrustWindowFor`): the debit is applied at a *release*, but the client
re-predicts the earlier still-thrusting commands every frame, so as plain fields the debited bank
leaked backward onto them — the fuel bar read low there and the cutoff crossed zero on the wrong
command, jittering the vertical. Rolled back, the bank restores to its acked pre-command value
before each replay, so the fuel reads identically first-time and re-predicted, and the debit is
idempotent (it re-subtracts from the same restored base) — so it needs no `IsFirstTimePredicted()`
gate. Reach for a plain accumulator only for a quantity that never has to agree across realms; if it
does, put it on a DTVar or derive it from a synced deadline.

---

## 6. Other prediction traps specific to this plugin

- **`Player:SetGravity` is not predicted** (Facepunch garrysmod-issues #3648). We call it
  in `sh_levitation` and `sh_grapple` from **shared** `StartCommand`, so both realms set
  it each command and it stays consistent in practice — but never call `SetGravity` from a
  server-only path and expect the client to predict the changed gravity, and prefer
  writing gravity as an explicit per-tick velocity term (as the wall-run / jump pack do
  with `sqrt(gravityScale)`) when you need it to be exactly predicted.
- **`mv:SetOrigin` during prediction** is fine and rolls back — the mantle/vault arc drives
  the whole traversal through origin writes — but the tick that *ends* it and clears
  `ixTraversal` must re-apply the exit origin+velocity on replays (guard (a)), or the
  landing snaps.
- **Never script an origin the world does not allow — the engine's stuck resolution is NOT
  predicted state.** A scripted `mv:SetOrigin` that puts the hull inside a brush hands the
  penetration to the engine, whose stuck/unstick handling runs off static per-realm throttle
  tables — nothing in the predicted datamap — so the realms can resolve it on different ticks.
  The 2026-08 mantle case: the raw arc lerp put the hull up to 30u inside the ledge for a third
  of every vault (measured over seven recorded arcs), producing an intermittent pure-single-axis
  origin split that grew ~2.8u/command and collapsed at the exit — while every Lua-visible state
  (DTVars, entry/exit origins, gates) compared byte-identical across realms, because the
  divergence lived entirely in the engine's penetration handling. Fix shape: script a path
  measured to be clear (`TraversalPath`, tuned live to 0-in-solid over the recorded arcs), and
  clamp every write with a swept hull trace against static brushes (`SweepTo`) so both realms
  clamp identically. A note for the diagnosis, because five instruments missed it: comparing
  realm state per-command can come back clean while the engine still reports 20u errors — when
  that happens, suspect state you cannot reach from Lua, and go measure the *world* (the arc
  re-trace is what cracked it).
- **Dispatch order is id-sorted and realm-identical.** Movement methods are dispatched from
  `libs/sh_movement.lua`: one engine hook per event walks `ix.movement.ordered`, an
  id-**sorted** list, so the call order is a pure function of the id set — the same on client
  and server. This is deliberate, and NOT what a per-movement `hook.Add` gives you:
  `hook.Call` iterates `pairs(Hooks[event])` in hash order over a table shared with every
  other plugin's hooks, so per-movement hooks can run in a *different* order on each realm — a latent
  desync if two modules ever both write velocity on the same tick. The sorted walk removes
  that hazard. Even so, prefer order-independent guards: at most one module should own the
  velocity on a given tick (each yields to the others' state flags, and jump-press
  contenders defer through shared gates like `CanWallBounce` / `ixWallJumpTime == CurTime()`).
  If you add a velocity-writing module, make it yield the same way rather than relying on
  where its id sorts.
- **Helix ships a shared `GM:Move`** (`gamemode/core/hooks/sh_hooks.lua`) that writes
  `SetForwardSpeed`/`SetSideSpeed` for the ALT-walk (`IN_WALK`) slowdown and zeroes
  velocity while an *act* is playing (reading the non-predicted `actEnterAngle` netvar).
  Our `Move` (momentum/sprint) coexists with it; be aware both run and don't fight over
  the same keys in the ALT-walk / act cases.
- **`SetMaxSpeed` vs `SetMaxClientSpeed`.** In `SetupMove`, `SetMaxClientSpeed` also sets
  `SetMaxSpeed`; in `Move` it does not — set both, identically, on client and server, or
  you get a per-tick speed-cap mismatch. `sh_sprint` sets both.
- **Entity-angle reads are banned in every predicted decision path** — that is
  `GetForward`/`GetRight`/`GetUp`/`GetAimVector`/`EyePos` *and* `EyeAngles()`. They re-read
  the live camera on the client, so every replay of a command sees the CURRENT view, not the
  view the command carried — a mouse turn during the unacked window re-aims the decision on
  each replay while the server keeps the original. Use `mv:GetAngles()` / `mv:GetMoveAngles()`
  (and `mv:GetOrigin() + client:GetViewOffset()` for an eye position). This applies **inside
  `OnPlayerHitGround` handlers too** — no move-data there, so read the command via
  `client:GetCurrentCommand()` (the dodge landing roll and `CommandKeyDown` pattern).
- **`Entity:SetVelocity` on a player is a BASE-VELOCITY write, and base velocity is a
  predicted field.** The wiki entry is easy to misread: `Entity:SetVelocity` binds to
  `CBaseEntity::SetBaseVelocity`, so it *adds* an impulse through `m_vecBaseVelocity`
  rather than setting `m_vecVelocity`. Call it from a server-only path and the client
  never wrote that field, so the ack mismatches and the engine fires a **Full latch
  reset** — the interpolation-history flush, felt as a hitch. Inside prediction, write
  `mv:SetVelocity` on both realms instead; never touch the player entity's velocity from
  a `sv_` hook.
- **The offender may not be our code — grep `helix/plugins/` too.** Helix's bundled
  **`bastion`** plugin cancelled horizontal velocity on *every* landing from a
  server-only `OnPlayerHitGround` (`client:SetVelocity(-Vector(vel.x, vel.y, 0))`), which
  is precisely the trap above. Signature in `cl_showerror 2`: `m_vecBaseVelocity` present
  on the server for one tick and on the client the next, magnitude ≈ run speed, `z`
  exactly `0`, once per landing — while `m_vecNetworkOrigin` differs by only a fraction of
  a unit, because both realms *do* end up stopped and merely split the stop between two
  fields. That hook was cut from `bastion` itself (it also deleted the landing momentum
  this plugin is built to carry — `sh_sprint` owns the high-speed coast precisely so a
  slide leap or wall-jump chain survives touchdown), so nothing in this plugin patches
  around it. When a predicted field mismatches and nothing in `gratua_movement` writes
  it, check the framework's own plugins before hunting further in here. If a landing
  ever *should* kill momentum, implement it here, on both realms, through move-data.
- **A predicted gate must not read state only one realm writes.** `IsGestureSlotBusy` reads
  `client.tweens`, which only the server populates (every gesture call sits in `if (SERVER)`),
  so a gate on it refuses on the server what the client happily predicts — the airdash lost
  its dash exactly this way whenever a jump gesture was tweening (same class the old
  commit 846aa62c removed from other modules).

---

## 7. Detecting prediction errors

Two complementary tools. Use them in this order.

### 7a. Offline harness — `tools/movement_prediction_test.lua` (CI)

Reproduces the replay loop with no game: runs a module's `SetupMove` as first-time-
predicted, then re-runs the **same command** with the move-data rolled back but the Lua
fields left as-is (exactly as the engine does), and asserts the two results agree. A
divergence is an eat. Self-validates with a deliberately-broken canary (must be flagged)
and a guarded canary (must pass).

```bash
bash .agents/skills/gratua-dev/verify.sh prediction
```

Add a scenario when you add a move: construct the firing state, return the rolled-back
velocity/origin, and call `assertPredictable`. If it can't be triggered without a trace,
set `_G.__trace` to a hit. This is the regression net — a future edit that reintroduces an
eat fails CI here instead of only in-game.

### 7b. Live field-level truth — `ix_movement_predtrace`

`movement/sh_predtrace.lua` (baseline-listed, convar off by default). While
`ix_movement_predtrace 1` is set, the client stores its predicted per-command entry state
(origin, velocity, every `ixMove_*` DTVar) and the server sends its authoritative copy for the
same command number; the client prints **only the fields that differ**, with both values:

```
[predtrace] cmd 51234: m_vecVelocity cl=(300.0,0.0,-12.0) sv=(0.0,0.0,-12.0)
[predtrace] cmd 51234: ixMove_slide_SlideEnd cl=105.400 sv=0.000
```

That names the module and the exact variable that diverged, per command. Debug-only (~66 net
messages/s per traced player while on); the shipped cost when off is one convar read per command.

### 7c. Engine truth — `cl_showerror` (server-vs-client origin error)

The offline harness (7a) catches divergences reproducible without the game. To see
the **true** error between what the client predicted and what the server actually did, use
the engine's own check (`CPrediction::CheckError`):

- `cl_showerror 1` — HUD-prints `pred error %6.3f units (dx dy dz)` whenever the client's
  predicted origin for the just-acked command differs from the server's by more than
  `0.5` units (and less than `64`, above which it's treated as a teleport and ignored).
  The number is the error length in units (inches).
- `cl_showerror 2` — also prints the specific predicted **field** that differed
  (`[Tick N] NNN C_BasePlayer::m_vecVelocity - …`) and "Full/Partial latch reset!" lines.
- `cl_predict 0` — turn prediction off entirely to confirm a bug *is* prediction-related
  (movement will feel laggy but won't jitter from misprediction).
- Correction smoothing: `cl_smooth 1` / `cl_smoothtime 0.1` (default) — the view error is
  offset by the full delta and decays linearly to zero over `cl_smoothtime` seconds. Set
  `cl_smooth 0` to see the raw snaps.
- `cl_pred_optimize 2` (default) skips re-predicting old commands **while there are no
  errors** — so an eat may only manifest visibly right after some *other* prediction error
  forces a full replay. Don't be fooled by intermittency.

---

## 8. Checklist for a new movement module

1. Drive everything off **move-data + the synced clock**: `mv:Get/SetVelocity`,
   `mv:GetMoveAngles`, `cmd:KeyDown/KeyPressed`, `CurTime()`, `engine.TickInterval()`.
   Never `RealTime()`, live input, `math.random`, or un-rolled-back globals for movement.
2. Keep predicted move state on a **`MOVEMENT:NetworkVar`** (§3) — the engine rolls it back,
   so the move re-predicts cleanly. Anything left in a plain `client.ixFoo` is **not** rolled
   back; use it only for cooldowns/start-gates (leak-safe) or as a NetVar-style *mirror* for
   remote-facing readers. Never treat a plain field as predicted state.
3. With the state on a DTVar, a one-shot impulse needs **no guard** — the firing command
   re-detects and re-fires on replay. Only if you can't migrate the state (cross-plugin reads
   on remote players, slot budget) fall back to a **re-apply guard** (§5a/b). A move that
   re-derives velocity from the clock every tick needs neither (§5c).
4. Gate accumulators on `IsFirstTimePredicted()` (§5).
5. Gate manual effects (particles, non-`EmitSound` sounds) on `IsFirstTimePredicted()`
   (§4). Keep SFX/gestures/net in `if (SERVER)` where possible.
6. Predict off **DTVars** (or the plain field where a mirror is needed); replicate cosmetics
   off **NetVars**. Never gate velocity on `GetNetVar`.
7. A raw-key trigger (a `PlayerButtonDown` flag) is **not predicted** — sample the key in a
   client `CreateMove` and OR a spare command bit (`IN_GRENADE1`/`IN_GRENADE2`) into `cmd`, then
   read it with `mv:KeyDown`/`KeyPressed` so both realms trigger on the same command (see
   `sh_dodge.lua`, `sh_grapple.lua`).
8. **Yield** to the other active states (`ixSliding`, `ixWallRunning`, `ixTraversal`,
   `ixThrusting`, `isvector(ixDodge)`, …) so the dispatch order can't matter.
9. Add an `assertPredictable` scenario to `tools/movement_prediction_test.lua` (seed predicted
   state via `ply.dt = {ixMove_<id>_<name> = …}`, which the harness rolls back like the engine).
10. Test in-game with `cl_showerror 2` (and `cl_pred_optimize 0` to force full re-prediction so an
    eat can't hide behind the optimizer); a clean move produces no `pred error` lines for its state.

---

## 9. Reference

**GMod wiki:** `Prediction`, `Prediction_Examples`, `Game_Movement`, `Lua_Hooks_Order`,
`GM:SetupMove`, `GM:Move`, `GM:FinishMove`, `GM:PlayerTick`, `GM:StartCommand`,
`GM:CreateMove`, `Global.IsFirstTimePredicted`, `Global.GetPredictionPlayer`,
`Player:GetCurrentCommand`, `Entity:NetworkVar`, `CMoveData`, `CUserCmd`,
`CMoveData:SetMaxClientSpeed`, `Enums/IN`, `ConVars_In_Garrysmod` (all under
`wiki.facepunch.com/gmod/`).

**Valve wiki:** `Source_Multiplayer_Networking`, `Prediction`, `Interpolation`,
`Lag_Compensation`, and Yahn Bernier, *Latency Compensating Methods in Client/Server
In-game Protocol Design* (GDC 2001).

**Source SDK 2013 (`ValveSoftware/source-sdk-2013`):**
`game/client/prediction.cpp` (`RunCommand`, the replay loop, `CheckError`),
`game/client/prediction_private.h` (`MIN_PREDICTION_EPSILON 0.5f`,
`MAX_PREDICTION_ERROR 64.0f`), `game/client/c_baseplayer.cpp`
(`BEGIN_PREDICTION_DATA`, `NotePredictionError`, `m_nTickBase`),
`game/shared/predictioncopy.cpp` (`CPredictionCopy` — the rollback/compare engine),
`game/shared/gamemovement.cpp` (`ProcessMovement`, `CheckJumpButton`, `Friction`,
`AirAccelerate`), `game/shared/baseentity_shared.cpp` (`SetPredictionRandomSeed`),
`public/datamap.h` (`DEFINE_PRED_FIELD`, `FTYPEDESC_NOERRORCHECK`).

**Helix core:** `gamemode/core/hooks/sh_hooks.lua` (shared `GM:Move`,
`GM:CalcMainActivity`, `GM:StartCommand`), `gamemode/core/libs/sv_networking.lua` +
`cl_networking.lua` (`SetNetVar`/`SetLocalVar` = net messages, not predicted),
`gamemode/core/hooks/sv_hooks.lua` (`SetWalkSpeed`/`SetRunSpeed` from `ix.config`),
`plugins/stamina/sh_plugin.lua` (the canonical "predict a netvar-lagged value locally,
reconcile on `OnLocalVarSet`" pattern).

**Key constants:** `TICK_INTERVAL ≈ 0.015` (66 tick), `MULTIPLAYER_BACKUP = 90`,
`MIN_PREDICTION_EPSILON = 0.5`, `MAX_PREDICTION_ERROR = 64`. **Key convars:** `cl_predict`,
`cl_showerror` (1/2), `cl_smooth`, `cl_smoothtime` (0.1), `cl_pred_optimize` (2),
`cl_interp` (0.1).
