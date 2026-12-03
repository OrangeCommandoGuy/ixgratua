# Gra'tua Sit Helper — pose picker

A **pose** wedge on the hand wheel (`F1`). Every act Helix has registered for your
model is bucketed into categories, browsed as **cards with a live animated preview
of your own character**, and the one you pick starts a **placement session**: a
translucent copy of you, already in the pose, that you position and turn in-world.
Commit and the server moves you there, faces you the way the ghost faced, and runs
the act's own `/Act<Name>` command.

Nothing here re-implements acts. It is a picker and a positioner in front of
Helix's `ix.act` and the schema's `ix.placement`.

## The path a pose takes

1. **Wheel.** `CreateWheelOptions` adds one segment, `pose`, whose flyout lists the
   categories that actually have something in them for your model, each with its
   entry count. Picking one (or clicking the wedge itself) closes the wheel and
   opens the browser.
2. **Browser** (`ixPoseBrowser`). A category rail, a search box that matches both
   the readable label and the raw act name (`sitwall`), and a grid of cards. Each
   card runs an `ixPosePreview` — a `DModelPanel` playing that exact sequence on
   **your** model, skin, bodygroups and submaterials, framed from the sequence's own
   bounding box (see below) and turned `PREVIEW_YAW` (5°) off dead-on.
3. **Request.** Clicking a card sends `ixPoseBegin` with an act name and a variant.
   Nothing else — the client never names a position, an entity or a sequence.
   **Right-click** instead and the pose starts where you already stand: no ghost, no
   session, nothing to validate a position for and nowhere to come back from.
4. **Ghost.** The server validates and opens a placement session; the client builds
   the ghost from `LocalPlayer():GetModel()` and holds it on the act's main
   sequence, advancing the cycle by hand so dances read as dances.
5. **Commit.** `[LMB]` → the server re-validates everything, remembers where you were
   standing, then `SetPos` + `SetEyeAngles` + `ix.command.Run(client, "Act<Name>",
   {variant})`.
6. **Return.** **Jump** exits the act, as it always did — and puts you back exactly
   where you picked the pose from. A pose is a short trip, not a teleport.

## Categories

`libs/sh_pose.lua` holds the authored map: an ordered list of categories, each
naming the acts that belong to it. Acts are **discovered**, not listed — the
catalogue is built from `ix.act.stored` at the moment the wheel opens, so Helix's
own acts, `act_changes.lua`'s and anything a future plugin registers all appear.
An act no category claims lands in **other**, which is why nothing can silently
vanish; a category with no entries for your model is dropped rather than shown
empty.

Every variant is its own card (`Sit 1` … `Sit 8`), because choosing the sitting
pose you can see is the entire point of the previews.

Labels come from `poseAct<ActName>` phrases in both language files. An act with no
phrase falls back to `ix.pose.Label`, which just makes the identifier readable
(`SitWall` → `Sit Wall`) — a new act shows up named rather than not at all.

## Placement definition

The def is deliberately narrow (`ix.pose.BaseDefinition`):

* `rotate` — scroll to turn the pose. Yaw only.
* `axis` — `[E/C]` nudges, and the API's first axis is **Z**, so the default nudge
  is height. Bounded by `AXIS_LIMIT` (32) and by the contact rule below, which is
  what stops it becoming flight.
* **no `snap`** — a pose must stay upright, so the ghost never takes the surface
  normal. Sitting on a ramp sits you *on* the ramp, not tilted into it.
* **no `collision`** — deliberately. The API's test rejects the whole spot if *any*
  of eight OBB corners touches anything, which is exactly the punishing behaviour a
  pose must not have; `OnGhostThink` judges by volume instead (below).
* **no `scale`, no `continuous`** — and `ix.placement.SanitizeState` strips exactly
  what the def did not permit, so a crafted commit packet cannot re-enable any of
  them or exceed `AXIS_LIMIT`.

`OnPlace` returns `true` rather than an entity: nothing is spawned, so no
`OnEntityPlaced` fires (see the placement API README).

## Clipping is a volume, not a yes/no

A pose resting flush against a crate has corners inside it, and refusing that made
half the map unusable. So the question is not *does anything touch* but *how much of
you is inside*: `ix.pose.SampleOffsets` lays a 3x3x5 grid through the player's own
hull (inset by `SAMPLE_INSET` so resting on a floor is not counted as being in it),
`util.PointContents` asks the world about each point, and the spot is refused only
once **more than `PENETRATION_LIMIT` (half)** of the hull is in solid world.

Height comes with the matching rule: the pose must **rest against something**.
`ix.pose.HasContact` grows the hull by `CONTACT_REACH` and takes one zero-length
hull trace — ground, wall, ceiling or prop all count, other players do not. Nudge
up past a step's worth of air and the ghost goes red. That is the whole of the
anti-flight rule; there is no "must be level ground" requirement any more, so
leaning against a wall or sitting on a slope is fine.

Both run on the client through `OnGhostThink` (throttled, so the ghost reddens
before you click) and again on the server at commit, from the same shared functions.

## Framing a preview

A pose's shape is nothing like the model's. `Entity:GetRenderBounds` cannot tell you
that: measured live, a *sitting* sequence still reports the standing model's
`z = 71.09` and its full y width, because the render box is a **union** — so framing
off it boxes every pose the same, and drifts with whatever the entity last did.
`Entity:GetSequenceInfo(seq).bbmin/bbmax` carries the sequence's **own** box
(`gratua_female_sit01` → `z -2.4 … 51.0`, `gratua_female_injured` → `z -3.6 … 18.6`), is
correct the instant the sequence is set, and needs no draw first. `GetModelBounds`
is the fallback if a sequence has no usable box.

The camera distance is then **solved from the lens** — `(size / 2) / tan(fov / 2)`,
times a small margin — instead of guessed as an offset, so a prone pose and a
standing one fill the same card.

### The card and the ghost agree by construction

`ix.pose.VIEW_YAW` (5°) is where the card's camera sits, measured from dead-front.
A placement ghost is built from the player's **eye yaw**, so at yaw 0 it faces
*away* — its back to you, nothing like the card. The def therefore opens at
`rotationYaw = 180 + VIEW_YAW`: 180 turns its front to you, and the remaining 5°
makes the aspect in-world the one the card showed. One constant feeds both, and the
suite asserts the relation, so they cannot drift apart again.

`rotationStep` opens at **5°** rather than the API's default 45°, because a pose is
aimed, not snapped to a grid.

## The ghost is the authority

What you positioned is what you get — the commit does not trust the engine to have
caught up. Two things break that on their own:

* **The act records the wrong angle.** `ix.act`'s command captures its render angle
  from `client:GetAngles()`, which is the player's own **look** yaw and has nothing
  to do with where the ghost was turned. Setting the player's eye angles first does
  not help either: a player's entity angles only follow `SetEyeAngles` once the
  **next usercmd** is processed, so within the same call it still reports the
  pre-placement facing. The pose is therefore stated outright —
  `SetNetVar("actEnterAngle", Angle(0, ang.y, 0))` after the act starts, from the
  ghost's own yaw.
* **Some acts move you.** Helix's leans carry an `offset` that shoves the player
  along after we have already put them where the ghost stood, so the position is
  re-asserted after the command too. (Nothing registered for this schema's usual
  model classes uses one, but it costs a `SetPos` to be right.)

The player's **view** is deliberately left alone. The ghost describes the *body*;
snapping the camera to it would whip the player around by however far the ghost was
turned, and the act is orbit-locked anyway.

The wire itself is exact — `netstream` serialises through pon, which writes vectors
and angles as full-precision decimal, not through `net.WriteVector`/`WriteAngle` and
their quarter-unit compression.

## Going and coming back

`OnPlace` stores your position and eye angles before it moves you, and the act
ending puts you back. Detecting "the act ended" is the fiddly part: an act runs
**several** `ForceSequence` calls (start, main, finish), so `PlayerLeaveSequence`
fires on the internal handovers too. The end is the one where `actEnterAngle` is
gone — and it is cleared inside a callback that runs *during* `LeaveSequence`, so
the check is deferred a tick.

The return point is a **position**, nothing more. Your view is not restored, because
held-RMB aiming during the pose is a look you chose on purpose and snapping out of it
would undo that. The point is dropped on death, respawn and character load, and the
return itself is skipped if you are dead or the spot has since filled in — better to
leave you standing at the pose than to post you inside a wall.

## Camera

An act locks the body to `actEnterAngle`, so look input has nothing to steer. That
is the same state `gratua_pcs` already describes with the **`ixLockCamera`** netvar,
which is what tells `ix.camera` to orbit instead of turning the character — so a
`PlayerEnterSequence` hook claims it for the duration of any act, and hands it
straight back. It is only claimed if nothing else holds it.

Being locked would otherwise mean a posed player cannot turn their head at all, so
**holding RMB** hands the look input back for as long as it is down, through
`gratua_camera`'s `CameraReleaseLock` hook — the raw mouse is read rather than
`IN_ATTACK2`, because the act plugin strips the attack keys out of the command
before anything downstream sees them. Aim set that way survives the pose: the
return trip restores your **position** only.

That alone does nothing, because **Helix's act plugin runs its own third-person
`CalcView`** and sits ahead of `gratua_camera` in the chain (measured live: `act` at
index 6, `gratua_camera` at 8), so it returns first and aborts the chain — the
schema's rig never solved an act at all, despite `gratua_camera`'s README
documenting acts as one of the states it owns. It also drove `SetEyeAngles` every
frame, fighting the rig outright. `cl_pose.lua` drops that one cached entry to a
no-op so the chain falls through, the same way `cl_gratua_worldtip.lua` already
replaces a framework hook it has to own.

## Security contract

`ixPoseBegin` carries an act name and a variant number; the commit packet carries
a position, an angle and a state blob. The act being performed is read from the
**session the server granted**, never from the commit.

Before a session opens: rate limit (`REQUEST_DELAY`), a character exists, the act's
own `Act<Name>` command exists and its `OnCheckAccess` passes (which is the CAMI
`Helix - Player Acts` privilege *and* the model-class check), and
`ix.pose.CanUse` bounds the variant against that model class's sequence list.

On commit, all of it again — a player can change model mid-session — plus:

* `ix.pose.Blocker`: alive, out of a vehicle, not `IsRestricted`, not held by
  `ix.movement.IsRestricted`, on the ground, not already in an act. A right-click
  pose runs the same blocker and the same `CanUse` bounds check — it skips the
  *placement*, not the gating.
* `ix.command.Run`'s own half-second cooldown, checked first so a pose never moves
  you and then silently declines to pose you.
* `ix.pose.HasContact` and `ix.pose.IsRoomEnough`, run against the player's real
  hull rather than the ghost's OBB — the anti-flight rule and the clipping budget
  described above.

The client mirrors both through the placement API's `OnGhostThink` hook so the
ghost turns red before you click, but that is a courtesy — the server result is
the one that counts.

An act may still carry a `check` of its own, and it runs inside the command, *after*
the move — fail one and you are stood at the spot you chose, facing the way you
chose, with the act's own reason in your notifications. The wall-behind requirement
that used to make SitWall and Lean refuse is gone (`plugins/act_changes.lua`), which
was the only one a placed pose could plausibly trip; `Pant` keeps Helix's
face-a-wall check.

## Tests

`bash .agents/skills/gratua-dev/verify.sh pose` — the catalogue, the label
humaniser, the sequence extractor, the ground threshold, the capability set, and
`ix.pose.CanUse`, which is the bounds check standing between a crafted
`ixPoseBegin` and a session for an act the model cannot perform. The browser and
the ghost need a running client; everything deciding what a pose is *allowed* to be
is pure and covered.

## Tuning

No convars. `libs/sh_pose.lua`: `MAX_DISTANCE` (how far you may place yourself),
`CONTACT_REACH`, `PENETRATION_LIMIT` / `SAMPLE_INSET` / `SAMPLE_GRID`,
`AXIS_LIMIT` / `AXIS_STEP`, `REQUEST_DELAY`.
`derma/cl_posebrowser.lua`: card geometry `CARD_W` / `CARD_H` / `CARD_GAP` /
`CARD_FOOT`, preview camera `PREVIEW_FOV` / `PREVIEW_MARGIN` / `PREVIEW_YAW` /
`PREVIEW_LIFT`, and
`CULL_MARGIN` / `PREVIEW_DROP` — a card builds its `DModelPanel` only once it
scrolls into the viewport and drops it again `PREVIEW_DROP` seconds after it
leaves, so a hundred-card category never means a hundred live player models.
