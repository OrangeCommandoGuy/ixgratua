# gratua_nextbots — internals reference

Code is comment-free by policy; the contracts and rationale live here. README.md is the
user-facing overview (commands, setup, feature tour); this file is for people editing the
Lua. Anchors are `dir/file.lua` under `plugins/!!!gratua_nextbots/`.

## Scheduling & LOD ladder (nb_core)

A bot's server cost is governed by four stacked levels; each level only runs if the one
above allows it.

| Level | Where | Rule |
|---|---|---|
| Behaviour coroutine | `nb_core/behaviour.lua` | One coroutine per bot (`BehaveThread`), body = `RunBehaviour` → `CustomBehaviour`, then `coroutine.wait(GetThinkInterval())`. |
| Distance think LOD | `GetThinkInterval` | Idle think slows with distance to the nearest non-noclip player: `runBehaviourTime` inside `thinkNearDistSqr`, lerped up to `thinkFarInterval` at `thinkFarDistSqr`. Combat tactics yield per tick and are unaffected. |
| PVS dormancy | `BehavePVSCheck` | Checked every 1–4 s (jittered). No player in PVS + calm (`GetStatement() == 1`) + `timeBeforeDeactivation` grace elapsed → the coroutine is dropped. Grace refreshes while any player stays in PVS so deactivation is measured from the *last* player leaving. |
| Deep sleep | `EnterDeepSleep` / `ExitDeepSleep` | Opt-in (`allowDeepSleep`); no shipped bot opts in today, it is kept as a core capability for a future non-combat derivative. On top of dropping the coroutine, sets `EFL_NO_THINK_FUNCTION` so the engine stops calling Think. A jittered engine timer (`nbDeepWake`, engine timers fire regardless of the EFL) polls `AnyPlayerInPVS` and wakes the bot: EFL cleared, timer removed, coroutine restarted only if a player is actually present and the bot is not held by a dialogue. |

`ixEventSuspended` (set by gratua_events) short-circuits `BehaveUpdate` entirely.

### Observer LOD

Cosmetic work is skipped while no player can *see* the bot (`IsObserved`, a PVS check
cached `observeCheckInterval` ≈ 0.33 s):

- `BodyUpdate` skips the move-blend pose (`nb_core/init.lua`).
- `BehaveUpdate` resumes the coroutine only every Nth eligible tick — `unobservedCombatStride`
  (2) with live targets, `unobservedIdleStride` (4) without. Locomotion continues following
  the current path, so nothing pops when a player rounds the corner.

### OnBehaviourStopped — the claim-cleanup seam

Whenever the coroutine is intentionally **abandoned** (PVS deactivation, deep sleep, a
dialogue hold, `ResetBehaviour` from an RTS re-order or FSM `Transition(..., true)`, a
resume error), `OnBehaviourStopped()` fires. A suspended coroutine holding a claim across
a yield never runs its own post-yield release, so without this seam the claim leaks.
nb_core's default releases the held idle spot (`self.heldSpot` → `ReleaseHeldSpot`, also
run from `OnRemove`). Any code that claims a resource across a yield must track it on
`self` and release it here — the idle spot routine does (`heldSpot`).

### Out-of-world watchdog

`nb_core/init.lua` Think removes any bot below z −16384 (beneath the engine's map-coordinate
limit; no valid map has geometry there). A bot that escapes the world free-falls to the
engine's coordinate floor, spams `SetAbsOrigin` warnings forever, and still counts as a live
zone-roster member — removal frees the slot so the zone director respawns it on real ground.

### Hull, unstick and fall guard (nb_core/init.lua)

The locomotion hull IS the collision bounds, and `SetModel` derives those from the
model's bbox. Several player models carry a bbox floor below zero (`luxe.mdl`:
mins.z −7.96), so a bot placed at floor level spawned *inside* the floor: the engine
treated it as airborne, never damped its velocity, every move trace started solid, and
the AI read as "bots never move" (loco velocity == desired speed, entity velocity 0,
`IsOnGround()` false). `ApplyHull()` re-applies `hullMins/hullMaxs` (player hull,
−16..16 × 0..72) after EVERY `SetModel` (core Initialize, base Initialize,
`SelectClass`). Diagnose with a hull trace at the origin plus `loco:IsOnGround()`.

`IsHullFree(pos)` / `FindFreeHullPos(pos)` (lifts 0..48 × ±24 nudges, then the
nearest nav-area centre) are the shared free-spot search; the spawner's `FreePos` is a
thin wrapper. `UnstickCheck` runs from Think every `unstickInterval` (0.5 s) and only
acts on an AIRBORNE bot — an on-ground hull that overlaps a lip or slope is normal and
must not be teleported: airborne + solid twice in a row → `FindFreeHullPos` or the last
free ground position; airborne + free for `fallChecks` (2) checks → back to
`lastGroundPos`. Both fire well before the −16384 watchdog, which is now the backstop.

### Engine update rates (measured)

`Think` runs every tick (79 of 80); `BodyUpdate` runs at the NextBot update rate, ~9–10 Hz
(`nb_update_frequency`), and the SERVER origin only moves on those updates (9 of 66 ticks).
So per-tick work — the pose reconcile and the footstep strides — lives in `Think`, and
anything measuring displacement per tick must tolerate 5–6 zero ticks between moves.

### Footsteps (nb_core/footsteps.lua, shared)

Player models carry no foot animation events and a NextBot's velocity is not networked, so
the old client-side emitter was silent by construction. `StrideFootsteps()` (server, from
Think) accumulates the horizontal origin delta and emits every `footstepStrideWalk` (52) /
`footstepStrideRun` (74) units at `footstepLevelWalk/Run` (62/72), resetting only after
`footstepIdleTicks` (12) near-zero ticks or a `footstepTeleportDelta` (100) jump. Per-class
`footstepSounds`; `footstepsByEvent` re-enables the client anim-event path for models that
have one. The client `Footsteps()` no-op exists because a plugin reload re-serves the
boot-snapshot `cl_init.lua` whose `Think` still calls it.

### Busy windows and deferred resets (behaviour.lua, nb_base_fsm/init.lua)

Reset sites — every place the behaviour coroutine is replaced: `Transition(state, true)`
from `OnTargetAdd` (idle/search → encounter), the encounter → combat hop, `RunCombat`'s
search/idle exits, `hearing.lua`/`vision.lua` investigate → search, orders
(`control.lua`), and `AddToCoroutine(fn, true)` from the danger reflex. Reloads no longer
reset anything (gesture + entity timer, `bReloading` gate). An action that must finish —
grenade throw, heal, reload gesture, melee — wraps itself in `BeginBusy(duration)` /
`EndBusy()`; while `IsBusy()`, a reset-transition is queued in `pendingTransition` and
applied by `BehaveUpdate` the tick the window ends, so the throw lands before the state
changes. The danger reflex still interrupts immediately unless `reflexRespectsBusy`.

## Manager (runtime/sv_nextbot_manager.lua)

Registry of live bots + per-tick budgets + a spatial grid + phase profiling.

- **Budgets** interpolate between `budgetTiers` rows by live bot count: `behaveMs`
  (coroutine-resume wall clock per tick), `computeMs` (path A*), `scan` (vision scans per
  tick), `maxSlide` (anti-starvation: a bot denied that many times in a row runs anyway).
  The first grant of a tick always passes so one overrunning consumer can't deadlock a
  budget. `nbDebugPerf` prints grant/deny/forced counts and per-phase ms once a second.
- **Grid**: 2D XY buckets of `GRID_CELL` = 256 u, rebuilt lazily on the first query of each
  tick from the registry (bots only — never props/players). `GetBotsInRadius(origin, radius,
  maxCount, out)` visits cells in expanding rings, so `maxCount` returns approximately the
  nearest N and stops early; the final ring may overshoot slightly. The real test is 3D
  `DistToSqr` — the grid only narrows candidates, so tall maps stay correct. Includes the
  querying bot; callers skip self.
- **Buffer contract**: pass `out` (a caller-owned table) to skip the per-call allocation;
  the stale tail is cleared and the same table returned. Used by the separation steer
  (10 Hz per moving bot — the hottest query). A scratch buffer
  must be consumed before the next call from the same scope; never hold one across a yield.
- **Phases**: `PhaseStart/PhaseEnd/PhaseAdd` accumulate wall-clock per named phase.
  Component phases (`combat.decide`, `teamwork.allies`, `move.separation`, `path.compute`)
  nest under `behave` and each other — read absolute ms per row, don't sum.

The spatial grid is rebuilt once per tick; a bot removed later in the same tick is still
in its bucket, so `collectCell` checks `IsValid` (a NULL entity there killed the caller's
behaviour thread mid-fight).

## Movement (nb_core/movement.lua)

- `MoveToPos2(pos, bRun, options, abortFunc)` is the coroutine-side path walk; `abortFunc`
  is polled per tick and must be cheap.
- **Separation steer**: `ApplyMoveSeparation` runs at most every `separationInterval`
  (0.1 s) while pathing, blends `GetSeparationOffset()` into the approach goal so bots bow
  around each other instead of wedging. nb_core's offset pushes away from *every* bot within
  `separationRadius` (56 u, weighted closer-is-stronger, grid-backed, nearest-8 cap);
  `nb_base/teamwork.lua` overrides it with an ally-aware version. Combat bots are
  `MASK_NPCSOLID_BRUSHONLY` so firefights don't wedge.
- **FaceOpenYaw(bYield)**: probes `openYawOffsets` (0, ±60, ±120, 180 relative to current
  yaw) with 160 u brush traces and faces the most open direction, preferring the current
  facing when already clear (early-out on a full-fraction probe). Called once per wander
  arrival — this is the anti-wall-stare measure; keep it off per-tick paths.
- **Locomotion ramp** (`SetLocoActivity`, nb_core/animation.lua): every time the loco
  activity changes it re-applies `SetAcceleration(moveAcceleration)` /
  `SetDeceleration(moveDeceleration)`. These are `CLuaLocomotion` *rates* in units/second²
  (how fast velocity slews toward/away from the desired speed), **not** speeds — the engine
  default is 400. Ours are `600 / 600`: middle-weight, deliberately between snappy combat
  (~1000+) and heavy (~250). A finite deceleration is the prerequisite for the arrival ramp;
  with the engine default the bot would still coast, but `MoveToPos2` drives the ease-in
  explicitly rather than trusting the governor's `1-(v/desired)^4` curve.
- **Arrival ramp** (`ArriveSpeed`, movement.lua): instead of letting the engine hard-stop on
  the goal, `MoveToPos2` ramps the desired speed down linearly over the last
  `arriveSlowRadius` (120 u) so the bot decelerates *into* a fixed goal. The per-tick check
  is fed **squared** range (`GetRangeSquaredTo`, no sqrt) and early-outs while
  `rangeSqr >= radius²`; the single `sqrt` only runs once inside the radius. Speed floors at
  `arriveMinSpeedFrac` (0.15) of full so the bot still creeps the last few units and touches
  down instead of stalling short. `arriveSlowRadius = 0` disables it (old hard-stop).
  Disabled while chasing a moving target (`options.noArrive`) — a live chase wants full speed
  the whole way; only fixed goals (wander/patrol/regroup destinations) ease in.

- **NavClamp(pos)**: every hand-built movement target (strafe step, backpedal,
  cover-ally guard point, reflex flee point, formation slot) is clamped onto the nearest
  nav area (`navClampRange` 600). A `PathFollower` computes to the nearest area and then
  walks a STRAIGHT final segment to an off-mesh point, and `loco:Approach` has no ledge
  sense at all — an unclamped guard point marched a bot off the hangar edge and out of
  the world.

## Idle behaviour

- **Wander target quality** (`nb_base/idle.lua` `GetIdleWanderPos`): candidate nav areas come from `navmesh.Find` around
  `idleHomePos`; areas smaller than `idleWanderMinAreaSize` (48 u) a side are skipped
  (slivers hug walls/corners) but remembered as a last-resort fallback; the random point is
  pulled 25 % toward the area centre (`LerpVector`) so targets sit off walls; water and
  points closer than 128 u are rejected. There is deliberately **no** whole-map fallback: no
  areas near home → no wander this cycle.
- **Combat idle** (`nb_base/idle.lua`): priority order is heard-noise investigate →
  formation hold (followers cohesion-lock to the leader) → patrol step → idle-spot routine
  (`idleRoutineChance`) → regroup → wander → glance + gesture. `FaceOpenYaw(true)` runs
  after regroup/wander arrivals.
- **Idle spots** (`world/sv_nextbot_idlespots.lua`, `gc_nb_idlespot`): map-placed markers
  with a tag (`seat`, `bar`, …) mapped per archetype to loop sequences via `idleSpotAnims`.
  Claim/Release single-occupancy with no timeout, so a claim MUST be tracked on
  `self.heldSpot` (the combat spot routine does) — `OnBehaviourStopped` /
  `OnRemove` then free it when the coroutine is abandoned or the bot despawns. The spot
  marker renders only to noclipping admins.

## Conversations & the dialogue bridge

- **Conversation runtime** (`social/sv_nextbot_conversation.lua`): deliberately not the
  gratua_dialogues engine — a line-script walked on one server timer per session
  (`ixNbConv_<id>`). A script is data: `{lines = {{slot=, gesture=, sound=, hold=}, ...}}`;
  `slot` indexes the participants array. Each step: everyone faces the speaker, the speaker
  faces the others' centroid, gesture + voice line, then the next line after `hold`.
  `Finish` is idempotent (`session.finished`), removes the timer, clears `nbConvSession`,
  fires `onFinish`. `NextLine` is pure for the headless suite. Unknown gestures/sounds
  no-op, so pacing alone still reads as turn-taking. It has no caller in-tree today —
  it is the generic surface for scripted bot-to-bot exchanges.
- **Player dialogue bridge** (`social/sv_nextbot_dialogue.lua` + `nb_core/dialogue.lua`):
  gratua_dialogues fires `DialogueBegan`/`DialogueEnded`; `NbEnterDialogue` lifts deep sleep
  (EFL + wake timer cleared without restarting the loop, since `nbInDialogue` gates
  reactivation), drops the coroutine, releases claims via the seam, faces the initiator.
  `NbExitDialogue` clears the flag; `BehavePVSCheck` restarts the loop on its next pass.

## Zones (spawning/sv_nextbot_zones.lua, meta/sv_nextbot_zone.lua, sv_nextbot_zone_shapes.lua)

Per-zone presence-gated directors (L4D Active-Area-Set model): one 1 s timer steps every
registered zone; an idle zone costs a presence check and holds zero live entities.

- **Zone** = shape + spawn profile (`class`, `faction`, `cap`, `spawnPerCycle`,
  `activationPad`, `emptyGrace`, `policy`, `guardRadius`, `waveRespawnAt`) + live roster
  (`bots`, pruned by `CountLive`). `Register` on an existing id despawns the old zone first.
- **Director step**: player within shape + `activationPad` → policy update (spawn);
  otherwise, once `emptyGrace` elapses with the zone active → `DespawnAll`.
- **Policies** (`ix.nbZonePolicies`): `keepToppedUp` fills `cap − CountLive()` at most
  `spawnPerCycle` per tick; `wave` spawns `cap` once live count ≤ `waveRespawnAt` (0 =
  cleared). A policy is `{Update = function(zone) end}` — drop-in extensible.
- **Spawn placement**: `FindSpawnPos` samples the shape volume, snaps each candidate through
  `ix.nbSpawner.SnapToGround` (reject, never heal, when unstandable), and returns only a
  point hidden from every player. All standable spots visible → nil, batch skips, retried
  next tick (no on-camera pop-in). No standable ground at all → one-shot console warning
  (zone authored over missing navmesh). A wave batch can come up short when candidates run
  dry mid-batch; short-but-real beats void spawns.
- **Shapes** (`ix.nbZoneShapes`): plain-data `{kind = "sphere"|"polygon", ...}` dispatched
  through `ix.nbZone.ContainsPoint/IsNear/GetCenter/RandomPointInside`. Sphere sampler
  normalises `VectorRand()` before scaling (raw `VectorRand` reaches magnitude √3 — ~7 % of
  draws would land outside). Polygon is a PNPoly XY ray-cast + z band; `IsNear` outside the
  footprint approximates with the padded bounding box (only drives the activation ring).
  Adding a kind = adding a handler table; no director changes.
- **Persistence**: defs only (shape + `PERSIST_KEYS`), per map, `data/gratua_nb/zones_<map>.json`,
  loaded on `InitPostEntity`. Vectors are decomposed to plain numbers for JSON.

## Spawner (spawning/sv_nextbot_spawner.lua)

- **SnapToGround(pos)** — the one gate every spawn candidate must pass: downward brush trace
  (start +64, down 512; `StartSolid` = buried → nil, no hit = void → nil), then, when a
  navmesh is loaded, require a nav area near the ground hit and clamp onto it. Order
  matters: `navmesh.GetNearestNavArea` only finds areas at or *beneath* the queried point
  (`anyZ` is ignored by the engine), so it must be asked from the ground hit, not the raw
  sample. An under-floor point is "hidden from players" by definition (the floor blocks
  LOS), so without this gate the visibility filter actively prefers exactly the points that
  drop bots out of the world.
- **IsHiddenFromPlayers(pos)** — visible only if inside a player's frontal cone (dot ≥ 0.26)
  AND clear LOS; NikNaks PVS (when installed) is a cheap early reject before the trace.
- `Spawn` homes the bot on its spawn point (`idleHomePos`); `SpawnSquad` spreads
  `60 + 15·count` and wires an `ix.nbSquad`. `IsNextbotClass` requires `nb_core` lineage
  AND an NPC-list entry, filtering the abstract bases.

- **FreePos(pos, bot)** — runs after `Spawn`/`Activate` (the hull exists only then) and
  delegates to `bot:FindFreeHullPos`; a nav random point can sit a few units inside a
  wall or below a stair nose, which is exactly the embedded spawn the hull note above
  describes.

## Support modules (nb_core)

- **timers.lua** — per-entity wrappers over engine `timer.*`, ids namespaced
  `ixnbt_<creationID>_<id>`; the engine scheduler is C and touches only due timers (the old
  hand-rolled list walked every Think). `TimersCleanup` removes everything on entity removal;
  callbacks self-remove when the entity dies. Engine timers ignore `EFL_NO_THINK_FUNCTION` —
  deep sleep depends on this.
- **faction.lua** — disposition resolution order: per-bot override → global faction registry
  (`libs/sh_nextbot_factions.lua`) → default. `D_NB_*` values; `isFriendlyToPlayers` wins
  for players.
- **statement.lua** — numeric mood: 1 idle/calm, 2 alert, 3 combat. Statement 1 is the
  dormancy/deep-sleep gate; combat code raises it, idle code returns it to 1.
- **barks.lua** — event → voice-line table (`ENT.barks`), fired by name from the AI
  (`contact`/`suppress`/`flank`/`cover`/`reload`/`search`/`grenade`/`danger`). Anti-spam
  is a **proximity speaking lock**, NOT squad membership (event/zone bots aren't squadded,
  so a squad lock silently did nothing): each bark stamps `self.barkSpeakingUntil =
  CurTime() + SoundDuration(file) + Rand(barkGapMin, barkGapMax)` — the line's own length
  plus a 2–4 s breather (fallback `barkFallbackDuration` 2 s, since `SoundDuration` can
  return 0 on some dedicated servers). A bark is gated on: its own `barkSpeakingUntil`
  (this bot's cooldown), a `barkChance` roll, then `BarkBusyNearby` — a grid query
  (`barkQuietRadius` 1500 u, checked last so the cheap gates cull first) that suppresses
  the line if any bot within earshot is still inside its speaking window. So a knot of
  bots takes turns with a beat between lines instead of shouting over each other.
  `force` (grenade) bypasses all three gates for the urgent line but still stamps the
  window. Emitted at `barkSoundLevel` (90) — audibly loud; loudness never feeds
  perception (hints key on firing/sound-identity, and the dispatcher skips
  `isGratuaNextbot` emitters), so a shout is never misread as gunfire. Empty `ENT.barks`
  by default.
- **ragdoll.lua** — `OnKilled` calls `CreateRagdoll`: a serverside `prop_ragdoll` cloned
  from the model/pose, damage force applied, `bNoPickup` honoured by the
  `CanPlayerHoldObject` guard in `sv_plugin.lua`, faded out after `ragdollLiveTime` by a
  **detached** `timer.Simple` (the bot's own namespaced timers die with it in
  `TimersCleanup`, so the fade must not live there). The killcam targets the ragdoll.
- **unitClasses (nb_base/unitClasses.lua)** — `SelectClass(class)` copies the class def onto
  the bot (everything except `tacticWeights`, which multiply-compose with the archetype's),
  saving each field's prior value in `classOverrides` so a re-select (the spawn-time random
  class followed by an explicit one) restores it — an instance is a FLAT copy of its class
  chain, so clearing a field to nil deleted inherited defaults like `coverAllyChance` and
  crashed `BuildCombatContext`. It then re-rolls health/model (+ `ApplyHull`), names the bot
  `<chatNamePrefix><1–999>`. Defensive defaults:
  `chatNamePrefix` falls back to "Unit", nil class data → `ErrorNoHalt` + ENT defaults —
  a throw here would abort `PostInit` before the FSM's first `Transition` and leave a
  state-less bot erroring every think (the FSM also self-heals to idle now).

## Target HUD (nb_core/cl_hud.lua)

Screen-space, drawn from `cl_hooks.lua`'s `HUDPaint` — **not** a `cam.Start3D2D`
billboard, which is what it used to be.

- **Why it moved.** The 3D2D version built its billboard angle from
  `LocalPlayer():EyeAngles()` and culled on `client:EyePos()`. Both are the player's
  *input* basis, not the frame's rendered view, so every camera in the schema
  (this plugin's own killcam, `gratua_cinematictools`, dialogue framing,
  `gratua_takedown`, `gratua_seamlessragdoll`) skewed the panels edge-on and culled
  against the wrong origin. `Vector:ToScreen()` in `HUDPaint` resolves against the
  drawn view, so it is correct under all of them for free.
- **Toolkit load order.** `!!!gratua_nextbots` sorts before
  `!gratua_interface_newuitoolkit`, so `ix.gratua` does **not** exist at file scope
  here. It is resolved once per frame in `DrawOverlay` and passed down as `gc`;
  fonts come from `gc.GetFontExact` at draw time, never `surface.CreateFont` at
  load. With the toolkit absent the overlay returns early instead of erroring.
- **Frameless.** No panel, border, bracket or shadow backdrop — the readout floats
  on the world. Legibility comes from a hard offset shadow under every bar and chip
  plus a two-pass offset copy behind every glyph. The toolkit's own
  `DrawShadowText` is not used because it offsets *up*-right
  (`x + dist, y - dist`), which reads as a glow rather than a drop shadow.
- **A CRT treatment was built and removed.** Scanline grille, RGB convergence
  fringing and phosphor bloom were tried on the elements; verified in-game, the
  fringing bled a red and a blue copy into the segment gaps so the meter read as
  smeared pink rather than discrete segments, the hit-flash state became
  illegible, and at 1440p a 3 px grille on a 13 px bar read as dirt, not raster.
  Do not reintroduce it at this size. (`ix.shader`'s L9 `crt` unit is not an
  option either: it is an RT→RT panel unit ending `float outAlpha = inside`, so it
  composites opaque and would put back the very backdrop this design removed —
  see `.agents/skills/gratua-shaders/reference/ui-crt.md`.)
- **Damage shows as an under-rule, not a second fill.** `hudChip` trails `hudFill`
  and is drawn at `h * 0.22` along the bottom of each segment. Drawn full height —
  even heavily dimmed — it reads as health, so an 18 HP bot looked like it still
  had five segments left.
- **Shield and armour are vertical pips, not horizontal bands — that is a form
  decision, not a styling one.** They began as full-width bands stacked above the
  meter and no amount of recolouring rescued it: three near-identical horizontal
  bars of the same width are mush, and every colour pass traded one complaint for
  another (vivid cyan/violet out-shouted health at 1.80x its luminance; muting
  toward the grey track desaturated *and* darkened them into illegibility; capping
  luminance to the accent dulled the hue). The fix was to move them to a
  **perpendicular axis**: two narrow gauges left of the accent cap, filling
  bottom-up, on `PIP_OVERHANG` so they stand taller than the meter and are
  separated from it by `PIP_GROUP_GAP`. At equal height and width they read as
  extra meter segments — the overhang and the gap are what make them a different
  kind of object. Colours are the vivid palette `amber` (shield) and `hot`
  (armour): on their own axis they no longer compete with the health red, so they
  need no muting. `BandColors` is a plain lookup and exists only because
  `ix.gratua` does not resolve at file scope in a `!!!` plugin.
- **No name text, and effect chips are icon-only.** The bot's `PrintName` is not
  drawn at all; identity is the icon row and the caller's own crosshair context.
  Every shipped status effect declares a real `STATUS.icon` PNG
  (`gratua/statuseffects/*_w.png`), so the two-letter text fallback only ever
  masked a missing icon — an effect without one now gets a plain dot. The
  remaining-duration bar sits *under* the chip rather than behind the glyph, where
  it was both invisible against the track and in competition with the icon.
- **A colour scratch ring cannot hold a value across a loop.** `tint()` cycles
  eight `Color` tables; `DrawHudMeter` computes its live and chip colours once and
  then issues two `tint()` calls per segment, so with the ring those two colours
  were overwritten partway through and a 74 HP bar lit only ~3.5 of its segments.
  They use dedicated `cLive` / `cChip` objects via `mixInto`. Anything held across
  iterations needs its own Color.
- **Empty tracks are `cEmpty` at 40, not the palette's dark values.** The frame
  crushes UI values below ~60, so a track at 26 was invisible and a 20 %-full
  armour band read as a stray tab rather than a partly-drained pool.
- **Colour scratch ring.** `tint()` hands out one of eight rotating `Color` tables
  rather than allocating per call. Eight, not one: `DrawMeter` takes *two* colours
  in a single call, so a single shared table would alias both arguments to the last
  value written.
- **Distance handling.** Scale falls 1 → `FAR_SCALE` over the near/far band and is
  quantised to 1/20 steps, because the font size is derived from it and
  `GetFontExact` creates a font per distinct pixel size — unquantised scale would
  churn the font cache every frame.
- **Draw order.** Panels are collected into a reused `drawList` (no per-frame
  allocation), sorted far → near, then drawn, so nearer bots overlap farther ones.
- **Armour is read from the netvar**, not `ix.nbArmor.Get`: the lib's `ent.nbArmor`
  field is server-side only, and its `startArmor` fallback is the class default, so
  a client calling `Get` would render the wrong number. Max armour is tracked as the
  high-water mark of the observed netvar, since unit classes assign `startArmor`
  server-side and the client never sees that assignment.
- **Suppression** is `hook.Run("HUDShouldDraw", "ixNextbotHUD")` — a name no stock
  element uses, deliberately. Helix's `GM:HUDShouldDraw` keeps a `hidden` table
  (`CHudHealth`, `CHudBattery`, `CHudCrosshair`, …) that returns `false`
  *unconditionally*, because Helix draws its own bars; asking about any of those
  names therefore answers "no" on every frame and suppresses the overlay forever.
  Helix's `hook.Call` runs plugins → Schema → stock/GM, so an unknown name falls
  through to `GM` and answers `true`, while `gratua_cinematictools`'
  `PLUGIN:HUDShouldDraw` (which ignores the element name) still answers `false`
  during a scene.

## Combat stack (nb_base)

### Perception (vision.lua)

- Per-entity **records** (last-known position, sight times, velocity at the fix) are
  created on demand and survive target drops, so search and blind-fire keep a stale fix
  on entities no longer tracked. Stale non-targets are pruned by the vision timer.
- **Acquisition**: a freshly-sighted target must stay visible `reactionTime` (skill-tier
  driven) before it becomes a target — no instant lock the frame a player edges into view.
  Non-visual acquisition (being shot, ally alerts) calls `AddTarget` directly and skips the
  delay. Seeing one *player* chains attention to nearby players only — bots never cascade
  into each other.
- **Prediction**: `GetPredictedPosition` carries the last-known position forward along the
  velocity at the fix, capped at `predictLeadTime` (1.25 s), so blind pursuit aims where
  the target is heading. Memory confidence fades to 0 over `memoryTime`.
- **Caches**: `CanSee` and `IsLineOfSightClear` are memoised per tick per entity (the LOS
  wrapper is installed per-instance in Initialize to capture the engine implementation).
  Head-bone position is memoised per tick (`GetHeadPos`, nb_core/shared.lua).
- **Bounded gather**: `FindEnemiesInDistance` = all players (cheap) + nearest
  `visionMaxCandidates` bots from the manager grid (scratch-buffered) + optional NPC
  sphere (`targetsNPCs`). The faction check runs on a bounded set, not the whole pile —
  this was the 400-bot O(n²) that used to dominate the vision phase.
- Guards: notarget players are invisible; players with no loaded character (char select /
  respawn) are not live targets — also protects `GetCharacter()` nil-derefs mid-coroutine.
- The vision timer (nb_base/init.lua) runs at ~1 s jittered per bot, skips dormant bots,
  and is capped per tick by the manager's scan budget.

### Hearing (hearing.lua + runtime/sv_nextbot_hints.lua)

Bots react to **semantic hints, keyed on what a sound IS, not how loud it is** (a
slammed door at 100 dB is not a gunshot). Two sources, no `SoundLevel` heuristic:

- **Gunshots** = the act of firing. `GM:EntityFireBullets` → `ix.nbHints.OnFireBullets`
  emits a `gunshot` at `data.Src` for any non-nextbot shooter. Bot weapons already emit
  their own `gunshot` directly (`nb_base/weapons.lua`), so nextbot shooters are skipped
  here to avoid double-counting. The passive listener does not interfere with the bullet
  (returns nothing; only an explicit `return false` would suppress it).
- **Explosions** = sound identity. `EntityEmitSound` → `ix.nbHints.TranslateSound` matches
  `data.SoundName` against `hints.explosionSounds` (`{"explo", "blast"}` by default);
  nextbot emitters are skipped. Both lists extend via `RegisterExplosionSound` /
  `RegisterGunshotSound` (the gunshot list is empty by default — for projectile/energy
  player weapons that don't `FireBullets`, register their fire-sound fragment).

`ix.nbHints.Emit` rate-limits per emitter+kind and delivers through the manager grid to
at most `cap` nearby bots — never an every-bot loop, so N shooters near M bots stays
O(near), not O(N×M). Deaths arrive as `death` hints (`OnNPCKilled`/`PlayerDeath`).
nb_core's `OnHint` forwards every kind to `OnHeardSound` (note position, snap head,
`investigateChance` walk-over via search), weighting explosions at 140 and gunshots and
deaths at 100.

### Reaction burst (vision.lua) vs danger reflex (dangers.lua) — two priority windows

Both are short timestamps that let `BehaveUpdate` (`behaviour.lua`) skip throttling, but at
two strengths:

- **Reaction burst — `nbReactUntil`** (`AddTarget`, stamped only when `!hadTargets`, i.e. a
  calm bot's *first* target — sight/alert/injury; `reactionBurstTime` 1.5 s). `BehaveUpdate`
  skips the observer stride and the `CanBehave` gate while it is set, so the whole
  turn→encounter→fire pipeline runs every tick even off-screen and under governor load. It
  does **not** touch the path-compute budget: `CanCompute` (movement.lua) still gates, but
  since the stride is gone the retry is per-tick, so the compute slide resolves in ~0.1 s
  instead of `maxSlide × stride`. Not re-stamped mid-fight, so sustained combat keeps riding
  the budget/stride. This is what fixed the off-screen "13 strided resumes ≈ 1.5–3 s to
  react" latency.
- **Danger reflex — `nbReflexUntil`** (`OnDangerReflex`, dangers.lua) is stronger: `HasReflex`
  in the manager makes `CanBehave` **and** `CanCompute` grant unconditionally, and the
  governor never sheds it. Dispatch runs in parallel to the coroutine (danger spawn + a 4 Hz
  pulse while any danger lives, per-bot per-danger deduped with weak keys); `OnDangerReflex`
  stamps `nbReflexUntil` then `AddToCoroutine(reset)` into `ReflexEvade` (flee ~1.2 s).

Both are honoured together in `BehaveUpdate` (`if (!bReflex and !bReact)` guards the
shed/stride/behave block).

### The tactic score scale (combat_tactics.lua)

Scores are named bands, not loose numbers, and the spacing is load-bearing:
**every gap must exceed the bot's `tacticScoreJitter`, or the ordering does not
survive the roll.** Jitter is proficiency-scaled — 4 (high), 8 (average), 18 (low)
— so the bands are spaced against the *average* bot at 8, and a low-skill bot
blurring two adjacent bands is the intended "picks wrong more often" behaviour,
not a bug.

| Band | Value | Means |
|---|---|---|
| `SCORE_REFLEX` | 1000 | survival; must beat everything (danger evade) |
| `SCORE_CRITICAL` | 90 | a window that is closing (punish a reload) |
| `SCORE_URGENT` | 70 | this bot cannot win the fight as it stands |
| `SCORE_HIGH` | 55 | strong situational preference |
| `SCORE_MODERATE` | 40 | ordinary situational preference |
| `SCORE_LOW` | 30 | hold-the-line fallback |
| `SCORE_BASELINE` | 20 | always available, wins only when nothing else scores |

`PREFERENCE_STEP` (3) is the deliberate *sub*-jitter nudge for two options that
are meant to be comparable — `push` sits one step under `flank` so a bot that
wants to advance usually flanks but still charges sometimes. That is a real
coin flip on purpose, and is the only place one is allowed.

**Tactics must be separated by SITUATION, not by score alone.** `takeCover`,
`retreat` and `fakeRetreat` originally shared one trigger
(`health < 0.35 or range < 200`) with scores of 55/54/54 — inside the jitter, so
which one fired was noise, and a *feint* went off half the time a bot was dying.
They now key off different worlds:

- `takeCover` — the pressured default: hurt, cornered, flanked, blind-fired at, or
  facing a dangerous enemy.
- `retreat` — only when the fight is unwinnable: critical health, or hurt **and
  alone**. A bot with a live squad never abandons it.
- `fakeRetreat` — only a bot that is *not* in trouble: healthy, supported, under
  fire with line of sight, at bait range, and not flanked.

`ScoreTactics` walks a sorted key list (`GetTacticOrder`, cached against the
registry identity) rather than `pairs`, so a tie resolves the same way every time
instead of on hash order.

### Activities: these bots wear PLAYER models, so it is the HL2MP family

`holdType` on a weapon def is a key into two tables: `shootGestures` and
`locoAnimations` (both `nb_core/animation.lua`, overridden per archetype). A key
with no entry silently falls back to `locoAnimations.normal` — the *unarmed* set
— so a rifle bot animates empty-handed with no error anywhere.

**Only `ACT_HL2MP_*` activities exist on these models.** Measured on
`nextbotModels[1]` with `SelectWeightedSequence`: the NPC family is absent —
`ACT_WALK`, `ACT_RUN`, `ACT_CROUCH`, `ACT_WALK_CROUCH` and every
`ACT_RANGE_ATTACK_*` return -1, while every `ACT_HL2MP_*` loco set and gesture
resolves. The shared defaults used to be NPC activities, which meant bots played
no shoot gesture at all and walked on an idle sequence.

Each loco entry is indexed by **statement** (1 calm, 2 alert, 3 combat), so a set
is `{calm, armed, armed}`. `LocoSet(armed, calm)` in `nb_darver_boy.lua` builds
that shape; calm defaults to the `_PASSIVE` weapon-down variants, and `duel`
passes the unarmed set instead because there is no passive dual-pistol pose.

Verify a new holdType against the real model rather than assuming — a wrong
activity is invisible, not an error.

**Pose follows velocity, intent only sets speed.** `SetLocoActivity(loco)` records the
intent and desired speed; the pose actually played is chosen by `PoseForSpeed` from the
entity's real 2D velocity — idle below `locoStillSpeed` (20), walk up to `locoWalkMax`
(110), run from `locoRunMin` (125), with the band between kept sticky — and
`ReconcileLocoActivity` (every BodyUpdate) re-picks it, after a `locoStillGrace` (0.05 s)
when a mover stalls. `PlayLocoActivity` restarts the sequence only when the activity
actually changes. `BodyMoveXY` already scales playback rate to ground speed, so this is
the whole animation contract: no running on the spot at a path stall, no sliding idle,
walk while accelerating or arriving. The harness measured running-in-place at 58 % of
samples before, 6–9 % after (what remains is the grace window on each stop).

### Class kit: sniper, grenades, healing, adaptive ammo

The medic carries the GYBE-3 scattergun (`nb_wep_gybe3`), the nextbot mirror of the player's
`gc_mersonn_shotgun`: the same `mrc_mersonn` model, `gybe3_shot.wav`, 8 pellets of 15 at
2400 u/s, and the same asymmetric fan the SWEP uses — `spreadPitch` 3.15° by `spreadYaw`
7.16°, applied per pellet as a rotation rather than as a cone, so the pattern is wide and
flat. `DarverScatter` fires it: one flash, one report, `pellets` bolts, all tagged with the
loaded belt. It is bolt-action-slow (`shotTime` 1.42 s, 5 rounds) so the medic is a
short-range deterrent, not a duellist.

Healing now reads on screen: the medic closes to `healReach`, plays `gesture_item_give`
through `DoGestureAndWait` (which parks the coroutine for the animation), then `ApplyHeal`
emits `healSound` and broadcasts `ix.gratuaNB.Heal`, which the client turns into an expanding
`ix.fx.WorldRing` and glow on the patient for 0.9 s.

Sniper posting (sniper.lua): `FindSniperPost` scores nav stances within
`sniperPostSearchRadius` (2200) by distance to the enemy (capped at 1.3× `sniperStandoff`,
heavily penalised under 0.7×), distance from the allies' centroid and from any ally
(`sniperTeamSeparation` 700), minus a little travel, exposure required (line to the
enemy). The post persists: it is only re-picked when no target has been seen for
`sniperRelocateAfterMin..Max` (15–30 s, rolled per post) or the post has been blind for
`sniperBlindTime` (8 s). Inside `sniperPistolRange` the sniper drops the post, swaps to the
pistol and holds; the laser (`sniperLaserDwell`) only ever rides the rifle.

Sniper shots are hitscan (`DarverHitscan` → `HitscanShot`, weapons.lua): a `FireBullets`
block shaped like the ASTW2 sniper rifles — `Src` at the rifle muzzle, `Dir` through
`ApplyAimSpread` (weapon `spread` × `accuracyMul` × `aimErrorMul`), `Damage` 95 (× the
adaptive-ammo `damageMul`), `Force` = damage / `hitscanForceDiv` (3), `HullSize` 1,
`Distance` = `effectiveRange` × `hitscanRangeMul`, `IgnoreEntity` = the rifle; the callback
sets `DMG_ENERGYBEAM`, the rifle as inflictor, the weapon impact effect, the ammo-kind mark
and the `puncture` status by `status.chance`. The tracer is ASTW2's
`effect_astw2_swbf_laser_red_sniper`; `tracerVariants` is a weighted list (red 0.85,
crimson 0.15) rolled per shot by `PickTracer`, and the shot also runs
`ix.suppress.ProjectilePass` so the whiz/suppression pass sees it. The laser rides the aim
point (`GetLaserAimPoint`, shared: a player's shoot position, a bot's head, else the
centre), so the client beam ends where the shot will land instead of at the torso.

Grenades ARE the old `gratua_weapons` nade, thrown the way the ASTW2 base throws it:
`ThrowGrenade` creates `grenadeEntity` (`astw2_swbf_thermal_detonator_thrown` — VPHYSICS,
`COLLISION_GROUP_PROJECTILE`, 2 s fuse, bounces with its own impact sounds, 175 blast damage
in 350 u with the thermal-detonator particle, sound and shake), wires `SetOwner` +
`SetNWEntity("Owner")` and the legacy `.Owner` field the entity reads, then sets a real
BALLISTIC velocity from `GrenadeLaunchVelocity` — the launch angle solved for
`grenadeSpeed` (900) against world gravity, low arc — plus `grenadeInheritVel` (0.3) of the
thrower's own motion and a random spin. Measured: 585 u of travel in the first second on a
visible arc, landing 79 u from the target. The previous entity was the CONCUSSION grenade,
which `SetParent`s itself to whatever it touches — that is why grenades used to stick to
people — and it was launched with a nearly flat `ApplyForceCenter`, so it was a bullet with a
fuse rather than a thrown object. The throw
animation is `ACT_HL2MP_GESTURE_RANGE_ATTACK_GRENADE` (the SWEP's own `Anim_Shoot`),
released at `grenadeReleaseFrac` (0.55) of the gesture inside a busy window. Gates:
`grenadeMinRange` (580) keeps the thrower outside its own blast, `grenadeMaxRange` (1000),
a clear arc (`grenadeArcCheck` 160 u trace), no ally — nor the thrower — within
`grenadeRadius × grenadeFriendlyClear` (450 × 1.25) of the target; `grenadeRadius` must
match the entity's `BlastRadius`. The thrown class matches the danger patterns (`grenade`,
`thrown`), so every bot's reflex evade fires on it exactly as on a player's; `dangerSenseRange`
and `dangerFleeDist` are 520 and `ix.nbDangers.reflexRadius` 560, all past the blast radius.

Ammo belts (weapons.lua) are magazine-deep, not per-shot: a weapon is LOADED with one
kind (`ammoKind` on its definition — the default belt, copied onto the weapon entity at
`EquipWeapon`, falling back to `ammoKindDefault`), every shot uses whatever is loaded
(`LoadedAmmoKind`), and the only way to change it is to finish a reload. `PickAmmoKind`
reads the target's outermost layer through `ammoKinds` (shield → ion, armor → ap, else
standard), ignoring a layer thinner than `ammoLayerThreshold` (25) so a shield regenerating
from zero cannot flip a bot back and forth between belts and `WantedAmmoKind` caches that per target for `ammoSwitchInterval` (1.5 s).
`AmmoSwitchCheck` — run at the top of `Shoot`, before the weapon's own `canShoot` — queues
the wanted kind in `pendingAmmoKind`, so ANY later reload (including an empty magazine)
loads it; and, when it is worth interrupting the shot, calls the weapon's own `Reload`
and holds fire for that beat. The reload's completion timer calls `ApplyPendingAmmo`,
which is what actually seats the new kind (and mirrors it onto a dual-wielder's offhand).
Gates on spending a reload: the class-level `canSwitchAmmo` (heavy is `false` — it never
changes belts), the weapon's `adaptiveAmmo = false` opt-out, the weapon's optional
`ammoLoadable` whitelist (the sidearm takes standard only), `ammoSwitchCooldown` (8 s
between swaps), `ammoSwitchMinSpent` (3 — a bot opens fire rather than reloading a
magazine it has not touched) and `ammoSwitchSafeRange` (350 — it will not stop to change
belts at knife range unless the magazine is empty anyway). What a loaded belt changes:
`ApplyAmmoKind` scales the shot by `damageMul`, recolours the bolt and tags it with
`ammoKind` (passed through `ix.nbProjectile.Fire` so `gc_projectile` marks the victim and
the armour soak reads the right kind), and `AmmoColor` gives the MUZZLE FLASH the loaded
kind's colour — the weapon's own `boltColor` for standard, orange for AP, blue for ion —
on bolts, hitscan, both duelist pistols and the charged volley.

Four capabilities live outside `combat.lua` so an archetype opts in by field, not
by subclassing.

- **Sniper** (`nb_base/sniper.lua`, flag `isSniper`) adds one tactic,
  `sniperPost`. It holds `sniperStandoff` (1400) by sampling nav stances that are
  BOTH far enough and have line of sight, breaks contact to cover the moment
  `bReloading` goes up, and swaps `primary`/`secondary` by
  `sniperPistolRange` (600) so a sniper caught close fights with the sidearm. The
  `nbLaser` netvar drives the target telegraph, drawn from the bot's own `Draw`
  in `nb_core/cl_init.lua`.
- **Grenades** (`nb_base/support.lua`, field `grenadeCount`) are a projectile with
  gravity plus an `aoe` def; the thrown entity is handed to `ix.nbDangers.Add`, so
  the existing danger reflex makes *allies* scatter from it exactly like a player's.
  `CanGrenade` gates on ammo, cooldown, the range band and line of sight.
- **Healing** (same file, field `healCharges`) picks the most-wounded ally under
  `healThreshold`, walks to `healReach`, and spends a charge. Both tactics score
  0 unless the class carries the resource, so they cost one comparison on every
  other bot.
- **Adaptive ammo** (`nb_base/weapons.lua`) reads the target's outermost live
  layer and returns `ion` for shields, `ap` for armour, `standard` for bare flesh
  — the choice is cached per target for `ammoSwitchInterval` rather than
  recomputed per bolt. `ApplyAmmoKind` folds the kind's `damageMul` and
  `boltColor` into the projectile and marks the victim through `ix.gcammo.Mark`
  on impact, which is what makes the per-layer multipliers in `nbArmor`/shield
  actually apply.

**Do not monkey-patch a method onto a bot to test it.** A nextbot is userdata;
`bot.GetRangeTo = function() ... end` does not override the class method, and a
probe that does it silently measures the real value instead. Drive the pure
function against a plain table carrying the class's fields.

### Combat decision layer (combat.lua)

- **CanShootAt** = clear line of sight AND facing within `aimTolerance` (dot ≥ 0.5). LOS
  alone let bots fire backwards while fleeing; the full cone made them hold clean shots.
  Tactics that mean to fire `FaceTowards` first and align within a tick or two.
- **Subsystems** (`ENT.subsystems`): per-bot/per-class opt-out toggles — separation,
  suppression, reposition, staleAdvance, targetSwitch, predictedSearch. Anything not
  explicitly false is on (`SubsystemOn`).
- **Damage reaction** (`OnInjured`): flinch roll, under-fire flag (feeds `IsUnderFire` /
  `ShouldRethink`), attacker position fixed BEFORE acquiring (so an unseen shooter can be
  suppressed and the contact broadcast carries a position), and a hit from outside the
  facing (`flankDotThreshold`) by a threat other than the current enemy flags **flanked**
  — combat biases to cover and re-decides immediately.
- **Reachability**: `IsEnemyReachable` (cached briefly) tests that the nav mesh comes
  within `reachableThreshold` horizontally and `reachableClimb` vertically of the enemy.
  Unreachable (highground/off-mesh) → hold and shoot if a line exists, else move to a
  firing vantage, else **back off** `backoffStep` per think (up to `backoffMaxRange`) to
  open an angle instead of grinding beneath the ledge.
- **Anti-jitter**: `ShouldRethink` re-decides on real signals; `minCommit` (0.2 s) stops
  re-planning within a moment of committing. `repositionMinDist` makes a reposition a real
  move. `loseContactTime` (20 s) gives up a target with no line for that long.
- **Flank pathing** snaps the flank point to the navmesh — a raw point in a wall made
  `MoveToPos2` fail instantly and the bot just stood there.

- **Preferred range**: `GetPreferredRange()` (weapon `preferredRange`, else
  `ENT.preferredRange` 500) is the distance a class wants to FIGHT at — carbine 450,
  conc 320, sidearm 350, marksman rifle 850, sniper 1400 — distinct from
  `effectiveRange` (can it hit at all). `IsFarOut` = beyond `preferredRangeSlack` (1.35×).
  `DoEngage` closes to the preferred range (firing on the move with a line), and
  `StrafeFire` holds its radial band around it, so the sides actually converge instead of
  plinking at the effective-range edge (avg contact 1170 u → 550–820 u).
- **Snapshot at tactic start**: `DoEngage`, `DoPush` and `DoFakeRetreat` call
  `SnapshotSituation` first. Without it `ShouldRethink()` was true on their first tick
  (`rethinkBy` unset) and engage lasted 0.1 s; `rethinkInterval` is 2 s.
- **Retry delay**: a tactic whose run returns within `tacticMinRun` (0.3 s) is skipped by
  `ScoreTactics` for `tacticRetryDelay` (2 s); if that leaves nothing eligible the
  scorer re-runs ignoring the delays, so a bot never stands with no tactic. Reflex
  scores are exempt.
- **In-contact think**: `GetThinkInterval` returns `alertThinkInterval` (0.1 s) while
  the statement is above calm or an enemy is set; the 0.5 s idle beat between tactics
  was a visible freeze after every tactic.
- **Strafe legs** are 0.9–1.8 s (`strafeFlipMin/Max`); a reversal every half second read
  as jitter.

### Positioning & posture (positioning.lua)

Movement is decided against WHO IS WHERE, sampled from the navmesh, never from a shape.
`FindFightSpot(enemy, advancing)` samples `spotSampleCount` (10) random points from the nav
areas within `spotSearchRadius` (420) plus the current position, keeps those with a line to
the enemy, and scores: distance from the preferred range (`spotRangeWeight` 2.5 per 100 u),
travel (`spotTravelWeight` 0.4), crowding an ally inside `supportMinSpacing` (110,
`spotCrowdPenalty` 25), having an ally inside `supportMaxSpacing` (450, `spotSupportBonus`
20), and leading the squad anchor by more than `supportLeadMax` (250, `spotLeadPenalty`)
unless the bot holds the `advance` role; staying scores `spotStayBonus` (3). Cached for
`spotRecomputeInterval` (2.5 s) or until the enemy moves `spotEnemyMoveRepick` (300).
Cost: ~0.15 ms per call, ≤ 40 calls per 30 s fight for six bots (`combat.spot` phase).

`DoEngage` (`engageStyle` "hold") = move to the spot (run beyond `spotRunDistance`, walk
under), then `HoldAndFire` for `holdTimeMin..Max` (2.5–4.5 s): plant, crouch by
`holdCrouchChance` (0.4), face, fire; ONE `SideStep` (`strafeStepLength` 120 u,
`strafeStepTime` 0.5 s) only when under fire and the `strafeChance` (0.2) roll passed at
the start of the hold; break after `holdBlindTime` (1.2 s) without a line. Bounds: when
far out, engage claims the `advance` role (`engageBounds`, `boundRoleTime` 6 s, cap
`GetMaxAdvancers`) so one element moves while the rest hold — measured holding 46–67 % of
contact time, sidesteps 0–2 per 30 s fight, nearest ally 300–580 u. `engageStyle =
"strafe"` restores the old `StrafeFire` juke. Cover searches pay `SquadBias` beyond
`coverSquadRadius` (500) of the squad anchor (`coverSquadWeight`).

### Am I actually hitting anything? (weapons.lua + combat.lua)

A bot keeps a HIT RATE, not a streak: shots fired and hits landed since the accounting last
started. `TallyShot` (called from `Shoot`) counts a shot only when the bot has an enemy AND
line of sight to it, so deliberate blind fire at a last-known position is never held against
it, and `IsSuppressing` (the current tactic is in `suppressionTactics` — `suppress` and
`coverRetreat`) is exempt outright, because area fire into cover is the point of suppressing.
`ReportShotLanded` — called from the `HitscanShot` callback and from the shared projectile
wrapper's `onImpact`, both filtered through `IsShotTarget` (a hostile player / NPC / nextbot,
never the world, an ally or the shooter) — counts a hit.

`IsWhiffing()` is true once the bot has taken `ShotTallyThreshold` shots (the weapon's
`whiffShots`, else its `burstCount`, floored at `whiffMinShots` 10) and `HitRate()` is under
`whiffHitRate` (0.12) — so 4 hits in 20 is a position worth keeping and 1 in 20 is not.
`whiffIdleReset` (4 s) of quiet starts the accounting over, so a bot that stops to move is not
judged on stale misses. The moment the verdict flips, once per streak, the cached fight spot
is dropped and `OnWhiff` fires. An earlier version tripped after one bad burst and forced a
relocation; it made whole squads run in circles, so the bar is now a magazine's worth of
evidence and the response is a re-score rather than a compulsion.

What the bot does about it:

- `ShouldRethink` returns true on the transition, so a hold or suppression loop breaks
  immediately rather than finishing its beat.
- `BuildCombatContext` exposes `whiffing`, and `ScoreTactics` applies `whiffTacticScale`
  (engage ×1.4, flank ×1.3, push ×1.25, takeCover ×1.2, ambush ×0.6, suppress ×0.5,
  sniperPost ×0.5) INSTEAD of the commit bonus. It MULTIPLIES rather than adds, because an
  additive nudge is a rounding error against a class weight — a sniper's `sniperPost` at
  HIGH × 1.8 is 99, and −15 changed nothing, while ×0.5 genuinely moves it.
- Acting on the verdict raises a standing demand: `DemandReposition` clears the tally (so the
  move it just chose is not interrupted by the same verdict) and sets `mustReposition` for
  `repositionWindow` (4 s). While that demand stands, `FindFightSpot` does NOT offer the bot's
  current position as a candidate at all, and `ScoreFightSpot` penalises anything within
  `whiffMoveMin` (250 u) by up to `whiffStayPenalty` (30). If the sampler still finds nothing,
  `DoEngage` falls back to cover or an approach position rather than standing still.
- The spot sampler's own clearance trace now runs on `MASK_SHOT` filtered past the bot and the
  enemy, not `MASK_SOLID_BRUSHONLY`, so a position screened by PROPS is no longer accepted as
  a firing position.
- `SniperNeedsPost` returns true, so a sniper that cannot hit from its post abandons it.

Measured live: a grunt whose cone was forced 30x wide reached the verdict after 5 shots and
switched off `flank` within 0.7 s; with the cone restored a landed hit cleared the tally.

### Covering a wounded ally's retreat (teamwork.lua + combat.lua)

A squadmate in real trouble pulls a covering party off the firing line. `FindRescueTarget`
takes the worst ally that is BOTH below `rescueHealthCap` (0.45 of its own health) and below
`rescueHealthGap` (0.6) of `GetSquadHealthFraction` — the average across the bot and its
nearby allies — so "hurt" is measured against how the squad as a whole is doing, not against a
fixed number. A squad that is uniformly beaten up never triggers it.

The `coverRetreat` tactic scores just under a grenade (`CRITICAL − STEP`), needs the volunteer
itself to be above `HEALTH_CONFIDENT`, and claims the `rescue` role capped at
`rescueMaxHelpers` (2), so a group forms rather than the whole squad abandoning the fight.
`DoCoverRetreat` runs to a guard position `rescueGuardOffset` (200 u) from the ally on the
enemy's side, then stands and fires for `rescueTime` (8 s). It is listed in
`suppressionTactics`, so those shots are area fire and are never judged as whiffing.

The ally's half is `MarkRescued`, refreshed every beat by its cover: while
`IsBeingRescued()` the `retreat` tactic returns `CRITICAL` outright, so a bot that would
normally stand and fight at 42 % health breaks contact while the group shoots for it. The
cover ends when `RescueTargetSafe` says so — the ally is dead, the threat is gone, the ally is
past `rescueSafeDist` (900 u), or it has broken line of sight.

### Drones (libs/sh_nextbot_drone.lua + nb_drone*.lua)

Two chassis, both straight from gratua_companions, both owned by a nextbot instead of a
player: `nb_drone` over `gc_companion_tech` (the `shock` arc — 200 u sweep, 22 damage, stun +
2 electricity stacks) and `nb_drone_medic` over `gc_companion_medical` (a sustained `heal`,
6 health per tick at 6 power, 220 u reach). The medic deploys the medical one; the heavy has a
50 % chance of the combat one.

`ix.nbDrone.Apply(ENT)` installs the shared overrides so neither entity file repeats them. The
companion base assumes a PLAYER owner in four places and those are exactly what it replaces:
`Think` (the base calls `owner:GetCharacter()` unconditionally), `IsHostile` (the base
compares `ent:Team() ~= owner:Team()`; ours asks the owner's own faction logic through
`IsAlliesWith` / `IsEnemyOf`), and `CanUseAbility` / `GetItem` / `SaveToItem` (the base gates
every ability behind an installed module and stored power on a Helix ITEM, which a nextbot
does not have — ours keeps the power cost and drops the module check). `ENT.NotifyLocalized`
is a no-op on nb_core so the base's player-only notices are harmless.

A class fields one by setting `droneClass` and `droneChance`; `SelectClass` schedules
`SpawnDrone` after `droneSpawnDelay`. It folds itself when the owner dies.

Rather than reimplementing the chassis, nb_core simply grows the three accessors every
player-facing system expects of an owner, so the companion code runs unmodified: `Name` /
`Nick` (a Helix log formatter calls `client:Name()` when a droid is destroyed, which used to
error and take the kill with it), `GetAimVector` (the aim trace behind `DeployField` and the
idle facing scan; it returns the line to the current enemy, else forward) and a no-op
`NotifyLocalized`.

THE BOT COMMANDS THE DRONE. `UpdateDroneOrders` runs off the bot's Think every
`droneOrderInterval` (1.5 s) and issues a real order from the same context the bot fights on,
so the drone gets the whole player-facing order set rather than one hardcoded mode:

| situation | order |
|---|---|
| medical chassis, a patient in reach | `assist` on the patient |
| combat chassis, an enemy in sight | `assist` on the enemy |
| either, a wounded ally and no target of its own | `assist` on the ally (a tech droid recharges its shield) |
| an enemy known but nothing to act on | `guard` |
| out of contact | `follow` |

`guard` and `assist` are the two orders whose tick runs `TryAutoRoutine` first and
`TryAutoDefend` second — that is what makes a medical droid heal and a tech droid shoot, where
`follow` does neither. Because `guard` pins the droid to the spot it was given, the shared
`Think` rewrites `ixOrderPos` to `GetAnchorPos()` every tick: the chassis' own station offset,
`followBack` / `followSide` (55 / 46 for a nextbot owner, so it trails rather than blocking the
firing line) at `hoverHeight`. Pointing it at the owner's raw origin instead — an earlier
mistake — parked the drone in its owner's legs. `DroneFieldCheck` also throws the tech
chassis' `bubble` when its owner comes under fire, on `droneFieldCooldown` (20 s), which is the
last ability a player could use that the bot could not.

### Tactic scoring (combat_tactics.lua)

`ENT.combatTactics`: name → `{score = fn(bot, enemy, ctx) → number, run = fn(bot, enemy)}`;
0 = ineligible; highest jittered score wins (`tacticScoreJitter` per skill tier — a worse
bot literally rolls noisier scores). Rough priority shape: grenade-evade → the peel trio
(takeCover / retreat / fakeRetreat, tuned to ~46/27/27 within jitter) → cover-a-wounded-ally
(one coverer per area) → flank/push under role caps (F.E.A.R. one-element-moves rule; the
reload-rush collapses the whole squad while the window is open) → suppress (blind-fires
the last-known spot on `recentContact` instead of going silent) / long-range ambush (only
while contact is fresh) / engage as the always-eligible baseline. Archetypes tune via
`tacticWeights` multipliers (compose, not replace) or override entries wholesale.

Context fields added for this: `farOut`, `allyAdvancing` (an ally holds the `advance`
role), `baitReady`. `fakeRetreat` is a set-piece, not a reflex: MODERATE, only when
`baitReady` (per-bot `fakeRetreatCooldown` 30 s) and the `bait` role is free (one baiter
per comms range, held 20 s) — it was 30 % of all picks and the sides jogged apart.
`suppress` is bounding overwatch: LOW+STEP while an ally advances, BASELINE−2·STEP when
far out, else as before. `engage` gets `BONUS_CLOSE` when far out with a line.

### Teamwork (teamwork.lua)

- **Ally scan**: `ScanAllies` pulls ~2× `allyScanLimit` nearest bots from the grid
  (scratch-buffered) and stops at `allyScanLimit` allies, so the faction check runs on a
  bounded set. `GetNearbyAllies` caches the comms-range superset per tick (a think calls
  it a dozen times) and serves tighter radii by distance-filtering the cache into a fresh
  array (callers sort/remove on results). The separation steer bypasses the cache and hits
  the grid at 56 u so it never pays a comms-range scan.
- **Contact sharing**: `AddTarget` on a fresh contact one-hop broadcasts to comms-range
  allies and the squad; receivers adopt the spotter's last-known position unless their own
  fix is fresher (`sharedContactStaleness`), and `bReceivingAlert` suppresses re-broadcast
  so alerts can't cascade.
- **Cross-squad intel** (`runtime/sv_nextbot_intel.lua`, `ix.nbIntel`): the same
  `BroadcastContact` also posts `Report(GetFaction(), enemy, lastKnownPos)` — an O(1),
  fresh-contact-only write to a **faction-keyed** board (`[faction][enemy] = {pos, time}`),
  so reaching beyond the squad costs nothing per tick. The READ is on the idle bot's
  ~1 Hz vision beat: `ConsiderSharedIntel` (vision.lua, called from `RunVisionScan` only
  when the bot saw nothing, has no target and is idle) queries its OWN faction board for
  the nearest contact within `intelAccessRange` (2000 u), adopts it as a last-known
  position and `Transition`s to search — investigate, not acquire (it hasn't seen the
  enemy). `intelReactCooldown` (8 s) prevents thrash; entries expire at `ix.nbIntel.ttl`
  (20 s), pruned lazily on read + a 10 s `ixNbIntelPrune` timer; `nbShareIntel` gates it.
  Only the reporter's faction can read a contact — the requested "same faction as the
  squad that marked it" gate.
- **Focus fire**: squad's deterministic focus when valid, else a radius vote over allies'
  current enemies — the squad piles onto one target.
- **Roles**: `ClaimRole/CanClaimRole/HasRole` cap how many allies hold a role concurrently
  (flankers/pushers break off while the rest form a base of fire). `CanClaimRole` is the
  side-effect-free check for scorers.
- **Formations**: shape functions (column/line/wedge/vee/echelons/staggered) map slot
  index → leader-relative offset (nav-clamped); followers cohesion-lock via
  `StepTowardSlot` (idle) or march with creep factor (advance, 0.55). The advance is an
  APPROACH: `RunFormationAdvance` never starts, and leader and followers both break, on
  `FormationContact` — under fire, or the enemy visible inside the preferred-range slack.
  Before that the squad crept for `formationMarchTime` (8 s) while being shot at, and the
  first tactic arrived 7–10 s after contact. `formationDeployTime` still governs the
  deployed hold. `AlertAllyDown` converges the squad on a killer.
- **Regroup**: idle bots drift back toward the ally centroid (`regroupChance`) when beyond
  `regroupRange`, so squads don't scatter; RTS orders zero the chance.

### Weapons & melee

- **Muzzle**: `GetMuzzleOf(wep)` / `GetMuzzle()` resolve the `muzzle_flash` attachment once
  per weapon (`muzzleAttachmentName`, fallback attachment 1). Bolts leave it and the flash
  normal is the bolt direction — a bone-merged child's own angles/origin are garbage (its
  origin sits off-map, hence the `Bad SetLocalOrigin` spam) and the flash streak used to
  point wherever that was.
- **Networked weapon**: `nbWeapon` carries the weapon's ENTITY INDEX; the client resolves
  it lazily (`GetNetWeapon`). Sending the entity itself decoded to NULL because the weapon
  did not exist client-side when the netvar arrived, and the laser fell back to the head.
- **Laser**: only weapon defs with `laser = true` (the sniper rifle) ever set `nbLaser`
  (`HasLaserWeapon`); an equip clears it, so the pistol never carries a beam.
- **Leading** (`GetLeadPoint`, combat.lua): bolts travel (2000-3200 u/s), so a bot aims where
  the target will be, `aimPoint + enemyVelocity x flightTime x leadFactor`, with flight time
  capped at `leadMaxTime` (0.6 s) so a distant runner is not led into orbit. A weapon with no
  `projSpeed` (the sniper's hitscan) is never led, and `leadFactor = 0` opts a class out.
  Before this existed bots aimed at where the target WAS: at 430 u a 2000 u/s bolt takes
  0.21 s, so a strafing target was missed behind by design, and turning `aimErrorMul` down
  only tightened the group around the wrong point.
- **Accuracy** is two independent terms, and the second one dominates:
  the per-shot cone, weapon `spread` (deg) × class `accuracyMul`, and the aim error
  `FireAtEnemy` adds to the aim point, which scales with the target's SPEED and the range:
  `enemySpeed × 0.5 × (range / 500) × aimErrorMul`. At 400 u against a target moving 150 u/s
  the cone is worth a few units of deviation while the aim error is worth 120 u at
  `aimErrorMul` 2.0 — so a class that misses is nearly always an `aimErrorMul` problem, not a
  `spread` one. `aimErrorMul` comes from proficiency (low 2.0, average 1.0, high 0.45) unless
  the unit class states its own, which wins (`PROFICIENCY_DERIVED` in unitClasses.lua). The
  heavy does exactly that: it keeps LOW proficiency for its slow reaction and wide tactic
  jitter, but overrides `aimErrorMul` to 0.5 and `accuracyMul` to 0.45, so it is slow to open
  up and then accurate. Shipped cones: sniper 0.12, marksman 0.35, heavy 0.72 (1.6 × 0.45),
  carbine 1.1, sidearm 1.5, dual 1.6.
- **Reload**: one implementation for every archetype, `PlayReload(wep, gesture, def)` in
  weapons.lua (an archetype's `Reload` is a one-line call into it). It resolves
  `reload_<holdType>` when the named sequence is missing (`"reload"` does not exist on these
  models — it used to be a 0.1 s silent reload), barks, opens a busy window the length of the
  sequence, plays the magazine-out sound, and then PARKS THE COROUTINE on the animation with
  `DoGestureAndWait` (padding out to `reloadMinTime` when the sequence is shorter). `Shoot`
  refuses outright while `bReloading` is set, so a bot cannot fire through its own reload —
  the old fire-and-forget timer let it keep shooting for the whole animation.
  `FinishReload` is the single completion path: magazine-in sound, `ApplyPendingAmmo`, refill,
  `OnReloadFinished`, flag cleared. It is idempotent and also armed on an `nbReload` safety
  timer at `duration + reloadSafetyPad`, so a coroutine reset mid-reload (the danger reflex
  ignores busy windows) can never latch a bot into never firing again — the same trick melee
  uses for its swing flag. Sounds come from the weapon def (`reloadStartSound` /
  `reloadEndSound`, string or list) falling back to the ENT defaults.
- `runAllowed = false` (heavy) turns every run intent into a walk (`SetLocoActivity`,
  `MoveToPos2`).
- **Charged shots**: a weapon def with `charge = {time, damageMul, scaleMul, speedMul,
  spreadMul, flashScale, sound, chargedType}` and a `chargedShot` gets the weaponbase
  treatment. `ChargeBeat(wep, charge)` opens a busy window, publishes the `nbCharge` netvar
  (`start`, `time`, colour, `sound`) and `coroutine.wait`s `time`; the client
  (`DrawChargeFX`, drawn from `PLUGIN:PostDrawTranslucentRenderables` in cl_hooks.lua)
  mirrors `gc_base`'s charge exactly — three additive glows with the 18 Hz pulse,
  `ChargeMotes` every 30 ms, the `LIGHT_CHARGE` dynamic light and the
  `energy_sing_loop4` whine sliding 80→160 pitch / 0.5→0.95 volume, stopped the moment the
  netvar clears. The dual blasters' `chargedShot` then fires one bolt per pistol from each
  muzzle through `ix.nbProjectile.Fire` with `damage × damageMul` (4 — a volley worth 48 against
  the burst's 30), `speed × speedMul`
  (1.2), `scale = scaleMul` (1.8 — `gc_projectile:SetBoltScale`), spread × `spreadMul`
  (0.5) and a `flashScale` (2.4) muzzle flash; one round per volley. Cadence: a
  `chargedShot` tactic (HIGH + 3·STEP — above every hold, below melee, grenade and the
  reflex; the duelist's weighted push/flank still outrank it) plus `ChargedOpener` at the
  head of engage / push / flank / suppress and every hold, so the charge happens whatever
  the tactic mix is. Every roll needs `chargedShotChance` (duelist 0.7, everyone else 0),
  `chargedShotInterval` (4 s) elapsed, a line on the enemy and
  `preferredRange × chargedShotRangeMul`; `DoFakeRetreat` / `DoAmbush` keep their scripted
  charged opener. `sv_nextbot_projectile.lua` passes `scale` through to the projectile def.

- `weapons.lua`: weapon defs registered by id (`equipInventory` categories → `EquipWeapon`);
  an unknown id raises a clear error instead of the old `pairs(nil)` crash mid-spawn.
  Blaster cadence (`BurstDelay`) models a gun, not a dice roll. A weapon has ONE cycle time,
  `shotTime` (seconds per round; `shotMin`/`shotMax` still work and their midpoint becomes it),
  varied only by `shotJitter` (±5 %) — mechanical wobble, not the old ±30 % uniform band that
  made a magazine sound like it was being shaken. Burst LENGTH is what varies: `BurstLength`
  rolls `burstMin`..`burstMax` once per burst (`burstMin` defaults to `burstCount` ×
  `burstLengthSpread`, 0.6), so the same gun fires 3, then 5, then 4. The rest between bursts,
  `BurstPause`, is triangular across `burstPauseMin`..`burstPauseMax` (two uniforms averaged),
  so most pauses sit mid-band and the extremes are rare. The counter and the rolled length
  both reset at the pause, and `burstReset` still restarts a burst that went quiet.
  A one-round burst has no separate rest: the delay is `max(pause, cycle)`, which is what the
  sniper's authored 2.65 s means — under the old modulo it fell through to the DEFAULT
  0.7-1.2 s pause and fired three times faster than its own data said. `PerturbAim`
  spreads a direction by degrees. Legacy melee fields remain as fallbacks for
  `meleeAttacks` defs that leave fields unset.
- `melee.lua`: data-driven attacks (`ENT.meleeAttacks`, "default" arc swing; archetypes add
  e.g. the darver's "kick" cone shove thrown by `DoPush` on contact via `meleeOnReach`).
  Gating = range + LOS + cooldown + not mid-swing. Hit detection: a fan of
  `meleeArcSamples` hull traces across the arc, world-blocked (no through-wall hits),
  deduped, allies excluded. Players are knocked back via `SetVelocity` (this gamemode
  ignores damage force). A safety timer always clears the busy flag so a coroutine reset
  mid-swing can't latch melee off.

### Class abilities (abilities.lua)

Four opt-in abilities, each a tactic with its own chance/cooldown/range band, all firing real
`ix.projectile` types through `ix.nbProjectile.Fire` and all playing `abilityGesture`
(`ability_wrist`, which exists on the darver models) through `DoGestureAndWait` so the
coroutine is parked for the wind-up:

| ability | class | what it does |
|---|---|---|
| `flamethrower` | heavy 0.8, duel 0.7 | a stream of `flame` bolts inside `flameRange` (420) for `flameTime`, each applying the `fire` status |
| `wristRocket` | duel 0.9 | one low-damage `rocket` (8 direct, 22 in a 130 u blast) between 300 and 1600 u |
| `shock` | duel 0.6 | an arc bolt applying `electricity`, 150-1200 u |
| `mortar` | heavy 1 | see below |

`BallisticLaunch(from, to, speed, gravity, bHigh)` solves the launch angle for a given speed
and gravity, high or low arc. `mortar` uses it with the projectile type's own numbers (speed
1500, gravity 700) so the shot actually lands where it was aimed. `CanMortar` only fires when
the heavy CANNOT hit directly — no line of sight, or it is whiffing — and it aims at the
enemy's last known position. The wind-up is telegraphed: for `mortarAimTime` (1.4 s) the bot
holds `aim_pitch` at `mortarAimPitch` (-55) so it visibly cranks the barrel skyward before the
shot, then returns to zero.

Measured live: rocket 28 damage through armour, mortar 18 on a high arc, shock 69 plus the
electricity status, flame ignites. All four need line of sight; the abilities are quiet
without it by design.

### Close quarters (closequarters.lua)

Inside `meleeEngageRange` (200 u) with a line on the enemy the `melee` tactic scores
`CRITICAL` when the enemy is already inside `meleeReach`, else `URGENT + STEP` — above every hold and advance, below a grenade (CRITICAL) and the danger
reflex — gated by `meleeChance` (grunt / duelist / heavy 1, marksman 0.6, sniper 0.5,
medic 0.4; 0 opts a class out) and `meleeTacticCooldown` (3 s). The chance roll is MEMOISED
for `meleeRollInterval` (1.5 s) by `MeleeWindowOpen` rather than rolled inside the scorer:
the scorer runs several times a second, so rolling there meant a class with a fractional
chance failed constantly, and the old code compounded it by imposing a lockout on each failed
roll — a bot at knife range would go seconds without ever swinging. Score functions must stay
free of side effects. `DoMelee` chases to `meleeReach` (100 u) for at most `meleeCloseTime` (1.5 s),
swings `meleeOnReach` (the darver's kick) through `MeleeAttack` — busy-windowed, so the
swing always completes — then splits on role: an `advance` holder runs `MeleePressure`
(plants, faces, fires with `burstPauseMin/Max × meleePressureBurstMul` (0.4) for
`meleePressureTime` 3 s); everyone else runs `KeepDistance` (backpedals at run speed along
the nav clamp, still firing, until `preferredRange × keepDistanceFrac` (0.8) or
`keepDistanceTime` 2.5 s). Melee defs carry `statuses`: the darver's default swing and kick
apply `stun` and `impact` through `ApplyStatusEffect(id, self)` inside `ApplyMeleeDamage`,
so a hit player is staggered exactly as by a player's melee and a hit bot goes down (next
section). A `melee` bark set is looked up (`Bark("melee")`); none ships, so it is silent
until an archetype adds one.

### Stun reactions (nb_core/statuses.lua)

Bots read their own `ixAppliedStatusEffects` every Think (`StatusStunCheck`); a reaction
lasts exactly as long as the status entry does — no timer of its own, so stacks and
re-applications extend it through the status. `stunStatuses` maps status → kind, checked
in `stunStatusOrder` (`stun` before `electricity`):

- **knockdown** (`stun`): `mgs4_knockback_big_front` when the inflictor is in front (the
  flat inflictor direction · the bot's forward ≥ 0) else `mgs4_knockback_big_back`; then
  the cycled `mgs4_knocked_out_loop_faceup` (hit from the front) /
  `mgs4_knocked_out_loop_facedown` (from the back) while the status lasts; then
  `mgs4_stun_recover_faceup` / `mgs4_stun_recover_facedown` once; then the current loco
  pose is restarted with `StartActivity` (not the deduping `PlayLocoActivity`, because a
  `ResetSequence` never changed the activity the engine remembers).
- **shock** (`electricity` at `electricStunStacks` 2 or more): the cycled `mgs4_shocked`,
  or `mgs4_shocked_crouched` when the bot was in a crouch pose, released straight back to
  the pose when the status ends.
- A knockdown landing on a shocked bot replaces the shock; a shock on a downed bot waits
  for the recover. A missing sequence (`LookupSequence` ≤ 0) degrades to the next phase.
- **Reposition** (`StunReposition`, the takedown plugin's trick): the knockback and recover
  sequences carry root motion the locomotion never applies, so the body ends up away from
  the entity origin and would snap back when the next sequence starts. At the end of the
  knockback and again at the end of the recover the origin is moved under the body — the
  pelvis bone's XY (`stunRepositionBone`, falling back to `GetSequenceMovement`), capped at
  `stunRepositionMaxStep` (160 u) — through a hull sweep from the old origin, a ground
  hull trace (`stunRepositionDrop` 72 u), `util.IsInWorld` and a final hull-free check;
  any failure leaves the origin alone. The move sets `EF_NOINTERP` for
  `stunRepositionNoInterp` (0.15 s) so the client snaps with the sequence instead of
  sliding, and refreshes `lastGroundPos` for the unstick guard.

While `nbStunned`: `BehaveUpdate` does not resume the coroutine (whatever it was doing
continues afterwards — no reset), `IsBusy()` is true (deferred transitions, reflex
respect), `Shoot` refuses, `ReconcileLocoActivity` / `StrideFootsteps` are skipped, the
laser is cleared and the loco is zeroed. Loops restart with `ResetSequence` + `SetCycle(0)`
so the client snaps instead of interpolating the cycle backwards.

### FSM (nb_base_fsm)

States: **idle** (statement 1, clears enemy/targets, unequips) → **encounter** (equip,
face, pick group focus or priority target) → **combat** (`RunCombat` scores tactics each
think) → **search** (statement 2 so dormancy won't sleep a hunting bot; advance to the
last-known/predicted spot, sweep nearby, stand down after `searchDuration`). `Transition`
tolerates a nil current state; `CustomBehaviour` self-heals a state-less bot to idle
(a failed spawn used to error every think). `transitions` tables are optional per state —
`DispatchEvent` no-ops on states without them. `OnTargetAdd` yanks idle/search bots into
encounter; combat reacquires on its own.

### Archetype pattern (nb_darver_boy, nb_trooper)

An archetype supplies content and temperament only — models, animations, weapons, barks,
`unitClasses` (stats + `tacticWeights` multipliers), melee defs — and inherits the whole
brain. The darver's duelist presses (push 1.5 within jitter of flank 1.3, tuned in
tools/nb_tactics_test.lua); the marksman pins from range (suppress/ambush high, push 0.15).
nb_trooper extends the darver, swaps rifle + cautious base-of-fire weights. PreInit must
not transition (the FSM enters idle before `SelectClass` runs — loco lookup breaks);
PostInit does the real setup. AI skill applies after PostInit so a class-set proficiency
wins over the server-wide `nbProficiency` config.

## Tunables quick sheet

| Field | Default | Meaning |
|---|---|---|
| `runBehaviourTime` / `thinkFarInterval` | 0.5 / 2 | near/far idle think intervals |
| `timeBeforeDeactivation` | 30 | grace before PVS dormancy |
| `deepWakeInterval` | 2 | deep-sleep PVS poll period (jittered ±15 %) |
| `observeCheckInterval` | 0.33 | observer-LOD cache period |
| `unobservedCombatStride` / `unobservedIdleStride` | 2 / 4 | think-skip stride while unseen |
| `separationRadius` / `separationPush` / `separationInterval` | 56 / 50 / 0.1 | crowd steer |
| `moveSpeed` / `moveSpeedMultiplier` | 100 / 2 | walk speed / run = walk×mult |
| `moveAcceleration` / `moveDeceleration` | 600 / 600 | loco slew rate units/s² (engine default 400) |
| `arriveSlowRadius` / `arriveMinSpeedFrac` | 120 / 0.15 | ease-in distance / speed floor (0 radius = hard stop) |
| `idleWanderRadius` | 1200 | wander reach around home |
| `idleWanderMinAreaSize` | 48 | min nav-area side for wander targets |
| `openYawOffsets` | 0, ±60, ±120, 180 | FaceOpenYaw probe fan |
| `ZONE.cap` / `spawnPerCycle` / `activationPad` / `emptyGrace` | 6 / 2 / 600 / 10 | zone profile defaults |
| `ZONE.policy` / `waveRespawnAt` | keepToppedUp / 0 | director policy and the wave refill threshold |
| `ix.nbConversation.holdDefault` | 2.5 | seconds per line when a line has no `hold` |
| RTS: `ix.nbRTS.maxSelect` / `maxPatrolPoints` | 128 / 64 | order/patrol message caps |
| `aimTolerance` | 0.5 | min dot(forward, dirToTarget) to fire (~60° off-forward) |
| `reachableThreshold` / `reachableClimb` | 120 / 48 | off-mesh / highground detection |
| `backoffStep` / `backoffMaxRange` | 250 / 1400 | unreachable-enemy distance opening |
| `flankDotThreshold` / `flankReactTime` | 0.2 / — | side/rear-hit surprise detection |
| `minCommit` / `repositionMinDist` / `loseContactTime` | 0.2 / 120 / 20 | anti-jitter / real moves / give-up |
| `visionMaxCandidates` | 48 | nearest bots one vision scan considers |
| `predictLeadTime` | 1.25 | dead-reckoning cap for lost targets |
| `allyScanLimit` / `commsRange` | 48 / 1500 | ally scan bound / radius |
| `sharedContactStaleness` | 0.5 | own-fix freshness that beats a relayed one |
| `regroupRange` / `regroupChance` | 900 / 0.35 | squad drift-back |
| `allyDownAlertRange` / `allyDownReactTime` | 2000 / 5 | ally-death rally |
| `formationSpacing` / `formationChance` / `formationBreakRange` | 96 / 0.6 / 200 | formation shape/entry/break |
| `formationCreepFactor` / `formationMarchTime` | 0.55 / 8 | unassembled march speed / longest approach |
| `advanceFormationsChance` | 0 | shaped advance march (off: engage bounds instead); patrols keep `formationChance` |
| `spotSearchRadius` / `spotSampleCount` / `spotRecomputeInterval` | 420 / 10 / 2.5 | fight-spot sampler reach / samples / cache |
| `supportMinSpacing` / `supportMaxSpacing` / `supportLeadMax` | 110 / 450 / 250 | squad spacing band / max lead of the anchor |
| `spotRangeWeight` / `spotTravelWeight` / `spotStayBonus` | 2.5 / 0.4 / 3 | spot score terms per 100 u / staying put |
| `spotCrowdPenalty` / `spotSupportBonus` / `spotLeadPenalty` | 25 / 20 / 30 | crowding / supported / leading |
| `holdTimeMin` / `holdTimeMax` / `holdBlindTime` / `holdCrouchChance` | 2.5 / 4.5 / 1.2 / 0.4 | hold-and-fire beat |
| `strafeChance` / `strafeStepLength` / `strafeStepTime` | 0.2 / 120 / 0.5 | the single sidestep under fire |
| `engageStyle` / `engageBounds` / `boundRoleTime` | hold / true / 6 | hold vs strafe; leapfrog via the advance role |
| `coverSquadRadius` / `coverSquadWeight` | 500 / 1 | cover search bias toward the squad |
| `footstepStrideWalk` / `footstepStrideRun` / `footstepLevelWalk` / `footstepLevelRun` | 52 / 74 / 62 / 72 | server strides |
| `accuracyMul` / weapon `spread` | 1 / per weapon | aim cone (deg); heavy 0.45 |
| `aimErrorMul` | proficiency (low 2 / avg 1 / high 0.45) | aim error vs a MOVING target, the dominant miss term; heavy overrides to 0.5 |
| `whiffMinShots` / weapon `whiffShots` | 10 / weapon `burstCount` | shots of evidence before a bot judges a position |
| `whiffHitRate` | 0.12 | hit rate below which the position is judged useless |
| `rescueHealthCap` / `rescueHealthGap` | 0.45 / 0.6 | an ally must be under this health AND under this fraction of the squad average |
| `rescueMaxHelpers` / `rescueTime` / `rescueGuardOffset` / `rescueSafeDist` | 2 / 8 / 200 / 900 | size of the covering party, how long it covers, where it stands, when the ally counts as out |
| `droneClass` / `droneChance` / `droneSpawnDelay` / `droneOrder` | nil / 0 / 1.5 / guard | which class fields a drone and how often (medic: nb_drone_medic 1, heavy: nb_drone 0.5) |
| `droneOrderInterval` / `droneFieldAbility` / `droneFieldCooldown` | 1.5 / bubble / 20 | how often the bot re-issues orders, and the panic field it throws under fire |
| `ix.nbDrone.followBack` / `followSide` | 55 / 46 | where the drone stations itself relative to its owner (the chassis defaults put it in front, for a third-person player) |
| medic `healGesture` / `healSound` | gesture_item_give / items/medshot4 | the heal animation the coroutine waits on, and its cue |
| `whiffIdleReset` | 4 | quiet time that forgets the tally |
| `whiffTacticScale` | engage ×1.4 … suppress ×0.5 | how each tactic is re-scored while whiffing (replaces the commit bonus) |
| `whiffMoveMin` / `whiffStayPenalty` | 250 / 30 | how far a new fight spot must be to escape the standing-still penalty |
| `repositionWindow` | 4 | how long the demand to relocate outlives the verdict that raised it |
| `suppressionTactics` | suppress, coverRetreat | tactics whose shots are area fire and are never judged |
| `leadFactor` / `leadMaxTime` | 1 / 0.6 | how much of the travel-time lead a class takes, and the cap on it |
| weapon `shotTime` / `shotJitter` | per weapon / 0.05 | seconds per round and the ± wobble on it |
| weapon `burstCount` / `burstMin` / `burstMax` / `burstLengthSpread` | per weapon / count×0.6 / count / 0.6 | rounds per burst, rolled fresh each burst |
| weapon `burstPauseMin` / `burstPauseMax` / `burstReset` | 0.7 / 1.2 / 1.2 | rest between bursts (triangular) and the gap that restarts one |
| weapon `ammoKind` / `ENT.ammoKindDefault` | standard / standard | the belt a weapon is loaded with, and the floor if it names none |
| weapon `ammoLoadable` | nil = any | kinds this weapon can be loaded with (sidearm: standard only) |
| `canSwitchAmmo` | true (heavy false) | class-level permission to change belts at all |
| `ammoKinds` | shield ion / armor ap / flesh standard | which kind each target layer asks for |
| `ammoSwitchInterval` / `ammoSwitchCooldown` | 1.5 / 8 | re-read the target / least time between two swap reloads |
| `ammoLayerThreshold` | 25 | a shield/armour layer thinner than this doesn't justify its own belt |
| `ammoSwitchMinSpent` / `ammoSwitchSafeRange` | 3 / 350 | rounds spent before a swap is worth it / no swapping at knife range |
| `reloadMinTime` / `reloadSafetyPad` | 0.4 / 0.25 | floor on a reload with no sequence / grace on the completion safety timer |
| `reloadStartSound` / `reloadEndSound` / `reloadSoundLevel` | everfall d8b / d8a / 100 | magazine out and in, overridable per weapon |
| `runAllowed` | true (heavy false) | walk-only class |
| `reflexRespectsBusy` | false | let a busy window delay the danger reflex |
| `sniperTeamSeparation` / `sniperPostSearchRadius` / `sniperPostSamples` | 700 / 2200 / 24 | post search |
| `sniperRelocateAfterMin` / `Max` / `sniperBlindTime` | 15 / 30 / 8 | when a post is abandoned |
| `grenadeEntity` / `grenadeSpeed` / `grenadeSpin` / `grenadeInheritVel` | astw2_swbf_thermal_detonator_thrown / 900 / 1000 / 0.3 | the detonator and the ballistic launch that throws it |
| `meleeRollInterval` | 1.5 | how long a melee chance roll is remembered (the scorer must not roll per call) |
| `drawGestures` | holdType -> draw_pistol / draw_rifle / draw_rpg / draw_physgun / draw_melee / draw_melee2 / draw_dual | the draw played when a weapon is equipped |
| ability chances | flame / rocket / shock / mortar per class | 0 disables; see the ability table above |
| `mortarAimTime` / `mortarAimPitch` | 1.4 / -55 | how long and how high the heavy telegraphs a mortar shot |
| `grenadeMinRange` / `grenadeMaxRange` / `grenadeAimHeight` / `grenadePitchLift` | 580 / 1000 / 12 / 1.5 | throw window; aim at the feet, tiny lift |
| `grenadeArcCheck` / `grenadeFriendlyClear` / `grenadeRadius` | 160 / 1.25 / 450 | arc trace, friendly clearance (radius = the entity's BlastRadius) |
| `grenadeGesture` / `grenadeReleaseFrac` | ACT_HL2MP_GESTURE_RANGE_ATTACK_GRENADE / 0.55 | throw animation and release point |
| `dangerSenseRange` / `dangerFleeDist` / `ix.nbDangers.reflexRadius` | 520 / 520 / 560 | evade reach, all past the 450 u blast |
| `hullMins` / `hullMaxs` | −16,−16,0 / 16,16,72 | locomotion hull, re-applied after every SetModel |
| `unstickInterval` / `fallChecks` | 0.5 / 2 | airborne-in-solid / free-fall guard cadence |
| `navClampRange` | 600 | nav clamp reach for hand-built move targets |
| `locoStillSpeed` / `locoWalkMax` / `locoRunMin` / `locoStillGrace` | 20 / 110 / 125 / 0.05 | pose-by-velocity bands |
| `alertThinkInterval` | 0.1 | behaviour beat while in contact (near players) |
| `preferredRange` / `preferredRangeSlack` | 500 / 1.35 | fighting distance / far-out threshold |
| `rethinkInterval` / `tacticMinRun` / `tacticRetryDelay` | 2 / 0.3 / 2 | periodic rethink / instant-bail detection / re-pick delay |
| `fakeRetreatCooldown` | 30 | per-bot bait cooldown (plus the 20 s `bait` role) |
| `strafeFlipMin` / `strafeFlipMax` | 0.9 / 1.8 | strafe leg duration |
| `investigateChance` | 0.5 | idle bot walks to a loud noise |
| `idleRoutineChance` / `idleWanderChance` / `idleGlanceChance` | 0.4 / 0.6 / 0.55 | combat-idle action odds |
| `meleeTraceHeight` / `meleeArcSamples` / `meleeKnockback` | 40 / 5 / 220 | melee swing geometry/shove |
| `barkChance` / `barkQuietRadius` | 0.6 / 1500 | bark roll / earshot the speaking lock covers |
| `barkGapMin` / `barkGapMax` | 2 / 4 | breather added after a line before the next |
| `barkSoundLevel` / `barkFallbackDuration` | 90 / 2 | bark loudness (< hint 100) / SoundDuration fallback |
| `hitscanForceDiv` / `hitscanRangeMul` | 3 / 1.5 | sniper bullet force = damage / 3; trace distance = effectiveRange × 1.5 |
| sniper `tracer` / `tracerVariants` | red / red 0.85, crimson 0.15 | ASTW2 sniper tracer effect and its weighted variants |
| `chargedShotChance` / `chargedShotInterval` / `chargedShotRangeMul` | 0 (duelist 0.7) / 4 / 1.6 | charged opener roll per hold |
| weapon `charge` | time 0.8, damageMul 4, scaleMul 1.8, speedMul 1.2, spreadMul 0.5, flashScale 2.4 | the weaponbase-shaped charge (dual blasters) |
| `meleeEngageRange` / `meleeReach` / `meleeChance` | 200 / 100 / 1 (marksman 0.6, sniper 0.5, medic 0.4) | when a bot goes for the melee |
| `meleeTacticCooldown` / `meleeCloseTime` | 6 / 1.5 | re-roll delay / longest chase before giving up |
| `meleePressureTime` / `meleePressureBurstMul` | 3 / 0.4 | advancer's fire pressure after a hit |
| `keepDistanceTime` / `keepDistanceFrac` / `keepDistanceStep` | 2.5 / 0.8 / 200 | non-advancer's backpedal after a hit |
| `electricStunStacks` | 2 | electricity stacks that shock a bot |
| `stunSequenceEnd` / `stunPlaybackRate` | 0.98 / 1 | cycle at which a stun sequence counts as finished / its rate |
| `shockSequences` / `knockdownSequences` | mgs4_* | the reaction sequences per phase (stand/crouch; front/back hit, loop, recover) |
| `stunRepositionBone` / `stunRepositionMaxStep` / `stunRepositionDrop` / `stunRepositionNoInterp` | Bip01_Pelvis / 160 / 72 / 0.15 | origin follows the knocked body: bone, cap, ground drop, no-interp window |
