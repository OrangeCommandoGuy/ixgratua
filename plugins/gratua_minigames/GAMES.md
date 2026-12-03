# Minigame suite — game reference

One `ix.meta.minigame` instance per game, hosted by the `ixGCMGDevice` shell.
Authoring contract in `CONVENTIONS.md`; framework in `libs/sh_minigame.lua`.
Each game is a faithful Derma port of its JS reference (named below).

* **Device shell (`ixGCMGDevice`)** — the "Reclamator" scanner every minigame
  runs inside: rugged shell, chamfered inset screen (grid/scanlines/vignette),
  header strip, footer chevrons, soft-fail time bar, result overlay.
  Composition, not inheritance; fully config-driven.
* **МАГНИТ · Mag-Collect (`ixGCMG_Magnet`, magnet.js)** — steer/pull/dodge: a
  mag-grapple reticle follows the cursor, scrap inside its pull field is drawn
  in, carried to the COLLECTOR to bank. Charged (red) fragments discharge the
  grapple — captured bits scatter and the magnet stalls a beat.
* **РЕЗАК · Mining Cut (`ixGCMG_MiningCut`, cut.js)** — trace-the-seam: drag
  along the target seam; coverage + line-hug = accuracy = ore. Six seams;
  clean traces chain a combo, sloppy ones chip. No hard fail — the run always
  completes, reporting average accuracy as the result quality.
* **РЕКЛАМАТОР · Scrap Salvage (`ixGCMG_Reclamator`, salvage.js)** —
  radar-extraction: pulse as the sweep line crosses glowing veins. A first
  wide КАЛИБРОВКА pulse sets run-long purity (yield multiplier); then
  extraction pulses drain the node, bank scrap and chain a combo while CORE
  HEAT climbs; misses spike heat.
* **ГЛУШИТЕЛЬ · Signal Attune (`ixGCMG_Attune`, attune.js)** — VotV-style
  tuning: hunt a hidden signal peak on two axes (X frequency, Y polarity);
  the closer both attune, the stronger the lock and the faster the download.
  The target drifts on a sine; storms jolt it. Three captures; each banks
  scrap scaled by lock steadiness.
* **СТАБИЛИЗАТОР · Core Siphon (`ixGCMG_Siphon`, siphon.js)** —
  push-your-luck: hold LMB to siphon, steer the wandering needle inside the
  safe band. Instability grows with pressure — siphoning raises it, venting
  releases. Full drain = full haul; pressure 100 = rupture (hard fail).
* **СОНАР · Ping Survey (`ixGCMG_Sonar`, sonar.js)** — echo sweep: pings send
  expanding rings that reveal buried caches; revealed caches glow then fade —
  extract before they're gone. Pings cost recharging energy; recover the
  caches before the cycle clock; fewer pings = better rank.
* **ТРАССА · Circuit Trace (`ixGCMG_Trace`, trace.js)** — Warframe-style
  routing: rotate junction tiles to route flow SOURCE→SINK; a continuous
  circuit floods and clears the board. Three boards per cycle timer; fewer
  rotations + faster = better rank.

## Tool SWEP base (`gc_tool_base`)

Reusable base for handheld tools that open a minigame as a **3D2D panel
anchored to a hand-mounted model**: aim at a workable target, primary-fire —
the tool resolves the minigame for that target (`SWEP.MinigameHook`), opens
it on a screen riding a hand WElement, and eases the camera in to frame it
(gratua_camera / ix.capture). The weapon owns the minigame derma — it paints
the device shell in the world each frame and feeds it live world state. Its
net receivers (cut beam/pos) are session-scoped and clamp all inputs.
