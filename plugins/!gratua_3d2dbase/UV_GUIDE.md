# Fitting a new model screen

Use `uv` to fit the **whole logical panel** into a rectangular region of the model's existing texture coordinates. It changes texture mapping, not entity geometry or the panel's layout.

## Select the rectangle directly

As an administrator, run `/WorldPanelUV` in chat or `ix_worldpanel_uv` in the
console. The command targets the world-panel entity you are interacting with,
falling back to the entity you are looking at. An attached submaterial panel must
already exist. With no ID, it chooses the cursor's submaterial panel, or the first
attached submaterial if the cursor points at a plane.

For a specific panel, use `/WorldPanelUV ixGCWorldPanelTest` or
`ix_worldpanel_uv ixGCWorldPanelTest`. IDs are passed unchanged; an explicit
unknown ID does not fall back to a different panel. Permissions and target class
are checked on the server; the editor opens only for the caller.

The RT test console also has a **Select UV area** button. The native editor
displays the model slot's original base texture, even while that slot is showing
an RT panel. Client Lua can call `ix.worldPanel.OpenUVEditor(entity, panelID)`;
omitting `panelID` uses the same automatic selection.

- Drag a box to select the area; drag its corner handles to resize it.
- **Mouse wheel** zooms the texture around the pointer, from 25% to 1600% of the
  fitted view. Zoom out to see space around the texture, or zoom in for precise
  corner placement. The current zoom is shown in the sidebar.
- **Middle-button drag** pans the view. **Fit texture** recentres it and returns
  to 100% without changing the selected UV bounds, flips or exported values.
- **Shift + drag** moves the box without changing its dimensions.
- Right-click, or press **Full texture**, to select the complete `0..1` square.
- Edit **Left / Top / Right / Bottom** for exact normalized bounds. U increases
  rightward and V downward; the preview keeps the texture's aspect ratio.
- **Flip horizontally / Flip vertically** toggle the panel orientation without
  reversing the material's UV selection. The active toggle uses a filled button;
  the controls require a surface supporting `SetFlip(flipX, flipY)`.
- **Preview on model** applies those bounds to the active screen locally. It does
  not change registration tables, source files or other players' screens.
- **Copy UV** copies ready-to-paste `uv = {...}`, `flipX` and `flipY` fields without
  rounding away precision. Paste them into the panel's registration to make the
  result permanent.
- Closing the editor leaves the local preview applied, so you can inspect the
  model unobstructed. Reopening starts with the currently applied bounds.
- **Restore model** explicitly returns to the bounds and flip settings captured
  when this editor was opened. Closing does not restore or overwrite that state.

Preview bounds are local and last for the lifetime of the attached surface;
recreating the screen uses its authored registration again. Use **Copy UV** and
update that registration to make the fit permanent.

Invalid or inverted bounds disable preview/export. Each span must be at least
`0.000001`, avoiding unusable texture transforms. A rectangle picker does not infer
which atlas island belongs to which physical face: confirm the selection on the
model, especially when casing and screen faces share a material.

## Confirm with the calibration panel

Temporarily register `ixGCWorldPanelUV` instead of your real panel, and put it in the shot's `associatedPanels`:

```lua
ENT.shots[1].associatedPanels = {"ixGCWorldPanelUV"}
ENT.storedPanels["ixGCWorldPanelUV"] = {
	submaterial = "models/kingpommes/starwars/misc/palp_panel_screen1",
	width = 1536,
	height = 1440,
	interactive = false,
	uv = {
		left = 0.2315710037946701,
		top = 0.2860249876976013,
		right = 0.9997609853744507,
		bottom = 0.9998409748077393
	}
}
```

These bounds are specific to `models/kingpommes/starwars/misc/palp_panel1.mdl`; measure new models rather than copying them. Recreate the active panel after changing its registration; editing `storedPanels` does not update an already attached surface. New panel classes require a schema/client reload.

The test pattern has a 10×10 grid, an outside border, a labelled centre, and four coloured corners: **red = (0,0), green = (1,0), blue = (0,1), yellow = (1,1)**. Fit until all four markers and the whole border are visible on the intended screen. Keep effects disabled and curvature absent while fitting.

## Find the material and its UV bounds

Run this read-only snippet in an authorized **client Lua** context, with the correct model and screen material:

```lua
local model = "models/kingpommes/starwars/misc/palp_panel1.mdl"
local screenMaterial = "models/kingpommes/starwars/misc/palp_panel_screen1"
local meshes = assert(util.GetModelMeshes(model), "model mesh unavailable")

for index, mesh in ipairs(meshes) do
	print("mesh", index, "material", mesh.material)

	if (mesh.material == screenMaterial) then
		local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge

		for _, vertex in ipairs(mesh.triangles) do
			left = math.min(left, vertex.u)
			top = math.min(top, vertex.v)
			right = math.max(right, vertex.u)
			bottom = math.max(bottom, vertex.v)
		end

		print("uv", left, top, right, bottom)
	end
end
```

`util.GetModelMeshes` returns visual mesh data, including triangle vertices and their `u`/`v` coordinates. U runs left to right in texture space, V top to bottom. The snippet uses default LOD/bodygroups/skin; supply those arguments when your entity uses a different variant.

**Those are whole-mesh bounds, not automatically the screen bounds.** One material/mesh can contain several disconnected UV islands. Inspect triangle `pos`/`normal` values to select the actual screen face, then compute min/max over only its vertices. On `palp_panel1.mdl`, the full screen-material mesh starts near `(0.003678, 0.003615)`, but the main screen region in the example starts at `(0.231571, 0.286025)`. Taking the whole mesh would fit the decorative islands too. If the geometry is unclear, the coloured grid is the quickest way to confirm the selected rectangle.

To inspect an entity's actual material slots, use `entity:GetMaterials()`: Lua list index `1` corresponds to submaterial slot `0`. Prefer the exact returned material path over a numeric slot.

## What each value changes

All bounds must be finite numbers in `0..1`, with `left < right` and `top < bottom`.
Each span must be at least `0.000001`. Omitting `uv` means the full `0..1` square.

The mapping is `panelU = (modelU - left) / (right - left)` and likewise for V. The configured rectangle's edges become the logical panel's edges.

| Adjustment | Result |
| --- | --- |
| Move both U bounds by the same amount | Move the assigned screen region horizontally in the atlas; positive shifts select a region farther right. |
| Move both V bounds by the same amount | Move the assigned region vertically; positive shifts select a region farther down. |
| Increase `right - left` | A fixed model region samples a smaller portion of the panel horizontally. |
| Increase `bottom - top` | A fixed model region samples a smaller portion vertically. |
| Change `width` / `height` | Change logical layout, text density and sampling quality; **not** the atlas crop. |

Change one axis at a time. Measure first, then make small adjustments against the grid. Set the logical canvas aspect ratio for the physical screen and your intended layout, not merely the atlas rectangle's pixel ratio.

## Pick the right workaround

| What you see | Correct next step |
| --- | --- |
| Only a piece of the grid fills the screen | The screen occupies an atlas region; fit `uv` to that island. |
| All four corners appear, but cells look stretched | Adjust canvas aspect ratio/layout; check the model's own UV distortion. |
| Text is small but the crop is correct | Reduce logical canvas dimensions or increase panel control/font sizes. |
| Image is upside down, mirrored or rotated | This rectangular crop has no flip/rotation option. Correct the model UVs or add an explicit orientation transform; swapping min/max bounds is rejected. |
| Image also appears on the casing | The casing shares the selected material. A submaterial replacement affects every face using it; crop alone cannot isolate them. Split the screen into its own material, or use the plane-based `pos` / `ang` / `res` mode. |
| Several screen islands overlap or tile outside `0..1` | A single bounded rectangle cannot represent that mapping. Rework the UVs/material split, or use a separately placed plane. |
| Screen is trapezoidal and grid cells skew | Model UVs determine the geometry; axis-aligned cropping cannot perform a projective correction. Fix the mesh UVs or accept the authored mapping. |
| Clicking feels too fast | Set `sensitivity = 0.2` for fine control; the default is `0.35`. This is independent of the UV crop. |

After fitting, restore your real panel ID in both `storedPanels` and `associatedPanels`. Recreate it, check controls at the edges, then enable CRT/curvature as described in [README.md](README.md).

API references: [util.GetModelMeshes](https://wiki.facepunch.com/gmod/util.GetModelMeshes), [MeshVertex](https://wiki.facepunch.com/gmod/Structures/MeshVertex).
