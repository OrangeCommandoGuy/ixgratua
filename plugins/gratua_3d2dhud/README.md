# Gra'tua 3D2D HUD — orbital instrument cluster

World-space self-status HUD replacing the old bar/icon `ixCharHUD`, laid out
as a tall portrait plate floating beside the character (per the
`screens-hud3d2d` / `hud3d2d.css` concept):

* **TOP** — the gauge: health ring + inner stamina ring, hunger/thirst arcs,
  jump-pack fuel on the free top of the hunger/thirst ring, status pips, and
  health/stamina/ammo stacked in the bore. Fuel is the gauge only — no readout. The fuel band is drawn as two
  arcs filling outward from 12 o'clock — not one sweep — because `arc()` needs
  `a1 > a0` and so cannot express a band that crosses 0°. It fades in on
  `aPack` (pack equipped) and reads FULL outside a flight window, since
  `GetThrustRemaining` answers 0 until a double jump is spent and the tank
  refills on the next one.
* **MIDDLE** — the weapon block (name + fire mode), centred under the gauge.
* **BOTTOM** — three SWTOR-icon hex ability slots strung on a horizontal spine.

Art-deco etched corners, the scratched "7" tally, band dividers and a baseline
rule frame it. Built on the `ix.gratua` toolkit + RNDX for every circle.

## Rendering contracts (`derma/cl_orbitalhud.lua`)

* **Coordinate space:** paints in 3D2D *panel* space — the manager renders at
  scale 0.01 — NOT screen space. Author in fixed panel-pixels via `U` (the
  design-px → panel-px map from the CSS reference units), never
  `ix.gratua.Scale` (that's for resolution-relative screen UI). Fonts go
  through `GetFontExact` at exact panel-pixel sizes; a central multiplier
  bumps every generated font size (in-world text reads larger than design).
* **Hologram drift:** only `uy()` carries the vertical bob, so the whole
  cluster floats together while widths/heights stay exact.
* **Fade model:** the manager writes `self.ghostAlpha` (proximity ghosting
  measured from `GetGhostFocus` = the gauge centre); show/hide adds
  `self.vis`. Both fold into one `surface.SetAlphaMultiplier`, so the plate
  fades as one.
* **CRT treatment:** content draws with `STENCIL_ALWAYS`+`REPLACE` so it both
  renders and stamps a mask; the scanline + sweep pass then draws
  `STENCIL_EQUAL`, so the lines sit on the hologram itself and never spill
  into the world (same treatment as the reticle / notification toasts).
* Hex slots UV-map a square material across the hex's bounding box — crops to
  the hex at native aspect with no stencil, so it coexists with the
  panel-wide mask.
