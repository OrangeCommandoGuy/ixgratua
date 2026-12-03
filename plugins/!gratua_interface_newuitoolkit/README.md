# Gra'tua Cuun — Derma UI Toolkit

A pure-Derma re-implementation of the **GRA'TUA CUUN** interface design system
(the vermilion-on-charcoal Mandalorian sci-fi kit defined in
`plugins/!!!!!!!!gratua_ui_htmlcssreference`). Every motif from `gratua.css` —
chamfered panels, corner brackets, the scratched "7" tally, dot fields, tick
rails, segmented meters, trapezoid chevrons — is drawn with `surface`/`draw`
calls instead of baked textures or Awesomium HTML.

Open the live gallery in game:

```
gratua_uikit
```

It rebuilds all nine reference screens (menu, character create/load, HUD,
dialogue, galaxy map, skills, vendor, death) using only the elements below.

## Layout

> The plugin folder is `!gratua_newuitoolkit` — the `!` makes it sort first in
> `file.Find`, so the toolkit (and the node-editor base below) loads before the
> editor plugins that build on it.

```
libs/
  cl_gratua_theme.lua    palette, adaptive scaling, dynamic font system, geometry
  cl_gratua_render.lua   low-level draw primitives (every CSS motif)
  cl_gratua_editor.lua   ix.gratua.editor — shared node-editor helpers (Menu/Prompt/Confirm/Bezier/Ellipsize…)
  sv_grandnotice.lua     ix.gratua.SendGrandNotify — server entry point for the Grand Notification
derma/
  cl_gratua_base.lua     ixGratuaPanel / ixGratuaLabel / ixGratuaImageSlot / ixGratuaScroll / ixGratuaViewport
  cl_gratua_decor.lua    Tally / DotField / TickRail / Ticks / TitleRule / Chevrons / HudFrame / Logo / Scanrail / Ruler / Sigil
  cl_gratua_controls.lua Button / NavItem / Chip(+Group) / Entry / Field / Meter / Step(+Nav)
  cl_gratua_widgets.lua  CharCard(+Roster) / MapNode / SkillNode(+Tree) / DialogueChoice / ItemCard
  cl_gratua_numberslider.lua ixGratuaNumberSlider — drag / click-the-value-to-type numeric field
  cl_gratua_code.lua     ixGratuaCode — a bounded Lua code field (line-number gutter + internal scroll)
  cl_gratua_form.lua     ixGratuaForm (+ ixGratuaSwatch) — the reusable inspector builder column
  cl_gratua_nodegraph.lua ixGratuaGraph / ixGratuaGraphNode — the pan/zoom node-graph base
  cl_gratua_grapheditor.lua ixGratuaGraphEditor — the fullscreen node-editor host shell
  cl_gratua_tabmenu.lua  TabButton / TabRail — the Tab-menu nav rail and its .f1item buttons
  cl_gratua_tabwidgets.lua SectionHead / PlayerRow / HelpRow / Toggle / Slider / SubTabs / BigBar / StatCard / CartRow / ResTier
  cl_gratua_inventory.lua ixGratuaInventory — the functional inventory grid (derives ixInventory, restyled)
  cl_gratua_tabpages.lua the reference Tab-menu pages (registered via CreateMenuButtons)
  cl_gratua_menu.lua     the Tab menu (ixMenu) itself
  cl_gratua_grandnotice.lua ixGratuaGrandNotice(+Manager) — the Grand Notification takeover + queue + API
  cl_gratua_showcase.lua the gratua_uikit gallery
```

## Cosmetic Aurebesh

Non-authored Aurebesh captions render as stable glyph noise, not translations or
readable messages. `ix.gratua.AurText(text)` generates the display string without
changing its source value or the global random-number generator. Spacing and
separators survive, and the result stays the same across paints and cache eviction.

`DrawText`, `DrawAurText`, tracked/glow/shadow helpers and `ixGratuaLabel` apply
this policy automatically. Toolkit font factories register Aurebesh fonts in
`ix.gratua.aurFonts`; custom factories must register their Aurebesh names there too.
Use `AurTextSize` for captions drawn with `DrawAurText`, including its separator
advances. Native draws must transform the complete string before measurement,
wrapping, ellipsizing or typewriter slicing; do not scramble individual glyphs.

Captions explicitly authored through in-game editors opt out with the final
`bAuthored` argument on the drawing/measurement helpers, or
`SetAuthoredAurebesh(true)` on labels and form section heads. Preserve only the
authored segment of a mixed caption. Editor chrome, automatic name-derived codes
and status labels are still cosmetic. A previously resolved/ellipsized display
string also bypasses further scrambling when passed to a drawing helper.

Functional counts and instructions use readable fonts instead of Aurebesh.

## The node-graph editor base

`gratua_dialogues` and `gratua_quests` are both **node-graph editors** — a
pan/zoom canvas of draggable, wire-connected node cards, a left node list, a
right inspector and a status bar. They used to each ship their own near-identical
copy of all of that. The toolkit now owns the base and each editor is a thin
subclass that only describes what differs:

* **`ixGratuaGraph` / `ixGratuaGraphNode`** — pan/zoom, multi-select, rubber-band,
  group drag, snap, drag-to-connect with a live bezier, grid, fit/centre and the
  edge scaffolding. A subclass sets `nodeClass` / `nodeW` / `inPortFrac` and
  implements `NodeHeight`, `GetOutPorts` (describe a node's out-ports), `PaintCard`
  (the card art), `ApplyConnect` (wire an edge) and the captions.
* **`ixGratuaGraphEditor`** — the docked shell (toolbar TOP, status BOTTOM, list
  LEFT, inspector RIGHT, graph FILL — laid out with `Dock`), undo/redo, dirty
  tracking, the keyboard shortcuts and generic rename / duplicate / delete /
  copy / paste / auto-layout over the `.next` / `option.next` / `branch.next`
  edge shapes. Keys: Esc close · F fit · Del delete · Ctrl+S save · Ctrl+Z /
  Ctrl+Y undo/redo · C/V copy/paste. Nodes snap to a 20u grid (hold Alt to
  free-place); Shift/Ctrl-click multi-selects and a multi-selection drags as
  a group; drag from an out-port wires an edge with a live bezier preview.
* **`ixGratuaForm`** — the inspector column. `AddSection` / `AddField` /
  `AddNumber` / `AddCode` / `AddToggle` / `AddButton` / `AddPicker` / `AddSwatch`.
  Fields commit on every keystroke and multiline fields auto-grow.
* **`ixGratuaNumberSlider`** — a numeric field you can **drag** to scrub or
  **click the value to type an exact number** (Enter/blur commits, Esc cancels).
  `AddNumber` wraps it for the inspectors.

## The Tab menu

`cl_gratua_menu.lua` rebuilds the Tab menu (opened with TAB) on the kit. Rather than copying
the tab machinery, it **inherits the stock `ixMenu`** — `CreateMenuButtons`,
subpanel transitions, the anchor / TAB-hold close behaviour and the on-close
model cleanup all come from the base class. It only overrides the shell
(`Init`/`Paint`/`OnOpened`), remakes the tab buttons (`PopulateTabs` →
`ixGratuaTabRail` + `ixGratuaTabButton`) and pins the chrome from the
`screens-f1menu` reference, every piece a real element (`ixGratuaScanrail`,
`ixGratuaSigil`, `ixGratuaChevrons`, `ixGratuaRuler`).

Inheritance is **reload-proof**: instead of re-registering a snapshot of
`ixMenu` (fragile — a failed clone could abort this file and leave the old menu
live), it copies just the methods it keeps (`TransitionSubpanel`,
`HideBackground`/`ShowBackground`, `GetActiveTab`, `OnKeyCodePressed`, `Think`,
`Remove`, `AddManuallyPaintedChild`) from the registered `ixMenu` onto its own
table and derives from the stable `ixSubpanelParent`. It never self-chains
across `lua_refresh` and its `vgui.Register` always runs and wins.

Each tab gets a short Aurebesh "callsign" badge (`.ix`). Tabs may set
`info.code` in `CreateMenuButtons`; otherwise it's derived from the tab name via
`ix.gratua.Codeify` (Cyrillic → Latin), so nothing is hardcoded per tab. The source
code seeds cosmetic glyph noise when rendered; it is not a readable tab caption.

### The page set

`cl_gratua_tabpages.lua` defines the reference pages — **ПЕРСОНАЖ / ИГРОКИ /
ПОМОЩЬ / ЭКИПАЖ / НАСТРОЙКИ / КОНФИГ** (codes CHAR / PLYR / HELP / CREW / CONF /
SYS — inventory is merged into ПЕРСОНАЖ). After the `CreateMenuButtons` hook
runs, `ixMenu:PopulateTabs` calls `ix.gratua.ApplyTabPages(tabs)`
(order-independent) to adopt the reference set over the plugin tabs:

* **ПЕРСОНАЖ** is the character + inventory merged into one page: the live 3D
  model and equip slots, the rebuilt `ixGratuaInventory` grid (derives from
  `ixInventory`, inheriting the real drag/move/combine/equip and networking)
  wired to the character's actual inventory, and a live health/armour/credits
  readout. Bag windows paint on top while it's active.
* **ИГРОКИ** is a live roster (real players, factions, ping, Steam avatars,
  right-click menu).
* **НАСТРОЙКИ** is wired to `ix.option`, **КОНФИГ** to live server info + the
  `ix.config` admin editor (over the `ixConfigSet` net message).
* **ПОМОЩЬ** lists the real chat commands from `ix.command.list` next to the
  schema key bindings.
* **ЭКИПАЖ** reads the real `ix.crew` backend: live level / XP / depot-fill,
  the three material tiers (`rawMaterials`/`materials`/`hqMaterials`) against
  their capacities, and the real depot contents (the `+/−` stepper marks items
  into `ixCrewItemCart`, withdrawn at the craft station). The orbital-support
  category is wired to `ix.crew:CanCallOrbital` — a support-points pool (derived
  from active cooldowns) plus ability cards showing point cost / cooldown /
  level / leader requirement, with a live status badge and draining cooldown
  bar. The call button *queues* the ability (`ixCrewOrbitalPending`); it is
  deployed from the radial (F1) wheel, which fires `ixCrewOrbitalRequest`. The
  server then has the player throw a beacon and the effect resolves where it
  lands (`OnCrewOrbitalCalled`).

If a real page isn't registered (its plugin is disabled), the matching designed
page is used as a fallback. To turn any other page into its real legacy tab,
set `real = true` on its entry in `PAGES`.

Subpanels are full-screen; `SetSubpanelPos` pins the active page top-left and
slides its neighbours off. Designed pages sit in the reference content box
(`left:486 right:54 top:150 bottom:150`); real pages keep their own layout.

## The Grand Notification

The cinematic mid-top **takeover** for the big beats — quests completed,
level-ups, codex entries, skill unlocks. It's a 1:1 rebuild of the reference
`.gn-*` card: a sweeping top accent band, a glowing medallion (sunburst rays +
ring + the scratched tally "7"), an engraved twin-rule with a centre diamond, a
huge accent headline, a tracked Aurebesh sub-caption, a white title, and a sub
line with accent-highlighted values. Fully animated — the lines rise + fade in
(staggered), the medallion settles, the rules sweep open, the ring glow pulses,
and it drifts up on exit.

A persistent overlay (`ix.gui.gratuaGrand`, like `ix.gui.notices`) owns the
**queue**: cards play one at a time; several queued together form a *batch* and a
row of progress dots appears at the bottom (one per item, the active one lit).

Raise one from the **server** (any system — quests, levelling, codex, skills):

```lua
ix.gratua.SendGrandNotify(client, {
    type  = "quest",                          -- preset: quest | level | codex | skill
    title = "Защита ретранслятора · Сектор Кето",
    sub   = "Награда *1 240 кр* · *+850 XP*", -- *…* renders the value in the accent
})
```

`targets` is a player, a table of players, or `nil` for everyone. A `type` fills
in the accent / headline / Aurebesh caption from `ix.gratua.grandPresets`; any
field passed explicitly (`accent`, `label`, `aurebesh`, `title`, `sub`, `scene`,
`dotLabel`, `duration`) overrides it. The same shape works **client**-side via
`ix.gratua.GrandNotify(data)` (and `ix.gratua.GrandClear()` to dismiss).

Preview it in-game:

```
gratua_grandnotify              -- cycle all four presets (the reference board)
gratua_grandnotify level        -- a single preset
```

Toggles live in **Options → Grand Notifications** (enable + sound).

## Adaptive by design

Nothing is hardcoded to a resolution. All sizes are authored in the reference
`1920x1080` space and converted at draw time:

```lua
ix.gratua.Scale(px)   -- uniform (squares, borders, fonts)
ix.gratua.ScaleW(px)  -- proportional to width
ix.gratua.ScaleH(px)  -- proportional to height
ix.gratua.GetFont(style, px)        -- generated, screen-scaled font
ix.gratua.GetFont("disp", 52)       -- e.g. a 52px display font for this screen
```

Fonts are generated on demand for any style/size and cached, so a resolution
change simply produces new entries at the new scale — there is no fixed font
list to maintain.

**Layout: prefer docking.** Every element is a normal panel, so `Dock`,
`DockMargin` and `DockPadding` are the recommended (and most stable) way to lay
screens out — margins authored in reference px and passed through `Scale*`. The
showcase's main menu and all the key/value rows are built this way; absolute
positioning is reserved for inherently positional overlays (HUD corners, map
nodes, the skill-tree graph).

**Glow** is real font blur: `GetFont(style, px, blurPx)` returns a `blursize`
font that's stacked under the crisp glyphs (`DrawGlowText`), rather than cheap
offset copies.

## Surfaces & texture

Large surfaces are never a flat saturated fill. The standard card is
`GC.DrawSurfacePanel(x, y, w, h, {notch, alpha, ghost, border, borderT,
hot, sel, selColor, glow, worn})` — a surfaceTop→surfaceBot vertical gradient,
a thin accent border, eased hover (`hot`) and a selection double-ring + glow
(`sel`). Header bands are `GC.DrawHeaderBand` (accent ghost gradient + bottom
rule — never a filled bar). Solid accent colour is reserved for small elements:
badges, chips, kbd keys, active tool cells. Supporting motifs:
`GC.DrawHazardStripes` (the dashed bar-edge strip), `GC.DrawPort`
(node in/out/terminal ports with dark halos), `GC.DrawStartChevron`
(the `.gstart`/`.estart` launcher), and node-category accents via
`GC.Cat("spawn"|"flow"|"map"|"player"|"scene"|"none")`.

**Gradient warning:** the engine's `vgui/gradient-u/-d/-l/-r` names refer to
the edge the fade *starts* from — `gradient-d` is opaque at the BOTTOM fading
up. The render lib binds them by intent (`GC.DrawGradient(..., bUp)`), so use
the helpers instead of raw materials.

Interactive elements derive from `EditablePanel` (not `DButton`/`DLabel`) and
handle their own input/draw, so there is no native `"Label"` text to leak — they
render only the kit's custom text.

**Pan/zoom** is `ixGratuaViewport`: mouse-wheel zooms toward the cursor, drag
pans, double-click recentres. Subclasses implement `:LayoutWorld()` (place +
**resize** child panels by the current zoom/pan, so node text scales too via
`GetFontExact`) and `:PaintWorld()` (connectors/decoration behind the children).
The skill tree and galaxy map are both viewports.

## The palette

`ix.gratua.colors` mirrors the CSS `:root` block 1:1 (`red`, `redHot`, `amber`,
`cyan`, `green`, `tx`, `bg`, …). Accent-driven elements (meters, nodes) take a
channel key instead of a colour:

```lua
meter:SetAccent("green") -- "red" | "green" | "cyan" | "amber"
```

## Example

```lua
local panel = parent:Add("ixGratuaPanel")
panel:SetVariant("clipTR")     -- chamfered top-right, .panel fill + border
panel:SetBrackets("bl")        -- L-bracket on the bottom-left corner
panel:SetSize(ix.gratua.ScaleW(430), ix.gratua.ScaleH(150))

local title = panel:Add("ixGratuaLabel")
title:SetPreset("dispGlow")    -- .disp.glow
title:SetTextSize(52)
title:SetText("ПАРАМЕТРЫ")
title:SizeToContents()
```
