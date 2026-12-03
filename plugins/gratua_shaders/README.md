# Gra'tua Shaders

A Helix plugin wrapper around the **GShader** / **Mercury** post-process shader
stack (originally a loose pile of `lua/autorun` + `lua/postprocess` files driven
by ~250 client ConVars).

The shaders are visually identical to the raw addon, but all configuration is a
**server-authoritative two-layer option store**: a *universal* layer that applies
everywhere and a *per-map* layer that overrides it for the current map only.
Clients have no say — there are no client settings, no ConVars, no Helix options
menu entries. The screen-space colour grade that used to be hardcoded in
`gratua_colorcorrection` also lives here now (the `cc.*` options, rendered with
`DrawColorModify`).

**Placeable anti-force fields:** see [RIFT.md](RIFT.md) for admin
placement commands, per-volume controls, research sources and rendering limits.
The Rift renderer generates an irregular, seeded crack-in-reality field
inside each map-persistent placement envelope, with white-hot fractures, distorted
surface fragments, frame feedback and approximately 30% untouched interior pockets.
Author with the `Rift*` commands; areas are stored per map.

**Map color grading:** `/ColorGrade` opens a private grading workspace with
scene comparisons, curves, RGB/master primaries, color wheels, an eight-band
HSL mixer, LUTs, finishing controls and sampled scopes. Publishing is explicit
and map-local; it does not overwrite this plugin's existing option layers.
See [COLORGRADE.md](COLORGRADE.md) for the workflow, import limits and build/test
instructions.

**Surface-damage prototype:** client-side relief cavities and saber incisions,
with independently cooling heat and retained cold scars. Start with
`ix_surface_damage_demo both`; see [SURFACE_DAMAGE.md](SURFACE_DAMAGE.md) for
the trace-fed API, tuning, renderer limits and verification. Cross-patch groove
continuity and final native acceptance remain open; this is not a seamless
long-cut or production-readiness claim.

**Archived visual deformation:** disabled because of its native performance cost.
The inactive implementation, tests and evidence are in
[.deprecated/visual-deformation](../../.deprecated/visual-deformation/README.md).

---

## 1. What changed

| Before (raw addon) | After (Helix plugin) |
| --- | --- |
| `CreateClientConVar("pp_mercvignette", …)` | option `vignette.enabled` in `sh_schema.lua` |
| `cvars.AddChangeCallback("pp_mercvignette", fn)` | `PLUGIN:BindToggle` / `PLUGIN:OnOptionChanged` |
| `convar:GetFloat()` inside a render hook | `PLUGIN:GetOption("vignette.outerRing")` |
| `list.Set("PostProcess", …)` spawnmenu panel | dropped (config flows through options) |
| client-only, no server control | server decides everything, per map or globally |
| files in `lua/autorun`, `lua/postprocess` | proper Helix plugin with sh/sv/cl realms |

No `CreateClientConVar` / `CreateConVar` exists anywhere in the plugin. Genuine
*engine* ConVars (`mat_viewportscale`, `r_3dsky`, `mat_motion_blur_*`, …) are
still read where the shaders need them — those are Source engine settings, not
our configuration.

---

## 2. Architecture

```
gratua_shaders/
  sh_plugin.lua        entry point; declares PLUGIN, controls load order, loads niknaks
  sh_options.lua       shared: option registry + type coercion/clamping + pure resolve
  sh_schema.lua        shared: the option definitions (the ex-ConVar surface + cc.*)
  sh_commands.lua      shared: /ShaderConfig + CAMI privilege and Rift command metadata
  sv_options.lua       server: two-layer store (universal + per-map), sync, persistence, editor state
  cl_options.lua       client: effective-value resolution + render-hook binding + sync receiver
  derma/
    cl_shader_config.lua  the docked admin editor (right side of the screen)
  languages/           editor phrases (en + ru)
  shaderlib/
    cl_core.lua          core GShader lib (constants, matrices, screen quads) — no ConVars
    sv_projected.lua     env_projectedtexture → networked vars relay
    sv_physical_sky_sun.lua  ensures a single env_sun for the physical sky
  effects/             one file per effect, bound through BindRenderHook/BindToggle
```

### Realms
- **shared** (`sh_`): the schema + coercion. Both sides agree on defaults/types,
  which is what makes safe networking and validation possible.
- **server** (`sv_`): the only place that *decides* values. Two override layers,
  validation/clamping, sync, persistence, the editor protocol.
- **client** (`cl_`): resolves the effective value and renders. Never authoritative.

### Value precedence
```
map override   >   universal override   >   (client runtime value)   >   schema default
```
The two override layers are configured by admins and persisted server-side. The
"client runtime value" is not a preference — it's internal plumbing effects use
via `SetLocalOption` to force-enable their own dependencies (depth buffer,
bumps) or feed computed values (ambient colour); an explicit server override
always beats it.

### Sync model
The server broadcasts one compact full-state message (`{values = {...}}`
containing only the explicitly-set overrides, map layer already resolved on
top) on load, on join request and after every edit. Clients diff it against
their current effective values and fire only the callbacks that actually
changed. No per-frame traffic, no deltas to get out of sync.

Persistence is one global `ix.data` blob (`ixShaderConfig`,
`{universal = {}, maps = {}}`). A legacy flat `ixShaderOverrides` store is
migrated into the universal layer on first load; unknown keys are scrubbed and
values re-clamped against the schema on every load.

---

## 3. Configuring (admins)

```
/ShaderConfig
```

opens the docked editor on the right side of the screen (admin, or the CAMI
privilege **"Helix - Manage Shaders"**):

- **UNIVERSAL / THIS MAP** scope tabs — map values sit on top of universal ones.
- Overridden rows get a red edge marker and a ✕ to clear back to inheritance;
  RMB on a slider does the same. In map scope, inherited rows render dimmed.
- Search filters the ~230 options; section headers show per-category override
  counts and collapse.
- RESET clears the current scope (confirmed), for the current map only when in
  map scope.
- Every edit applies live to every connected player and persists immediately;
  several admins can have the editor open at once and see each other's changes.

### Server API

```lua
local shaders = ix.plugin.Get("gratua_shaders")

-- set/clear one option in a layer ("universal" or "map"; map = current map)
shaders:SetScopedOption("universal", "filmgrain.enabled", true)
shaders:SetScopedOption("map", "vignette.outerRing", 0.8)
shaders:SetScopedOption("map", "vignette.outerRing", nil)  -- back to inherit

-- wipe a whole layer (map = current map only)
shaders:ResetScope("map")

-- read the resolved server-side value / all of them
local amount = shaders:GetOption("caber.amount", 0.5)
local all = shaders:GetAllOptions()
```

Values are coerced and clamped to the schema automatically, so
`SetScopedOption("universal", "posterize.steps", "999")` stores the integer
`64` (its max).

---

## 4. Writing / reading options on the client

Effects never see ConVars. A typical effect is now one binding:

```lua
PLUGIN:BindRenderHook("vignette.enabled", "RenderScreenspaceEffects", "ixShaders.vignette", function()
    render.UpdateScreenEffectTexture()
    mat:SetFloat("$c0_x", PLUGIN:GetOption("vignette.outerRing"))
    mat:SetFloat("$c0_y", PLUGIN:GetOption("vignette.innerRing"))
    render.SetMaterial(mat)
    render.DrawScreenQuad()
end)
```

Client helpers:
- `PLUGIN:GetOption(key, default)` – effective value (cheap, allocation-free).
- `PLUGIN:BindToggle(enableKey, onEnable, onDisable)` – run on enable/disable and
  at bind time (the multi-hook case, e.g. effects that also need a depth pass).
- `PLUGIN:BindRenderHook(enableKey, event, name, fn)` – sugar for the single-hook case.
- `PLUGIN:OnOptionChanged(key, id, fn)` – react to a live parameter change
  (the direct replacement for `cvars.AddChangeCallback`).
- `PLUGIN:SetLocalOption(key, value)` – internal runtime plumbing only (dependency
  forcing / computed values); shadowed by any explicit server override.

---

## 5. 3D2D panels are masked out

World-space UI (the interaction screens, the 3D2D HUD, the minigame device) is drawn
into the scene, so a full-screen pass would blur, smear, posterize or outline it along
with the world. `ix.shadermask` (`schema/libs/cl_shadermask.lua`, schema-level so the
3D2D layer and this plugin can both reach it) marks those panels in the stencil buffer
and the four passes that would otherwise touch them reject the marked pixels:

```lua
local bMasked = ix.shadermask.Begin()
    render.SetMaterial(mat)
    render.DrawScreenQuad()
if (bMasked) then ix.shadermask.Finish() end
```

`Begin` returns false when no eligible panel drew this frame — then it has touched no render
state and `Finish` must not be called, so a scene without 3D2D costs nothing.

**Rift is intentionally exempt from this stencil exclusion.** Its anti-force
field corrupts scene-composited HUD and panel pixels wherever the depth/volume mask
admits them. It does not clear or alter the shared stencil; other shaders keep their
existing protection. Focus-shell suppression still applies. Ordinary 2D HUD drawn
after the post-process pass is not part of the framebuffer being corrupted.

Panels record themselves from `Panel:Paint3D2D`, so every `vgui.Start3D2D` user is
covered automatically. A panel opts out with `bNoShaderMask`, and one drawn on top of
the world (`render.DepthRange(0, 0)`, as the 3D2D HUD does) sets `bShaderMaskIgnoreZ`
so its mark is not depth-rejected.

RT/submaterial screens do not call `Panel:Paint3D2D`. Their world-panel update
records each initialized, attached, visible screen's entity with
`ix.shadermask.RecordEntity(entity, alpha)` every frame, independently of texture
repaint limits. Each entity contributes one depth-tested model silhouette,
including the casing, without replaying its drawing callbacks or panel painting.
Hidden, removed and opted-out panels do not record; alpha at or below 25 is rejected.
This path shares the existing exclusions and leaves the Rift exception unchanged.

The orbital, notification and status HUDs supply a drawing-only `PaintShaderMask`
method. After normal painting, the 3D2D layer records that method and its transform;
it never records an opaque HUD root rectangle. Empty or faded-out HUDs record
nothing. Notification masks draw the cached line layout without advancing it;
status masks draw children without calling `Update`, including stack glyphs above
the root. The orbital mask reuses its existing RT composite, opacity and drift,
with a drawing-only fallback when that RT is unavailable.

Raw `cam.Start3D2D` callers record themselves:

```lua
ix.shadermask.Record(pos, ang, scale, x, y, width, height, bIgnoreZ, alpha)
```

`x, y` is the box's top-left in the caller's own 3D2D space, which is not always its
origin — a Derma panel passes `0, 0`, but the world tooltip is built around a
bottom-centre origin and lives almost entirely in negative coordinates.
`cl_gratua_worldtip.lua` does this for the tooltip itself and for the speaking and
typing signal bars, deriving the box from the same layout values the draw uses rather
than from `CANVAS_W`. Everything else on raw `cam.Start3D2D` — floating name tags,
weapon screens, LVS effects — is still unmasked and can opt in the same way.

**HUD masks use effective alpha strictly greater than 25.** Their drawing-only pass
renders into a reusable, transparent, separate-depth RT with MAX-alpha blending.
Two overlapping subthreshold shapes therefore cannot add up to a mask. An
alpha-tested material admits byte alpha 26–255 into the stencil; transparent texture
regions and glyph interiors remain available to DoF and other shaders. Panel, child,
ghost and content fades participate in that alpha. Neither the mask RT pass nor
stencil stamping writes the scene's depth.

Panels can clear their own stencil during painting, so the exclusion mark is still
stamped from `PreDrawEffects`, after those clears. The mask RT owns a separate stencil
buffer; clearing it cannot erase the scene's marks. Non-HUD panels and raw callers
retain rectangle masks, with optional `alpha` defaulting to 255. Rectangles at alpha
25 or below are not recorded. `bNoShaderMask` still overrides either path.

Two measured constraints drive the design:

- **`cam.Start3D2D` draws nothing inside `RenderScreenspaceEffects`**, so posterize
  and outline cannot mark their own mask. The mark is stamped from `PreDrawEffects`
  instead, which is why `Stamp` is separate from `Begin`.
- **The hook order is** `PostDrawTranslucentRenderables` → `PreDrawEffects` →
  `RenderScreenspaceEffects` → `PostDrawEffects`, so `PreDrawEffects` is the last
  point a panel can still be marked and the first that every pass sees.

The marks stay in the stencil buffer for the rest of the frame, so `Stamp` marks once
per frame rather than once per shader, re-marking only when a panel has been recorded
since (motion blur runs before the 3D2D HUD draws, so the frame's set can still grow
after a consumer has run). HUD silhouettes are rasterized at stamping time, not once
per shader. Their RTs and materials are reused at each record slot and canvas size.

The frame's records are dropped by whoever touches the library first in a new frame,
deliberately not from a `PreRender` hook: one plugin returning non-nil from `PreRender`
aborts the whole chain, and a reset that silently stopped running would grow the list
every frame until stamping it cost the frame.

The reference value is `0x60`, chosen not to collide with `0x30` (ssr), `125`
(contact shadows), `68` (viewmodel), `1` (UI toolkit) or `9` (3D2D divider). Those
effects mark pixels in the world pass and read them back later, so nothing here may
clear the stencil buffer.


### The F1/F2 shells are exempt, not masked

The handwheel and the weapon-customise panel are drawn onto the player's own hands,
and no stencil mark is correct there. Their elements draw over the hand while the
depth buffer still holds the hand, so a depth-tested mark is rejected in exactly the
hand's silhouette and the pass eats the panel along that edge; marking without depth
instead covers hand pixels the panel never drew. So while a focus shell is open the
four passes bail outright:

```lua
if (ix.shadermask.Suppressed()) then return end
```

`Suppressed` is true while `ix.focus.current` is set — the single slot the focus shell
(`cl_gratua_focus.lua`) fills on open and releases at the close fade's midpoint, so it
covers F1, F2 and any shell added later without this library knowing about them.
Anything else that draws where a mask cannot follow can opt in by returning true from
`ShouldSuppressScreenShaders`; only a literal `true` counts.

Posterize is included even though it is not depth-based — otherwise it still recolours
the panel. Dropping that one line in `cl_posterize.lua` is all it takes to keep it on.

---

## 6. Verification

`bash .agents/skills/gratua-dev/verify.sh shadercfg` runs the headless suite
(`tools/shadercfg_test.lua`) over the real shipped files: coercion clamps,
map > universal > default priority, persistence + legacy migration, scrubbing,
netstream edit authorization and the client resolve chain.

`verify.sh shadermask` covers the mask and HUD producers
(`tools/shadermask_test.lua`, `tools/shadermask_hud_test.lua`): strict alpha boundaries,
MAX-alpha rasterization, root-box exclusion, empty HUDs, drift, child fades and
overflow, drawing-only callbacks, and balanced render state including painter errors.
The stencil needs a GPU, so the runners pin emitted calls; live GPU readback is still
required to verify the material cutoff and transparent coverage.

---

## 7. Assumptions & limitations

- **Shaders are client-side.** "Server control" means the server *decides* and
  *pushes* values; rendering still happens on each client. This is inherent to GMod.
- **No player-facing settings by design.** Clients render exactly what the
  server configured. The old per-player transient pushes and the Helix options
  menu bridge were removed with the two-layer rewrite.
- **Persistence** is one global `ix.data` blob; map layers are keyed by
  lowercased map name and pruned when emptied.
- **External content/deps.** Materials such as `effects/shaders/merc_*` ship with
  the original Mercury content; `DOFModeHack` (used by depth effects) comes from
  the Mercury base and is guarded. `niknaks` is loaded defensively.
