# Gra'tua Companions (`gratua_companions`)

Deployable droid companions. Carried as a **Hands**-slot item that unfolds into a hovering
droid, commanded from a bindable order overlay, and rebuilt on a timer when destroyed.

Its own plugin rather than a folder under `gratua_charclasses`: it reads `gratua_equipment`
(shields), `gratua_medical` (down state) and `gratua_weaponbase` (`ix.fx`), and a plain
`gratua_` prefix sorts after all of them.

Headless suite: `verify.sh companion`.

## A chassis IS its entity class

There is no separate definition registry. `scripted_ents` is the registry, `ENT.Base` is the
inheritance, and the class table doubles as the def — so the same table answers questions
whether or not a droid is currently spawned. That is what lets the overlay show a rebuild
countdown for a droid that does not exist.

```
entities/entities/gc_companion/        -- abstract base: fields, item-facing gates, movement
entities/entities/gc_companion_medical.lua
entities/entities/gc_companion_tech.lua
```

**Resolve a chassis with `ix.companion.GetChassis(class)`, never `scripted_ents.GetStored`.**
GMod resolves `ENT.Base` *lazily*: `GetStored(class).t` is the raw table the file declared, so
a derived chassis carries none of the base's fields or methods and every lookup through it
silently answers nil. `scripted_ents.Get` walks the Base chain and returns a merged copy;
`GetChassis` wraps it with a cache because that copy is per call. This cost a live debugging
round — the suite's first mock used `setmetatable(__index)`, which made the raw table *look*
inherited. The mock now reproduces both functions exactly, and asserts that the raw table is
bare.

Concrete chassis set `isCompanionSelectable = true`; the base does not. A "this one is
abstract" flag would be merged *down* into every derived table instead, which is backwards.

## State

Three states, but only **one** persisted field — the rebuild deadline on the item:

| State | Meaning |
| --- | --- |
| `stowed` | folded by choice; unfolds instantly |
| `deployed` | entity is alive |
| `broken` | destroyed; `cmpReadyAt` is in the future and unfolding is refused |

`broken` beats `deployed`, so a save taken mid-deploy cannot resurrect a droid that was never
rebuilt. The deadline is **wall clock** (`os.time`), so a rebuild keeps counting down while
the server is off — otherwise an overnight restart preserves a punishment nobody remembers
earning.

## Movement — hybrid, deliberately

`MOVETYPE_VPHYSICS` with gravity off, steered by setting velocity toward a target. Physics is
what makes it read as a real object: it bumps doorframes, gets shoved, settles. But physics
alone wedges a hovering box on world geometry forever, so a droid that has *wanted* to move
and hasn't for `STUCK_PATIENCE` is stepped along by hand — a hull trace picks the first free
of up-and-forward, straight up, or forward. Everything solid falls back to the owner's
position. Steps are small so it reads as squeezing past, not teleporting.

Steering runs in **`PhysicsSimulate`** off `StartMotionController`, not in `Think`. Correcting
velocity at Think's 20Hz against a 66Hz physics simulation lands every correction as a visible
step, which is what made the droid twitch; on the physics clock the same spring reads as smooth
acceleration. Overspeed is bled off with an opposing force rather than by clamping velocity,
which would fight the integrator. (`PhysicsSimulate` returns **angular force first**, then
linear — the reverse of what the name suggests.)

Station-keeping is a **spring-damper**, not a chase. Acceleration is
`delta * stiffness - velocity * damping`, and with damping at or above critical
(`2 * sqrt(stiffness)`) the droid mathematically cannot overshoot: it eases in, settles, and
holds. The damping term opposes *all* velocity, not just the part pointing at the target, so
tangential drift bleeds off on its own.

**The orbiting was the anchor, not the steering.** Station is a **local offset on the owner**
— `followBack` along their facing (negative sits the droid ahead of them), `followSide` off one
shoulder — so it turns with them. The first version
read the owner's eye yaw *live*, and that is what orbited: a mouse flick threw the station point
across the owner and the droid dutifully flew the circle to chase it. The yaw is now **eased**
toward the owner's (`STATION_YAW_RATE`), so a deliberate turn walks the droid round at a rate a
machine would plausibly hold and a flick that comes straight back barely moves it.

Which shoulder is **not** the droid's choice: it takes the one the camera is not over, so it is
never the thing between the operator and what they are looking at, and it swaps live when they
hit the shoulder bind (**T**). `GetStationSide` reads `thirdpersonHorizontalG` and flips its
sign — which meant making that option **shared and `bNetworked`**, because `gratua_camera`
registered all three of its camera options inside `if (CLIENT)`. A client-only option is not
merely empty on the server: `ix.option.Get(client, key, default)` finds nothing in
`ix.option.stored`, hands back the caller's own default, and never once looks wrong.

The fix this replaces — a *latched world bearing* — cured the orbit by giving up on facing
altogether, leaving the droid wherever it happened to arrive however the owner turned. Deriving
the anchor from the **owner** keeps what the latch was actually for. An anchor derived from
where the *droid* is gets redefined by its own drift, so the spring only ever corrects distance
and nothing pulls it back sideways (measured: 6° of wander and 10 u/s while everyone stood
still). An offset on the owner has a restoring force in both axes wherever the droid has got
to, and needs no latch at all. Measured live on a deployed droid: the anchor resolves to the
**same offset in the owner's own frame at every yaw**, which a world bearing never did, and to
the side away from the camera. The offsets themselves are feel, not physics — tune them on the
chassis.

Two more, both found live:

* **Stuck means "not getting closer", not "not moving".** A droid grinding along a wall is
  moving plenty — sideways — and a raw-movement check reads that as healthy. One stalled 141
  units short of its target and sat there.
* **But being far from station is not being stuck either.** A droid trailing its owner across
  a room sits at a steady thirty-odd units and never gets closer, and judging on progress
  alone had it declare itself stuck and teleport every patience-interval while flying along
  perfectly happily. The gate now requires it to be *slow* as well: something that is moving
  cannot be wedged. Measured: **0 teleports** while chasing an owner around a room, against
  one roughly every 0.9s before.
* **The stuck check must not run at station.** Parked, "no progress" is true every tick, and
  the droid would step itself across the room once a second.
* **The spring never quite reaches zero.** Resting contact and physics jitter keep feeding it
  a small error, it answers with a small correction, and the droid wanders in a slow circle
  forever — measured at 12 u/s and 6 degrees of drift while nominally parked. Arrived *and*
  slow is now zeroed outright and steering stops, which took it to a flat 0.
* **The bearing has to be LATCHED.** Derived live from where the droid happens to be, any
  drift simply redefines the anchor, so the spring corrects distance and nothing at all pulls
  it back sideways. It is re-latched on a new follow order and whenever something other than
  its own steering has moved it.

It is solid to the world but **passes through people**, via `SetCustomCollisionCheck` plus
`ShouldCollide`. No collision group can express that (none is both bullet-hittable and
player-passable), and without it a 25 kg hull at flight speed body-checks whoever it follows.
Any impact damage that still escapes is zeroed by inflictor, so a droid can never hurt someone
by flying into them; ability damage is unaffected because it carries the owner as attacker.

An unreachable destination is abandoned on a **flat deadline from when the order was given**
(`MOVE_TIMEOUT`). The deadline cannot live on the stuck detector: a droid being stepped free
drifts nearer and further from a buried target, which re-arms any timer that resets on
progress, and it grinds forever. Measured: still trying at 6s, gave up at 13s, flew home.

## Lifecycle

The item is the droid's save file. Power is written back on every change that must survive
folding; the entity holds health and armour only while deployed, so a shot-up droid stays
fragile until it is folded and rebuilt.

Ownership is **self-correcting rather than hook-ordered**. `PostPlayerLoadout` was the obvious
place to clear a stale droid and it is wrong — `ITEM:OnLoadout` deploys from the same event,
so it folded the droid it had just spawned. Instead the droid stamps its owner's character id
and folds itself in `Think` if that no longer matches. Disconnect and death recall explicitly;
one droid per player is enforced in `Deploy`, because the Hands slot plus a bag of items would
otherwise let someone unfold a squad.

## Combat feedback

Accepted damage emits `CompanionDamaged(droid, dmginfo, absorbed, armorBroke)` after health
is updated and before a lethal hit removes the entity. The hitmarker plugin reports the
combined armor/health damage once, shows the armor layer and its break cue, and sends a kill
confirmation for destruction. Owner damage and non-positive damage produce no feedback.
Nextbot-owned drones inherit the same behavior; lab feedback remains suppressed.

Destruction plays `gc_companion_explosion`: a compact flame burst, sparks, short-lived smoke,
a warm flash and a positional explosion sound. It is cosmetic, uses stock particles and
`ix.fx`, and does not require LVS. Folding, owner cleanup and ordinary removal do not explode.
The `companion` suite exercises the real damage and hitmarker paths plus the client effect.

## Presence

It watches what it is working on; failing that, it looks where its operator is **aiming**
rather than at their face — a droid that stares at you while you aim elsewhere reads as a pet,
not an instrument. Parked (guard, or an arrived move) it watches the operator instead when it
can see them, which reads as a sentry waiting for orders. Line of sight is traced on a
throttle, since the answer changes on the scale of someone walking behind a pillar.

Idle motion is **authored, not slop**: the server holds the droid perfectly still, so a slow
two-rate hover sway and a bob are added client-side, fading out as it picks up speed because
purposeful flight should not wobble. It leans into where it is *about* to go rather than where
it has been — the smoothed velocity lags the real one, so their difference points along the
recent change, without dividing by a frame time that can spike. There is no facing deadband:
the wobble that looked like rotation was the droid physically drifting, fixed at the source,
and a deadband would only make real tracking read as stepping between angles.

Every hand-move goes through **one** `WarpTo`, so the effect cannot be forgotten at a call
site and the bearing latch cannot be left stale. A warp plays a deconstruct at the old
position and a reconstruct at the new one: a scan plane runs down the old silhouette and up
the new, with shards converging on the way out and spreading on the way in, so it reads as
being taken apart and put back together rather than simply vanishing.

A world-space **HUD** hangs over the droid for its owner alone, fading out with distance —
**nothing at all**. There is no world HUD. The panel lost its frame, then its labels, then its
subject line, and the bars that were left were still a readout *about* a machine standing in
front of you — owner-only, and inside a fade range. Condition is shown BY the chassis instead,
so everyone sees it and a droid across the room reads at a glance:

| Tell | Means |
| --- | --- |
| sparks | below `SPARK_HEALTH` — an electrical fault, the earlier symptom for a droid |
| sparks + smoke | below `SMOKE_HEALTH` — systems burning; both rates accelerate toward death |
| blinking red lamp | below `FAULT_POWER` — the blink shortens as the cell empties |
| chassis glow dimming | power running down toward `DIM_FLOOR` |

Two bands rather than a continuous ramp, so *hurt* and *about to die* are not the same effect at
slightly different rates. The lamp **blinks** because the blink is the signal and the colour
cannot be — the tech chassis' own glow is already amber. Emitters are throttled on an interval,
never run per frame: `ix.fx.Sparks`/`Smoke` build and finish a `ParticleEmitter` per call, which
is right for a weapon impact and ruinous for a sustained state on twenty droids.

Working on someone means holding station **off to one side** (`standoffRange`), not hovering
inside their head, and every routine that lands pulses an aura on its subject — a ring that
climbs them and fades, keyed one-per-subject so a sustained routine pulses rather than stacking
into a wall of light. A short additive ribbon streaks while it moves and collapses to nothing
while it hovers, swept from the hull **centre** — sampled at `GetPos` it trailed out from under
the droid rather than through it, and the centre is where the glow already sits.

## Giving orders

One front end: a standalone overlay on **I**, built from `ix.companion.BuildEntries`.

It is deliberately **not** a popup panel and never shows a cursor, and that is also why the
hand wheel's `DROID` category was removed rather than kept beside it. A wheel captures the
mouse to drive its segments, so by the time the player clicks, the server's eye trace no longer
points where they were aiming — it misses, the heal
falls back to the owner, and the droid reports "they are not hurt" about a player who was
pointing at a wounded bot. The overlay leaves the crosshair live, scrolls with the mouse wheel
(`invnext`/`invprev`) and fires on `+attack`, so the trace the server runs is the one the
player is looking down. It names its current target under the crosshair, resolved from the
same live trace, so what it says is what the server will act on.

Every one of those binds is consumed while the overlay is open, so selecting a routine cannot
also fire your weapon.

## Modules

Found or crafted **items**, installed into the droid item and stored in its data. Gating lives
on `ix.meta.companionModule` (modules are defs, not entities): `FitsChassis`, prerequisites
via `requires`, and refusal to install twice. Abilities name the module that carries them; an
ability with no module is innate to the chassis. Both module and power are read from **item**
data, so "can I use this?" answers identically folded or deployed.

Installing lives on the **droid**, not the module, and has two entry points that share one
implementation (`ITEM:InstallFrom`) so they cannot disagree about what is allowed:

* drag a module onto the droid — `ITEM.functions.combine`, which Helix runs on the item being
  dropped *onto*, with the dragged item's id in `data[1]`;
* **Install ▸** on the droid, an `isMulti` submenu listing every module in the bag *or the
  equip inventory* that fits this chassis and is not already in.

## Orders

Registered, not hardcoded — `ix.companion.RegisterOrder(id, def)` with defs in `orders/`,
behaviour on `ix.meta.companionOrder`. The registry is the single source for the overlay rows
*and* the netstream whitelist, so an unregistered id simply cannot be given and the two can
never drift apart.

| Order | Behaviour |
| --- | --- |
| `follow` | shoulder station, no autonomous action |
| `move` | fly to a point and **hold it** — arriving is not completion; only an unreachable destination ends the order, and only before it has arrived |
| `guard` | hold a point and decide for itself inside its radius: speciality first, then drive off whatever is close |
| `assist` | **escort** that person and treat whoever within radius needs it most, them included — not a fixation on one subject |

`RegisterOrder` **rebuilds** its ordered list from the map rather than appending. Appending
survives a Lua refresh by listing every order once per refresh — four, then eight, then
twelve, with no error anywhere. Caught live and pinned by the suite.

### The decision is pure

Choosing who to help is the part worth testing, so it takes plain numbers and flags rather
than entities:

```lua
ix.companion.Classify(mode, subject)   -- urgency, or nil for "nothing to do"
ix.companion.PickSubject(subjects, mode)
ix.companion.RoutineFor(chassis, mode, subject)
```

Urgency beats proximity (someone on the floor across the room outranks a scratch at arm's
length); equal urgency breaks on distance rather than on whatever order the entity sweep
returned. The scan keeps running **while a routine is in progress**, so a droid does not
commit to the first patient it found and ignore the man bleeding out beside it — but it only
switches for a clearly worse case (`SWITCH_MARGIN`), or two equally hurt people would make it
flip between them and treat neither.

A sustained routine that ends **without ever landing a tick** tells the owner why. Ending
after doing some good is just "they are better now" and needs no announcement; ending having
done nothing is indistinguishable from the droid ignoring you, which is exactly how ordering
a heal on someone at full health used to read. The entity reads live entities into that shape in `DescribeSubject` and does nothing
else clever. Sweeps are throttled — a sphere query per tick per droid is invisible with one
droid out and miserable with twenty.

Orders resolve their subject from the **owner's own eye trace on the server**; the client
sends only an order id.

### Fold, unfold and finding the droid

Always through `ix.companion.FindEquipped(character)`. Equipped items are **moved into the
character's equip inventory** by the slot system, so a droid in your hands is not in your bag —
scanning only `character:GetInventory()` finds nothing and the overlay silently hides itself
while a droid is flying beside you. The client tracker is likewise self-registering from the
entity's own `Think` rather than caught on `NetworkEntityCreated`, which misses every droid
that already existed when the code loaded — and an unset tracker falls back to a throttled
scan rather than to "no droid", because the alternative greys out every row while a
droid is flying beside you.

Fold and unfold are **one message the server decides** (`ixCmpToggle`). Letting the client
pick sent an unfold to a droid that was already out whenever its tracker was empty, which is
why folding appeared to do nothing.

## Not built yet

Balance numbers are a first pass. Nothing spawns the droid or module items yet — they need
vendor or loot entries to reach players. The droid has no combat targeting of its own beyond
the tech chassis' arc, which is deliberate.
