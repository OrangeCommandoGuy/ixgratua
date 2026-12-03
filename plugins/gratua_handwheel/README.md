# Gra'tua Hand Wheel — first-person gauntlet radial

Replaces the old flat `gratua_interactivecircle` (`ixWheel`) with a **3D2D**
radial projected off the raised gauntlet, viewed from a first-person camera
cut to the LocalPlayer's **`eyes`** attachment. Built on the `ix.gratua`
toolkit and the shared 3D2D VGUI wrapper (`schema/libs/thirdparty/cl_3d2dvgui`).

Open/close with **F1** — ixMenu-style: tap to toggle, or hold and release to
close (`HOLD_GRACE`). The panel is still registered as `ixWheel`, still stored
in `ix.gui.wheelOptions`, and is still populated through the
**`CreateWheelOptions`** hook with the same `wheel.options = {{id, text,
clickFunc}}` contract (a `clickFunc` gets a segment whose `.parent` is the
wheel, so `seg.parent:Close()` keeps working) — `gratua_crew`'s item-request
and orbital-call entries need no changes.

An option may also carry an **`items`** list, which turns that segment into a
**category**: hovering it opens a **flyout subpanel to the right** (the concept's
`.hw-fly`) listing the items, and each item is the clickable leaf. An item is
`{id, text, sub, status, statusColor, accent, statusFunc, clickFunc}` — `text` is
the big name, `sub` the codename under it, `accent` the icon/border colour, and
its `clickFunc` gets the item (`item.parent` is the wheel). The right-aligned
badge is either the static `status`/`statusColor`, or — for values that change
while the wheel is open — a **`statusFunc(item)`** the panel calls **every frame**
that returns `text, color, enabled`; a falsy `enabled` dims the row and blocks the
click. A category with `items` and no `clickFunc` does nothing when the wedge
itself is clicked — you pick from the flyout. `gratua_crew` uses this for its
**crew support** category: each orbital call-in's `statusFunc` recomputes from
`GetOrbitalCooldown`/`CanCallOrbital`, so the badge shows a **live-ticking
cooldown** (or ready / `LVL n` / leader), and picking a ready one throws the
signal beacon at your aim.

## Pieces

* `derma/cl_wheel.lua` — the `ixWheel` panel, a close match to the CSS concept
  (`.hw-*` in `hud3d2d-world.css`). Painted through `Paint3D2D`, so the
  controller projects the crosshair onto the panel plane; hover is an exact polar
  radius+angle test and a segment fires on the mouse-down edge (`seg.clickFunc`,
  main view only). The band is drawn the way the concept is: a **faint red base
  band** (`rgba(232,54,42,.05)`), thin **dividers** at every boundary, an inner
  and outer **rim**, per-segment **labels** at mid-band each with a **diamond
  glyph**, and — only for the **hovered** segment — a bright solid **highlight
  arc**. The chrome (backing disc, band, rims, hub, glow) is **RNDX**
  (`RNDX().Circle():Color()/:Outline()`, the same 3D2D usage the orbital HUD
  relies on), falling back to `surface` if RNDX is absent. The highlight is
  **round 100 %**: a full RNDX ring (perfect inner/outer arcs) **clipped to the
  wedge by a stencil pie** whose angles come straight from the panel's own
  `atan2` convention — so the lit arc, the labels and the polar hit-test can
  never drift apart, and the compiled-shader RNDX *sector* (which renders rotated
  from the cursor and can't be calibrated without in-engine testing) is avoided.
  The active wedge carries faint concentric **matrix** scanlines, the dashed
  outer ring slowly spins, and the outer ring / labels **parallax** off the
  crosshair for depth; all faded as one via `SetAlphaMultiplier`.
* `libs/cl_handwheel.lua` — the `ix.handWheel` controller (state machine, view,
  draw loop, omnitool gesture). All tuning lives in **local constants** at the
  top of the file — no convars.
* `sh_plugin.lua` — `CalcView` at priority **3000** (above dialogue's 2999 and
  the 3D2D base's 2998), `ShouldHide3D2DHUD`, and the F1 button forward.

## Flyout subpanels

A segment built with an `items` list becomes a category. The panel tracks a
**sticky `activeSeg`**: it only changes when the crosshair is actually over a
wedge, so once a category is hovered you can slide the crosshair *off* the disc
and rightward into its flyout without the selection collapsing. `GetFlyoutHovered`
polar-independent, rectangular-tests the item rows to the right of the disc;
while the crosshair is in that rectangle the category stays lit and the row under
it is the `hoveredItem`. A left click fires `hoveredItem` (a flyout leaf) if there
is one, otherwise the hovered segment's own `clickFunc`. The flyout eases in with
`flyFrac` (fade + a short slide), draws a connector bar back to the disc's right
edge, and renders each item as an RNDX rounded box — icon diamond, name + `sub`,
right-aligned `status` badge — that brightens and nudges right on hover. It lives
on the same 3D2D panel, so it tilts, parallaxes and fades with the wheel as one.

## Camera + fade (`ix.handWheel`)

The camera **cuts** — no settle, no blend. The cut is hidden by a **fade
through black**: on each transition `cover` ramps 0→1 (`COVER_IN`), the state
**commits at the black peak**, then 1→0 (`COVER_OUT`). `opened` flips at that
peak, and `CalcView` keys off it, so the eyes view appears (open) or the game
view returns (close) only while the screen is fully covered. The view sits at
the `eyes` attachment looking along **`client.camAng`** — the mouse-driven aim
`gratua_camera` maintains every frame; real `EyeAngles` *freeze* when the weapon
is lowered, so `GetView` reads `camAng`, not `EyeAngles`, or the head wouldn't
turn — pulled back `CAM_BACK` with a near clip of `CAM_ZNEAR` (8) so the player's
own head doesn't clip the eye-level camera. `CreateMove` clears movement and the
attack keys (so a select-click can't fire); **look is not frozen** — you turn
with the mouse and the crosshair (projected onto the disc by the controller,
since the shared wrapper's no-cursor path is broken) drives selection. With the
weapon lowered the body stays put, so the disc is world-stable and you simply
**look at a wedge** to pick it.

## Anchor + face

`PostDrawTranslucentRenderables` draws the panel with `render.DepthRange(0, 0)`
(so it is never occluded by the player's own body), anchored to the **left**-hand
attachment (`anim_attachment_LH`, bone fallback; `HAND_FWD/UP/SIDE` offset) so the
disc rides the raised omnitool gesture.

The disc **lerps to face the eyes**: each frame the target is the billboard that
aims the panel normal at the `eyes` attachment, and the drawn angle eases toward
it (`FACE_SETTLE`, frame-rate-independent via `RealFrameTime`), so as the hand
moves the facing follows smoothly instead of snapping (reset on each open).

On top of that billboard the disc **leans toward the crosshair** — the MGFX
`PointerTilt` effect. Each frame the controller derives a small tilt from the
crosshair's position on the disc: a radial-falloff `strength`
(`dist / TILT_REACH`, capped, ×`TILT_STRENGTH`, faded in by `openFrac`) times the
cursor's unit direction, capped at `TILT_MAX_V` / `TILT_MAX_H` degrees and damped
(`TILT_DAMP`). It is applied as a real 3D rotation of the 3D2D plane about its own
in-plane axes (`ang:Forward()` vertical, `ang:Right()` horizontal) **before** the
crosshair is projected, so the lean, the hover hit-test and the draw all share the
tilted plane and the camera gives it true perspective. The panel then adds a
**slight** inter-layer parallax on top: its outer dashed ring (`BACK_DEPTH`) and
its labels (`LABEL_DEPTH`) shift off the crosshair in opposite directions about
the fixed band, for depth between the layers.

## Omnitool gesture

On commit the LocalPlayer plays the **`omnitool_idle1`** sequence as a client
gesture layer (via `wn7_gestures`' `ApplyGestureLayer` + `AddGestureWeightTween`),
frozen at cycle `GESTURE_CYCLE` (0.5, playback rate 0) and weight-blended **in**
(`AddGestureWeightTween(1, …, "inOutSine")`) on open / **out** (`…(0, …)`) on
close over `GESTURE_BLEND`. It is client-only — `GM:UpdateAnimation` (wn7) does
the per-frame weight follow, and the controller re-asserts the held cycle each
frame — so no networking is needed. If the model lacks the sequence it is
skipped silently (the disc then rides the un-raised hand — low/out of view).

## Tuning

No convars — every knob is a **local constant** at the top of its file.
`libs/cl_handwheel.lua`: camera `CAM_BACK` / `CAM_UP` / `CAM_FOV` / `CAM_ZNEAR`,
`DRAW_SCALE`, `FACE_SETTLE`, pointer tilt `TILT_MAX_V` / `TILT_MAX_H` /
`TILT_REACH` / `TILT_STRENGTH` / `TILT_DAMP`, hand `HAND_FWD` / `HAND_UP` /
`HAND_SIDE`, `GESTURE_CYCLE` / `GESTURE_BLEND`, `COVER_IN` / `COVER_OUT`,
`OPEN_RATE`, `HOLD_GRACE`. `derma/cl_wheel.lua`: band geometry `SEG_OUTER` / `SEG_INNER` /
`HUB_R` / `LABEL_R`, label offsets `GLYPH_DY` / `NAME_DY` / `DESC_DY` /
`GLYPH_R`, outer ring `RING_R` / `RING_GHOST` / `DASH_COUNT` / `DASH_FILL` /
`DASH_TH` / `RING_SPIN`, parallax `BACK_DEPTH` / `LABEL_DEPTH`, and the
`BASE_BAND_ALPHA` / `HL_ALPHA` tints.
