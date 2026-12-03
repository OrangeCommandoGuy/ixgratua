# Gra'tua Galaxy Flight (`gratua_travel`)

Two distinct kinds of travel, deliberately built differently:

| | Galaxy flight | Location travel |
|---|---|---|
| **Scope** | Between planets (across the galaxy) | Between places on one planet |
| **Trigger** | Galaxy map on the hub ship | Landing list / `LocationTravel` |
| **Map change?** | **No** — the hub map stays loaded | **Yes** — a real `changelevel` |
| **What moves** | The world around the ship (props spawn/despawn in space) | The whole server (everyone) to a new map |
| **Where allowed** | Only on the configured **hub map** | Only to the **current planet's** locations |

The mental model: the hub map *is* the ship. Galaxy flight never leaves it — instead the
ship "jumps to hyperspace", and when it arrives the destination planet spawns its own
props/entities into space around the ship. Once parked at a planet you can *land* at one of
its locations, and that is the only time the map actually switches.

## The galaxy tree (meta objects)

Registered meta objects in `meta/`, pulled in with `IncludeDir` from `sh_plugin.lua`:

```
PLANET   (meta/sh_planet.lua)        Mandalore — a galaxy-flight destination
 │        (meta/sv_planet.lua)       ...its space props + Arrive()/Depart() live server-side
 └ LOCATION (meta/sh_location.lua)   Keldabe City — a landable place == its own GMod map
```

- **PLANET** — a destination. Shared half carries chart data (position, hyperlanes, stat
  readouts, locations). Server half carries the **space props** and the arrival behaviour.
- **LOCATION** — a landable place bound to a GMod map; travelling to it is a `changelevel`.

## Arrival flow ("stuff spawned in space")

```
ix.spaceFlights:TravelToPlanet(planet)
  → :EnterHyperspace()              -- sets state + fires OnEnterHyperspace (jump effect is the hub map's)
  → current planet :Depart()        -- old space props removed at once (gone for the trip)
  → (wait the travel time — distance-based, see below)
  → :LeaveHyperspace()
  → :SetCurrentPlanet(planet)
  → (1s beat)
  → planet:Arrive()                 -- spawns the planet's space props, then runs OnArrive
```

`PLANET:OnArrive` is the per-planet **"out function"** — it runs the instant the ship drops
out of hyperspace (after the props have spawned) for any bespoke set dressing. Define it in
the galaxy file (see `galaxy/sh_planets.lua`).

## Configuring space props **in-game**

Space props are data (`{model, pos, ang, scale, ...}`) so they're authored live, not just in
code. As an admin, parked at the planet you want to dress, on the hub:

```
/GalaxyEdit            -- respawns this planet's props as physgun-movable objects
/GalaxyPropAdd <model> [skin] -- drops a prop where you're aiming
/GalaxyPropRemove      -- deletes the prop you're aiming at
/GalaxyEditSave        -- snapshots every transform, persists, respawns as final scenery
/GalaxyEditCancel      -- finish without saving
```

A prop's `class` defaults to `prop_dynamic`; `prop_effect` works too (lightweight clientside
scenery). Because `prop_effect`'s visible model is a child the server's scale/skin never reach,
its scale, skin and render bounds are applied client-side (`cl_spaceflights.lua`) off the
networked `ixSpaceProp` marker. There's no warp animation — the scene appears a second after the
ship drops out of hyperspace and is removed the instant it jumps.

Saved scenes live in the database (`ix_galaxy_scenes` + `ix_galaxy_props`, one row per prop)
and **override** the code-defined defaults for that planet. They reload automatically and
re-spawn whenever the ship is parked at that planet on the hub.

`/GalaxyPropAdd` and `/GalaxyPropRemove` used **outside** an edit session write through
immediately. **Inside** a `/GalaxyEdit` session every change is staged: `/GalaxyEditSave`
commits the whole scene (transforms *and* scale/skin/material/colour/bodygroups read back off
the live entities, plus any props spawned from the spawnmenu), and `/GalaxyEditCancel` reloads
the last persisted scene, so a cancelled session leaves nothing behind.

Deleting every prop and saving persists as an **empty** scene — the `ix_galaxy_scenes` row is
what separates "authored and empty" from "never authored, use the `galaxy/` defaults".

## Other commands

```
/GalaxyTravel <planetID>     -- jump the ship to a planet (hub only)
/LocationTravel <locationID> -- land at a location on the current planet (changelevel)
/GalaxyReturn                -- changelevel back to the hub ship
/GalaxyList                  -- list planets + current position
/GalaxyRefuel                -- fill the hyperdrive fuel to maximum
/GalaxyFuel <amount>         -- set the hyperdrive fuel
```

## Hub map & config

The hub map (the ship that hosts galaxy flight) is a plugin variable, not a runtime config —
set `PLUGIN.hubMap` in `sh_plugin.lua` (default `gm_construct`).

Config (Helix config menu → "Galaxy Flight"):

- `spaceFlightStartPlanet` — planet the ship starts at before anyone travels (default `keto`).
- `spaceFlightAdminOnly` — restrict piloting to admins (default `true`).
- `spaceFlightMinTravelTime` — minimum hyperspace time in seconds, regardless of distance (default `4`).
- `spaceFlightTimePerUnit` — seconds of hyperspace per unit of galaxy-chart distance (default `0.02`).
- `spaceFlightMaxFuel` — hyperdrive fuel tank capacity (default `100`).
- `spaceFlightFuelPerUnit` — fuel burned per unit of galaxy-chart distance on a jump (default `0.1`).
- `spaceFlightDistanceScale` — display distance (parsecs) shown per unit of chart distance (default `0.025`).

The destination panel's distance and fuel-cost readouts are computed live from the ship's
current position (`ix.spaceFlights.GetDisplayDistance` / `GetFuelCost`), not authored per
planet — a planet's `SetStats` only supplies the faction and threat rows.

Stats are addressed by a semantic **key**, never by their display text:

```lua
mandalore:SetStats({
	{"distance", "—",           "cyan"},
	{"faction",  "МАНДАЛОРЦЫ",  "red"},
	{"threat",   "НИЗКАЯ",      "green"},
	{"cost",     "—",           "cyan"}
})

mandalore:GetStat("faction")   --> "МАНДАЛОРЦЫ", "red"
```

Readers used to match the authored label string (`row[1] == "ФРАКЦИЯ"`), so a planet worded
differently silently dropped those rows from the transfer board. Row labels come from phrase
keys on the client; only the values are authored content.

## Travel time

Hyperspace time is **distance-based**: `max(spaceFlightMinTravelTime, distance × spaceFlightTimePerUnit)`,
where distance is the galaxy-chart distance (`SetMapPos`) between the planet you're leaving and
your destination — so nearer planets are quicker, and every jump takes at least the minimum.
The first jump (no origin yet) uses the minimum. A planet can opt out with a fixed override via
`PLANET:SetTravelTime(seconds)` in its galaxy definition.

## Fuel

The ship has a persistent hyperdrive fuel tank. A jump burns
`ceil(distance × spaceFlightFuelPerUnit)` fuel and is refused (`sfNoFuel`) if the tank can't
cover it. Fuel is **server-authoritative**: persisted via `ix.data` (ignore-map, like the
current planet) and **networked to clients** (broadcast on change + replied to each client's
load-time sync), so `ix.spaceFlights.GetFuel()` is valid on both realms. The galaxy map shows
a live gauge (current / max) and the destination's fuel cost (red when unaffordable).

Server API: `ix.spaceFlights:SetFuel(n)` / `:AddFuel(n)` / `:ConsumeFuel(n)`; shared reads
`GetFuel()`, `GetMaxFuel()`, `HasFuel(n)`, `GetFuelCost(from, to)`. Wire a refuel station to
`:AddFuel`. The `OnSpaceFuelChanged` hook fires on every change.

## Plugin layout

Domain folders, included explicitly from `sh_plugin.lua` in dependency order (Helix only
auto-includes `derma/`, `languages/` and `entities/`):

```
spacetravel/  galaxy flight core (ix.spaceFlights), the space-prop editor,
              and the database store (ix.spaceFlights.store)
meta/         planet + location metaobjects
galaxy/       destination definitions
locations/    transfer zones + the muster-to-jump transfer flow (ix.transfer)
```

`sh_commands.lua` (plugin root) holds the chat commands over both systems.

## Persistence

Everything durable is in the database via the Helix `mysql` query builder, created in
`PLUGIN:DatabaseConnected()` (`spacetravel/sv_galaxystore.lua`):

| Table | Row | Notes |
|---|---|---|
| `ix_galaxy_scenes` | one per authored planet | presence marks the props table authoritative for that planet |
| `ix_galaxy_props` | one per space prop | `posX/Y/Z`, `angP/Y/R`, `scale`, `skin`, `solid`, `material`, `colorR/G/B/A` (-1 = unset) and a `bodygroups` JSON column; `sortOrder` keeps authored order |
| `ix_galaxy_zones` | one per (map, location) | transfer-zone corners, loaded scoped to the current map |
| `ix_galaxy_state` | exactly one (`id = "ship"`) | parked planet + hyperdrive fuel, cross-map |

Props carry a stable `id` that the spawned entity mirrors as `ent.ixSpacePropID`, so deleting
one prop never disturbs the others' rows.

The old `ix.data` keys (`ixSpaceFlightsProps`, `transferZones`, `ixSpaceFlightsCurrentPlanet`,
`ixSpaceFlightsFuel`) are imported automatically and then cleared — the cleared key *is* the
migration marker, so each runs exactly once and an emptied scene is never resurrected from the
old file. Props and ship state migrate on the first boot after the update; `transferZones` was
stored per map, so each map's zones migrate the first time the server loads that map.

Because the store loads asynchronously (mysqloo) while the map's entities appear on
`InitPostEntity`, the scene spawns on whichever lands second (`RestoreOnMapLoad` is idempotent).

## Transfer zones

A transfer zone is an axis-aligned box on the current map bound to a destination location.
Zones are authored **in-game** (Helix area-editor style), persisted per map via `ix.data`
and mirrored to clients:

```
/TransferZone <locationID>        -- LMB sets corner one, LMB again saves, RMB cancels
/TransferZoneMain                 -- the map's main zone (destination resolved live, see below)
/TransferZoneRemove <locationID>
/TransferZoneList
```

### The main zone

`/TransferZoneMain` authors one zone per map whose destination is **not fixed** — it is
whichever way you are not currently facing:

| Standing on | USE sends the muster to |
|---|---|
| the hub ship | the parked planet's landing site (`PLANET:GetMainLocation()`) |
| anywhere else | back to the hub |

So the same dropship bay is "board the ship" planetside and "make planetfall" aboard, without
re-authoring it every time the ship moves. It is stored under the sentinel id `@main` (no
registered location id can contain `@`) and resolved at USE time by
`ix.transfer.ResolveMain()` — shared, so the HUD hint always names the place the server will
actually send you. Parked at a planet with no landing site, the hint reads "no destination"
and USE refuses rather than opening an empty board.

A planet's landing site defaults to its **first registered location**; mark a different one
with `LOCATION:SetMain(true)`. Where a specific `/TransferZone` overlaps the main zone, the
specific one wins — `GetZoneAt` never lets table order decide where you end up.

Remove it with `/TransferZoneRemove @main`.

While editing, every zone on the map renders as a wireframe box with its location id, plus a
pulsing preview of the box being drawn. Zone editing is CAMI-gated
(`Helix - Manage Location Transfers`). A HUD hint (`[E] ПЕРЕБРОСКА · <name>`) shows while
standing inside a zone.

## Location transfer (muster-to-jump)

The board is **zone-scoped** — it never opens for the whole server (unless the session has
no zone at all, the legacy GM fallback):

- entering the zone of a **running** session opens the board (once per entry),
- pressing **USE (E) inside a zone** opens it — or **initiates** a session toward the
  zone's location when none is running. Anyone may initiate if BOTH hold: the
  `allowLocationTransfer` config is on AND the location is not flagged
  `LOCATION:SetGMOnly(true)`. Otherwise USE answers "GM only".

Two server-checked gates arm the jump: **everyone in the transfer zone** (zone-less
sessions treat this as met) and **a majority AGREE vote** (`floor(n/2)+1`). Zone containment
is padded (a few units outward, generously downward) so floor-traced boxes don't flicker.

**Dead players are not on the muster roster** — they can neither block the zone gate nor
count toward the majority, matching the landing-zone check. A vote cast while dead is still
recorded and counts the moment they respawn, and the changelevel takes them along regardless.

If the jump itself is refused at the last moment (`sfZoneNotClear`, `sfWrongPlanet`, …) the
votes are dropped along with the spool: the gates would otherwise still be met, and the next
tick would re-spool straight back into the same refusal forever.

Destinations are bounded to the parked planet (the hub is always reachable). A location
flagged `LOCATION:SetMultiDimensional(true)` bypasses that bound — reachable from anywhere;
leaving it follows the normal rules.

Authority (CAMI is used only here and for zone editing):

- **player sessions** (USE-initiated) are vote-resolved — the 3.6s spool auto-starts when
  both gates are met, aborts if either breaks, and any voter can press ABORT;
- **GM sessions** (`/LocationTransfer <id>`, or `ix.transfer.Start(loc, {gm = true})`) put
  ENGAGE/ABORT behind the `Helix - Manage Location Transfers` privilege.

The CANCEL button kills the session and works for everyone; the board plays a reverse
cascade (leave sequence) on any close. ESC closes the board locally (session continues) —
re-pressing USE in the zone reopens it. When the jump is approved (spool completes), every
player gets the loading screen (`ix.loading`) to cover the changelevel.
Hooks: `OnLocationTransferStarted` / `OnLocationTransferJump`.

The board's key art comes from `LOCATION:SetRender(image, {scale, offX, offY})` — a material
path or an http(s) URL (rendered like a codex banner, same offset semantics).

## The hub location

The hub ship is itself a planet-less LOCATION registered by default: id `hub`,
"Agressor-class Cruiser", `type = "ship"`, map resolving to `PLUGIN.hubMap`. It never appears
on a planet's landing list, and travelling to it (including via the transfer board) routes
through the return-to-hub path. Give it key art with `SetRender` in `sh_plugin.lua`.

## Landing zone (prefab)

A location may gate landing on the whole crew being gathered in a zone (the dropship bay),
since the drop is a server-wide changelevel: `LOCATION:SetLandingZone(pos, radius)` (see the
commented example in `galaxy/sh_planets.lua`). `TravelToLocation` then refuses with
`sfZoneNotClear` unless `ix.spaceFlights.IsEveryoneInLandingZone(pos, radius)` passes
(`GetPlayersOutsideZone(pos, radius)` lists who's outside). Pass `opts.zone = {pos, radius}`
to gate a one-off landing without a per-location zone.

Landing sites (a planet's locations) are drawn on the galaxy chart as small **non-clickable**
markers next to their planet — you plot a course to the planet, the sites are informational
(prefab in `derma/cl_mapchart.lua`).

## Security (CAMI)

Registered in `sh_plugin.lua`, all `MinAccess = "admin"`:

* **`Helix - Pilot Galaxy Flights`** — gates the nav-terminal travel
  receivers via `ix.spaceFlights.CanPlayerTravel` while the
  `spaceFlightAdminOnly` config is on (a `CanPlayerUseGalaxyFlight` hook
  return still overrides either way; server/console-initiated travel always
  passes).
* **`Helix - Manage Location Transfers`** — manual ENGAGE/ABORT authority on
  the transfer board and the roster's lead flag. With no privilege holder
  online the vote itself resolves the jump (the `leadsOnline` state field).
* **`Helix - Manage Galaxy Props`** — physgun pickup of editable space props
  (`ent.ixSpacePropEditable`) during a `/GalaxyEdit` session.

All `/Galaxy*` and `/LocationTransfer*` commands are `adminOnly`, which Helix
itself gates through per-command CAMI privileges. Player-facing receivers
validate: transfer votes are session+zone scoped, travel requests re-check
`CanPlayerTravel` server-side.

## Extending

- **Add destinations:** drop a `sh_*.lua` into `galaxy/` and call
  `ix.spaceFlights:RegisterPlanet / :RegisterLocation`.
- **Open piloting to a Pilot class:** override the `CanPlayerUseGalaxyFlight(client, planet)`
  hook (or turn off `spaceFlightAdminOnly`).
- **Hyperspace jump effect:** the effect lives on the hub map and is triggered server-side from
  `EnterHyperspace` / `LeaveHyperspace` (the example fires `hyper_on` / `hyper_off` map buttons).
  The `OnEnterHyperspace` / `OnLeaveHyperspace` hooks and the `ixInHyperspace` netvar are
  available for any extra effects.
- **React to travel:** hooks `OnEnterHyperspace`, `OnLeaveHyperspace`,
  `OnGalaxyFlightStarted/Finished`, `OnPlanetArrived/Departed`, `OnLocationTravelStarted`,
  `PreLocationChangelevel`, `PreReturnToHub`.
