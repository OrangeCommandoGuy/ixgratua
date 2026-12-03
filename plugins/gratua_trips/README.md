# gratua_trips

A registered-config system for **trips** — client-experienced visual effects
(hallucinations, sensory overlays, drug/vision states) built from **Derma
panels**, `RenderScreenspaceEffects` and `PostDrawOpaqueRenderables`, started and
stopped **server-side** on a player.

Structurally it mirrors `gratua_charclasses`: an `ix.meta.trip` metatable
(`meta/sh_trip.lua`), an `ix.trip` registry that instances it (`libs/sh_trip.lua`),
and one **`trips/sh_<id>.lua`** file per trip whose filename is its `uniqueID`.
The one thing it adds over charclasses is first-class support for declaring a
**Derma panel inside that single shared file** without realm boilerplate — see
`TRIP:RegisterPanel` below.

## A trip lives in one shared file

`trips/sh_<id>.lua` is loaded into **both realms**. It holds the shared
definition, the server-side gameplay hooks, the client-side render hooks and its
Derma overlay together. The realm split is handled two ways, both shown in
`sh_spice.lua`:

* **The register func** — `TRIP:RegisterPanel(name, PANEL, base)` registers a
  `vgui` panel on the client and is a **no-op on the server** (where `vgui`
  doesn't exist). You can call it at file scope with no `if (CLIENT)` guard; it
  also records `TRIP.panel = name` so the panel is auto-spawned/removed with the
  trip. `base` defaults to `"EditablePanel"`.
* **`if (CLIENT)` checks** — for raw client-only asset creation
  (`surface.CreateFont`, `Material`) that isn't wrapped by a helper. The render
  methods themselves (`Paint`/`RenderScreenspaceEffects`/`PostDrawOpaque`/`Think`)
  are only ever *called* on the client by the pump, so their bodies need no
  guard — only defining them is realm-neutral.

## Definition fields (`ix.meta.trip`)

| Field | Default | Purpose |
| --- | --- | --- |
| `nameKey` / `name` | `""` | Display name (`GetName(client)` prefers the lang key) |
| `descriptionKey` / `description` | `""` | Display description |
| `duration` | `15` | Seconds; `0`/`false` = runs until stopped |
| `thinkRate` | `0` | Server tick interval for `OnThink`; `0` disables it |
| `panel` | `false` | `vgui` class auto-created client-side while active (set for you by `RegisterPanel`) |
| `camera` | `false` | Declarative virtual-camera effect (see below), blended in on start and reset on end |
| `startSound` / `endSound` | `""` | Played client-side on start/end |

## Callbacks

Every callback receives an **activation record** `info`
(`{id, startTime, endTime, data = {}, panel}`) so per-activation state lives on
`info.data`, never on the shared def (trips can stack). Helpers:
`TRIP:GetProgress(info)` → `0..1` across the duration, `TRIP:GetElapsed(info)` →
seconds since start.

| Callback | Realm | When |
| --- | --- | --- |
| `TRIP:OnStart(client, info)` | server **and** client | trip begins (once per realm — branch on `SERVER`/`CLIENT`) |
| `TRIP:OnEnd(client, info)` | server **and** client | trip ends / expires / cleared |
| `TRIP:OnThink(client, info)` | server | every `thinkRate` seconds while active |
| `TRIP:Paint(w, h, info)` | client | `HUDPaint` 2D overlay |
| `TRIP:RenderScreenspaceEffects(info)` | client | post-process (`DrawColorModify`, `DrawMotionBlur`, …) |
| `TRIP:PostDrawOpaque(info, …)` | client | opaque world pass (`render.DrawSprite`, …) |
| `TRIP:Think(info)` | client | every client frame while active |

A Derma `TRIP.panel` panel may implement `PANEL:SetTrip(def, info)` to receive
the def + activation record when it is created, then animate from
`def:GetProgress(info)` in its own `Paint`.

## Camera effects

A trip can declare a `TRIP.camera` spec — a virtual-camera shot handed to
`gratua_camera`'s capture system (`ix.capture`). It **blends in** on trip start
and, because the client pump calls `ix.capture:Stop` on trip end, **blends out
and resets to the gameplay camera** automatically. Guard the spec in
`if (CLIENT)` since it holds `Vector` waypoints and is client-only.

```lua
TRIP.camera = {
    mode      = "path",                         -- "path" | "orbit" | "angle" | "fixed"
    target    = "self",                         -- "self" → LocalPlayer, an entity, or a function → entity
    bone      = "ValveBiped.Bip01_Head1",       -- focus this bone (falls back to OBB centre)
    pathLocal = true,                           -- waypoints are in the target's local space (path rides them)
    loop      = true,
    pathTime  = 16,                             -- seconds per full traversal
    fov       = 62,
    blendIn   = 1.6, blendOut = 2,              -- seconds
    priority  = 2,                              -- higher wins; killcams/dialogue/cinematics outrank it
    posSettle = 0.5, aimSettle = 0.4,           -- damping (seconds to settle)
    parallax  = 0.4,                            -- subtle mouse parallax
    path = { Vector(64, 42, 58), Vector(-58, 66, 66), Vector(-78, -46, 50), Vector(52, -70, 72) },
}
```

The `bacta` trip uses this for a slow head-focused orbit ("floating in the
tank"). The underlying camera capabilities — bone focus, the local-space `path`
mode (Catmull-Rom), and `ix.capture.cam:Path` — live in `gratua_camera`; trips
just supply a spec. If `gratua_camera` is absent the field is ignored.

## Driving trips

**Server** (authoritative), on a `Player`:

```lua
client:StartTrip("spice")          -- default duration
client:StartTrip("spice", 40)      -- explicit seconds, 0 = indefinite
client:StopTrip("spice")
client:StopAllTrips()
client:IsOnTrip("spice")           -- shared read (server + owning client)
client:GetActiveTrips()
```

Timed trips end themselves via a server timer; the client also self-expires as a
fallback. Trips are cleared on death and disconnect.

**Admin commands** (`sh_commands.lua`):

* `/TripStart <player> <tripID> [duration]`
* `/TripStop <player> [tripID]` — one trip, or all if omitted
* `/Trips` — list the registry

**Client preview** (authoring/testing, purely local — no server):

* `ix_trip_preview <tripID> [duration]`
* `ix_trip_stop [tripID]`

## Adding a trip

1. Create `trips/sh_<id>.lua`; `<id>` becomes the `uniqueID`.
2. `local TRIP = TRIP`, set `nameKey`/`descriptionKey` (phrases in `languages/`),
   `duration`, and any sounds.
3. Put server gameplay in `OnStart`/`OnEnd`/`OnThink` (guard client-only bits
   with `if (CLIENT) then return end`).
4. Add client visuals via the render methods and/or a Derma panel registered
   with `TRIP:RegisterPanel(...)`.

## Layout

| Path | Purpose |
| --- | --- |
| `meta/sh_trip.lua` | `ix.meta.trip` metatable: fields, getters, `GetProgress`, `RegisterPanel`, callback stubs |
| `libs/sh_trip.lua` | `ix.trip` registry: `Register`/`Get`/`LoadFromDir`, timer-id helpers |
| `sh_commands.lua` | `/TripStart`, `/TripStop`, `/Trips` |
| `meta/sv_player.lua` | `Player:StartTrip/StopTrip/StopAllTrips` (timers + `netstream`) |
| `meta/sh_player.lua` | `Player:IsOnTrip/GetActiveTrips` (shared reads) |
| `cl_plugin.lua` | client active-trip store, `netstream` receivers, HUD/screenspace/world/think pump, preview concommands |
| `sv_hooks.lua` | log types, death/disconnect cleanup |
| `trips/sh_<id>.lua` | trip definitions (`sh_spice.lua` full overlay, `sh_bacta.lua` `OnThink` heal + `camera` orbit) |
| `languages/` | English/Russian phrases |

The shared registry logic is covered headless by `tools/trip_runtime_test.lua`
(`verify.sh trip`).
