# Rift — anti-force anomaly

A Source/DX9 crack-in-reality visual built on the Rift renderer in the existing Gra'tua shader pack. Authored boxes are placement envelopes, not the visible shape: a seeded, warped, branching field splits the world into displaced fragments. White/silver static, white-hot fissures with pale-red halos, moving traces and persistent blockwise datamoshing disturb the affected surfaces. Coherent clear pockets leave approximately 30% of the anomaly's interior untouched. This is a visual treatment, not gameplay Force suppression. Authoring uses the `Rift*` commands; area IDs and tuning are unchanged. No Cyberpunk textures, models or shader binaries are redistributed.

## Place an area

Run these as an administrator in Helix chat:

```text
/RiftBox breach 768 768 512
/RiftTune breach displacement 1.5
/RiftTune breach distortion 1
/RiftTune breach emission 1.4
```

Aim at a solid surface before `RiftBox`. Width is world X, depth is world Y, height is world Z, all in Source units. Omitted sizes default to 512 × 512 × 256. The box is centred horizontally on the server's eye trace. Its base is inset below the hit by up to 32 units, capped at one quarter of its height, so the aimed floor lies inside the effect rather than on its feathered boundary. The requested total height is preserved.

Put the placement envelope through the floor, walls and props you want to corrupt, leaving a small margin beyond the solid surfaces. A surface-normal projection keeps the seeded field attached to walls and floors even near a box face; the box faces themselves are never rendered. Empty space shows sparse animated traces. Actual geometry reveals displaced fragments and openings into a separate procedural space. Use two-corner placement for precise wall or floor coverage.

The area ID deterministically seeds its silhouette and pockets. Different IDs generate different patterns; reloading or synchronizing the same area preserves its shape. Pockets are world-anchored, not randomly rerolled every frame. The approximately 30% clear-space target is measured inside the irregular field, not across its larger rectangular placement envelope or as a fixed fraction of screen pixels.

For a less opaque field with more emphasis on broken surfaces:

```text
/RiftTune breach membrane 0.2
/RiftTune breach density 0.3
/RiftTune breach feather 80
```

For exact axis-aligned bounds, aim at one corner and run `/RiftStart breach`, then aim at the opposite corner and run `/RiftEnd`. Both traces must hit solid surfaces and every dimension must span at least 8 units. Keep the corners outside the surfaces that should be fully corrupted: the effect fades at the boundary. `/RiftCancel` discards an unfinished selection. Selections are separate for each administrator.

Management:

```text
/RiftList
/RiftEnable breach false
/RiftEnable breach true
/RiftRemove breach
```

IDs are case-sensitive, 1–48 ASCII letters, digits, underscores or hyphens. A duplicate ID does not overwrite an area. Remove and recreate an area to change its bounds. There is no graphical area editor in this implementation.

## Controls

`/RiftTune <id> <parameter> <value>` clamps finite numbers to these ranges:

| Parameter | Default | Range | Effect |
| --- | ---: | ---: | --- |
| `intensity` | 1 | 0–1 | Overall blend; zero skips the area |
| `displacement` | 1 | 0–3 | Spatial separation, folding, shearing and opened crack width; zero disables scene-pixel displacement |
| `distortion` | 0.65 | 0–2 | Blockwise feedback advection and strip tearing, independent of geometry displacement |
| `emission` | 1 | 0–3 | White-hot fissure cores, pale-red halos and travelling traces |
| `scale` | 1 | 0.25–4 | Pattern frequency; higher values make smaller features |
| `speed` | 1 | 0–3 | Animation rate; zero freezes the time-driven pattern |
| `feather` | 24 | 0–256 | Irregular-volume softness, capped at 72 units; surface-boundary fade is capped at 8 units |
| `density` | 0.65 | 0–2 | Sparse empty-space haze; does not control the opened interior |
| `membrane` | 0.7 | 0–1 | Sparse interior traces and ghosted fragments through empty space |

The shader editor (`/ShaderConfig`) exposes `rift.enabled`, `rift.maxVisible` (default 4, range 1–8), and `rift.drawDistance` (default 8192). Up to 32 volumes can be stored per map; each axis spans 8–8192 units, within world coordinates ±32768. The nearest eligible volumes receive the rendering budget. Avoid stacking large overlapping envelopes: each rendered volume adds a full-screen pass with depth rejection, a bounded field march and cellular fracture evaluation. Another overlapping anomaly can affect a pocket that is clear in the first.

`membrane = 0` and `density = 0` remove the empty-space field while preserving surface corruption. This is useful when you only want walls and floors to break apart.

Use `/RiftTune <id> displacement <value>` to tune geometry without changing the
area's bounds or overall opacity. Values below 1 produce restrained motion; 1 is
the default, 1.5–2 opens stronger folds, and 3 is the maximum. `speed` controls
animation rate. `displacement = 0` stops the spatial reprojection, but crack light
and temporal corruption remain separately controlled by `emission` and
`distortion`; use `intensity = 0` to remove the entire effect.

## Rendering

- Reconstructs world positions from resolved scene depth and the current render camera, including its actual horizontal FOV.
- Derives the visible surface normal from reconstructed depth, projects the field along that normal, and folds fragments in a tangent frame on their host surface. Normal peeling is bounded rather than pushing fragments radially off the wall. Reprojected samples from a different surface plane are rejected. Positive `displacement` retains a nonzero screen offset; these are scene-sample displacements, not mesh edits.
- Opens torn gaps onto the existing `redscape.antiforce_trip` landscape: the red sea, world-anchored spherical sun and halo rings, cloud masses, broken reflection and drifting horizon mist. Both effects execute `gratua_redscape_landscape.hlsl`; Rift no longer hides the landscape behind a substitute corridor. Three sparse layers of broken bone-white rebar add surface-relative parallax without enclosing that view. Openings remain opaque within occupied support, and feedback cannot overwrite them. The separate airborne field march stays bounded to 16 steps.
- Restores the earlier bone-white accent palette, silver static and stronger travelling filaments. Seeded surface-space circuit branches, small glyph fragments and held white-noise strips add detail between the tears; these share the same coverage and clear-pocket rejection rather than becoming a full-screen overlay.
- Intersects camera rays with each placement envelope, then evaluates the actual irregular field along those rays. Foreground geometry and rays missing the envelope remain unchanged.
- Returns the original scene immediately for surface points in clear pockets, before sampling history or adding glow. Feedback cannot smear back into those pockets. Outside the envelope's visible surfaces, airborne traces integrate only through occupied portions of the field.
- Holds and advects previous effected frames in macroblocks, with staggered refresh, horizontal strip tears, colour-channel displacement and quantized residuals. Clean previous frames supply a coarse brightness-gradient motion estimate; this is not just fresh procedural noise.
- Keeps normal movement and panning in the feedback history. Camera cuts, FOV changes, interruptions, resizing and long frame gaps invalidate it. History decay uses elapsed time rather than assuming a fixed frame rate.
- Intentionally bypasses the HUD/3D2D exclusion stencil for this effect only; panels already composited into the scene can corrupt inside the field. Later 2D HUD is not affected. Focus-shell suppression remains; no shared stencil state is changed.
- Requests resolved depth while active and waits one active frame before drawing, avoiding unrequested first-frame depth. Bypasses secondary render targets and unsupported camera projections.

This is a visual illusion: no BSP, collision, material files, meshes, Force abilities or gameplay damage are changed. Translucent objects that do not participate in the resolved depth pass cannot be isolated as accurately as opaque geometry. Screen-space displacement cannot reveal genuinely hidden scene geometry; the apparent interior is procedural. The coarse screen-space motion estimate is not an engine velocity buffer, video-codec corruption or the original game's datamoshing implementation. There is no full compute-based pixel sort or copied pattern atlas. ps30 support and a functioning GMod depth pass are required; native non-DX9 client paths have not been tested.

The renderer owns one effected-history target and two ping-pong clean-scene targets per active resolution. Both materials bind their real samplers at creation. The current clean scene is captured before any volume draws; it never overwrites the source being sampled. Only a successful frame advances the clean history. These copies and allocations are skipped while no area is eligible.

## Ownership, persistence and networking

`ix.meta.rift` owns each volume, with `meta/cl_rift.lua` supplying rendering parameters. `ix.rift` owns validation, the registry and snapshots. Volumes use the existing `ix.region` box implementation; only their own registered region is removed.

All command definitions live in shared `sh_commands.lua` so client chatbox discovery sees their metadata. Their administrative handlers live in `rift/sv_rift.lua` and recheck `IsAdmin`, server traces, finite values, dimensions and parameter whitelists. Notifications, help and audit actions have English and Russian phrases. Clients can request a rate-limited snapshot but cannot submit edits through the sync channel.

Changes immediately save through `ix.data` as `ixRiftAreas` with schema and map scoping, then synchronize through `netstream`. Plugin `LoadData` restores areas alongside shader options. Initial client load and hot inclusion request a full snapshot, which also removes deleted local entries. No manual shader-file deployment is needed for players: the versioned generated pack mounts before material creation.

## Research basis

Mathieu Girard's GDC 2024 demonstration reconstructs world position, displaces 3D tiles toward the effect origin, and exposes raymarched internal lines. Relevant sections are 04:57–06:49 for reconstruction, 11:14–13:24 for tearing, and 13:25–14:56 for the internal rebar. Those spatial features are the primary reference here, rather than a red screen overlay.[1]

Peter Ankermann's base-game portfolio provides a separate Blackwall/cyberspace visual reference and describes his effects and datamoshing contributions.[2] The SIGGRAPH 2021 paper discusses vertical luminance sorting and temporal datamoshing for cyberspaces; those techniques should not be confused with Girard's later Phantom Liberty world-tearing breakdown.[3]

All lattice patterns in this implementation are procedural originals. This is an inspired approximation constrained by Source's screen/depth buffers, not a bit-exact port of CD Projekt RED's renderer.

## Verification

```bash
bash .agents/skills/gratua-dev/verify.sh rift shadercfg shadermask
bash .agents/skills/gratua-dev/verify.sh
bash .agents/skills/gratua-shaders/scripts/build-shader.sh --ver 30 plugins/gratua_shaders/shadersrc/gratua_rift_ps2x.hlsl
python plugins/gratua_shaders/shadersrc/build_pack.py
```

The `rift` suite exercises real plugin cold-load order, both realms, refresh ownership, command authorization, map-scoped persistence, snapshot limits, localization and renderer state/history. It is wired into both the local harness and CI.

Wall/interior revision verification:

- The compiled Rift binary matched its entry in mounted pack `1790896615`; no diagnostic shaders were packed. The final full harness finished `pass:101 fail:0`, including 30 Rift runtime cases and 284 renderer checks.
- Six near-boundary wall-plane GPU atlases reproduced zero coverage in the previous shader. Surface-normal projection raised occupied coverage to 53.69–66.89% in the tested planes while retaining the unchanged pocket field. All tested fragment samples stayed within the 24-unit normal-peeling band at displacement 1; measured maximum was 20.33 units.
- Interior GPU readback found geometry on 63.23% of sampled rays, three material classes and nonconstant hit depth. A compositing regression changed an occupied opening from byte coverage 89 to 255, while clear pockets and zero intensity stayed at zero.
- A verified front-facing live camera recorded 48 frames over 5.90 seconds. Every frame used the final production shader, displacement 1 and active feedback. Encoding, full-video decoding and contact-sheet inspection passed without capture padding. These timings are capture intervals, not a frame-time benchmark.
- The temporary client area, region, camera-cache entry, hooks, timer and deployed probe binaries were removed. No server authoring, tuning or save commands were issued by this pass. Final client/server readback agreed on the existing `breach` area with displacement 3; it was retained rather than restoring the initially empty snapshot.

Geometry-animation verification on 2026-10-02:

- Shader compilation, pack mounting and decoded-GMA comparison succeeded. The shipped Rift binary matched the compiled shader; diagnostic shaders were not included in the pack. The final full harness finished `pass:101 fail:0`, including 30 Rift runtime cases and 284 renderer checks; GLua lint passed.
- A GPU diagnostic including the shipped reprojection functions sampled 1,284,416 occupied surface pixels. Every sample had a nonzero UV displacement at amounts 0.25, 1, 2 and 3; all samples remained stationary at amount zero. Mean offsets increased from 17.83 to 69.15, 130.91 and 190.29 pixels respectively in this 2560 × 1440 view.
- Same-frame production-shader readback kept 640,698 outside-ray pixels and 32,347 clear-pocket pixels byte-identical to the clean scene at both sampled times, at stronger displacement and with feedback enabled. A changed shader time altered the reprojection vectors while the input scene and depth stayed fixed. The field header and its calibrated pocket/envelope functions were unchanged.
- A corrected 60-frame actual-game recording covered 7.31 seconds. Each frame confirmed the production adapter uploaded displacement 1 with the tested seed and pack version; feedback was active in every recorded frame. Encoding and full-video decoding succeeded, and the frame sheet was inspected for motion and capture padding.
- Temporary preview areas, regions, hooks, timers, adapter wrappers and deployed diagnostic binaries were removed. No server authoring or save commands were issued by the probes. An independently authored `breach` area present at final readback was left intact. These checks do not establish a GPU frame-time budget.

Reality-rift verification on 2026-10-01:

- Shader compilation and versioned pack mounting succeeded; the full harness finished `pass:100 fail:0`, including 26 runtime cases and 269 renderer checks.
- GPU sampling of the shipped field functions used 19 atlases, each representing 262,144 world positions. Five seeds, minimum/default/maximum pattern scales, feather extremes and a second time sample retained approximately 30% exactly clear interior. Every sampled point on all six placement-envelope faces had zero field weight. Different seeds produced different fields; time did not shuffle their clear pockets.
- Same-frame production-shader readback kept all 1,902,191 tested outside-ray pixels and all 34,377 tested interior-pocket pixels byte-identical to the clean scene, including with feedback enabled. Both time-driven motion and history contribution changed affected pixels.
- A short actual-game sequence exercised the animated field. Capture hooks and the client-only preview area were removed; saved areas were not changed. These tests establish visual rendering and isolation, not a GPU frame-time budget.

Original renderer baseline, before the anti-force redesign:

- Shader compilation and versioned pack generation succeeded.
- Rift runtime: 19 cases passed; renderer: 36 checks passed.
- Full harness: `pass:100 fail:0`.
- Live GMod on `rp_crisis_ivent`, 2560 × 1440: inspected localized floor/wall corruption and a view from inside a volume.
- Same-frame GPU comparison: 144 sampled pixels; all 35 rays missing the volume were unchanged (`maxOutsideDelta=0`), while 78 samples within intersecting rays changed.
- Actual admin box creation, forced disk readback, cache-free reload, client receipt and removal were exercised. Temporary areas and capture/timer hooks were removed afterward; the existing `breach` area was retained.

Live execution used exact-source hot inclusion, not a game restart. The full cold-start lifecycle is covered by the headless integration test, but a fresh multiplayer client and non-Windows renderer were not exercised live. These checks are not a GPU frame-time benchmark.

## Sources

[1] https://gdcvault.com/play/1034523/Visual-Effects-Summit-Creating-the — Mathieu Girard: Creating the Blackwall VFX, GDC 2024
[2] https://peterankermann.artstation.com/projects/rAqGx5 — Peter Ankermann — Cyberspace and Blackwall, Cyberpunk 2077
[3] https://history.siggraph.org/wp-content/uploads/2022/06/2021-Talks-Swierad_The-Tech-and-Art-of-Cyberspaces-in-Cyberpunk-2077.pdf — Swierad, Ankermann, Krzyscin — The Tech and Art of Cyberspaces in Cyberpunk 2077, SIGGRAPH 2021
