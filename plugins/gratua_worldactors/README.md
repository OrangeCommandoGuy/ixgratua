# Gra'tua World Actors (`gratua_worldactors`)

Placeable, persistent, admin-editable **actors**: a world NPC built on the cinematic
scenic-character base, given the things that base deliberately does not have — a real
collider, health, and a configuration an admin authors in game rather than in Lua.

They survive map restarts through `ix.saveEnts`, are addressed by name **or tag**, can be
assigned a dialogue or made a vendor, and are driven from the events node graph.

Headless suite: `verify.sh actor`.

## Why the folder is `worldactors` but the API is `ix.actor`

Helix loads plugin folders **alphabetically**, and this plugin calls
`ix.event.RegisterNode` / `ix.event.RegisterKind` at load time. A folder named
`gratua_actors` would sort before `gratua_events` and index a nil table.
`gratua_worldactors` sorts after every dependency. Same trap, same shape, same fix as
`gratua_worldfx`.

Entity **base** resolution is the exception and needs no ordering: `scripted_ents.Register`
stores only the base's *name*, and `scripted_ents.Get` resolves it on demand — the engine
explicitly waits for `OnLoaded` because "load order could cause some entities to load
before their bases".

## The moving parts

| Piece | Where | What it is |
| --- | --- | --- |
| schema + trust boundary | `libs/sh_actor.lua` | **pure**: every constant, sanitiser, the preset merge/re-seed and the collider hull |
| speech scheduling | `libs/sh_speech.lua` | **pure**: shuffle bag, interval windows, chance rolls, the "is a line due" predicate |
| server core | `libs/sv_actor.lua` | name index, apply, spawn, state, death/respawn, saveEnts |
| speech runtime | `libs/sv_speech.lua` | emission, subtitles, sound schedules, sequence dispatch |
| editor plumbing | `libs/sv_editor.lua` | validated netstream receivers — every one re-checks CAMI |
| preset store | `libs/sv_presets.lua` | `ix.data`-backed presets that override same-id Lua ones |
| client | `client/cl_actor.lua` | ESP registration |
| entity | `entities/entities/gc_actor.lua` | the actor itself |
| editor | `derma/cl_actor_editor.lua` | `ixGratuaForm` drawer |
| integration | `integration/` | the event nodes, the event entity kind, the editor labels |

Nothing in `libs/` may reference another `libs` file at **load** time — the folder
auto-loads alphabetically. Everything with an ordering requirement is included by hand
from `sh_plugin.lua`: `client` → `integration`.

## Using it in game

Context menu (**C**) on an actor: **Настроить актёра**, **Переключить актёра**,
**Удалить актёра**. Commands (superadmin, `Helix - Manage Actors`):

- `/ActorSpawn [preset]` — place an actor where you are aiming and open the editor
- `/ActorEdit` — edit what you are looking at
- `/ActorList` — every actor on the map, with state, tags and position
- `/ActorGoto <name>` — teleport to one, including one that is switched off
- `/ViewActors` — toggle actor markers on screen without needing noclip

Players read an actor off its 3D2D nameplate. Admins also get a 2D `ix.esp` marker, which
is the only way to find an actor that is switched **off** — a switched-off actor draws
nothing at all. The default `ix.esp` gate is admin **and** noclip, which is right for an
emitter you only touch while building; an actor is something you walk up to and talk to,
so `/ViewActors` lifts the noclip half for actors only. Still admin-gated, and still
opt-in, so the markers are not permanently in the way of an admin who is playing. The
marker only covers actors in your PVS; `/ActorList` is the map-wide view.

Aiming at a marker brackets it, and **E** opens that actor's editor. That half stays admin
**and** noclip even when `/ViewActors` is on: lifting the noclip gate is about *seeing*
markers, and capturing the use key while you are walking up to talk to someone is not the
same permission.

## The settings panel

Same drawer as the world-FX editor — right-anchored, full height, `ixGratuaForm` — but the
actor's config is several times larger, so three things are done differently:

- **Apply, switch and delete live in a fixed footer**, outside the scroll. The ambient
  editor keeps them in a trailing section, which is fine for a form five sections long; an
  actor with a dozen lines runs to several screens, and an Apply you have to go looking for
  is an Apply that gets forgotten with the work still unsaved. The footer also carries the
  dirty state, and the header subtitle reads `name · Off · unsaved`.
- **Every line and every sound is its own collapsible section**, titled with the line, so a
  script reads as a script rather than as two hundred undifferentiated rows. The section
  *key* is the index rather than the title, so editing the text does not reset which lines
  were open — and collapse state survives a rebuild, so applying does not close them.
- **`ix.actor.Lint` surfaces what the sanitiser would silently absorb.** This is the part
  worth having: the trust boundary is *supposed* to drop a line with no text and no audio,
  and doing that invisibly is how you get "the editor ate my line". Each section's header
  rail tints amber or red through the toolkit's `SetIssueSource`, so a fault inside a
  collapsed section is still visible, and the issues are spelled out as notes inside it.

Lint is pure and suite-covered. It takes an optional `probe` supplying the two questions it
cannot answer alone — whether a sequence exists on the model, and whether a dialogue id is
registered — and **skips** those checks when the probe is absent rather than guessing; a
warning that fires because the panel could not check is worse than no warning.

### Items

Open **Items** in the actor editor and add a prop model. New items default to a
hand; choose another hand or any named bone from the actor's model. Use **Move
Item** and **Rotate Item** to fit it in the world, or type bone-local offsets,
angles and scale for precise placement. **Apply** saves the preview for everyone;
closing the editor without applying discards it.

Items follow the actor's animation. They're decorative models, not inventory
items, usable weapons or physics props. If the actor's model changes and no
longer has the selected bone, the prop stays hidden until its bone is available
again or you pick a different one.

## What the base gives, and what this adds

`ix_gc_scenic_character` — the cinematic suite's `DEFAULT_ACTOR` — already supplies
gestures with blend envelopes, pose-parameter animation, eye and head look-at, a
coroutine behaviour thread, per-entity timers and `MoveToPos`. It ends its `Initialize`
with `SOLID_NONE` / `MOVETYPE_NONE` / `PhysicsInit(SOLID_NONE)`, which is right for a
stand-in that a camera flies through and wrong for something players walk into.

`gc_actor` overrides `Initialize`, lets the base finish, then builds the collider:

| `collision` | What it means |
| --- | --- |
| `solid` (default) | `SOLID_VPHYSICS`, motion disabled and asleep. Players and bullets collide; it never tips over or drifts. |
| `debris` | Same, in `COLLISION_GROUP_DEBRIS` — bullets hit it, players walk through. |
| `none` | The base's own behaviour: pure scenery, no physics object at all. |

### Where the physics shape comes from

`PhysicsInit(SOLID_VPHYSICS)` first — that builds the collider from **the model's own
physics mesh**. It is kept only when the result turns out to *be* the model, and the check
is **measurement, not counting**:

- **Counting does not work.** A character `.phy` is a ragdoll, and on an anim entity it
  collapses to a *single* convex — usually the pelvis. `PhysicsInit` succeeds,
  `GetPhysicsObjectCount()` returns 1, and the collider is a block at hip height with a
  walk-through torso above it. That is what "no proper collisions" looks like, and no
  object count can distinguish it from a legitimate prop mesh.
- **Measuring does.** `ix.actor.PhysicsFits` compares the physics AABB against
  `GetModelBounds`; a mesh covering less than 70% of the model's height is thrown away.
  A droid, a console, a turret or a crate passes and gets a collider a box can never
  match; a citizen fails and falls back to the box.

The box path is `PhysicsInitBox` **plus `SOLID_BBOX`** — the physics object is what the
physgun and damage forces need, the bbox is what players actually collide against.
`gc_vendor` has stood on `SOLID_BBOX` for years; `SOLID_VPHYSICS` over a box hull is the
part that did not hold up.

The fallback box comes from `Entity:GetModelBounds()`, **not** `OBBMins`/`OBBMaxs` — the
OBB reports whatever `SetCollisionBounds` last wrote, so sizing a hull from it means
reading back the previous hull. `GetModelBounds` is documented as not scaled by
`SetModelScale` ([garrysmod-issues#2231](https://github.com/Facepunch/garrysmod-issues/issues/2231)),
so the scale is applied by hand or a half-size actor keeps a full-size collider.

`hullWide` / `hullTall` force the box path and override it; zero means "ask the model".
They are **literal world units and are not scaled** — an admin typing 72 means 72. A
kneeling actor and a standing one need different hulls and neither knows that from its
class.

### The client has to be told it is solid

The scenic base's `Initialize` runs on **both** realms and ends with `SetSolid(SOLID_NONE)`
+ `PhysicsInit(SOLID_NONE)`. So however solid the server makes an actor, the client
locally declares it non-solid — and every clientside trace then misses it.

That is not a cosmetic problem. `properties.GetHovered` is a **clientside**
`util.TraceLine`, so hovering an actor with **C** silently produced no context menu at all
— which presents as "the C menu is broken" rather than as a solidity bug.

Collision *bounds* are networked by the engine and the base never touches them, so only
the solid **type** needs restoring. A `SolidMode` network var carries the server's choice
(off / solid / debris), and `ENT:ActorSolidThink` re-declares it clientside whenever it
changes — re-checked rather than set once, because the mode moves at runtime (an event
switching an actor off, a corpse being hidden) and because an entity re-entering the PVS
runs `Initialize` again. Every writer of that var goes through `ApplyCollision`, including
`SetHidden`, so there is one source of truth.

The rest of the extension is `OnThink` (the base's own extension point, gated to a
0.25 s beat rather than every tick), `OnTakeDamage`, and a client nameplate.

## In-world handles

Four gizmo modes in the WORLD section, built on `ix.cinematic.gizmo` — the same
screen-space hit testing the world-FX particle editor uses, so a nearly edge-on axis is
still grabbable:

| Mode | What it does |
| --- | --- |
| **Move** | Translate axes off the actor's origin. Sends on release, clamped into the world and to within reach of the admin. |
| **Rotate** | Yaw / pitch / roll rings around it. |
| **Turn bones** | Every pickable bone draws a marker; click one, then the same rings rotate *that* bone. |
| **Move bones** | The same selection, translated instead — the cinematic editor's other half. |

One mode at a time — they all want the same mouse, and a rotate ring overlapping a
translate axis is a coin flip about which one you grabbed. Both bone modes share the
selection, so switching between turning and moving does not make you re-pick the bone.

Bone markers, grouping and short names come from `ix.cinematic.bones`, so the skeleton
reads the same way it does in the cinematic editor.

### The handles live on the C menu, not in a panel

**Hold C, look at an actor, and its handles are live.** No drawer, no mode to enter, no
Apply. A mode strip appears at the bottom of the screen with the four tools, the mouse
wheel cycles them, and every other actor within range draws a small marker so you can see
what else is posable. The last tool you used is remembered, so the second time you hold C
over an actor you are already holding the handle you want.

That is the point of the design, and it is why bones stopped riding the editor's Apply:
posing something has to be a thing you *do*, not a form you fill in. The settings drawer is
still there behind a **Settings** button on the strip (and the C-menu *Настроить актёра*
entry), because names, speech and vendors genuinely are a form.

The drawer keeps its own copy of the handles for when you are already in it, and the two
paths are the **same code**. The gizmo layer resolves a *session* — a drag already in
progress, else the C menu, else the open drawer — and everything downstream only knows
about `{entity, mode, bone}`. Nothing is written twice.

Bone values are read back off the entity with `GetManipulateBoneAngles` /
`GetManipulateBonePosition` rather than out of a config, which is what makes the C-menu
path possible at all: the client has no config for an actor it has not opened an editor
for, but it always has the manipulations the server networked to it.

### Hold to drag, and the frame that broke it

The interaction is **press, drag, release**. The plugin previously shipped
click-to-grab/click-to-drop, and the reason it had to is a one-frame bug rather than a
platform limit: the press *event* arrives before the polled button state goes true, so a
naive hold reads `input.IsMouseDown` as false on its very first frame and dies instantly.

The fix is a poll that is **not allowed to fire on the frame of the grab** — `FrameNumber()`
is compared against the frame the drag started on. Where there is a panel to hang it on
(the drawer), `Panel:MouseCapture(true)` is taken as well and dropped the moment the drag
ends, since capture routes the release to a panel the cursor is nowhere near. The C menu
gets no capture: it has its own `OnMousePressed`/`OnMouseReleased` and hijacking those to
win a race the frame guard already wins is not a trade worth making.

### Why a drag used to be twitchy

Four separate causes, all of them fixed here, and none of them a sensitivity value:

- **The entity was moved with `SetPos` clientside.** An actor is a networked entity that
  receives an update every tick (look-at alone rewrites pose parameters constantly), and
  every update re-applies the networked origin over the local one. The result is an actor
  that flickers between where you are dragging it and where the server still has it. The
  drag now drives **`SetRenderOrigin` / `SetRenderAngles`**, which is a render override
  rather than a position, so nothing fights it.

  The override is held for `RECONCILE_TIME` after the release rather than cleared
  immediately, or the actor visibly snaps back for the length of one round trip. Note that
  `Entity:GetPos` **returns the render origin while the override is live** — so the gizmo
  reads its own drag position through a helper rather than asking the entity, and the
  reconcile is a timer rather than a position comparison that would always be true.

- **`atan2` wraps at the half turn.** Subtracting raw ring angles across that seam reads as
  a 358° spin in a single frame. Rotation now accumulates `ix.actor.AngleDelta`, which
  normalises each frame's delta and **discards** anything larger than `GIZMO_MAX_STEP` — no
  hand moves 90° in one frame, so a value that big is a wrap or a plane flip, not input.

- **A ray nearly parallel to a translate axis.** `gizmo.AxisParam` divided by `1 - b²` and
  only rejected the result below `1e-6`; an axis a tenth of a degree off parallel sailed
  through that guard and produced an enormous offset. The guard is now
  `gizmo.MIN_AXIS_DENOM`, and the function returns a **second value** saying whether the
  answer is usable, so a degenerate frame holds the previous offset instead of jumping.
  Rotation has the matching guard: a ring seen edge-on (`GIZMO_MIN_FACING`) is not sampled.

- **A click that was one pixel of drag.** Nothing is applied until the cursor has travelled
  `GIZMO_GRAB_PIXELS`, so grabbing a handle no longer nudges the actor.

Holding **Shift** snaps — 8 units on the dragged world axis, 15° on a ring. Holding **Alt**
scales the drag to a fifth for fine work. Both read live, so you can start a drag and then
decide to snap it. A live readout follows the gizmo with the offset or the angle, because
the fastest way to stop a control feeling twitchy is to let the person see the number.

**Everything here sends itself on release** — move, rotate and both bone tools. Bones go
through `ixActorSetBone`, one bone per message, and the server writes it into the config,
re-applies, saves, and pushes the new bone table to anyone with the drawer open. The
drawer's numeric bone fields go through the same receiver, throttled per bone so dragging
a slider does not become a message per frame.

That removes a whole class of bug rather than just moving it: there is no unsaved pose to
lose, nothing to put back when a panel closes, and no way for the drawer and the world to
disagree about how an actor is standing.

**Bone manipulations are keyed by bone NAME, never index.** An index is a different bone on
a different model and this config outlives model changes; a name at least fails to resolve
instead of twisting the wrong limb. They are stored as plain number triples rather than
`Angle`/`Vector` because the config rides `util.TableToJSON` into the save, which has
neither type — and a half-decoded Angle reaches `SetManipulateBone*` as a table it cannot
use. Every manipulation is cleared before the configured ones are applied, so removing one
in the editor actually takes it off the model.

## Idle phase

A restored street of guards is built from one saved config, so without help every one of
them starts its idle loop on frame zero and the row breathes in lockstep — which reads as
one animation playing forty times rather than forty characters standing around.

`ix.actor.ApplySequence` therefore takes a `bPhase` flag and drops the actor at a random
point in the loop instead of at `SetCycle(0)`. When it is set is the whole design:

- **The first apply an entity ever gets** — spawn and restore both — always phases.
  `ENT:OnInit` seeds `ixConfig`, so "is this a restore?" cannot be answered by checking
  whether a previous config exists; the entity carries an `ixPhased` flag instead.
- **A later apply phases only if the sequence actually changed.** Re-rolling on every apply
  would shift the pose out from under an admin who is building one with the bone gizmo and
  pressing Apply between adjustments.
- **Revive always phases**, since a corpse coming back is rejoining the crowd.
- **A sequence that is already the one playing is not restarted at all** when no phase is
  asked for. The old code called `ResetSequence` + `SetCycle(0)` unconditionally, so every
  Apply popped the animation back to its first frame — the same authoring problem, just
  louder.

The roll is **injected** (`ApplySequence(entity, bPhase, rng)`, defaulting to
`math.random`), the same way `sv_speech` injects it into the shuffle bag, so the suite pins
the behaviour instead of hoping the RNG cooperates.

## Idle animations, and the ones that do not loop

An idle is meant to run forever, and most do — but whether a sequence loops is a **flag on
the sequence**, not a property of how it is played. `STUDIO_LOOPING` is bit zero of
`GetSequenceInfo(seq).flags`. A sequence without it plays once, stops on its last frame and
stays there: the actor freezes mid-pose and never recovers.

Measured on three live actors: `gesture_dance` and `gratua_upd_dance_goat` both report flags
**12289** and cycle forever; `amod_heavy_aerobic` reports **12288** and was sitting on cycle
`1.0000`. `IsSequenceFinished()` returned true for all three, so it cannot tell them apart —
only the flag can.

### Re-looping without a hitch: reset the sequence, not the cycle

The obvious implementation is `SetCycle(0)` and it is wrong, visibly. `m_flCycle` is a
**networked, interpolated** variable, so a value that jumps backwards is interpolated
backwards — the client smears through the animation in reverse for a frame. Sampled on the
client at 184 fps across a wrap, with `SetCycle(0)`:

```
0.9776  0.9840  0.9947   ->  0.1880  <-  0.0059  0.0125  0.0189
```

One frame parked at 18.8% of the way through: a completely wrong pose, once every loop.
That is the jitter.

Source already has the mechanism for this. `CBaseAnimating::ResetSequence` calls
`ResetSequenceInfo` whenever the sequence does not loop, which bumps
**`m_nNewSequenceParity`**; the client watches that parity and calls `m_iv_flCycle.Reset()`
instead of interpolating across the discontinuity. (The comment in Valve's own source
describes the mirror-image bug — parity being bumped on a *looping* animation caused a
hitch on Barney's helmet.) So the re-loop is `ResetSequence(idle)`, not `SetCycle(0)`, and
the same sample becomes:

```
0.9776  0.9840  ->  0.0038  0.0038  0.0038  0.0082  0.0146
```

No spike, nothing backwards, three frames (~16 ms) of plateau while the interpolator
re-latches. `ResetSequenceInfo` also resets the playback rate to 1, so the rate is read
before and put back after — an event running the idle at half speed keeps its speed.

A sequence whose last frame does not match its first will still pop; that is inherent to
looping an animation that was never authored to loop, and it beats freezing forever.

`ApplySequence` reads the flag when it records the idle sequence, and the entity re-loops by
hand on its Think when there is no flag to do it. `ix.actor.ShouldReloop` is the pure guard
set, and three things keep it narrow:

- **Only the sequence the config named.** The entity compares `GetSequence()` against the
  recorded idle, so an event playing a one-shot animation is left alone rather than being
  put on repeat forever.
- **Never while dead.** `deathMode = "anim"` deliberately holds its last frame.
- **The flag is read even when nothing is restarted.** An apply skips restarting a sequence
  that is already playing — which is every actor placed before this existed — so reading the
  flag has to happen above that guard or exactly the actors that need looping never get it.

## `!previous` could never fire, and it cost three features

`ENT:OnInit` seeds `self.ixConfig = ix.actor.Sanitise({})`, so by the time `Apply` runs there
is **always** a previous config. Four guards in `Apply` were written as `!previous or
<changed>` to mean "first time, or it changed" — and the first half of every one of them was
dead code. What they actually meant was "only when it changed", on an entity whose real
state had never been set at all.

Measured on a live server, creating an actor and applying an ordinary config:

```
PROBE_FRESH_BEFORE_APPLY   cfgEnabled=true  GetActive=false  noDraw=false
PROBE_FRESH_AFTER_APPLY    cfgEnabled=true  GetActive=false  noDraw=false
```

Three separate bugs came out of that one mistake:

- **The switch lied.** `Active` networks `false` by default. With `enabled = true` on both
  sides of the guard, `SetEntityActive` was never called, so a freshly placed or freshly
  restored actor reported **off** while standing there visible and solid. The editor offered
  to switch on something plainly already on, `/ActorList` said `off`, and — the part that
  actually hurt — `OnThink` returns early on `!GetActive()`, so **speech and ambient sounds
  never ran** until someone toggled it twice. The mirror case was worse: an actor authored
  `enabled = false` never got `SetNoDraw`, so "not present by default" was fully present.
- **Bodygroups were wiped on every restore.** Dropping bodygroups when the model changes is
  right — index 2 is a backpack on one rig and a face on the next. But the seeded default
  carries `DEFAULT_MODEL`, so restoring an actor wearing anything else looked like a model
  change and stripped its bodygroups every single map load.
- **Preset actors re-seeded themselves on every restore.** The preset picker deliberately
  strips an actor back to its identity and lets the preset supply the rest. The seeded
  default carries an empty preset, so a saved preset always looked like the admin had just
  picked a new one — and every authored override went with it.

The fix is one flag. `entity.ixApplied` is set the first time `Apply` runs, and `bFirst`
replaces `!previous` in all four guards. The switch additionally reconciles against the
**entity** rather than the config (`bFirst or entity:GetActive() != clean.enabled`), because
the entity is what actually holds the state. It deliberately does *not* reconcile
unconditionally: `SetEntityActive` revives a dead actor when it switches one on, and an
admin editing an unrelated field must not resurrect a corpse.

### The suite could not see any of it

The first pass of tests for this passed against the *broken* code, because `FakeActor` never
seeded `ixConfig` the way `OnInit` does — so `!previous` was genuinely true in the stub and
the dead guard looked alive. That is the whole failure mode of a stub that is kinder than
the engine, and the only defence is to make the stub mirror the real constructor and then
**check the test fails without the fix**. With the stub corrected, reverting each guard on
its own now costs 3, 1 and 2 assertions respectively — and correcting it immediately failed
an existing bodygroup test, which is how the second bug was found.

`SetEntityActive`, `Kill` and `Revive` also push an `ixActorState` message to anyone with the
editor open, so a switch thrown from the context menu, a command or an event never leaves a
stale label in a drawer somewhere else. It carries only `active`/`dead`/`health`, not the
config, so it cannot discard what an admin is part way through typing.

## ID prefixes: addressing a crowd

`tags` already grouped actors, but a tag is something you remember to set on each one. A
**prefix** is the name you were going to use anyway — `club_dancer1`, `club_bouncer` — so a
crowd that was placed one at a time is already a group before anyone thinks about it.

`cfg.prefix` is a stored identifier (`club_`), and `ix.actor.MatchPrefix` resolves membership
two ways:

- an actor with an explicit `prefix` belongs to **that** group and nothing else;
- an actor with no prefix falls back to **its name starting with** the string.

The explicit field has to win, or an actor could never be moved out of the group its name
implies. The fallback is what makes an existing naming convention work with no re-tagging at
all.

### One new scope, and everything already built understands it

Every dispatch verb in this plugin already routes through `ix.actor.Targets(target, scope)`,
and every event node already takes `target` + `scope`. Adding `"prefix"` alongside `"name"`
and `"tag"` therefore lit up **all five existing nodes** — `actorState`, `actorKill`,
`actorSpeak`, `actorAnim`, `actorDialogue` — with no per-node work. `ix.actor.SanitiseScope`
is the single place an unknown scope falls back to `name`.

### Assigning one to a crowd

Three commands, differing only in how they pick the actors:

| Command | Selection |
| --- | --- |
| `/ActorPrefix <prefix>` | the one you are aiming at |
| `/ActorPrefixRadius <prefix> [radius]` | everything within a radius of you |
| `/ActorPrefixLook <prefix>` | everything you can actually see |

`-` as the prefix clears it, because a command argument cannot be an empty string.

The prefix arguments are `ix.type.string`, not `ix.type.text`. `text` concatenates every
remaining token, so Helix **refuses to register a command that uses it anywhere but the last
argument** — and refuses by returning after an `ErrorNoHalt`, so the file keeps loading and
every other command in it registers normally. The only symptom is one command quietly not
existing. `verify.sh wiring` now fails on it.

**"Look" is not just a trace.** A trace from your eye to an actor behind you *succeeds* —
nothing is in the way. Range alone is equally wrong. So the selection is a **cone**
(`ix.actor.WithinCone`, pure and suite-covered) intersected with a line of sight, and the
sight trace uses `MASK_SOLID_BRUSHONLY`: world geometry hides an actor, a crate in front of
one does not. For an admin tool "I can see it" should mean the room, not the clutter.

All three, plus the group verbs, **draw what they touched** — a sphere at the radius and a
wireframe box around every actor selected, held for a few seconds.

It is a **sphere**, not a ring, because the selection is spherical (`DistToSqr <= radius^2`)
and a flat ring on the ground would misrepresent what is actually being picked. The draw
follows the pattern `ixhl2rp` uses for its own radius previews (`bettergas` on `/npcgas`,
`npcspawner`'s ESP): `render.SetColorMaterial` then a translucent `render.DrawSphere` plus a
`render.DrawWireframeSphere` outline, in `PostDrawTranslucentRenderables`.

One thing those two do not have to deal with: their spheres are centred on an NPC or a
spawner, so the viewer is outside. A radius command is centred on **the admin running it**,
who is therefore always *inside* the sphere — and a positive-radius `DrawSphere` is
backface-culled to nothing from within. So the fill is drawn twice, once at `radius` and once
at `-radius`, which flips the winding and makes it visible from inside as well. The wireframe
is lines and is not culled either way; the small solid sphere at the centre marks where the
radius is measured from.

### Driving the group

- `/ActorGroup <prefix> <on|off|toggle|kill|revive>`
- `/ActorPrefixList` — every prefix in use and how many actors carry it
- `/ActorReseed <prefix>` — re-sow the preset across the group (see below)

Anything else — speech, animation, dialogue binding — is already reachable through the event
nodes with `scope = prefix`.

### From quests and dialogues

- **Quests:** two entries in `ix.quest.actions` (`integration/sv_quests.lua`) — `actorGroup`
  and `actorSpeak`, both taking `target` + `scope` + a verb. The editor UI, validation and
  runtime dispatch come free from the quest system's own schema. `toggle` is deliberately
  **not** offered: `RunActions` fans out over the whole party, so a toggle would fire once
  per member and land wherever the party size left it. `on`, `off`, `kill` and `revive` are
  all idempotent. Note the quest editor's *simulate* pane hardcodes five action types, so a
  new one runs correctly live but shows as a no-op in the preview.
- **Dialogues:** there is no effect registry to extend, so this goes through the designed
  data path — `gives.actorGroup` / `gives.actorScope` / `gives.actorState` on an option,
  handled in `ix.dialogues:ApplyGives`. (A dialogue's `onEnter`/`effect` Lua can also call
  `ix.actor.Dispatch` directly; the sandbox denies console commands, not `ix`.)

## Re-sowing a preset

A preset is a **seed**, and the picker re-seeds *when the pick changes*. Picking the preset
an actor is already on is not a change, so nothing happens — which reads exactly like
"presets do not set the model and anims". They do; they just will not do it twice.

That matters once a preset is shared: updating `clubdancer` does not reach the actors already
wearing it. `ix.actor.Reapply` is the explicit re-sow — the **Re-apply preset** button in the
editor's preset section, and `/ActorReseed <prefix>` for a whole group. It strips the actor
back to its identity, lets the preset supply the rest, and takes the same
bodygroups-survive-their-own-model path a fresh pick does.

## Speech

Three things, because they fail in different ways:

| | Shape | What happens |
| --- | --- | --- |
| Subtitled line | `text` (or `phrase`) + optional `sound` | `ix.subtitles` owns the audio, so the caption is timed against the file rather than guessed |
| Unsubtitled line | `sound` only | Emitted straight through `EmitSound` |
| Sound | its own entry with its own interval | An ambience one-shot, unrelated to speech, on an independent schedule |

A speech with neither text nor audio is dropped at sanitise time: it would take a turn in
the rotation and then produce nothing, which in game is indistinguishable from a broken
actor. Audio with no text cannot be subtitled however the flag is set.

`speechMode` decides what triggers a line — `idle` (on a timer, **only when a player is
in `speechRange`**, so lines are not burned into an empty room), `use` (the player's use
key, when nothing else claims it), or `manual` (events and commands only).

Line choice is a **shuffle bag**: every line plays once before any of them plays twice,
and the seam between bags is fixed up so a line never immediately follows itself. A fair
shuffle deals that case regularly and it reads as no shuffling at all.

## Life and death

`mortal` is off by default and gates **damage** — an immortal actor returns 0 from
`OnTakeDamage`. An event, a command or Lua can still kill one outright, which is what
scripted deaths want.

On death: `ragdoll` (a `prop_ragdoll` copying model, skin, bodygroups and — best effort —
the actor's last bone pose, with the damage force applied), `anim` (the death sequence,
frozen on its last frame), `remove` (hidden), or `keep` (stays standing, marked dead).

**Death is runtime state and is never written to the save.** A restart returns the map to
what the admin authored, exactly as a world-FX emitter switched off by an event does. An
event that wipes a street of actors must not permanently delete the placements. Only an
explicit admin delete removes an actor from `ix.saveEnts`.

`respawn` + `respawnDelay` bring one back on a single map-wide sweep rather than a timer
per corpse — per-entity timers outlive the entities that made them.

## Dialogues and vendors

`useMode` decides who owns the use key, and only one of them ever does:

- `dialogue` — `ix.dialogues:AssignEntity`. The dialogue plugin's own `PlayerUse` takes it
  from there; nothing is duplicated here.
- `vendor` — `ix.vendor.Attach`, then the **existing** vendor editor opens from the actor
  editor's *Vendor settings* button. A vendor assigns its own dialogue, so this plugin
  keeps its hands off the dialogue slot while vendor mode is on.
- `speech` — the actor says a line.
- `none`.

The vendor's serialised payload rides this plugin's `OnSave`, so an actor-vendor's stock,
prices and money survive a restart.

## Presets

`ix.actor.RegisterPreset(id, data)` in Lua, plus in-game presets persisted to the
**`ix_actor_presets` table** that override same-id Lua presets on load.

### Why a table and not `ix.data`

`ix.data` has no row identity. It rewrites the *whole* value on every `Set`, so saving one
preset rewrites all of them, and it cannot express "delete this row" at all —
`ix.data.Set(key, nil)` writes an empty list rather than removing the key. That is the same
reasoning that produced `saveEnts`, and it applies to anything that must survive a restart
*and* be edited one entry at a time.

One row per preset: `id` (primary key), `title`, `created`, `data` (the JSON blob).
Loading happens in the `PLUGIN:DatabaseConnected` create-callback chain and **never** in
`PLUGIN:LoadData` — `GM:DatabaseConnected` runs `RunLoadData` itself, so `LoadData` can
fire before the table exists.

Presets already stored under the legacy `ixActorPresets` `ix.data` key are imported once,
**after** the load and only for ids the table did not already return. Migrating first would
race its own inserts against the select that follows them. The cleared key *is* the marker,
so a preset an admin deletes is not resurrected from the file on the next boot.

A preset is a **seed**, and the picker **re-seeds**: a stored actor config carries every
field, so merging a preset underneath it could never win and the picker would appear to do
nothing. Changing the preset strips the actor back to its identity — name, display name,
tags, enabled, use mode, dialogue — and lets the preset supply the rest. That is the only
path where a preset overwrites authored values.

A preset's own display name is `title`, never `label`. `label` is the actor's in-world
display name; a preset carrying one would name forty guards "guard".

Lists (`speeches`, `sounds`, `tags`, `idleGestures`, `bodygroups`, `bones`, `poses`,
`subMaterials`) replace wholesale rather than merging element-wise.

### Missing and empty are different statements

`ix.actor.Merge` used to skip any list in the override that was **empty**, so a preset's
list could never be wiped. That protects the seed path — and breaks everything else, because
the merge runs on *every* apply, not just when seeding. The consequence, reproduced on a live
server: seed an actor off a preset carrying a bodygroup, turn that bodygroup off in the
editor, press Apply, and it is simply back. Anything a preset carried was unremovable.

The distinction that actually matters is **absent** versus **present-and-empty**:

- A sparse seed — `{preset = "guard", name = "gate_a"}`, an event node, `/ActorSpawn guard` —
  has no `speeches` key at all, so the preset supplies it.
- A stored config that says `speeches = {}` is an admin having deleted them, and must win.

`ix.actor.Reseed` returns **identity keys only**, so on the re-seed path every list the
preset should supply is genuinely absent rather than empty. The empty-list rule was therefore
never load-bearing for seeding, only destructive afterwards, and is gone: a key present in
the override wins, a key absent falls back to the preset.

### A preset keeps the bodygroups it hands over

Bodygroups are dropped when the model changes, because index 2 is a backpack on one rig and a
face on the next. That fired *after* the preset had supplied both, so a preset that changed
the model always lost its own bodygroups — the model, skin and sequence arrived, the
bodygroups did not. The wipe now skips the re-seed path, where the bodygroups and the model
came from the same preset in the same breath and are consistent by construction. Changing the
model **by hand** still drops them, which is the case the rule exists for.

## Exposed API

```lua
ix.actor.Get(name)                                  -- → actor entity or nil
ix.actor.GetByTag(tag)                              -- → { entity, ... }
ix.actor.Targets(target, scope)                     -- scope: "name" | "tag"
ix.actor.Dispatch(target, scope, state)             -- state: "on" | "off" | "toggle"
ix.actor.Speak(entity, index)                       -- index nil = draw from the bag
ix.actor.SpeakTargets(target, scope, index)
ix.actor.PlaySequence(entity, sequence, bGesture, speed)
ix.actor.PlaySequenceTargets(target, scope, sequence, bGesture, speed)
ix.actor.Kill(entity, attacker, dmginfo) / ix.actor.KillTargets(target, scope)
ix.actor.Revive(entity)
ix.actor.BindDialogue(target, scope, defID)
ix.actor.Spawn(pos, ang, cfg, bTransient)
ix.actor.Apply(entity, cfg) / ix.actor.Remove(entity)
ix.actor.RegisterPreset(id, data)
ix.actor.Reapply(entity) / ix.actor.ReapplyTargets(target, scope)

ix.actor.GetByPrefix(prefix) / ix.actor.Prefixes()
ix.actor.SetPrefix(entity, prefix)
ix.actor.MatchPrefix(cfg, prefix)                   -- pure: explicit field, else name
ix.actor.SanitiseScope(scope)                       -- pure: name | tag | prefix
ix.actor.WithinCone(origin, forward, pos, range, fov)  -- pure
ix.actor.SelectRadius(origin, radius) / ix.actor.SelectVisible(client)

ix.actor.ReadAppearance(entity)                     -- what the model is wearing right now
ix.actor.AppearanceDelta(live, cfg)                 -- pure: changed keys, or nil
ix.actor.AbsorbAppearance(entity)                   -- true when a tool change was taken in
ix.actor.LookPlan(poseDescriptors, cfg)             -- pure: name -> {axis, weight, min, max}
ix.actor.LookAim(yaw, pitch, cfg)                   -- pure: yaw, pitch, bInRange
ix.actor.LookStep(current, desired, step, deadband) -- pure
ix.actor.SnapTo(value, step) / ix.actor.AngleDelta(now, previous)
ix.actor.SanitiseBone(entry)                        -- pure: one bone, or nil if neutral
```

Gamemode hooks raised: `CanActorTakeDamage`, `OnActorTakeDamage`, `OnActorKilled`,
`OnActorRevived`, `OnActorSpoke`.

## Events

Nodes — `actorState` and `actorKill` (category `spawn`), `actorSpeak` and `actorAnim`
(`fx`), `actorDialogue` (`player`). Every one takes `target` + `scope`, so a node reaches
one actor by name or a whole crowd by tag.

Entity kind — `actor`, with `preset`, `name`, `label`, `health`, `mortal` and `dialogue`.
The generic `sent` kind already whitelists every `gc_` class, so an actor *could* be
placed as one; it would spawn with no configuration at all, which is the difference
between placing an actor and placing an empty one.

**Event-placed actors are transient.** `ix.saveEnts` auto-saves every entity of a
registered class, so without the `ixActorTransient` flag an event that spawns a crowd
would write that crowd permanently into the map the first time anything triggered a save
sweep. `ShouldSave` excludes them.

## Security

Trust boundaries live in `sv_` files only. Every editor receiver re-checks
`CAMI.PlayerHasAccess`, clamps every number and sanitises every string:

- **names** are held to an identifier — they are mirrored to the engine targetname and
  reach `ents.FindByName`
- **bone names** must resolve on the model the actor is *currently* wearing before a pose is
  stored. A restored config may legitimately carry a name the current model does not have —
  that is the whole reason bones are keyed by name — but a handle that was just dragged in
  the world cannot be, so junk never accumulates against the `MAX_BONES` budget
- **model paths** must be a real `.mdl` under `models/` — a rejected path falls back to the
  default rather than becoming the error model
- **sound paths** are rejected for traversal or absolute roots before reaching `EmitSound`
- **sequence names** are held to an identifier before reaching `LookupSequence`
- **placement** is bounded to 1024 units from the admin, so nothing lands in a wall on the
  far side of the map

The sanitisers deliberately mirror `ix.ambient.*` rather than calling them: a security
check that silently changes when another plugin is refactored is not a check you can rely
on. Both sets are covered by their own suites.

## Appearance

Model, skin, scale, bodygroups, tint, material overrides and pose parameters are all
editable in game. Skin, bodygroup, material and pose options are read off the actor
**standing in the world**, so the names, counts and ranges are the model's real ones
(`SkinCount`, `GetBodygroupCount`, `GetBodygroupName`, `GetMaterials`,
`GetPoseParameterName`, `GetPoseParameterRange`) rather than a guess; groups with a single
option are skipped because they are not choices. Picking a model in the browser applies it
immediately — until the server has the new model, the panel would still be offering the old
one's bodygroups.

Tint is four channels rather than a colour wheel, because the useful edits here are
"knock it down to 40% opacity" and "make this one crate-brown", both of which are typed
faster than they are picked. Alpha below 255 also switches the render mode to
`RENDERMODE_TRANSALPHA`, without which the alpha channel does nothing at all.

Materials get their own section: `SetMaterial` for the whole model, then one row per slot
`GetMaterials` reports, each labelled with the material it is overriding. An empty row is
stored as *absent* rather than as an empty string, so a cleared override goes back to the
model's own material instead of blanking the slot.

Pose parameters are listed with the model's own range and a step sized from it — a rig with
`neck_trans` spanning 0.47 units and `spine_yaw` spanning 260° cannot share one step.
**Look-at drives its own poses every tick and overrides anything typed here**, which the
section says out loud rather than leaving you to discover.

### Changes made with a tool are absorbed, not lost

The config is authoritative over the model, so anything set with the bodygroup, colour or
material tool used to be overwritten the next time the actor was applied — the old README
listed that as a known gap. It is now closed from the other end: on its 0.25 s beat the
actor **reads its own appearance back** (`ix.actor.ReadAppearance`) and diffs it against
the config (`ix.actor.AppearanceDelta`, pure and suite-covered). A difference is written
into the config, saved once, and pushed to any admin with the editor open.

Three details make that safe rather than a write loop:

- **The live value wins, always.** The engine clamps what it is given — a skin of 99 on a
  two-skin model silently becomes 1 — so a config that copied *itself* back would diff
  forever and write to the save every quarter second. Absorbing copies model → config, so
  an impossible value is reconciled exactly once and then stays quiet.
- **Only real choices are recorded.** A bodygroup is stored when its group has more than one
  option *and* it is not zero; `ApplyAppearance` zeroes every group before it applies the
  configured ones, so "absent" and "zero" already mean the same thing. Without that, a rig
  with thirty single-option groups would fill the config with noise it can never use.
- **The push is a delta, not the payload.** Re-sending `ixActorEditOpen` would throw away
  whatever the admin had typed and not yet applied. `ixActorAppearance` carries only the
  changed keys, merges them into the open editor and rebuilds.

Model and scale are deliberately **not** absorbed: both invalidate the collider, which is
rebuilt by `Apply` rather than by the beat.

Two things this gets right that are easy to get wrong:

- **Bodygroup keys are strings.** The config is serialised with `util.TableToJSON` for the
  save, and JSON has no integer keys — a numeric-keyed table comes back string-keyed, or
  gets re-read as an *array* when the indices happen to run contiguously from 1. Strings
  are the only shape that means the same thing on both sides of a restart.
- **Every group is zeroed before the configured ones are set**, and bodygroups are dropped
  when the model changes. Without the first, removing a bodygroup in the editor leaves the
  last value showing — you can turn one on and never off again. Without the second, index
  2 being a backpack on one rig and a face on the next dresses the new model at random.

The same reasoning applies to the two new maps. Sub-material slots are cleared before the
configured ones are written, so removing an override takes it off the model. Pose
parameters are the exception: zeroing *every* pose would clobber look-at, gestures and
anything a cinematic is driving, so `ApplyPoses` remembers which poses it wrote last time
(`entity.ixPoses`) and only resets those.

## Looking at players

The scenic base looks at the nearest living player inside `lookRadius` and drives exactly
two pose parameters, `head_yaw` and `head_pitch`, at a fixed rate. That is a reasonable
default and a poor ceiling: the Star Wars rigs in this schema carry `spine_yaw`,
`spine_pitch`, `body_yaw`, `body_pitch`, `aim_yaw` and `aim_pitch` as well, and a guard who
only turns their head reads as a mannequin.

`gc_actor` overrides `PrecacheLookPoses`, `LookPoseThink` and `LookThink` on top of the
base and drives them from the config instead:

| Field | What it does |
| --- | --- |
| `lookYaw` / `lookPitch` | Offsets added to the computed angles — a guard who watches the door past your shoulder, or a droid that looks at your chest |
| `lookYawLimit` / `lookPitchLimit` | Yaw past its limit makes the actor **give up and return to neutral** rather than clamp; a head held hard over at its stop is worse than a head that looks away. Pitch clamps, because looking slightly too high is fine |
| `lookSpine` / `lookAim` | Weights, 0 by default, that let the spine and aim poses follow at a fraction of the head |
| `lookRate` | Degrees per second of approach |
| `lookDeadband` | How far off before it bothers moving at all, so an actor does not jitter at a stationary target |
| `lookInterval` | How often it re-picks a target |
| `lookEyes` | Whether `SetEyeTarget` is driven at all |

The offsets are applied **before** the limit test, or the offset would be a lie — a limit of
60° with an offset of 40° has to give up at 20° of real angle, not 60°.

### Why it used to look torn

Pose parameters are interpolated client-side (`C_BaseAnimating` registers
`m_flPoseParameter` with `AddVar`), so the client was never the problem — everything visible
came from what the server was feeding it. Three separate faults, all measured on the live
rigs before being fixed:

- **The look was aimed from the actor's feet.** `Entity:EyePos()` on an anim entity is just
  its origin — measured on a placed actor, `EyePos()` and `GetPos()` returned the identical
  vector. So the pitch was computed from the floor to the player's eyes, which means an
  actor craned its head further and further up the *closer* you stood. `ENT:LookEyeOrigin`
  now finds the head bone once, caches it as an **entity-local offset** and works from
  there; measured, that moves the origin 51–65 units up depending on the rig.

  It is cached as a local offset rather than read live for a reason: the head bone moves
  when the head poses turn it, so reading it every tick feeds the output back into the
  input and the head hunts. Cached, it follows the actor's position and facing and nothing
  else. `SetupBones` is **client only** — `GetBonePosition` works server-side on its own,
  and the fall-back is the model's own height when a rig has no bone with "head" in it.

- **The yaw limit was a cliff.** Past it the actor gave up and every driven pose slammed to
  neutral, so a player standing near the boundary flipped the whole head — and with spine
  follow on, the whole torso — on and off. Measured on a live actor with a 47° limit: at a
  real angle of −82.6° it was reporting `inRange=false` and holding dead centre.
  `ix.actor.LookAim` now takes the **previous** state and widens the limit by
  `LOOK_SLACK` while already looking, so letting go happens somewhere the taking hold did
  not.

- **The deadband stopped the motion.** `math.Approach` plus "do not move if the error is
  under two degrees" is a stutter by construction: turn, arrive, freeze, target drifts,
  turn again. The deadband now applies to the **aim** instead — `ix.actor.LookSettle` holds
  the previous target while the change is small — and the motion itself is always
  continuous.

`ix.actor.LookEase` replaces `LookStep`: an exponential ease toward the target with a hard
`lookRate` cap on top. A big swing runs at the cap like the old constant-velocity approach,
then eases in as it arrives, so it neither stutters nor overshoots, and it is frame-rate
independent — the suite pins that eight steps at 60 Hz land where four at 30 Hz do. Eye
targets are lerped for the same reason; a snapped eye target reads as a twitch.

Which poses exist is a question about the model, so `ix.actor.LookPlan` is pure: hand it the
model's pose-parameter descriptors and the config and it returns the map of name → axis,
weight and range. A pose the plan does not recognise is never touched, and a group whose
weight is zero is not in the plan at all, so the default costs exactly what it did before.
Both halves of the maths (`ix.actor.LookAim`, `ix.actor.LookStep`) are suite-covered.

## Realms

**`sv_plugin.lua` only runs because `sh_plugin.lua` includes it.** Helix boots a plugin
through `sh_plugin.lua` alone — it auto-includes `languages/`, `libs/`, `derma/`,
`entities/` and a few registry folders, and nothing else. A sibling `sv_plugin.lua` sitting
next to the boot file is not picked up.

This plugin shipped without that include and the failure was completely silent: no error,
no warning, just three features that were never there. `RegisterSaveEnts` never fired, so
`gc_actor` was never registered with `ix.saveEnts` and **every placed actor disappeared on
the next map load**; `InitPostEntity` never fired, so `respawn` did nothing; `PlayerUse`
never fired, so `useMode = "speech"` did nothing. Only the first was visible enough to
notice. `tools/check_wiring.py` (suite `wiring`) now fails the build on it.

`ix.command.Add` and `properties.Add` are **shared**; `ix.log.AddType` is **server only**
and helix defines it inside its own `if (SERVER)`, so a shared call is a nil call on every
client that aborts the rest of the file. Only the log types live in this plugin's
`if (SERVER)` block. `OnRun` executes on the server regardless, so a shared registration
whose body calls `sv_` functions is correct — they need to exist when `OnRun` is *called*,
not when it is registered.

## Known gaps

- Issue **notes** are rebuilt with the form, not per keystroke — the section rail retints
  live, but the written explanation catches up on the next structural change or apply.
  Rebuilding mid-edit would steal focus from the field being typed into.
- Clientside the actor is `SOLID_BBOX` over the networked collision bounds, while the
  server may be using the model's own convex mesh. For a box collider that is exact; for a
  mesh collider the client predicts against the mesh's AABB, so a player brushing past a
  non-box actor can take a small correction. `gc_vendor` has the same shape.
- Model and scale are still authoritative over anything a tool does — they are the two
  appearance fields the beat does not absorb, because both invalidate the collider.
- The C-menu handles are gated on `g_ContextMenu:IsVisible()`. A schema that replaces the
  sandbox context menu wholesale would need that predicate pointed somewhere else; the
  drawer's copy of the handles keeps working either way.
- A left-drag over the world with C held is assumed to be free. It is in stock sandbox —
  the context menu uses right-click for properties — but an addon that claims left-drag
  there would collide. Handles are only grabbable within a few pixels of one, so the
  overlap is small rather than absent.
- Ragdoll bone posing is best-effort: a rig whose physics bones do not resolve keeps the
  ragdoll's own default pose rather than the actor's last frame.
- `lookAtPlayers` and idle gestures come from the base, which drives them server-side every
  tick. Placing many hundreds of look-at actors on one map has not been profiled.
