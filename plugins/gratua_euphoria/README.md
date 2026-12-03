# Gra'tua Euphoria

A Euphoria-*like* procedural animation plugin. It does **not** replace the animation
system — it layers physics-flavoured motion on top of it so characters read as alive.

Two layers:

- **Client cosmetic layer** — a per-character rig that runs entirely on the client and
  only affects how a model is drawn. Scales to a full server because it costs nothing on
  the network and is gated by distance/visibility LOD.
- **Server active-ragdoll layer (deaths/knockdowns)** — a transient PD "muscle" controller
  that braces, protects and rights a downed body, then hands the stand-up to the seamless
  get-up blend. Bounded (fades to limp) and hard-capped so it stays cheap on a full server.

## How it fits together

- `ix.euphoria` — registry that loads **modifiers** (client) and **behaviors** (server)
  from their folders, the same way `ix.movement` loads movement modules.
- `ix.meta.euphoriaModifier` / `ix.meta.euphoriaBehavior` — the metaobjects.
- `meta/cl_rig.lua` — the rig metatable. From each player's `BuildBonePositions` callback it runs a
  forward-kinematics pass (parents before children) so rotation offsets propagate without
  limbs detaching. Modifiers run in two phases: **offset** (contribute local rotations,
  summed by the FK pass) then **ik** (override world positions afterward). Simulation
  (`Think`, once per frame) is separated from application (`Apply`, per render).
- `libs/cl_rig.lua` — the rig registry: attaches a metatable-created rig once per entity
  and removes its bone callback when the rig is detached.
- `libs/sh_ik.lua` — `ix.ik` (two-bone analytic IK, shortest-arc/Rodrigues helpers, CCD)
  and `ix.euphoria.ResolveBones` (Valve-biped bone lookup, cached per model, tolerant of
  non-standard skeletons).

### Modifiers (`modifiers/`)

| id | phase | what it does |
| --- | --- | --- |
| `secondarymotion` | offset | spring lag on spine/neck/head/shoulders from body accel + turn; the neck and head cancel the torso's roll so the head stays level |
| `lookat` | offset | subtle additive neck/head lead toward the aim |
| `hitreaction` | offset | decaying torso flinch from networked damage |
| `footik` | ik | plants feet up onto ground beneath them (push-up only) |

### Behaviors (`behaviors/`, server, deaths/knockdowns)

A `PLUGIN:Tick` driver runs a PD torque controller (`libs/sv_controller.lua`) on a downed
ragdoll's physics bones, toward each behavior's per-joint targets with a stiffness that
fades to limp. Behaviors are picked by priority each tick:

| id | when | what |
| --- | --- | --- |
| `brace` | first ~`bracetime` | stiff curl: tuck spine/head, draw arms in |
| `protect` | falling/tumbling, or dead | arms up toward the head |
| `getup` | knockdown, once settled | rights the pelvis upright; spine held at rest |

It hooks `OnCharacterFallover` / `OnPlayerCorpseCreated` / `OnEntityFallover` from
`gratua_seamlessragdoll` and never removes the ragdoll itself — the existing system owns
get-up timing and the client stand-up blend.

## Rig stability contracts (`meta/cl_rig.lua`) — do not "simplify" these away

- **`MAX_STEP` is a stability bound, not a tickrate.** The secondary-motion and
  hit-reaction springs use explicit integration, which goes unstable once the
  timestep exceeds a limit set by their stiffness/damping; below ~20 FPS an
  uncapped frame time pushes them over that edge and they blow up — and a blown
  spring **latches** (a huge/NaN velocity never settles), staying broken after
  the framerate recovers. Capping the step keeps them stable; the cosmetic
  motion just advances a touch slower on a struggling client.
- Belt-and-braces backstop in the shared spring step: velocity is clamped far
  above any real motion and the spring is zeroed outright if any component goes
  non-finite — recovery is guaranteed even past MAX_STEP.
- Motion inputs (`localAccel`, `yawRate`) are low-pass smoothed so acceleration
  and direction changes don't tear the secondary motion.
- `Solve`/`Update` run per bone, per frame, per nearby player: globals are
  localised, the modifier list is rebuilt only when the registered set changes,
  per-modifier scratch (spring state) survives between frames, and each model's
  parents-before-children bone order is cached.

## Config (in-game config menu, category "Euphoria")

`euphoriaEnabled`, `euphoriaLODDistance`, `euphoriaSecondaryMotion`, `euphoriaFootIK`,
`euphoriaLookAt`, `euphoriaHitReactions`, `euphoriaActiveRagdoll`.

## Tuning convars (client)

Everything tunable is a client convar so the feel can be dialled live. Turn on the
overlay with `euphoria_debug 1` (draws IK bones + foot ground-traces and lists values).

- secondary motion: `euphoria_secondary_stiffness|damping|accel|turn|max`
- foot IK: `euphoria_footik_traceup|tracedown|offset|fadespeed`
- look-at: `euphoria_lookat_maxyaw|maxpitch|yaw|pitch`
- hit reactions: `euphoria_hit_stiffness|damping|force|max`
- active ragdoll (server convars): `euphoria_ar_kp|kd|bracetime|fadetime|maxactive`

## Status — needs an in-engine tuning pass

This was authored without an in-engine test pass. The architecture and math are in place,
but these need verifying/tuning in GMod:

- secondary-motion and hit-reaction **axis mapping and signs** (local bone axes vary;
  flip a `force`/`gain` convar if a lean goes the wrong way),
- foot-IK `offset` (foot-bone height above the sole) and trace ranges,
- LOD distance vs. client cost with many visible players,
- **active ragdoll is the least-tested part**: `euphoria_ar_kp/kd` need careful tuning
  (too high oscillates/explodes the ragdoll), the brace/curl target angles are first
  guesses, and `getup` righting the pelvis against gravity may need stronger gains or the
  shadow-control fallback.

### Foot IK: a missed trace carries no information

`util.TraceHull` reports `Fraction = 1.0` when it hits **nothing**, which looks exactly
like "the ground is at maximum reach". Reading it as a distance therefore turns *no floor
under this foot* into the largest hip drop the solver can produce. Measured live with
`euphoria_footik_ground 50`: a foot over a gap hauled the hips down `50 - HIP_HEIGHT` = 20
units, which moved both feet, which made the next frame's traces miss too, which released
the hips again — **a stable two-frame ±20u oscillation while standing perfectly still**. It
shook the whole skeleton, and through `gratua_camera`'s bone-attached rig it shook the
entire view (1172u of camera path over 60 frames against 0.000u of player movement).

`ix.euphoria.SolveFootIK` is the pure solve, and only feet whose trace actually **hit**
contribute a distance; a foot with no ground beneath it rests at hip height and bends
nothing. Pinned headless by `verify.sh footik`. The smoothing is also an exponential now
rather than `Lerp(FrameTime() * rate)`, which saturated to ~1 at low framerates — i.e. it
lost all its smoothing exactly when the framerate was worst.

### Secondary motion: offsets accumulate down the chain, so the head was the loudest joint

`RIG:Solve` rebuilds every bone as `world[parent] * local`, which is what stops limbs
detaching — but it also means a bone's offset is **added to every one of its ancestors'**.
`secondarymotion` gave the head `weight = 1`, the largest in its table, sitting on top of
spine `0.25` + spine2 `0.4` + chest `0.55` + neck `0.8`. So the head's world rotation came
out at **3.0x the input force — 2.5x what the chest does**, and with the springs pinned at
the 14° clamp, five bones stacked to **70° of head roll**. The most stabilised part of a
real body (the head-righting reflex keeps your eyes level) was the least stable joint in
the rig, which reads as a bobblehead on every strafe.

The torso still leans — that is the effect. The neck and head each cancel **half** of the
roll the torso carries up (`level = 0.5` on both), so the head arrives level and neither
joint takes the whole counter-rotation. The head's own roll spring is simply not
integrated; pitch and yaw are untouched, so the head still lags and settles when you turn.

Two things this must not grow back:

- **Do not clamp the cancellation to `euphoria_secondary_max`.** Three torso bones pinned
  at 14° carry 42° up, so each levelling joint legitimately needs 21°. Clamping it to the
  spring bound left the head rolling the remainder — caught by the suite, not by eye. The
  cancellation is already bounded structurally, because it only ever sums springs that
  `ClampSpring` has clamped and made finite.
- **`level` values must sum to 1 across the levelled joints, and `torso` must mark exactly
  the bones between the root and them.** Shoulders branch off the chest and are deliberately
  outside both.

`Apply` sums the roll that was **actually applied**, not the table's declared weights, so a
reduced skeleton still lands level — including the case where `ResolveBones` falls both
`spine` and `spine2` back to one bone and that bone's roll is therefore applied twice.
Pinned headless by `verify.sh secondary`, which drives the real rig metatable rather than a
re-implementation, so `AddOffset`/`ClampSpring` under test are the shipped ones.

Note this is defined in the modifier's own `.r` channel, which is the same channel whose
axis mapping is listed above as unverified in-engine: the levelling cancels whatever that
channel does to the head, whichever visual axis it turns out to drive.

`hitreaction` still rolls the head on impact (it has the same `weight = 1`, cumulative
3.5x). That is left deliberately — a hit *should* snap the head — but it is the remaining
source of head roll if one turns up.

Known v1 limits: foot IK is push-up only (no downhill extension / pelvis drop); look-at is
additive on top of the engine's own head turn; active ragdoll uses fixed per-joint target
angles (no pose-tracking from an authored animation).

### Verify

1. Load on a listen server, `euphoria_debug 1`.
2. Walk slopes/stairs — feet should plant, not clip; markers sit on the ground line.
3. Turn sharply / start-stop — spine and head lag then settle.
4. Take damage from different directions — torso flinches away and recovers.
5. Spawn 20+ bots in view; watch FPS and raise/lower `euphoriaLODDistance`.
6. Knock down a bot (`lua_run ix.ragdoll.SetRagdolled(Entity(n), true, 5)`) — it should
   brace then read as recovering into the get-up, not flop. Tune `euphoria_ar_kp/kd`.
7. Kill a player — brief brace, then fades to limp; get-up never fires on death.
8. Trigger 10+ deaths at once — `euphoria_ar_maxactive` caps active controllers.
