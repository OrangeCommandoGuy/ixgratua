# World panels: 3D2D planes and RT submaterials

`!gratua_3d2dbase` supports two presentation modes on the same entity base.
Existing `pos` / `ang` / `res` definitions keep their world-space 3D2D rendering.
A definition with `submaterial` paints its panel into a render target and replaces
that model material slot. No panel plane, world-position adjustment or view-ray
projection is required for the RT mode.

## Entity configuration

Keep the existing `shots` / `associatedPanels` / `excludedPanels` configuration.
Change the relevant entry in the derived entity's client-side `storedPanels`:

```lua
ENT.storedPanels = {
	["ixMyConsole"] = {
		submaterial = 0,
		width = 1024,
		height = 512
	}
}
```

`submaterial` is either a zero-based slot from `entity:GetMaterials()` or the
**exact** material path in that list. A Lua material is applied client-side to
that slot; the rest of the model remains unchanged. A server-side override of
that same slot can take precedence, so reserve it for the screen.

The logical canvas is sized **before `OnAnchored` runs**. Use a width/height ratio
matching the model screen's UV layout. If omitted, dimensions come from the panel's
existing size. Dimensions are integral canvas pixels, independent of desktop
resolution; the backing RT uses power-of-two dimensions and scales the complete
canvas to fill it. `PaintManual(true)` removes the game's screen-size clamp while
native panel/ancestor clipping remains enabled. Only the separate cursor overlay
uses an unclipped scope; overflowing descendants must remain clipped to their parents.
This follows the documented distinction between
[Panel:PaintManual](https://wiki.facepunch.com/gmod/Panel:PaintManual) and
[DisableClipping](https://wiki.facepunch.com/gmod/Global.DisableClipping).

This does not infer screen geometry, physical aspect ratio or UV orientation from
a model. Set `uv = {left = ..., top = ..., right = ..., bottom = ...}` to fit the
complete canvas into an authored atlas rectangle. Bounds must lie in `0..1` with
positive width and height; omit `uv` for the full texture square. A screen sharing
a material with the casing is not isolated by this crop. No mesh/UV hit-testing or
automatic fitting is implemented.

See [UV_GUIDE.md](UV_GUIDE.md) for measuring the bounds, choosing a workaround and
using the material rectangle picker and reusable `ixGCWorldPanelUV` calibration grid
before registering real controls. Administrators can open `ixGCWorldPanelUVEditor`
with `/WorldPanelUV [panelID]` in chat or `ix_worldpanel_uv [panelID]` in the console.
The active interaction takes priority over the looked-at entity; the optional ID
selects a specific attached submaterial panel. With no ID, the cursor's submaterial
panel is preferred, then the first attached submaterial. Plane panels are skipped.
The test console's **Select UV area** button and
`ix.worldPanel.OpenUVEditor(entity, panelID)` use the same editor. Drag a rectangle,
preview it locally and copy the resulting `uv` entry. Closing keeps the preview
applied for unobstructed model inspection; **Restore model** explicitly returns to
the bounds captured on opening. Reopening uses the currently applied bounds.
The preview lasts for the attached surface's lifetime, not across screen recreation;
copy the `uv` entry into source to keep it permanently. After an input-related code
refresh, close and reopen the editor so its native body and controls are recreated.

### Options

| Field | Default | Meaning |
| --- | --- | --- |
| `submaterial` | Required for RT mode | Zero-based material slot or exact model material path. |
| `width`, `height` | Existing panel size | Logical canvas dimensions, from 1 to 2048. |
| `uv` | Full `0..1` rectangle | Model atlas region mapped onto the complete canvas; see the UV guide. |
| `interactive` | `true` | Allow an internal cursor; `false` is display-only. |
| `fps` | `30` | Unfocused display refresh rate, bounded to 1–120. |
| `drawDistance` | `512` | Unfocused RT refresh and plane painting distance, bounded to 1–8192 world units. |
| `sensitivity` | `0.35` | Canvas pixels per mouse-input delta, bounded to 0.1–10; use `0.2` for finer control. |
| `restorePaintedManually` | `true` | Manual-paint state to restore on detachment; set `false` for a normally painted panel. |

Focused screens update every rendered frame and bypass camera/distance culling and
display-rate throttling. Hidden or dormant screens still remain inactive. The first
successful potentially visible RT paint bypasses distance and rate limits, but an
offscreen pending screen keeps its original material until it enters the view.

### Dynamic culling

Unfocused plane panels skip painting when their world-space rectangle is back-facing,
outside the current camera frustum, or beyond `drawDistance`. The bounds include the
whole canvas rather than only its anchor, so a panel intersecting the view edge is
retained. Legacy bounds include the panel's current position and ancestor offsets;
culling neither moves caller-owned panels nor relies on cached layout coordinates.
This also applies to the shared `Paint3D2D` wrapper; direct callers may pass
their distance as `panel:Paint3D2D(drawDistance)`. Base-managed definitions forward
that field automatically. Ordinary planes still paint every visible rendered frame.

Captured planes apply the same geometry checks before RT painting and plane drawing.
Submaterial screens conservatively use the owning model's complete render bounds for
frustum culling: they do not infer a screen face or reject a model by its facing angle.
Their last successful texture stays bound while offscreen or beyond repaint distance.
Visible cached screens still register shader masks when distance/FPS limits skip a
repaint; entirely offscreen model owners do not enqueue that extra draw.

The player-view `PreRender` update is supplemented by a current-view recovery sweep
before opaque model drawing, including secondary `render.RenderView` cameras. It
initializes pending captured planes and submaterial screens before their owners draw,
without replaying input polling or calling `RenderView` itself. Depth/skybox passes
and reentrant panel/effect/composition/plane painting do not enter this sweep. Owned
RT/camera/matrix scopes remain balanced inside a secondary view's existing target.
Unfocused distance/FPS limits still apply after initialization; visibility in any
view on the preceding frame prevents the player-view cull from bypassing FPS every
frame. Painting remains capped at once per surface per frame.

Projection data is cached separately for the player view used by the initial update
and the current render view used by recovery and plane drawing. Camera position,
rotation, FOV, aspect ratio and clipping changes invalidate it immediately, including within one
frame. Orthographic/off-centre or unavailable projection data fails open rather than
hiding a screen. There are no wall/prop occlusion traces or pixel-visibility queries.

Culling retains panel trees, cursor wrappers, UV settings and RT resources. Returning
to view repaints a captured surface immediately without waiting for its old FPS
deadline. Legacy windows leaving view lose hover and cancel the actual capture owner
before clearing native capture, including a scrollbar grip's captured parent. Capture
is tracked while dispatching the press to the clicked control and its ancestors inside
that legacy window, with exact instance methods restored afterwards, including errors.
Capture acquired outside this owned dispatch is not tracked. Cancellation suppresses
release-time hover clicks and detaches pending input before callbacks can reenter;
stale unpainted input registrations are pruned even when native entity
culling prevents another `DrawPanels` call. Interaction with the owning entity bypasses
ordinary plane culling, and the selected captured surface has the same exemption.

## Internal cursor and focus

The existing server-authorized entity interaction selects the first interactive
RT panel. Its cursor starts at the canvas centre. Relative mouse movement moves
the cursor inside the canvas instead of turning the view. The OS screen clicker
and cursor-driven camera parallax are disabled for this mode. The existing Shift
exit and Alt shot switch remain the entity interaction's controls.

Left, right and middle buttons deliver panel mouse events. Releases go to the valid
capture owner, falling back to the original pressed control when there is no capture.
This includes a scrollbar grip capturing its parent and dragging outside its bounds.
Losing focus clears hover before releasing held buttons, so leaving a screen does not
activate a depressed control. Wheel events bubble through the panel's ancestors.
Client-side polling also covers singleplayer, where predicted player-button hooks
do not fire in the client realm.

Weapon selection is locked during entity interaction or explicit internal-cursor
focus. Focused commands retain the current weapon even when a selector queues a
switch directly instead of using `invnext` / `invprev` binds. The server also
vetoes switches while its entity interaction is active. Panel scrolling still
works, and leaving focus restores normal weapon selection.

For multiple panels on one shot, use `entity:SetCursorPanel(panelID)` to choose the
input owner. Selecting a regular 3D2D panel returns to the original screen-cursor
mode; a removed selection falls back to the first available RT screen.

Panels retain their existing `OnMousePressed`, `OnMouseReleased`, `OnCursorEntered`,
`OnCursorExited`, `OnCursorMoved`, `OnMouseWheeled` and `Think` handlers.
`CursorPos()`, `IsHovered()` and `MouseCapture()` are virtualized per panel instance.
`gui.MouseX/Y/MousePos` and `input.IsMouseDown` expose the internal cursor only
while a bound handler or panel paint runs, then are restored, including on errors.
The original 3D2D wrapper cancels pending legacy presses on entry to RT focus,
clears legacy hover/capture and input registries, and ignores ray input while an RT
cursor has focus. Legacy windows must paint again to reregister after returning to
plane input. This prevents click-through and delayed legacy releases.

The current descendant tree is reconciled on client updates even when a surface is
inactive or distance-culled. Removed nodes are pruned; reparented nodes cancel held
input and recover their original instance methods. A tree already owned by another
cursor is rejected rather than stolen. When moving controls between surfaces, let
the former surface reconcile before the destination can bind the moved controls.

This is a mouse-control surface, not a desktop or browser replacement. Native
keyboard/text-entry focus, detached popups, drag-and-drop's global engine state
and arbitrary code querying `vgui.GetHoveredPanel()` are not emulated. Use the
existing world-panel buttons/sliders or controls using the virtualized methods.

## Attaching to another entity

The client-side library is available independently of the scripted entity base:

```lua
local screen, err = ix.worldPanel.Attach(entity, panel, {
	submaterial = "models/example/console_screen",
	width = 1024,
	height = 512
})

if (!screen) then
	ErrorNoHalt(tostring(err).."\n")
	return
end

screen:Focus()
```

`screen:Focus()` selects explicit local input ownership for an independently
attached screen; `screen:Blur()` releases that explicit ownership.
`Attach` accepts only top-level roots: an ordinary `vgui.Create` root may have the
native `vgui.GetWorldPanel()` parent. Panels nested under any other valid panel are
rejected before allocation or mutation, rather than retaining that parent's offset.
`screen:Remove()` detaches and restores the panel and the previous material
without deleting a caller-owned panel. The entity base owns panels it creates
and deletes those when their surfaces are removed.

For base-managed screens, `panel.ixWorldPanelSurface` exposes the surface.
`surface.cursor:SetPosition(x, y)` positions its cursor programmatically;
`surface:MoveCursor(dx, dy)`, `surface:Press(code)` and `surface:Scroll(delta)` use
the same input paths as the runtime. `ix.worldPanel.GetFocused()` returns the
currently selected surface. Do not call `surface:Render()` from an arbitrary
nested paint: the plugin's `PreRender` and pre-opaque current-view recovery passes
own rendering and render-state setup.
These passes establish and restore a known baseline, not an arbitrary caller's
render state: blend/color/alpha/depth overrides off, blend and modulation at one,
depth range 0–1, IgnoreZ off, alpha multiplier one, stencil disabled with full masks,
zero reference and ALWAYS/KEEP operations, and render scissoring disabled. Cleanup
runs after both successful paints and exceptions, alongside balanced RT/camera/matrix
scopes and restoration of the incoming VGUI clipping flag.

## Resource and lifecycle rules

Each simultaneously active screen gets distinct capture, effect and composition
targets as needed. Freed targets are reused for matching backing dimensions.
The pool retains engine-created resources and caps both their count (32) and
aggregate backing pixels (33554432), including inactive cached targets. A CRT
console preserving its original material uses three targets; the budget allows
two 2048×2048 consoles alongside smaller cached targets.
Attachment reserves the panel tree and resource but leaves the original model
material in place until a successful first paint. The RT is cleared before painting;
failed initial paints retry on later visible frames without exposing the prior
owner's contents or a partial frame. Hidden pending panels remain unbound.
Attaching fails with an error string when its slot is occupied or its pool budget
is exhausted; do not create new RT names per frame or per interaction.

Changing shots, force-removing panels, deleting entities and replacing a closing
panel release ownership. Invalid targets and changed models are cleaned up by the
client sweep. On removal, a previous material is restored only if the slot still
contains this surface's material, preserving a newer external override.

Leaving client transmission suspends rendering and input without releasing the
screen, its UV/flips, or its cached output. `NotifyShouldTransmit` records both
edges because the native dormant flag still has its previous value inside the
notification. On re-entry, a cleared or restored-original slot is rebound to the
last successful RT before distance/FPS repaint limits; an explicit newer material
override is left alone. Client full-update retention also rearms this binding.
Ordinary active repaints do not reclaim an externally cleared slot.

RT materials are opaque `UnlitGeneric` model materials. They preserve normal model
occlusion. Initialized, attached, visible RT screens register their owning entity
with `ix.shadermask` every frame, even when distance or update-rate limits skip the
texture repaint. The deferred mask covers the depth-tested model silhouette,
including its casing, rather than an approximate screen rectangle. DOF, motion
blur, posterize and outline therefore leave it untouched; the Rift effect retains
its intentional exemption. `bNoShaderMask` opts a panel out, and alpha at or below
25 does not register a mask. Plane screens retain their existing plane masks.

The mask draws only model geometry, without replaying entity drawing callbacks or
panel painting. It does not change materials, write depth, or clear scene stencil.
Separate RT depth/stencil storage supports the existing world-panel controls;
engine/material-specific image rendering still requires an in-game check.

## Verification and reload

```bash
bash .agents/skills/gratua-dev/verify.sh worldpanel
```

The suite covers attachment, sizing, painting cleanup, cursor events and capture,
focus/polling, material ownership, validation, pooling, refresh identity and legacy
3D2D coexistence. Regressions include parent scrollbar capture, nested-tree clipping,
legacy descendant cancellation, mutated render state before exceptions, first-frame
pool safety, removed/reparented bindings, conflicting ownership and nested-root
rejection. The CI workflow runs the same suite and lints this plugin.

`verify.sh shadermask` covers entity-mask deduplication, expiry, depth-state cleanup
and callback restoration, including native `RenderOverride` dispatch. `worldpanel`
checks per-frame mask registration independently of texture repaint cadence.

New plugin hooks and library files require a real schema/client reload before
production acceptance. A successful compile check or headless paint recorder is
not a GPU/visual validation. Check a representative model, screen UV orientation,
text legibility, images, buttons and slider dragging in the game after reload.
The tree paint recorder models logical ancestor clipping; it does not establish
native scissor behavior under RT scaling. In particular, real `DScrollPanel` content,
text and overflowing descendants on canvases larger than the game resolution still
need a GPU check. No live wrappers or game mutations are installed by the headless suite.
