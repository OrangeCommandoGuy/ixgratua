# WN7 Gestures

Gesture wheel + hand signals + act animations, driven through the engine's
fixed gesture-slot set with smoothed layer weights.

## Weight system contracts (`sh_plugin.lua`)

* The engine only exposes a **fixed set of gesture slots**; the weight loop
  iterates that known list, never arbitrary keys. A slot we aren't actively
  driving is held at the engine default (`or 1`) **without** storing an
  applied value, so it can't pollute the next gesture's soft start.
* **Weight soft-follow:** what gets fed to `AnimSetGestureWeight` each frame
  eases toward the target instead of snapping (frame-rate-independent
  exponential low-pass, same idiom as gratua_cinematictools; `TAU` is the one
  feel knob). Starts, interruptions and fades all blend.
* **Auto blend-out:** an auto-stop gesture's target is driven to 0 shortly
  before its clip ends so the smoothed weight reaches ~0 by the time the
  engine auto-kills the layer (no end pop). Never fires before the clip is
  half played; cycle-driven so it tracks playback rate / hitstop.
* **The loop lives in `UpdateAnimation`, NOT `PlayerPostThink`.**
  PlayerPostThink is predicted — on a client it only runs for the local player
  (and not at all on a listen host), so every OTHER player's weights/tweens
  would never advance and their blends never show. UpdateAnimation runs
  clientside for every player every frame (and serverside), which is exactly
  where the base gamemode drives its own gesture weights.
* `AddVCDSequenceToGestureSlot` isn't networked — each realm rebuilds the
  layer locally and holds the weight here (re-asserted every frame). Teardown
  drops a faded slot only once the smoothed weight actually reaches ~0, and
  cancels any weight tween still queued on it (including delay-queued ones) so
  nothing eases on a nil subject afterwards.
* Server: gesture requests are rate-limited per client and validate the
  looked-up sequence before playing (`meta/sv_player.lua`).
