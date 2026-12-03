# Gra'tua Camera — `ix.camera`

A small Cinemachine / Unreal-style **virtual-camera framework** (client).

A rig (`ix.meta.cameraRig`) is an ordered pipeline of stages
(`ix.meta.cameraStage`). Each frame the rig samples gameplay into a reusable
`state`, then runs every stage against a reusable `frame`
`{origin, angles, fov}`. Stages are registered **singletons** — state lives on
the rig, not the stage — so a rig is just a recipe of stage names: reorder or
swap one and the whole feel changes without touching the others.
`PLUGIN:CalcView` feeds the active rig; `runtime/cl_capture.lua` drives the
observe/killcam rig (`ix.capture.cam`), `meta/cl_input.lua` owns input
sampling, `runtime/cl_stages.lua` registers the stock stages.

Each object owns its constructor and methods in a dedicated `meta/` file:
`cl_camera.lua` (rig), `cl_stage.lua`, `cl_shot.lua`, `cl_input.lua` and
`cl_shake.lua`. The autoloaded `libs/cl_camera.lua` holds receiverless maths,
defaults and registry facades. Boot loads all owners before the explicit runtime
modules; `runtime/cl_objects.lua` creates or rebinds the input/shake singletons.

## The shot — skeletally anchored, static lens

The camera hangs off the character's **real bones**, not a synthetic "origin + height"
point, so crouch height, step bob, landings and animated lean all arrive from the model
itself and stay in sync with what the player can see of it. There is no authored follow
height and no crouch factor any more — the pelvis already drops when the character does.

* **The blend is computed in the root bone's frame** (that is what `lean` measures against),
  then re-expressed as an offset from the **entity** for filtering, and converted back to
  world at the end. Two different frames for two different jobs:
  * *Root frame* is right for pose. Bone matrices are world-space, so a world-space blend
    mixes the character's position and facing in with the pose, and the trend would read
    plain locomotion as animation.
  * *Entity frame* is right for filtering, and getting this wrong made `skeletonSmooth`
    completely inert. The root bone is **itself animated** — on a model with no
    `ValveBiped.Bip01` (most of them) it *is* the pelvis — so filtering the root-local
    offset smooths a near-constant lever while the root's own transform, carrying all the
    motion, is re-applied raw straight afterwards. Measured live: the root-local offset
    moved 0.3 units while the root moved 1172 and the camera followed it exactly. The
    entity origin is the one part of a player that is neither animated nor bone-manipulated
    (0.000 units over the same window), so everything above it is animation by definition.
* Weights are `bonePelvis`/`boneSpine`/`boneHead` (0.75 / 0.15 / 0.10) — pelvis dominant,
  spine and head only leaning it. `skeletonHeight` lifts to framing height along **world**
  up, so a leaning character raises the camera rather than tipping it.
* **Two independent filters, and they do different jobs.** `skeletonSway` is *amplitude*
  (1 = rigid attach, 0 = trend only). `skeletonSmooth` is *rate* — a `SmoothDamp` on the
  anchor that takes the edge off foot-IK re-solving between frames and bones popping
  across an animation transition. Sway cannot do that job: a bone that snaps has the same
  amplitude as one that moved, so only a rate filter tells them apart. It is a
  `SmoothDamp` and not the exponential lerp on purpose — carrying a velocity means it must
  *accelerate* onto a new target and physically cannot follow a one-frame spike, where the
  exp-lerp jumps to peak speed immediately and merely scales the spike down (measured: 4.33
  of a 6u pop retired on frame one, versus a fraction of that). It is a low-pass, not a
  deadzone — sustained motion still arrives in full, and a pose discontinuity snaps the
  filter *and* drops its carried velocity so nothing flings past the new pose.
* **Lean** is the pose's deviation from its own trend, so a held stance contributes
  nothing and only a lurch reaches the view. Local yaw keeps a lower weight of its own
  (`skeletonLeanYaw`) because it is a torso twist, and `skeletonLeanMax` caps the whole
  thing — the animation can never fight the mouse. It reaches `frame.angles` only;
  `rig.lerpAng` stays clean because `!gratua_3d2dbase` places world panels off it.
* **The lens does not breathe.** Walk, ADS and velocity FOV are gone. Sprint is the single
  exception and is gated three ways: sprinting, actually moving, and weapon raised.
* A model with no recognisable pelvis **fails open** to the synthetic anchor.

### Releasing the lock

`ixLockCamera` pins the look input so the camera orbits a body that cannot steer.
Whoever sets it may hand the input back for as long as it likes, through
**`CameraReleaseLock(client)`** — return `true` and the lock is skipped for that
frame. `gratua_sithelper` uses it on held RMB, so a player frozen in an act can
still aim their head where they are looking. Returning nothing leaves the lock
exactly as it was; the escape is a courtesy from the lock's owner, not a way past
it.

### Orbit is MMB only

Look input steers the **body** — classic follow — in every state but two. It used to also
orbit whenever the weapon was lowered and you stood still, which meant the camera silently
changed what it steered depending on weapon state: the body would stop following mid-turn
the moment you holstered and start again when you raised. Now there is one behaviour plus
two deliberate exceptions:

* **MMB held** — free-look, the body stays put (`ixLockCamera` from `gratua_pcs` does the
  same thing server-side).
* **Ragdolled** — there is no body left to steer, so the look input turns the camera.

### One camera through acts, bleedout and death

`CanOverrideView` no longer yields on acts, on a ragdoll, or on being dead. Yielding handed
the view back to Helix, which snaps to the ragdoll's `eyes` attachment
(`helix/gamemode/core/hooks/cl_hooks.lua` `GM:CalcView`) — a first-person view out of a
flopping corpse, cut into and out of hard. Helix's branch never runs once this plugin's
`CalcView` returns a view, which is the same mechanism that makes ordinary third person work.

`ix.camera.GetViewTarget(client)` decides what the rig anchors to and mirrors Helix's own
choice of entity so the two can never disagree about which body is yours: the death ragdoll
once you are dead, the fallover ragdoll while you are still alive, otherwise the player. The
whole rig follows it — the skeletal anchor reads the **ragdoll's** bones, so the camera
rides the body as it settles, and the boom filters the ragdoll so your own corpse is never
treated as cover. Helix's `actEnterAngle` only zeroes movement (`sh_hooks` `GM:Move`); it
never owned the view, so nothing there needed the yield either.

### Collision: two sweeps, out of the root bone (`boom`)

The boom sweeps **twice** per frame:

1. **root bone → pivot.** The root is the one point guaranteed to be inside the character,
   and the character is filtered out of the trace, so this segment can never start solid on
   the player itself. If it hits, the pivot is clamped to where the sweep stopped.
2. **validated pivot → camera**, along the aim.

The sweep used to *start* at the pivot, which the shoulder offset and the ADS lean push tens
of units sideways — straight into whatever the character is standing against. A sweep that
begins inside a wall reports `StartSolid`, which then has to be ignored, and ignoring it
lets the camera extend to full length **through** the wall. Segment one removes the problem
at the source; segment two always begins somewhere the camera is legally allowed to be.

`StartSolid` on segment two still fails open rather than collapsing — after segment one it
is a degenerate frame rather than a real obstruction, and collapsing on it snaps the camera
onto the character's back for a frame before easing out again. A model with no skeleton
falls back to `EyePos`, which is also inside the player.

### First person in tight spaces (`firstperson`)

In a maintenance crawl, pressed against a bulkhead, or leaning on a handwheel, the boom has
nowhere to go: the shot collapses into the character's back and the player is looking at the
inside of their own model. The stage slides the camera onto the eyes instead.

* The trigger is how far the boom got as a **fraction of what it asked for**
  (`fpEnterFrac` 0.3 / `fpExitFrac` 0.55), never an absolute distance. A player who chose a
  short third-person distance has not been squeezed by anything, and an absolute threshold
  would pin them in first person for the whole session.
* Enter and exit differ deliberately — a boom sitting on one threshold would otherwise
  flicker the entire view — and the switch is damped by `settleFP`, never cut.
* **It stays formally third person.** `drawviewer` is never set and
  `ShouldDrawLocalPlayer` keeps returning true, so the engine never switches view modes —
  and therefore never draws the **viewmodel**, which this schema does not position for a
  first-person view and which would punch into frame the moment a corridor got tight. The
  character is hidden by `PLUGIN:PrePlayerDraw` instead, which suppresses the model without
  touching the view's mode. A suite assertion pins that no stage sets `drawviewer` in *any*
  state.
* The playermodel stops drawing at `fpHideAt` (0.35), *before* the camera arrives, or the
  last third of the blend renders from inside the character's head.
* `ix.camera.IsFirstPerson()` is the single source of truth. `PrePlayerDraw` and
  `ShouldHide3D2DHUD` both read it — the 3D2D HUD is anchored to the character's own body,
  so once the camera sits on the eyes it would be drawn from inside the panels it is meant
  to be reading.
* `rig.lerpedOrigin` follows the blend on purpose: `ix.camera.ConvergeAim` corrects the shot
  for the camera's offset from the eye, so an origin that has reached the eye disables that
  correction by itself rather than needing a second flag.

## Rig contract (`meta/cl_camera.lua`) — rules a new stage must not break

* **`RIG:Solve` is frame-guarded.** More than one `CalcView` can ask for the view in a
  single frame — `!gratua_3d2dbase` loads first and its exit blend solves the gameplay
  rig to blend toward, then this plugin's own `CalcView` solves it again. Every damper
  advances by `FrameTime()`, so a second solve would double the follow rate for the
  length of the blend. The second call hands back the frame already solved, exactly as
  `ix.camera.shake:Frame()` does. Stages must therefore be **pure functions of
  `(rig, state, frame)`** and carry their own state on the rig.
* `RIG:Gather` **samples**; it never writes to the player. `camAng` is owned by
  `meta/cl_input.lua` — the ADS pitch cone lives there as `ix.camera.ClampAimPitch`.

### Surviving a Lua refresh

`ix.camera.activeRig` deliberately outlives a refresh, so a live rig is routinely older
than the files that built it. Everything a rig would otherwise **snapshot** has to be
reconciled, or edits silently do nothing:

* **Settings are inherited, not copied.** `ix.camera.DEFAULT_SETTINGS` is a persistent
  table; a rig holds only its overrides and indexes through via `ix.camera.BindSettings`.
  When rigs copied the defaults instead, the first setting added afterwards read `nil` on
  the surviving rig and crashed every frame until the map reloaded.
* **The stage list is reconciled too**, and this one bit harder.
  `ix.camera.RegisterStage` builds a fresh table on every load and swaps the registry
  entry, but a rig holds direct references to the tables it was built from. So a
  refreshed rig kept running the *old* stage bodies in the *old* order — stage edits
  appeared inert and a stage newly added to the recipe never ran at all. Two fixes, both
  needed: `RegisterStage` swaps the new object into the live rig, and `GetActiveRig`
  calls `RIG:SyncStages` whenever `rig.stageEpoch` is behind `ix.camera.stageEpoch`,
  restoring the recipe and keeping foreign stages (`ixMovementFX`) last.

Stage order is load-bearing: `skeleton` → `lens` → `anchor` → `composer` → `boom` →
`aim` → `noise`. `composer` sizes the ADS shoulder offset from the `frame.fov` that
`lens` wrote, `boom` consumes `composer`'s pivot, and `anchor`/`aim` consume what
`skeleton` sampled. `verify.sh camera` pins the order and every rule above.

## Damping math (`libs/cl_camera.lua`) — why there are two smoothers

* **`DampFrac` / `DampVector`** — frame-rate-independent exponential lerp
  (critically-damped follow). Returns the lerp fraction that settles to within
  ~1% of the goal in `settle` seconds at ANY framerate, so the camera feels
  identical at 60 and 300 fps.
* **`SmoothDamp`** (Unity-style critically-damped spring) — carries a velocity,
  so it eases into AND out of every motion with continuous speed: it never
  starts or stops with a jerk, and because it must ACCELERATE onto the target
  it physically can't chase high-frequency jitter (animation bob). That makes
  it a true low-pass — unlike the exp-lerp (which jumps to peak speed on frame
  one and only scales jitter down) or a deadzone (which freezes then snaps —
  stick-slip). `vel` is the carried velocity (pass it back each frame),
  `smoothTime` ≈ time to reach the goal, `maxSpeed` caps the follow rate;
  clamps to the goal instead of overshooting.
* Angle springs unwrap each component the short way so they never wind the
  long way round. Blends use ease-in-out sine.

## Capture shots — bone focus & local paths (`meta/cl_shot.lua`)

`ix.capture` blends priority-ordered **shots** (`ix.meta.cameraShot`) over the
gameplay rig and eases back to it when they stop (`blendIn`/`blendOut`), so any
shot "resets to default" for free. Modes: `orbit`, `angle`, `fixed`, and `path`.

* **Bone focus** — any shot with a `bone` field (name or index) aims at that
  bone via `GetBoneMatrix` (falling back to `GetBonePosition`, then the target's
  OBB centre). `vecOffset` nudges the focus point.
* **`path` mode** — the camera flies a Catmull-Rom spline through `path`
  waypoints. With `pathLocal ~= false` and a `target`, the waypoints are in the
  target's **local space**, so the path rides the entity. Progress is
  `elapsed / pathTime` (set `loop` to cycle), or pin it manually with `pathU`
  (0–1). It focuses via `GetFocus()` (so it honours `bone`) and damps with
  `posSettle`/`aimSettle`. `ix.camera.SamplePath(points, u, bLoop)` is the pure,
  headless-tested sampler (`verify.sh camera`).
* Constructors: `ix.capture.cam:Observe(...)` (orbit), `:ObserveAngle(...)`,
  and `:Path(id, target, path, options)` where `options` carries
  `pathLocal/pathTime/loop/bone/offset/fov/duration/priority/blendIn/blendOut/
  posSettle/aimSettle/parallax`. `gratua_trips` drives this declaratively via a
  trip's `TRIP.camera` spec.

## Net

`ixKillcam` is a **server → client** cue (sent by nextbots on a kill); the
receiver lives in the client realm only.
