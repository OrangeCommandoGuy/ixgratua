# Gra'tua Events

Data-driven, SQL-persisted world **events**: an admin authors a node-graph that, when
toggled ON, spawns entities, drives map logic, and applies area effects — and it persists
across map restarts. Companion library: **`!gratua_regions`** (`ix.region`, the polygon/box
area primitive with `RegionEnter`/`RegionLeave` hooks).

Historical design docs: `docs/event-system/PLAN.md`, `EDITOR_SPEC.md`. Current critical
review + roadmap: `docs/event-system/REVIEW-2026-07.md` — read it before adding features.

## Folder hierarchy

The boot (`sh_plugin.lua`) is an ordered `IncludeDir` manifest; `libs/` auto-loads first.

```
libs/      sh_core (node+kind registries, NodeKind, pure condition/var helpers) · sh_sanitize · sv_sql (ix_events) · sv_maptargets
meta/      sh_event (ix.meta.event, GetSaveData) · sv_event (Activate/Deactivate/Suspend/Resume/Teardown)
event/     sh_event (ix.event registry, New/Register/Toggle, NormalizeZones/NormalizeLOS, GetIssues)
node/      sh_flow/sh_world (type schemas) · sv_world (server Run bodies + emitters + music)
entity/    sh_kinds (kind schemas + whitelists) · sv_spawn (+ ResolveActor) · sv_kinds (per-kind handlers) · sv_triggers
runtime/   sh_simulator (pure headless walker) · sv_runtime (real execution + live branch eval + signals)
area/      sv_kick (fade+teleport+cinematic) · sv_hazard (zone DPS)
editor/    sh_commands · sv_editor (round-trip)
derma/     cl_eeditor_main/graph/inspector/scene/viewport/widgets/util (the editor UI)
```

## Data model (the `ix_events.data` JSON blob)

```lua
{ id, name, map, author, active, version,
  suspend, oneShot, fired, autoReset, cooldown,
  variables = {{key, type, default}},
  graph = { start = "n1", nodes = { n1 = {kind=, next=, x=, y=, ...} } },
  placedEntities = { {id, kind, class, pos, ang, params, triggers, spawnChance, losHidden}, ... },
  roles = { {id, name, required, ref, fill, radius}, ... },
  losFade = { enabled, color = "r g b", alpha, fadeIn, fadeOut, range, cone },
  areas = { {
    id, name, shape = "poly", regionVerts = {{x,y},...}, zMin, zMax,
    kickOnEnter, exitPoint, exitAng,
    kickCinematic = {text, fadeColor, fadeTime, holdTime},
    hazard = {dps, type},
    onEnter = "<signal>", onLeave = "<signal>",
  }, ... } }
```

**Variables** are declared in the definition inspector (key, type, default — defaults are
type-coerced on save) and seed the runtime var table on activation; `setVar` and `branch`
var conditions offer a picker of declared keys plus a manual field.

**Canonical node key is `kind`.** Older blobs stored `type`; `ix.event.Sanitize` migrates
`type` → `kind` on save/load, and `ix.event.NodeKind(node)` reads either. New code writes
`kind` only.

**Built-in node kinds (20):** `start` · `onStop` · `end` · `wait` · `waitForSignal` · `waitForCleared` · `escort` ·
`branch` · `setVar` · `fireHook` · `toggleEvent` (flow); `spawnEntities` · `wave` · `despawn` (spawn);
`mapIO` · `doorControl` (map); `kickPlayers` (players); `music` · `particle` · `sound`
(fx). A `branch` routes on its `conditions` (an ANDed list, all editable in the
inspector) to `branch.t` / `branch.f`.

The inspector builds a node's parameter fields **from its registered `arguments`** — a
kind gets its UI for free, and the argument `type` picks the control: `number` scrub,
`bool` toggle, `signal` picker, `actor` (a placed entity or a cast role), `vector`
(world-pick, hidden when the sibling named by `hideIf` is set), and `sound` / `particle`
/ `composition`, which each borrow the matching browser from the cinematic suite and
degrade to a plain text field when that plugin is absent.

**`waitForCleared`** parks the walk until every tracked spawned entity matching its
`selection` (or `refs`; empty = all) is dead or gone — "when the ambushers are dead,
advance". Re-checked whenever an event entity is removed. **`wave`** spawns its selection
immediately and re-spawns it every `delay` seconds for `waves` rounds (0 = until the event
turns off); the timer is tracked, so teardown/suspend stops it.

**Escort to Route Finish** (`escort`) waits for a saved tracked loader on the current map.
Place it after the beat that should unlock the delivery. When the graph reaches the step,
it reserves the loader at the start. A nearby player with an active character can press
Use to lead it; no quest is required. Connect the next edge to a **Map I/O** node to
enable a map trigger or fire the cutscene relay. Only arrival advances the graph, and the
loader stays at the finish while the event remains active. Give the cutscene time to play
before stopping or auto-resetting the event if the loader is in shot.

An event cannot take a loader already reserved by a quest or another event. If the loader
is missing, busy, or cannot be placed at the start, fix the problem and restart the event.
Stopping or suspending releases it back to its prior pose when that space is clear.
Resuming a suspended event restarts an unfinished escort at route start; it does not replay
a completed arrival. The simulator shows the wait without moving anything. This node is not
allowed on an **On Stop** path.

**Condition types** (ANDed): `var`, `flag` (pure, headless-testable) + `areaCount`,
`playerCount`, `spawnedAlive` (`{selection, op, value}` over the event's live spawned
entities), `randomChance` (live, server-only). Not-equal is spelled `~=` — a literal
`!=` cannot appear in these data strings because the GLua→Lua transpiler used by the test
harness rewrites `!=` inside string literals too.

**Emitters.** `particle` and `sound` both resolve `ref` through `ix.event.ResolveActor`
(a cast role first, then a spawned entity by def id) and ride that actor; with no `ref`,
or one that no longer resolves, they fall back to the node's own authored `pos`
(`ix.event.EmitterPos`). `sound` emits from the actor via `EmitSound` or into the world
via `sound.Play`, with `level`/`pitch`/`volume` clamped server-side. `particle` fires a
one-shot `ParticleEffect` unless `loop` is set, in which case it spawns a tracked
`info_particle_system` the event owns.

**Music lifecycle.** A `music` node starts a 2D soundstream (`Soundstream:Play`,
composition id) with `fade` as the fade-in; the event owns it from then on —
`Teardown`/`Suspend` stops it (`ix.event.StopMusic`). A `music` node with an **empty
track stops** the event's music mid-graph.

**Suspend is reversible, teardown is not.** Suspending stops the owned music and removes
the looping particle systems, but keeps the records needed to rebuild them, and `Resume`
re-applies both (`SuspendMusic`/`RestoreMusic`, `RestoreParticles`) — otherwise a
suspended event would lose its fx forever, since the graph has already walked past the
nodes that started them. `Teardown` drops the records too (`_fx`, `_musicTrack`), so a
torn-down event restores nothing on a later resume.

## Zones

Each zone becomes its own region `"event:<id>:<zoneId>"` (both segments colon-free so the
key splits back). A legacy single `area` migrates to `areas[1]` (`NormalizeZones`).

**Kick.** `kickOnEnter` requires `exitPoint` — without one the kick is a no-op (a fade with
no teleport would strobe the player every re-enter tick; validation warns). Sequence:
`ScreenFade OUT+STAYOUT` over `fadeTime` → teleport to `exitPoint`/`exitAng` at `fadeTime` →
stay black for `holdTime` → `ScreenFade IN` over `fadeTime`. The `kickCinematic.text` line
is netted to the kicked client (`ixEventCinematic`, chat for now). All of it is authorable
in the zone inspector (exit point via world-pick).

**Zone signals** (the trigger-volume seam). `zone.onEnter` / `zone.onLeave` name signals
emitted when a player enters/leaves that zone while the event is active — a parked
`waitForSignal` node wakes on them, so the graph can react to player movement ("when
someone walks into the back room, spawn the guards"). The hooks `OnEventZoneEnter` /
`OnEventZoneLeave(event, zone, client)` fire for every active-event zone regardless.

**Hazard.** `zone.hazard = {dps, type}` damages every player inside the zone while the
event is active (`burn`/`shock`/`poison`/`radiation`/`generic`), applied on a 0.5s tick
scaled to true DPS and gone the moment the region comes down. A volume property, not a
graph node — sequence steps don't hurt people, places do.

## Spawn-cover fade (LOS)

Per-**event** (`def.losFade`). When a `spawnEntities`/`wave` node fires, any player
**facing a spawn point** (within `range`, inside the view `cone`, clear trace) gets a
**one-shot** engine `Player:ScreenFade(SCREENFADE.OUT)` to `color`/`alpha` over `fadeIn`
seconds; the entities materialise once the screen is fully covered, and the fade
auto-recovers (no `STAYOUT`) after `fadeOut` seconds of hold — so the pop-in happens behind
the fade. Nobody looking (or the fade off) → the batch spawns immediately, no delay.
Server-only: `ScreenFade` is server-called and engine-networked, so there is no client
module and no per-frame overlay to fight the kick's or a cinematic's engine fade. Knobs:
`color` ("r g b"), `alpha` 0–255, `fadeIn` (fade-to time, and the spawn delay), `fadeOut`
(cover hold), `range`, `cone` (view-dot threshold), plus a per-entity `losHidden` opt-out
(that entity's spawn point never triggers a cover) in the entity inspector.

## Entity kinds

`prop`, `nextbot`, `npc`, `sent`, `maplogic`, `marker` — each with a spawn-class whitelist
plus an inspector schema; new kinds = one handler in `entity/sv_kinds.lua`. The inspector's
per-kind params match what the spawn handlers actually consume — when adding a param, add
it to the kind's `arguments`, the spawn handler, and the inspector builder together.

**Markers**: the staffing slots (`sit`/`lean`/`work`/`guard`) spawn a tagged
`gc_nb_idlespot` that calm nextbots claim. The old `spawn`/`teleport`/`lookAt` "anchor"
slots were cut — they spawned nothing and no consumer ever read their position.
`IsStaffSlot` still guards the spawn handler so a legacy blob carrying one is a no-op
rather than an error.

**Nextbot `post`** maps via `ix.event.PostToOrder` to the nextbot order system: `hold`,
`defend` (+`postRadius`), `patrol`, `free`. **Factions:** the plugin registers `hostile`,
`friendly` (mutually enemy) and `neutral` as real nextbot factions at load, so bots tagged
with them fight each other as authored; `"friendly"` additionally flips
`friendlyToPlayers` at spawn. Any other string is passed through as a faction id —
register it with `ix.nbFactions.Register` or it degrades to neutral relations.

**Entity triggers**: `def.triggers = {onSpawn, onDeath, onUse, onDamaged}` map world events
on the spawned entity to graph signals (`ix.event.FireEntityTrigger` → `EmitSignal`).
Teardown/despawn sets `ent.ixEventTeardown` before `Remove()` so a cleanup never fires
`onDeath` (EntityRemoved runs end-of-frame — the flag must live on the entity).

**Roles** are casting slots: each binds a placed entity (`ref`); a `required` role that
can't cast aborts the whole activation (nothing half-spawned remains, staff notified via
`OnEventCastFailed`). `fill = "spawn"` (default) spawns the ref at activation;
`fill = "nearest"` **borrows** the closest live, unowned world entity of the ref's class
within `radius` (default 1024) and falls back to spawning when none matches. Borrowed
actors are never tracked for teardown — the event releases them (`ixEventRole` cleared)
instead of removing them. Role-managed entities are skipped by graph spawn nodes.
`EVENT:GetRole(id)` returns the cast actor.

## Runtime

`ix.event:Toggle(id, true)` → `EVENT:Activate()`: cast roles, create regions, walk the
graph from `start` (`wait` defers on a tracked timer, `waitForSignal` parks until
`EmitSignal`, `waitForCleared` parks until its selection is dead, `branch` evaluates live
conditions, every other node runs its `Run` body and falls through to `next`).
`Toggle(id, false)` → `Deactivate()`: teardown (or **suspend** — hide+freeze, timers
paused, and the nextbot brain halted via an `ixEventSuspended` guard in
`nb_core`'s `BehaveUpdate` — when `def.suspend` is set; resume restores entities, timers,
regions and environment in place).

**On Stop** is an optional second entry card. Add it from the node menu and link its
output to the actions that should run when the active event is turned off. For example,
use `Start → Map I/O (Close)` and `On Stop → Door Control (Open)` on the same target.
The stop chain runs once per deactivation, including editor Stop and auto-reset. It can
read the live variables and cast before cleanup. Ordinary door reversals run first on
non-suspended events, so authored stop commands have the last word. Suspension keeps
its normal snapshot; On Stop still runs when the event is suspended.

The shutdown walk is immediate: waits, spawns, waves, looping particles and starting
music belong on the activation chain. Map I/O can still use its own delay. Reaching the
ordinary `End` node only ends the current walk; it turns the event off later only if
auto-reset is enabled.

**Toggle Event** (`toggleEvent`) controls another event available on this map. Select a
target and choose **Turn on**, **Turn off**, or **Toggle** (flip its current state).
It works on both Start and On Stop paths, through the target's normal lifecycle and
activation limits. For example, use `Start → Toggle Event (Turn on)` and
`On Stop → Toggle Event (Turn off)` to run two events together. A missing target or a
link back into the current chain does nothing. During map startup, these nodes apply
after saved active events have been restored. Use an explicit action instead of Toggle
if you want the same target state on every replay.

Active events re-instate on
map load once BOTH the map has settled AND the async DB load has finished (the
`ixEventsLoaded` hook) — entities re-spawn fresh from defs; nothing live is persisted.

**Lifecycle knobs:** `oneShot` (fires once ever — `fired` is set only after a
*successful* activation, so a failed role-cast doesn't burn the shot), `cooldown` (secs
after deactivate before `Toggle` works again; in-session), `autoReset` (secs after the
graph reaches `end` → auto-deactivate). `CanActivate` also enforces
`LIMITS.maxActive` (default 12) for gameplay toggles; raw `Activate` (play-test, restart
re-instate) bypasses the policy gate.

**Editor save/play while live:** `StoreEditorDef` deactivates the previous object (its
tableau is torn down — never orphaned) before swapping the registry entry; the save
handler re-activates the new def if it was live, the play handler restarts it fresh.

## Public API & hooks

`ix.event:Register/Get/GetAll/IsActive/GetActive`, `ix.event:Toggle(id, bOn)`,
`ix.event.EmitSignal(event, signal)`. Hooks: `OnEventToggled(event, bOn)`,
`OnEventActivated/Deactivated(event)`, `OnEventNodeRun(event, nodeID, node)`,
`OnEventSignal(event, signal)`, `OnEventZoneEnter/OnEventZoneLeave(event, zone, client)`,
`OnEventCastFailed(event, roleLabel)`, plus the region engine's
`RegionEnter/RegionLeave(region, client)`.

**Quest ↔ event:** quest `fireHook` action → `PLUGIN:ixEventToggle(character, value)` →
`ix.event:Toggle(value, true)` (and `ixEventToggleOff`). The `gratua_quests` `event`
objective completes/fails on `OnEventActivated/Deactivated/OnEventZoneEnter`.

## Editor

`/EventEditor` (admin): world viewport (cinematic flycam) + scene rail + unified inspector
+ collapsible graph dock. Save round-trips through `sv_editor.lua` (admin-gated, sanitised,
validated, persisted, re-registered, `ix.log` audited). The editor opens with nothing
selected. Use **Events** to pick a saved event, or **+ Event** to create a blank event
with just a Start node. Export copies the event's JSON blob to the clipboard. `sent` and
`maplogic` params are authored as `k=v` keyvalue lines (passed verbatim to `SetKeyValue`
at spawn).

**Tools:** `Q` select · `E` place · `T` zone. There is no separate gizmo tool — the
translate/rotate gizmo is live on the selected entity in any non-drawing tool, which is
what the old `R` mode already did.

**Undo.** `Ctrl+Z` / `Ctrl+Shift+Z` (or `Ctrl+Y`) walk the per-event history, which
snapshots the **whole** definition — graph, entities, roles and zones alike. While the
zone tool has a polygon open, `Ctrl+Z` instead walks back one vertex, so a misplaced
point costs one keystroke rather than the whole outline; the keystroke falls through to
the event history once the draft is empty. Undo restores the zone inspector when a zone
was selected.

The eleven in-world `/EventEditArea` · `/EventEditProps` commands were **cut** — the
editor's `T` and `E` tools plus the gizmo author the same data with live preview.

Debug: `/EventToggle <id> [on]`, `/EventList`.

## Verification

GMod can't boot headless; the pure logic runs under CI via `tools/event_runtime_test.lua`
(graph walk / signals / lifecycle / emitters / sanitize / round-trip) and
`tools/region_test.lua`; the editor logic under `tools/event_ui_test.lua` +
`tools/event_layout_test.lua` (`tests/derma_sim.lua`, which also covers the zone undo).

```
bash .agents/skills/gratua-dev/verify.sh region event eventui eventlayout
```
