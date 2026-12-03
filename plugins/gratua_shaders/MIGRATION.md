# Migrating the remaining shaders

The original addon lives untouched in `plugins/!!!!!shaders_reference_notincluded/`
(Helix never loads it — no `sh_plugin.lua`). Port effects out of it into this
plugin one file at a time using the recipe below. The framework is already done;
porting is mechanical.

---

## The recipe

For each `lua/postprocess/<effect>.lua`:

1. **Move the ConVars into `sh_schema.lua`.**
   Each `CreateClientConVar(name, default, save, _, help, min, max)` becomes one
   schema entry. Pick a clean dotted key (`<effect>.<param>`), copy the default /
   min / max verbatim, and choose the type:
   - on/off toggle → `type = "bool"`
   - whole number → `type = "int"`
   - everything else numeric → `type = "float"`

   ```lua
   -- CreateClientConVar("pp_mercblur", "0", false, false, "Enable blur", 0, 1)
   -- CreateClientConVar("pp_mercblur_strength", "1", false, false, "Strength", 0, 10)
   ["blur.enabled"]  = {type = "bool",  default = false, category = "Blur"},
   ["blur.strength"] = {type = "float", default = 1, min = 0, max = 10, category = "Blur"},
   ```

2. **Create `effects/cl_<effect>.lua`** with the render body copied verbatim, then:
   - delete the `CreateClientConVar` lines;
   - delete the whole `list.Set("PostProcess", …)` block;
   - replace `cvars.AddChangeCallback("<enable>", fn)` that toggles a single hook
     with `PLUGIN:BindRenderHook(...)`; for the multi-hook case use
     `PLUGIN:BindToggle(...)` (see `effects/cl_grayscale.lua`);
   - replace every `someConvar:GetFloat()/:GetInt()/:GetBool()` with
     `PLUGIN:GetOption("<key>")`;
   - replace a live-parameter `cvars.AddChangeCallback` (one that pushes a value
     into a `Material`) with `PLUGIN:OnOptionChanged("<key>", id, fn)`.

3. **Keep genuine engine ConVars as reads.** Do *not* schema-ise these — they are
   Source settings, not our config:
   `mat_viewportscale`, `r_3dsky`, `mat_motion_blur_enabled`,
   `mat_motion_blur_falling_intensity`, `mat_aaquality`, `mat_antialias`, etc.
   Reading them with `GetConVar(...)` is fine and correct.

4. **Mind the load order.** Effects that depend on the reconstruction/depth chain
   (`shader_lib.lua`, `worldpos.lua`, `depthbuffer.lua`, `bumps_building.lua`,
   `lightmaps_building.lua`) need that chain ported first into `shaderlib/` (it is
   mostly a verbatim relocation — only `shader_lib.lua` carries the
   `r_shaderlib_*` options). `shaderlib/cl_core.lua` is already in place.

### Before → after (the common pattern)

```lua
-- BEFORE  (merc_fisheye.lua)
local pp_fisheye = CreateClientConVar("pp_mercfisheye", "0", false, false, "Enable fisheye", 0, 1)
local pp_fisheye_strength = CreateClientConVar("pp_mercfisheye_strength", "0.2", false, false, "Strength", -10, 10)
cvars.AddChangeCallback("pp_mercfisheye", function(cvar, old, new)
    if pp_fisheye:GetBool() then
        hook.Add("RenderScreenspaceEffects", "merc_fisheye_hook", function()
            render.DrawMercFisheye(pp_fisheye_strength:GetFloat())
        end)
    else
        hook.Remove("RenderScreenspaceEffects", "merc_fisheye_hook")
    end
end, "merc_fisheye_callback")
list.Set("PostProcess", "Fisheye", { ... })   -- dropped
```

```lua
-- AFTER  (effects/cl_fisheye.lua  +  one block in sh_schema.lua)
PLUGIN:BindRenderHook("fisheye.enabled", "RenderScreenspaceEffects", "ixShaders.fisheye", function()
    render.DrawMercFisheye(PLUGIN:GetOption("fisheye.strength"))
end)
```

---

## ConVar inventory (252 total)

`✓` = ported and loaded · `○` = pending (still in the reference folder).

**Status: complete.** All 31 postprocess effects and every support file are
ported. The only intentional omission is `merc_shadericonmaker.lua` (a dev-only
tool for authoring the shader icons, skipped by request). The reference folder
can stay for diffing or be removed.

### Self-contained screenspace effects
| File | Opts | Status |
| --- | --- | --- |
| merc_chromaticaberration.lua | 3 | ✓ `caber.*` |
| merc_vignette.lua | 3 | ✓ `vignette.*` |
| merc_filmgrain.lua | 6 | ✓ `filmgrain.*` |
| merc_posterize.lua | 3 | ✓ `posterize.*` |
| merc_fisheye.lua | 2 | ✓ `fisheye.*` |
| merc_radialblur.lua | 2 | ✓ `radialblur.*` |
| merc_grayscale.lua | 3 | ✓ `grayscale.*` (depth pass) |
| merc_blur.lua | 2 | ✓ `blur.*` |
| merc_depthblur.lua | 4 | ✓ `depthblur.*` (depth pass) |
| merc_depthblur2.lua | 4 | ✓ `depthblur2.*` (depth pass) |
| merc_videoglitch.lua | 2 | ✓ `videoglitch.*` |
| merc_vhs1.lua | 3 | ✓ `vhs1.*` |
| merc_shadericonmaker.lua | 3 | — (skipped by request; dev-only icon authoring tool) |
| ffx_cas.lua | 3 | ✓ `ffxcas.*` |
| fxaa.lua | 5 | ✓ `fxaa.*` |
| smaa.lua | 9 | ✓ `smaa.*` |
| pp_sharpness.lua | 4 | ✓ `sharpness.*` |
| vlazed_outline.lua | 12 | ✓ `outline.*` (depth/normal) |

### Heavier effects (depend on the reconstruction/depth chain)
| File | Opts | Status |
| --- | --- | --- |
| shader_lib.lua | 14 | ✓ `shaderlib.*` → shaderlib/cl_reconstruction.lua |
| gshader_motion_blur.lua | 12 | ✓ `motionblur.*` |
| gshader_ddof.lua | 10 | ✓ `ddof.*` |
| contact_shadows_gmod.lua | 21 | ✓ `contact.*` |
| pp_ssr.lua | 22 | ✓ `ssr.*` |
| ssao.lua | 11 | ✓ `ssao.*` |
| ssdo.lua | 10 | ✓ `ssdo.*` |
| hbao.lua | 8 | ✓ `hbao.*` |
| shader_screenspace_sunshafts.lua | 10 | ✓ `ssss.*` |
| proj_volumetric_light.lua | 9 | ✓ `vol.*` |
| phys_base_bloom.lua | 28 | ✓ `pbb.*` |
| physical_sky.lua | 20 | ✓ `physsky.*` / `clouds.*` (needs map sun + reconstruction) |
| spherical_sky.lua | 4 | ✓ `ssky.*` (optional env_sky entity) |

### Support / no ConVars (relocate verbatim, set realm by filename)
| File | Status |
| --- | --- |
| autorun/!!shaderlib.lua | ✓ → `shaderlib/cl_core.lua` |
| autorun/server/projected_shared.lua | ✓ → `shaderlib/sv_projected.lua` |
| autorun/server/physical_sky_sun.lua | ✓ → `shaderlib/sv_physical_sky_sun.lua` |
| autorun/!!dynamic_light_wrapper.lua | ✓ → `shaderlib/cl_dynamic_light_wrapper.lua` (used by contact shadows' `render.GetDynamicLights`; one-time install guard) |
| autorun/!!projected_texture_wrapper.lua | ✓ → `shaderlib/sh_projected_texture_wrapper.lua` (feeds `ENV_PROJTEXS` for cl_volumetric) |
| autorun/client/worldpos.lua | ✓ → `shaderlib/cl_worldpos.lua` |
| autorun/client/depthbuffer.lua | ✓ → `shaderlib/cl_depthbuffer.lua` (`r_3dsky` kept as engine) |
| autorun/client/bumps_building.lua | ✓ → `shaderlib/cl_bumps.lua` |
| autorun/client/lightmaps_building.lua | n/a — disabled in source (`do return end`) |
| autorun/client/proton_detect.lua | ✓ → `shaderlib/cl_proton_detect.lua` (sets `CEFCodecFixAvailable` for `system.IsProton`) |
| autorun/client/stencil_masks.lua | ✓ → `shaderlib/cl_stencil_masks.lua` (`STENCIL_WEAPON` for contact shadows) |
| autorun/client/fixes_for_workshop_addons.lua | ✓ → `shaderlib/cl_fixes_workshop.lua` |
| autorun/client/lut_writing.lua | ✓ → `shaderlib/cl_lut.lua` (`shaderlib.WritePixel/CreateLUT`) |
| autorun/client/translucent_crutch.lua | ✓ → `shaderlib/cl_translucent_crutch.lua` (dormant; `EnableTranslucentCrutch`) |
| entities/env_sky/* | ✓ → `entities/entities/env_sky/` (Hammer entity for cl_sphericalsky) |

> When porting `worldpos.lua` / `depthbuffer.lua`, the `r_shaderlib_*` reads become
> `PLUGIN:GetOption("shaderlib.*")` once `shader_lib.lua`'s 14 options are added to
> the schema; the `r_3dsky` read stays a `GetConVar` (engine).
