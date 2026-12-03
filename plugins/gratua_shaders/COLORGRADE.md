# Map color grading

Open **`/ColorGrade`** as an administrator with **Helix - Manage Shaders** access.
The workspace belongs to `gratua_shaders`; it does not replace the scene/status
`ix.shader.grade` stack or erase the existing `/ShaderConfig` values.

## Authoring and publication

- Adjustments are a **private local draft** until **Publish to map** succeeds.
  Other players continue to see the published grade.
- The header identifies the current map and the draft/pending/conflict state.
  Publishing stores the complete document, including an imported LUT, on the
  server using map-local `ix.data` storage (`ixMapColorGrade`). There is no
  universal fallback and no per-player preference.
- A newly authored map starts with this grade **disabled**. Changing a visual
  adjustment, curve, mixer or LUT automatically enables the private draft so its
  preview responds without first choosing a preset. Activation and the edit share
  one undo step. Opening or renaming a draft does not enable it; neither editing
  nor enabling a draft publishes it. Use **Bypass** or **Original** to compare.
- The server validates every document and checks both administrator status and
  the shader-management privilege. Revision checking rejects a stale editor
  rather than silently overwriting another administrator’s work.
- Editing during a pending publish must not erase those later edits. A result
  acknowledges the submitted snapshot, not whatever happens to be visible when
  the reply arrives. Failed or conflicting publication leaves the draft intact.
- Revert loads the latest published state. Closing a dirty workspace asks before
  discarding; closing never publishes.
- Publication uses verified staging and last-good records alongside the committed
  `ixMapColorGrade` record. A failed write must not be treated as a successful
  save merely because Helix's in-memory cache changed. If storage makes the commit
  outcome indeterminate, the editor reports that explicitly and the server blocks
  further publication until recovery; export the local draft before investigating.
  A readable backup can support a warned preview fallback, but cannot authorize
  overwriting an unreadable, possibly newer committed record. Uncertain canonical
  IO must clear first; durable-baseline checks still reject a conflicting save.
- The map store has one authoritative writer: this feature in the running server.
  Do not modify its committed/staged/last-good files concurrently from another
  process. File-backed `ix.data` does not provide an atomic cross-process
  compare-and-swap; revision checks serialize editor publications, not arbitrary
  external writers. Perform out-of-band recovery with publication stopped.

## Workspace

The main viewer uses the current scene captured before this grading pass, rather
than a second scene render. **Graded**, **Original** and the draggable **Split**
comparison refer to this pass only. **Private preview** switches between the draft
and the published grade. **Freeze** holds the captured image, not the game or its
simulation; adjustments remain editable against the held frame.

The inspector groups the controls by job:

| Group | Controls |
| --- | --- |
| Basic | Temperature, tint, exposure, contrast and pivot, highlights, shadows, whites, blacks, saturation, vibrance and hue |
| Primaries | Independent RGB and master lift, gamma, gain and offset |
| Curves | Master/R/G/B transfer curves; add, drag and remove control points |
| Wheels | Shadows, midtones and highlights hue/saturation/luminance, balance and blending |
| Mixer | Eight overlapping hue bands with hue, saturation and luminance adjustments |
| Finishing | Dehaze, clarity, sharpening, vignette shape, grain, fade, overall strength and LUT strength |
| LUT/files | Local `.cube` and grade-profile import/export |

Numeric controls support exact entry; right-click returns an adjustment to its
default. Curve endpoints remain anchored at input 0 and 1; intermediate points
cannot cross. Curves use piecewise-linear interpolation. Undo/redo coalesces a drag
rather than storing every mouse movement. **Ctrl+Z**, **Ctrl+Y** and **Ctrl+S**
provide undo, redo and publication; text editing retains its own native shortcuts.

Look thumbnails are processed from the captured scene. Histogram, luminance
waveform and vectorscope monitor the **Graded** signal, independent of the viewer's
Original/Split comparison mode. These are bounded, downsampled monitoring scopes,
not full-resolution broadcast measurement tools.

## LUTs and profiles

Use the local file tools or paste a `.cube` file. Local assets live below
**`garrysmod/data/gratua_colorgrade/`**, with LUT inputs in **`luts/`**.
A saved profile carries the complete editable grade; a `.cube` carries only a
color transform.

Supported LUTs:

- 3D `.cube`, 2–33 samples per axis, red changing fastest.
- Adobe-style `DOMAIN_MIN` / `DOMAIN_MAX` and Resolve-style
  `LUT_3D_INPUT_RANGE` input domains.
- Finite RGB samples and correctly sized arrays; malformed headers, invalid
  domains, unsupported shaper/1D LUTs and oversized inputs are rejected.
- Maximum imported text size: 4 MiB. LUTs are embedded in the published document;
  connected players do not need a matching local file or external download URL.

Exported cubes bake the reference color pipeline. **Clarity, sharpening,
vignetting and grain are spatial or time-dependent and cannot be represented in
one 3D LUT.** Neither existing scene effects nor the map’s original lighting are
baked into the exported cube. Keep a grade-profile export when you need the full
editable setup.

The tool operates on a **display-referred game framebuffer**. It is not an ACES,
RAW, camera-log or HDR finishing pipeline. Import LUTs intended for compatible
inputs; a camera-log conversion LUT is not automatically made appropriate by the
file being valid.

## Rendering and performance

The shared reference transform is compiled into a floating-point 3D LUT atlas in
bounded batches, with a coarse interactive bake followed by a refined bake. During
continuous tuning, the latest complete snapshot of the same private draft remains
visible while its replacement bakes; spatial controls and authored strength stay
with that snapshot. Once tuning settles, the latest completed bake replaces it.
Closing, reverting, replacing the session or turning private preview off cannot
reuse a mismatched private snapshot: the pass uses a matching selected bake or
temporarily bypasses. Bypass and zero strength take effect immediately. Partially
written atlases are never displayed. The workspace reports warming/baking until
the selected transform matches. Slider changes do not create an unbounded
collection of materials or render targets. Spatial finishing runs in the GPU pass.

Bake completion is not a fidelity certification. The renderer uses a uniform,
trilinearly sampled cube, so valid narrow curve features or LUT input ranges can
be severely distorted or missed between its grid nodes. Every completed enabled
bake retains an **Approximate LUT** warning, including while the image is drawable;
the original JSON profile and CPU reference retain the authored curves. Cube
export is itself sampled and is not an exact representation of every valid curve.
The renderer status also exposes uncertified representation/size/storage metadata.
Import validation does not reject these supported profiles or silently change
their curves to fit the lattice. Inspect the result rather than assuming that a
completed bake exactly reconstructs every valid transform.

If restoring graphics state has an ambiguous camera/target outcome, rendering is
quarantined instead of blindly popping an unknown stack. Export the private draft
and reload the client; source re-inclusion is not proof that native state recovered.

The renderer uses the existing versioned shader pack, preserves framebuffer alpha,
does not write scene depth, respects `ix.shadermask`, and skips secondary render
targets and focus-shell suppression. Monitoring readback runs only while an editor
needs it. Other post-process effects remain separate; **Original** means before
this grade, not before every effect in the gamemode.

The installed Helix `netstream.Start` sends one engine message. Large embedded LUTs
therefore use a bounded, chunked application protocol instead of relying on an
imaginary automatic large-message transport.

Server admission allows at most two uploads/decoded publication owners globally,
including requests waiting for final permission checks. The separate 16 MiB
transport-string reservation covers concatenation and decompression; it is not a
claim that all Lua tables or the entire process heap fit in 16 MiB. Decoded owners
remain reserved through persistence and are released on rejection, cancellation,
timeout, disconnect and refresh.

## Build and verification

Rebuild the shipped shader pack after HLSL changes:

```bash
python plugins/gratua_shaders/shadersrc/build_pack.py
```

The build requires the existing local `ShaderCompile.exe`. The generated pack
versions every compiled shader name before mounting it, avoiding Source’s
process-lifetime shader-name cache.

Run the regression suite and neighboring contracts:

```bash
bash .agents/skills/gratua-dev/verify.sh colorgrade shadercfg shaderparams shadermask rift
```

The grading suite includes document/LUT/session/transport checks, persistence
fault injection through a pinned native Helix data owner, renderer lifecycle and
state-cleanup tests, and native-toolkit layout/input simulation in both languages.

CPU/runtime tests do not establish GPU appearance, framebuffer precision or native
Derma behavior. Those need a connected game and actual rendered/readback checks.
A client reconnect or game restart is the authoritative cold-load check for newly
added plugin files; do not confuse a successful temporary current-source probe
with a verified reconnect.
