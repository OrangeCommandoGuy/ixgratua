# Gra'tua Placement API

Ghost-preview placement sessions. A plugin registers *what* may be placed; the
player positions a translucent clientside model in-world; the server re-validates
and spawns. Loads under a single `!` so plugins that register placements
(`gratua_crew` structures) come after it.

## Registering

```lua
ix.placement.Register("crewStructure:craftingStation", {
	class = "ix_crafting_station",              -- what the SERVER spawns
	model = "models/.../misc_panel_1.mdl",      -- what the ghost shows
	capabilities = {rotate = true, snap = true, collision = true, axis = true},
	maxDistance = 400,
	CanStart   = function(client, context) end,             -- gate opening a session
	OnValidate = function(client, pos, ang, state, ctx) end, -- gate committing
	OnPlace    = function(client, pos, ang, state, ctx) end, -- spawn it yourself
})
```

Omit `OnPlace` and the API spawns `class` at `pos`/`ang` itself.

Start a session server-side: `ix.placement:Begin(client, id, context)`.

## The registered def is a metaobject

`ix.placement.Register` validates the raw table, then hands back a live instance
with `ix.meta.placement` behind it — `ix.placement.Get(id)` returns that same
instance. The lib keeps only the registry, the capability catalogue, validation
and the stateless helpers; everything that answers a question *about one
definition* is a method on it:

```lua
local def = ix.placement.Get("crewStructure:craftingStation")

def:IsCapable("scale")            -- capability gate
def:ClampScale(v)  def:ClampAxis(v)
def:StepIndex()                   -- rotation step -> index into ROTATION_STEPS
def:WithinRange(from, pos)        -- reach check, spherical
def:ValidateSurface(trace)        -- shared surface gate: boolean, optional phrase key
def:ValidateGround(pos, ang, scale, context, filter)
def:NewState()                    -- a fresh, def-legal state table
def:SanitizeState(state)          -- the security boundary on a client packet
def:ResolveModel(context)         -- def.GetModel(context) or def.model
def:CanStartFor(client, context)  -- wraps def.CanStart
def:Validate(client, pos, ang, state, context)
def:Place(client, pos, ang, state, context)   -- returns entity, bHandled
```

Tunables (`maxDistance`, `scaleMin`, `scaleMax`, `axisStep`, `axisLimit`) are
metatable defaults, so a def only names the ones it changes. `model` is
deliberately **not** defaulted — `nil` means "no static model", and a def with a
`GetModel` callback needs no `model` at all.

`OnPlace` normally returns the entity it spawned. Return **`true`** instead for a
placement that spawns nothing — the commit counts as a success and no
`OnEntityPlaced` is fired, because nothing was placed. `gratua_sithelper` uses
this: its commit moves the player and starts an act.

## Client-side def hooks

Three optional callbacks run in the **client** realm, so a def can own its ghost
rather than settle for a static model:

* `GetModel(context)` — the model the ghost is built from (`def.model` is the
  fallback). A def whose model is only known per-session needs no `model` at all.
* `OnGhostCreated(ghost, context)` — the ghost has just been created; dress it
  (sequence, bodygroups, skin, render bounds).
* `OnGhostThink(ghost, state, trace, context)` — runs every frame **after** the
  API has positioned the ghost and decided `state.bValid`, so a def can veto a
  spot the API has no way to judge: set `state.bValid = false` and
  `state.invalidReason = "<phrase key>"`. The tint, the HUD banner and `[LMB]`
  all read the same `bValid`, so a def veto cannot be clicked through.

A veto is a courtesy to the player, never a security boundary — the server still
re-checks on commit.

## The ghost

With the shader pack mounted the ghost draws itself through
`ix.shader.DrawGhost` from its own `RenderOverride`: a solid blueprint
(opacity 0.9) lit by a view-relative key light, a hairline grid in the model's
own frame, a stencil outline ring a constant few pixels wide, a contact seam
where the surface meets world geometry, and a hatched x-ray fill for whatever
the world hides, so a ghost half inside a wall shows exactly which half.
Validity is the palette: schema cyan (`ghost.valid`) for a spot that will take
it, schema red with a pulse (`ghost.invalid`) for one that will not - a def
veto through `OnGhostThink` reads like any other rejection. Four laser beams
trace the OBB footprint on the resting plane and a drop line runs down to the
surface hit point once the ghost is lifted off it. Without the pack the ghost
falls back to the plain translucent tint.

## Capabilities

Everything adjustable is **opt-in** — a crew structure wants rotate + snap but
must never be scaled, an admin prop tool wants the lot:

`rotate` · `pitch` · `roll` · `axis` · `scale` · `snap` · `collision` · `continuous`

A def naming none gets `rotate + snap + collision`. `def:SanitizeState(state)`
strips anything the def did not permit *before* the server acts on it, so a
capability that is off cannot be re-enabled from the client.

## Controls

`[LMB]` place · `[RMB/Q]` cancel · `[SHIFT+LMB]` keep placing (`continuous`) ·
`[SCROLL]` rotate · `[R]` rotation axis · `[SHIFT+R]` step · `[ALT+R]` reset ·
`[E/C]` nudge · `[SHIFT+E]` nudge axis · `[ALT+C]` reset offsets ·
`[+/-]` scale · `[T]` surface snap · `[MMB]` collision check · `[9]` hide help

Non-movement binds are swallowed while a ghost is live.

A session almost always opens **on a click** — a menu entry, a wheel segment — and
the button that opened it is usually still down when the ghost appears a round trip
later. The edge record is only advanced while a session is live, so it had no idea
that button was already held and read it as a fresh press: the placement committed
on its first frame, wherever the crosshair happened to point. Opening a session now
**seeds the record from live input**, so a held button has to be released before it
can place anything. The same seeding runs every frame a menu is over the top, or
closing that menu on a held button would hand the loop the very phantom press this
prevents.

## Security contract

The client never names the entity class it wants. `ixPlacementCommit` carries a
position, an angle and a state blob; the server reads the class out of its own
registry against the session it granted, then checks, in order:

1. a session exists and its def is still registered,
2. `pos`/`ang` are really a vector and an angle,
3. `util.IsInWorld(pos)` and the position is within the def's `maxDistance` of
   `client:GetShootPos()`,
4. brush visibility and solid origin traces do not stop more than 64u short of
   the target; the solid trace extends 4u past the origin so a surface exactly
   at the endpoint cannot escape classification,
5. every surface those traces hit and the server's own `client:GetEyeTrace()`
   pass the definition's `ValidateSurface`; sky, start-solid, all-solid and
   unusable target hits are rejected,
6. the model's bottom reference has ground contact, using the scale already
   clamped by `SanitizeState`, unless the definition explicitly opts out,
7. the def's own `OnValidate`.

An eye-to-origin ray may legitimately miss the resting surface when the model's
origin is lifted by its model minimum. Such a miss is not itself a rejection:
the independently traced server eye target still has to be a permitted surface,
and the final model position independently needs ground contact. Grounded dynamic
definitions must make `GetModel(context)` usable in both realms; the exempt
player-animation definition retains its client-only model callback.

The wire format is unchanged and carries no surface normal or surface permission
flags. Client preview hooks and snap/collision toggles cannot override the
surface gate. The client hook can still veto an otherwise legal placement.

These are surface-selection and visibility gates, not a full server-side
reconstruction of the ghost's rotated model hull. Definitions still own their
additional overlap and final-transform rules through `OnValidate`. The server
checks its current eye trace at commit time; turning to another surface before
the packet is handled can reject a previously legal preview.

The exact spot stays the player's choice — as in any build tool — but it is
bounded on every axis the server can bound it on. Contrast the addon this was
modelled on, whose spawn receiver takes a client-supplied class string and
position with no validation at all.

## Rotation

A def opens the session however it likes: **`rotationYaw`** is the yaw a fresh state
starts on, and **`rotationStep`** the scroll step it starts with (one of
`ROTATION_STEPS`; anything else is rejected at registration rather than silently
falling back to 45). Both matter more than they look — a ghost is built from the
player's **eye yaw**, so at yaw 0 it always presents its *back*, and every def used
to open on the coarsest-but-one 45 degree step. `gratua_sithelper` sets
`rotationYaw = 185` so the pose faces the player the way its preview card showed it.

`SanitizeState` only takes the client's yaw when the client actually sent one, so a
def-authored opening yaw is not read away as "the player asked for zero".

Crew structures use a fixed **5-degree** scroll step. Their builder input profile
reserves `R` for construction/demolition mode instead of cycling rotation steps.

## Ground contact

`requireGround` defaults to `true` on the placement metatable and accepts only a
boolean authored value. The preview, server commit and direct `def:Place` calls
reject unsupported final positions with `placementNoGround`; they do not silently
move the player's selected position with `DropToFloor`. Direct crew placement
performs the same check before spawning, spending resources or saving a row.

The contact reference is `pos + ang:Up() * (HullMin.z * scale)`, using the resolved
model's bounds. A short vertical solid trace must find a floor or gentle slope
within one Source unit of that point. Missing model bounds, non-finite transforms,
no-hit, sky and solid-start traces fail closed. This checks the bottom reference,
not every foot, the full collision hull or a chain of supporting entities.

The preview lifts grounded models by their unscaled `GetModelBounds` minimum
multiplied by the selected scale, rather than relying on collision bounds to
change when the model is resized. Nudges, disabled snap/collision checks, wire
flags and custom ghost callbacks cannot waive the ground requirement.

`gratua_sithelper` explicitly sets `requireGround = false`: player animations can
retain elevated offsets and their existing animated ghost positioning. The
exemption belongs to the server's definition, never to a client packet.

## Surface permissions

Definitions are **floor-only by default**, regardless of their capabilities.
Both optional definition fields must be booleans:

```lua
ix.placement.Register("wallFixture", {
	class = "prop_physics",
	model = "models/props_lab/monitor01b.mdl",
	allowWalls = true,
	allowCeilings = false
})
```

`allowWalls = true` and `allowCeilings = true` are independent opt-ins; one does
not enable the other. Omitted fields resolve to `false` on the placement
metatable. Put the same metadata in both realms, as with all placement
registrations. Non-boolean values are rejected at registration.

These flags permit the aimed-at surface; they do not waive `requireGround`.
A wall or ceiling target alone cannot authorize a floating structure.

Surface classification uses the normalized **hit normal**, not the ghost's
rotation: `normal.z >= ix.placement.FLOOR_NORMAL_Z` (`0.7`) is a floor or gentle
ramp; `normal.z <= -0.7` is a ceiling; values between those thresholds are walls
or steep slopes. Floors stay allowed with either opt-in. No-hit, sky,
start-solid, all-solid, missing/zero and non-finite normals fail closed even if
both opt-ins are enabled.

The same `def:ValidateSurface(trace)` gate decides preview validity and server
acceptance. An invalid preview gets the red tint, a localized reason and cannot
send a commit. Losing the hit clears previously valid preview state. Turning
surface snap or collision checks off does not change surface permissions, and
`OnGhostThink` can veto a legal preview but cannot make an API rejection valid.

## Surface orientation

Orientation is rebuilt from the surface every frame (`normal:Angle()` rotated
`-90` about its own right, so the model's up follows the normal) and the user's
yaw/pitch/roll are applied on top in a fixed order. Nothing accumulates across
frames, so repeated nudges cannot drift the orientation the way composing euler
deltas does — and it needs no quaternion library.

## Tests

`bash .agents/skills/gratua-dev/verify.sh placement` covers the registry, capability
gating, surface permissions, ground contact and wire-state sanitiser.

The runner's `runtime` mode also executes the shipped server receiver and client
ghost/input hooks over a mocked engine, including a preview-to-server commit:

```text
lua5.3 tools/placement_test.lua <transpiled-directory> runtime
```

Besides `p_sh_placement.lua` and `p_meta_placement.lua`, that mode needs the
transpiled client/server libs named `p_cl_placement.lua` and `p_sv_placement.lua`.
It covers default rejections, independent wall/ceiling opt-ins, hostile flags and
normals, hook veto/re-enable attempts, stale no-hit previews, lifted origins,
grounded transforms, scaled and dynamic-model ghosts, floating nudges and crafted
commits, direct placement bypasses and the player-animation exemption. Native
trace geometry and rendering still require an in-game check.
