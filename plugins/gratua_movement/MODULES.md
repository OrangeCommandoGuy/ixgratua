# Movement modules — mechanics reference

What each module in `movement/` does and the shape of its prediction story.
The general prediction contracts (rolled-back state, DTVars, dispatch order,
re-apply rules) live in `PREDICTION.md` — this file is the per-module map.
Modules are dispatched in id-sorted order from one engine hook per event
(`libs/sh_movement.lua`); each declares predicted DataTable vars via
`MOVEMENT:NetworkVar` (namespaced `ixMove_<id>_<name>`).

## Shared momentum layer (`libs/sh_momentum.lua`)

Every module that writes velocity routes it through `ix.movement.*` so the plugin
has one feel and one tuning surface. Two rules it exists to enforce:

* **Rates are per second, never per call.** `LerpVector(0.15, …)` and
  `Lerp(ft * 6, …)` close a fraction of the gap per *call*, so feel tracked
  tickrate (and, on the camera, framerate) — and `Lerp` overshoots outright once
  `ft > 1/k`. `Damp`/`DampVector` close the same fraction per *second* at any rate.
* **Steer momentum, never rebuild it.** The old shape was
  `SetVelocity(dir * speed)`, which discards everything the player built up.
  `Steer` decomposes velocity along the wish axis and rate-limits only that
  component — the lateral part bleeds, so a turn *arcs*. `Impulse` adds to the
  speed already carried along its axis (with a floor for standing authority and a
  `retain` for the perpendicular), so chained moves compound instead of resetting.

Primitives: `Damp`/`DampVector`, `Steer`, `Impulse`, `SoftCap` (drag above a
ceiling, not a clamp), `Smoothstep` (scripted move that ends at rest) and `EaseIn`
(ends at unit slope, so a vault hands back to real velocity with no step).

Tuning is plain constants on `ix.movement` — `ACCEL`, `BRAKE`, `TURN`,
`AIR_TURN`, `AIR_DRAG`, `CAP` (× run speed), `DRAG`, `BLEND` — **not** convars.
This file hot-refreshes in a live session, so editing a number here *is* the
tuning loop: no map reload, and no archived cfg value quietly outliving a default
changed in source. Both realms run the same file, so they cannot disagree.
Read them through `ix.movement.*` at **call time**; copying one into a
module-level local caches it at load and a refresh silently stops taking effect.
Verified headless by the `momentum` suite; the momentum-carry assertions in the
`prediction` suite pin the per-module behaviour.

## Unlock gating (`libs/sh_unlocks.lua`)

**Every technique is locked unless the character's class or one of its traits
grants it.** Grants are authored in `gratua_charclasses` as plain id lists:

```lua
CHARCLASS.movement = {"wallrun", "slide"}   -- charclasses/sh_<class>.lua
TRAIT.movement = {"grapple"}                -- traits/<category>/sh_<trait>.lua
```

Both are additive, so a trait can hand out a technique the class never had, and a
class `innateTrait` contributes its own grants. `CHARACTER:GetMovements()` resolves
the union (id → `"class"` / `"trait:<id>"`); `ix.movement.CanUse(client, id)` is the
gate.

**Enforced in the dispatcher, not per module** (`libs/sh_movement.lua`): the `gated`
events (`SetupMove`, `Move`, `StartCommand`, `CreateMove`, `CalcMainActivity`) skip a
module the character has not earned. That means a **new module is gated by default**
and the check cannot be forgotten, and it costs one cached lookup per dispatch rather
than a `hook.Run` per gate. The lifecycle events (`PlayerSpawn`, `OnPlayerHitGround`,
`OnPlayerJump`, `EntityTakeDamage`) are deliberately **not** gated — they are how a
module cleans up, and gating them would strand `ixSliding` / `ixTraversal` /
`ixGrappleAnchor` on a character who lost a technique mid-move while every other
module keeps yielding to that flag. For the same reason, losing a technique calls
`ix.movement.ResetFor`, which resets it exactly as a respawn would.

`ix.movement.BASELINE` is the free list, and it is the one place to look: `sprint`
and `dodge` (the always-available pair), `animations` (not a technique — gating it
breaks gesture playback), `jumpassist` (coyote time + input buffering, i.e. base-jump
feel), and `mantle` + `shuffle` (the playable baseline so an unclassed character can
still navigate). Move the last two into a class grant if you want them earned.

**Debug override:** the `movementUnlockAll` config (category *Movement*, **default
off**) opens every technique to every player, ignoring class and trait grants. It is a
Helix config rather than a convar so both realms read the same replicated value — a
server-only toggle would have the client predicting techniques the server refuses,
which is the exact divergence the gate exists to prevent. It answers through the same
"ungated" `nil` the absent-charclasses case returns, so it adds no second code path
that could drift from the real gate. Toggling it either way calls
`ix.movement.ResetUnlocks` on every character, which *drops* the cached grant set so
the next resolve sweeps: turning it **off** has to reset the techniques it had opened,
because a move used while it was on was never in anyone's grant set and the ordinary
revocation diff would find nothing to revoke and strand its mirror.

**Absent vs. empty are different answers on purpose.** No character, or no
`gratua_charclasses` at all, resolves to *ungated* — deleting that plugin must not
brick movement, and the offline harnesses have no character surface. A character that
*has* the system but was granted nothing gets an empty set, and really is locked to
the baseline. The grant set is cached on the character and invalidated on class-id
change or trait-table identity change (both O(1), no allocation); anything mutating
`traitData` in place must call `ix.movement.InvalidateUnlocks`.

Verified end-to-end by the `moveunlock` suite, which drives the real registrars and
the real dispatcher across both plugins.

## Stamina (`libs/sh_stamina.lua` + `movement/sh_stamina.lua`)

**Helix's stamina is replaced outright, and the reason is prediction.** Helix keeps the value
in a `stm` LocalVar written by a 0.5s per-player server timer. That is a plain net message: it
lags a full RTT and moves twice a second, so every predicted move that gates on stamina had a
gate the two realms could disagree about — the dodge starts on the client and not the server, or
the reverse. It also clamped `SetRunSpeed` from that timer, which is an unpredicted write to a
predicted field (the trap `sh_sprint` exists to own).

The value now lives on a **rolled-back DTVar** on the player, owned by the `stamina` movement
module (baseline-listed — it is a resource, not an earned technique). `stm` survives as a
one-way **mirror** the server pushes for readers that are not predicted and should not be: the
3D2D HUD, the medical vitals panel, the melee base, the scope. Never gate a predicted decision
on the LocalVar.

Both Helix plugins (`stamina` and this box's `stamina_enhanced` fork) are unloaded via
`SetUnloaded` for the next boot, and neutralised in-session by `sh_plugin.lua` — its per-player
timer removed and its hook fields cleared, or it would keep fighting our value.

**The API** (`ix.stamina.*`, mirrored onto the player metatable in `meta/sh_player.lua` so
existing `ConsumeStamina`/`RestoreStamina` callers need no change):

* `Get` / `GetFraction` / `GetMax` / `Has` / `IsExhausted` — reads.
* `Consume(client, amount)` — **gates and pays atomically**, returning false when unaffordable.
  Callers use it as the gate (`if (!ix.stamina.Consume(client, COST)) then return end`), so a
  move can never be granted unpaid. Dodge, air-dash and slide all do; before this they defined a
  `GetStamina` helper that was never called and spent unconditionally inside `if (SERVER)`.
* `AddDrain(id, fn)` / `RemoveDrain(id)` — **this is the integration point.** A drain is a
  per-second rate, and any system registers one without this module knowing it exists. Rates
  **sum** (two drains at once cost both) and are walked id-sorted so the float accumulation is
  identical on both realms. `sh_sprint` registers its own, off the same `IsSprinting` predicate
  that grants the speed — one definition, so the thing that costs and the thing that grants can
  never disagree.

**Spending is predicted, so it happens on BOTH realms.** The three spend sites used to sit
inside `if (SERVER)`, which was right for a server-owned LocalVar and is wrong now: the client
would never debit and the two values would walk apart every dash.

**The accumulation is keyed on a tick stamp, not `IsFirstTimePredicted`.** A per-tick
accumulator is the classic trap (`PREDICTION.md` §5): SetupMove re-runs for every unacked
command each frame, so an ungated `x = x + rate * dt` drains several times per real tick on the
client and once on the server. Gating on first-time-predicted fixes the rate but not the
divergence, because the realms then advance over different command sets. A tick stamp on a
rolled-back DTVar is idempotent per command on both realms with no realm-specific branch at all.
Pinned by the `prediction` suite (regen applies once across six replays, and still advances on
the next command — the second half matters, or a system that never regenerates would pass).
Measured live: 17.87/s against 18.0/s configured, the shortfall being tick quantisation.

**Exhaustion is a latch with hysteresis**, not a threshold: it sets at zero and clears only past
`staminaExhaustRecover` of maximum. At a bare `> 0` test it would chatter every command as regen
and drain trade the same fraction, and each flip is a sprint being refused and re-granted. While
latched, `sh_sprint` refuses the sprint *speed* — predicted, where Helix clamped `GetRunSpeed`
from a timer.

**Tuning** is `ix.config` (`staminaEnabled`, `staminaMax`, `staminaRegen`, `staminaRegenDelay`,
`staminaCrouchBonus`, `staminaExhaustRecover`, all under *Movement*), scaled per character by the
`staminaMax` and `staminaRegen` **charstats** so a class, trait or item modifies either the same
way. `staminaEnabled` off makes every gate pass, so a server can disable the system outright.
Note `staminaRegen` is now **per second**; Helix's 1.75 was per quarter-second tick.

## Restriction (`libs/sh_restrict.lua`)

**A restriction is another system taking the controls away for a while** — the GM
intermission, a 3D2D screen, a cutscene, a minigame. Any plugin declares one by
answering the gate; there is nothing to register:

```lua
function PLUGIN:PlayerMovementRestricted(client)
	if (client:GetScene()) then return true end
end
```

Return `true` or nothing. **Never return `false`** — Helix aborts a hook chain on
the first non-nil return, so a `false` would hide every other plugin's restriction
behind yours.

The dispatcher carries it out, and *where* it does is the whole point:

- **`StartCommand` / `CreateMove` — before the modules.** The command is cleared and
  the movement keys (`IN_FORWARD`/`BACK`/`MOVELEFT`/`MOVERIGHT`/`JUMP`/`DUCK`/`SPEED`/
  `WALK`) are masked off, so no module arms a dodge or a slide off input the player
  is not supposed to have. Attack and use are deliberately left on: restricting
  movement is not disarming, and a 3D2D screen still needs its clicks.
- **`SetupMove` / `Move` — after the modules.** Speeds, max speed and horizontal
  velocity are zeroed, so nothing a module wrote can hand the movement back.
  Vertical velocity is **kept** (except in noclip/ladder, where there is nothing to
  fall with) so a restricted player still obeys gravity and lands instead of hovering.

`ix.movement.IsRestricted(client)` is the query, and `PLUGIN:PlayerFootstep` /
`PLUGIN:EntityEmitSound` use it to silence the step a landing still fires.

**Disarming is a second gate, `PlayerActionsRestricted`**, answered the same way and
queried with `ix.movement.AreActionsRestricted(client)`. It masks `IN_ATTACK`/
`ATTACK2`/`RELOAD`/`USE`/`ZOOM`/`GRENADE1`/`GRENADE2` off the command at the same two
sites, and `PLUGIN:PlayerSwitchWeapon` refuses the switch while it holds. It is
deliberately separate from the movement gate because the five systems already on that
one — intermission, 3D2D screen, cutscene, minigame, loading screen — want their
clicks; a **stun** is the case that wants both, and answers both
(`gratua_statuseffects/sh_hooks.lua`). `ApplyCommandRestrictions(client, cmd)` runs the
pair; the move-data half is movement-only, since action keys on `CMoveData` drive
nothing.

A weapon can still put a shot out with no button down — `gc_base` releases a held
charge when `IN_ATTACK` goes up, which is exactly what stripping the key looks like to
it — so `SWEP:FireShot` checks the gate as well. That is the choke point every normal,
charged, burst and timer-driven shot passes through.

**What this replaced, and why:** every call site used to run `cmd:ClearMovement()`
from its own `SetupMove` and `return true` from `Move`. Measured in-game, none of
that did what it reads like. The engine builds the move-data from the command
*before* `SetupMove` runs, so the cleared command never reached that tick's movement
(`mv:GetForwardSpeed()` stayed 10000 across the call); the `return true` pinned the
player by skipping engine movement, which **banked their velocity** (451 u/s still
on the server when the freeze lifted) and desynced the realms (client read 0), and
it aborted the Helix hook chain every tick, taking every movement module and the
base gamemode's own `SetupMove` down with it. Verified by the `moverestrict` suite.

Gate and value hooks (`PlayerCanUseSlide`, `PlayerSlideDuration`, `CanEdgyLand`,
…) go through `ix.movement.RunGate(event, ...)` (`meta/sh_movement.lua`), not raw
`hook.Run`: these fire per command per player, and with no consumer anywhere the
dispatch itself was the entire cost (~670k empty dispatches per 3 minutes at 8
players). `RunGate` probes `HOOKS_CACHE`, `Schema`, `hook.GetTable()` and the
gamemode table, and skips the dispatch only when all four are empty — the moment
any plugin/schema/addon implements a gate, dispatch resumes with exact `hook.Run`
semantics. Consumers keep working normally; there is nothing to opt into.
One-shot announcements (`OnPlayerJump`, `OnPlayerAirDash`, `OnPlayerWallBounce`)
stay raw `hook.Run` — they are rare and something usually listens.

* **sprint** — the ground (and light air) momentum owner. Velocity is *steered*,
  not rebuilt: only the component along the wish direction is rate-limited and
  the lateral part bleeds, so a turn arcs and a 180 decelerates through zero
  instead of reversing the vector in one tick. It no longer hands speed above
  1.5× run speed back to the engine (whose ground friction there is a ~960
  units/s² wall that deleted every chain on landing) — it owns the coast at the
  brake rate. Airborne it touches velocity only, never the move-data, so the
  engine's own `AirMove` still owns air acceleration; all it adds is drift
  authority (`ix.movement.AIR_TURN`) and the drag that makes the soft cap real in the
  air. Yields to every other velocity-owning state, `ixTraversal` included — a
  mantle can run while `OnGround()` is still true and this used to fight the arc.
  All derived from rolled-back move-data velocity + `FrameTime()` — no per-tick
  Lua accumulator to drift.
* **jumpassist** — coyote time (a grace window after walking off a ledge where
  jump still counts as a ground jump) + jump buffering (a press just before
  landing fires on touchdown). The double jump checks the same coyote window
  so a press inside it is a ground jump. All four states ride rolled-back
  DTVars (`LastGroundTick`/`CoyoteUsed`/`BufferUntil`/`DoBufferedJump`), so
  both impulses re-fire on replay from rolled-back state and the old
  CurTime-matched re-apply stash is gone.
* **landing** — touchdown bleeds horizontal speed, scaled by how hard you fell
  (nothing below a 300 u/s fall; ~27% shed over ~0.4 s at 1000+). Replaces Helix
  `bastion`'s server-only `OnPlayerHitGround` velocity cancel, which was wrong
  twice over: it deleted *all* horizontal momentum, and `Entity:SetVelocity`
  writes the **predicted** `m_vecBaseVelocity`, so a server-only call mismatched
  every ack and fired a `Full latch reset` per landing.
  Two properties carry the whole design, both learned by breaking them:
  **(1) nothing is captured at the boundary** — the single `LandBrake` DTVar is
  re-armed from the *current* fall speed on every airborne command, so both
  realms already hold the same value on whichever command they touch down. An
  earlier shape kept an `Airborne` flag and a `FallZ` capture seized at the
  transition, which is the "landing stamps" hazard PREDICTION.md §3 rule 2 names
  outright, and it churned the `m_GMOD_*` block on every landing.
  **(2) it is a decaying brake, never a one-shot multiply** — `vel * retain` on
  the single touchdown command put the whole factor on different commands
  (measured live: server 609 vs client 527, and 527/609 = 0.865 was exactly this
  module's retain for that fall, with a 1.2-unit origin gap past the engine's
  0.5-unit correction threshold). Spread over ticks, a one-command offset costs
  one tick of brake (~20 u/s, ~0.3 units) and then decays to zero on both realms
  — §5c's self-healing sustained shape.
  Runs in `Move`, not `SetupMove`, so `sh_slide` reads the *unscrubbed* landing
  velocity when it sizes a slide (landing straight into a slide was the reported
  repro). Yields to the moves whose design is to carry landing speed (dodge
  landing roll, slide, shuffle slide, traversal, grapple) and to a landing that
  jumped, so it cannot re-break the chains `sh_sprint` protects.
  Gate: `PlayerCanUseLandingSlow`.
* **doublejump** — one extra directional air jump per airtime, spent until
  landing (`ixDoubleJumpTime` gates). Defers to the wall moves and coyote
  time so their jump presses aren't eaten. Adds to carried speed rather than
  overwriting it (an air jump out of a slide leap used to *slow* you from 900 to
  a flat 500), and with no direction key held it keeps the heading you already
  had — the old code left `direction` at `(0,0,0)` and stopped you dead in
  mid-air. Vertical is `max()`ed, so it never clips an ascent.
* **jumppack** — BO3 jetpack: an airborne jump PRESS opens the pack's window and arms
  it in one go, and HOLDING that same press fires a sustained boost (up-push + momentum
  redirect) from the next tick — jump, press, hold, two presses total. Arming used to need
  a separate RELEASE, which cost a third press once the opening press stopped being a
  visible double jump. The window is the pack's OWN (`ThrustWindowFor`) and deliberately
  does **not** key off `doublejump`'s `DJSpentTick`: `doublejump` is not in
  `ix.movement.BASELINE` and no class or trait in the schema grants it, so a pack that
  waited on a spent double jump was inert on every character that owned one. The ground
  jump's own held press cannot open the window — `Move` runs before the engine applies the
  jump, so the player is still `OnGround()` on the press tick and `KeyPressed` is false by
  the time they are airborne — so an ordinary held jump never dumps the tank.
  Wearing the pack **suppresses `doublejump`**: `PLUGIN:PlayerCanUseDoubleJump` in
  `sh_plugin.lua` returns false while `IsPackEquipped`, so the airborne press drives the
  pack instead of spending an air jump, and a character who has both does not get both.
  That veto is safe only because the pack no longer reads `DJSpentTick` — suppressing the
  double jump under the old coupling would have disabled the pack along with it.
  **It is the one technique that also needs an ITEM.** `items/sh_jumppack.lua` is a
  `base_bgclothes` (so it toggles the model's `Jetpack` bodygroup rather than swapping
  the model) and writes the `HasPack` DTVar on equip, clearing it on unequip, on drop
  and on the item being removed; `Move` refuses everything with it false, and `jumppack` is in `ix.movement.BASELINE` so the ITEM is its ONLY gate — a class/trait grant would be a second gate the item cannot open, and the pack would equip and do nothing.
  Baseline alone would make `ix.movement.CanUse` answer *yes* for a player with no pack, and `movementUnlockAll` would too, so the pack is registered in **`ix.movement.REQUIRES`** — a hard requirement `CanUse` and `CHARACTER:CanUseMovement` both consult **before** the baseline list and **before** the override. The unlock system answers *"has this character earned it"*; a requirement answers *"is it possible at all"*, and a debug config must not be able to lie about the second. Register anything else that is granted by an item the same way.
  The requirement deliberately does **not** gate dispatch. Skipping `Move` when the pack comes off mid-air would skip the very branch that calls `StopThrust`, stranding `ixThrusting` and a looping `CSoundPatch` with nothing able to clear them — the exact hazard the gated/ungated split at the top of this file exists to avoid. The module runs and refuses itself instead. The clear
  hangs off a `RemoveOutfit` override — the single choke point all three of those
  paths funnel through, unlike `OnUnEquip`, which the base's drop hook never calls —
  and it delegates to `self.baseTable.RemoveOutfit` rather than reimplementing the
  bodygroup teardown the way `sh_helmet` does. The set is on `OnEquip` **and** a
  `PostHook("Equip")` because the base only calls `OnEquip` from inside its bodygroup
  loop: on a model with no `Jetpack` bodygroup that call never happens, and a gameplay
  capability must not hinge on a `FindBodygroupByName` hit — on a model with no
  `Jetpack` bodygroup that path never runs at all. It is a
  **server-written** DTVar for the same reason `downed`'s is: equipping is
  server-authoritative, the client could never have predicted it, and what the DTVar
  buys over a netvar is a value `Move` can read on the predicting client with no RTT
  lag. Its `outfitCategory` is **`"Satchel"`** and that is not cosmetic: `inventoryslots`
  refuses any equip whose `y` slot is not `PLUGIN.slots[outfitCategory]` in its fixed
  1×10 map, so an invented category makes the item literally unequippable. `"Satchel"`
  is the free slot that does not collide with body armour (`model`) or the helmet
  (`Head`).
  `PLUGIN:PrePlayerLoadedCharacter` clears it, which runs *before* the incoming
  character's spawn and its `OnLoadout`, so loading another character resets the pack
  to unequipped and only that character's own equipped pack turns it back on.
  `PLUGIN:PlayerLoadedCharacter` then re-derives it from the character's own items.
  That is belt-and-braces, **not** load-bearing, and the distinction is worth recording
  because it was initially documented backwards: equipped items do live in a separate
  **equip inventory**, but `inventoryslots` overrides `invMeta:GetItems` to merge that
  inventory into `character:GetInventory():GetItems()`, which is exactly what Helix's
  `PostPlayerLoadout` walks — so `OnLoadout` *does* fire for a pack in an equip slot,
  and `ITEM:Call` populates `self.player` there. Keep the re-derive anyway: it is the
  only writer that reads the item data rather than trusting an event, so it repairs a
  flag that any missed equip left wrong. The item data is the source of truth; the
  DTVar is its mirror.
  **The client argument must never be taken from `item.player` alone.** The two equip
  dispatchers disagree about it: Helix's `PerformInventoryAction` sets `self.player` and
  calls `postHooks.Equip(item, result, data)` (arg 2 is the RESULT), while
  `inventoryslots` calls `functions.Equip.OnRun(item, owner)` and
  `postHooks.Equip(item, owner)` directly — no `self.player` anywhere, arg 2 a PLAYER.
  Dragging into the Satchel slot is the *only* reachable equip path in this schema
  (`CanEquipOrUnequip` returns false clientside for any `outfitCategory` item, so the
  right-click Equip entry is filtered out of the menu), i.e. the path where
  `item.player` is nil. `ITEM:ResolveClient` takes the passed value when it is a valid
  player and falls back to `self.player` then `self:GetOwner()`; `SetPackState`
  `ErrorNoHalt`s when nothing resolves, because the previous silent `IsValid` bail
  turned this into a pack that equipped, painted green, and did nothing until the next
  respawn.
  It is deliberately **not** cleared in `PlayerSpawn`: that method is also how
  `ResetForRagdoll` and `ix.movement.ResetFor` reset a module, so clearing it there
  would confiscate the pack on the first ragdoll and leave nothing able to give it
  back. Pack ownership is item state, not movement state — only the item and the
  character-load reset write it.
  The thrust loop is a **`CSoundPatch`** (`CreateSound` + `:Play()`/`:Stop()`, the
  idiom `sh_flamethrow` and LVS's own `lvs_fighterplane_thruster` both use), not
  `EmitSound` + `StopSound`: a `CHAN_AUTO` emission has no stable channel to stop,
  so the loop outlived its session. And the stop sits **above** the `Thrusting`
  early return, because the patch handle is a plain field and the mirror rule at the
  bottom of this file applies to it exactly as it does to `ixThrusting` — behind the
  guard, any path that leaves the DTVar false with the handle still set (a death
  before respawn, the pack being unequipped on a command that had already stopped)
  strands a looping sound with nothing able to stop it.
  The nozzle effects are `cl_jumppack.lua`, drawn for every thrusting player as two
  families of layers working in tandem. The **Lua layers** are LVS's own idiom: a
  `DrawBeam` energy column per nozzle (a wide dim halo over a bright core, its lateral
  drift a sine of `CurTime` and segment index, never `VectorRand`, so the water
  reflection sees the same flame as the main view), an additive glow sprite and a
  near-white core sprite at the mouth, LVS `flamelet1..5` particles spawned at
  `FLAME_ORIGIN` along the column so the beam appears to break down into fire partway
  out, and smoke puffs spawned shorter along the exhaust than the fire, buoyant in the
  NOZZLE's frame (`direction * -SMOKE_LIFT`, not world-up, or the plume peels off the
  flame the moment the player tilts) and keeping `SMOKE_INHERIT` of the player's
  velocity so they lag into a trail. The **shader layers** ride the same nozzles: each
  keeps a ring of gas parcels (position, exhaust velocity and throttle at emission,
  pushed every `SAMPLE_INTERVAL`) re-integrated analytically every frame (exhaust speed
  under linear drag, `EXHAUST_INHERIT`, `EXHAUST_BUOYANCY`) into a chain that
  `ix.shader.DrawPlume` billboards as one ribbon - `plume.thruster_smoke` (alpha) under
  `plume.thruster` (additive) - where `u` is each parcel's AGE fraction of `TRAIL_LIFE`
  (so the shader's gas-attached turbulence rides its parcel instead of sliding through
  the strip) and the vertex alpha is the throttle the parcel was BORN with (so a cut
  engine dies from the nozzle outward). Because the parcels are integrated in the
  world, the ribbon bends into a trail behind a moving flier for free; the particles
  give it volume from any angle, including straight down the axis where a billboarded
  ribbon is edge-on. A `field.nozzle` halo and a `haze` emitter sit at each mouth.
  One envelope drives all of it: the Lua spawns key off the `Thrusting` DTVar as they
  always did, while every drawn layer's alpha rides a client-smoothed throttle
  (`THROTTLE_RISE`/`THROTTLE_FALL`, plus an ignition `KICK` on the ribbon's intensity),
  and state is simulated once per `FrameNumber` so the reflection pass cannot
  double-step it. Both nozzles are `LocalToWorld`-composed against bone **`j1`**, so
  `LEFT_POS`/`LEFT_ANG`/`RIGHT_POS`/`RIGHT_ANG` are plain locals to tune per model, and
  the resolved angle's *forward* is the exhaust direction.
  Fuel is a time BANK that only drains during an open thrust session
  (`ThrustSession` deadline model — remaining is a pure function of bank +
  session start + synced clock). A per-tick `used -= tick` accumulator drained
  over a DIFFERENT command set on the predicting client and cut off early;
  the session model can't drift mid-session. Refills on each fresh double jump.
  The momentum redirect is per-second now; as a fixed 0.1-per-call lerp the
  jetpack's turn rate was a function of server tickrate. Closing a session stamps
  a `ThrustNext` cooldown (`COOLDOWN`, 0.75 s at time of writing) so a jump *pump* — release,
  re-press, release — can't open a fresh session every press and re-run the climb
  ramp for a few ticks of fuel each time. It gates only the START, so a held burst
  is untouched, and it clears on landing (a fresh double jump is required anyway,
  so carrying it across a landing would just break a quick re-jump). The stamp
  rides a DTVar and `StopThrust` gates on the rolled-back `Thrusting` rather than
  the plain mirror: off the mirror the replay of the closing command skips the
  write and the client lets through a burst the server refused.
* **airdash** — dodge key in the air dashes toward held keys (or aim). Reuses
  the predicted IN_GRENADE1 bit sh_dodge stamps in CreateMove; recharges on a
  timer during airtime; predicted-DTVar cooldown (`AirDashNext`) rolls back.
  Compounds with the speed already carried along the dash axis and keeps a third
  of the perpendicular, so a dash mid-fall arrests the drop instead of deleting
  both it and your forward speed. The `IsGestureSlotBusy` gate is gone: gesture
  tweens exist only server-side, so the server refused dashes the client had
  already predicted — a guaranteed mispredict after any jump-slot gesture.
* **dodge** — ground roll. Predicted state is `DodgeDir`/`DodgeStart`/
  `DodgeEnd` DTVars (the roll's source of truth); `client.ixDodge` is KEPT as
  a plain cross-plugin mirror because remote clients have no DTVar accessors
  (Facepunch #892) — mirror = display/gameplay, DTVar = prediction. SetupMove
  only detects and records; every velocity write happens in Move. The LANDING
  roll seizes its heading from the current command's view angles
  (`GetCurrentCommand`), never `EyeAngles()` — entity angles re-read the live
  camera on every replay of the landing command, so a mouse turn during the
  unacked window aimed the client's roll away from the server's for the roll's
  whole duration: the single largest "landing fires a huge pred error" source. The launch
  keeps most of the perpendicular momentum (the sustain always did; the launch
  tick was the one place a roll threw away the motion you rolled out of) and the
  decay is per-second rather than a fixed 15%-per-tick lerp.
* **powerdodge** — the empowered dodge variant, delegated from PLAYER:Dodge
  when allowed; owns its aura particle networking and fall-damage immunity.
* **shuffle** — double-tap walk to hop; crouch shortly after breaks into a
  small self-contained slide (deliberately NOT sh_slide's slide) — a wish fed
  along a captured heading with clock-decayed speed. The double-tap ARM stamp
  rides a DTVar (`ShuffleArm`) and the detector checks fire-before-arm, so one
  press can never arm and fire in the same command. The old plain-field stamp
  armed on the first prediction and FIRED on every replay of the same command —
  a phantom ~1200 u/s hop per single tap for anyone with latency (the listen
  host never replays, so never felt it), which is why "shuffle false-triggers
  on remote players" was the bug report. The slide window clears in
  StopShuffleSlide, not at slide start, so the start command's replays re-fire.
* **slide** — BO3 slide: sprint+crouch locks heading, boost decays to run speed,
  crouch held, strafe locked; jump converts momentum into a leap. Stamina cost +
  cooldown — the cooldown on a DTVar (`SlideNext`), because it is stamped BY the
  starting command: as a plain field it blocked that command's own replays and
  the whole slide evaporated from the client's re-prediction (a violent snap at
  every slide start under latency). The boost now *compounds* with entry speed and is recorded as the
  slide's peak (`SlideSpeed` DTVar) so the decay runs from what you earned, and
  the velocity is damped toward that decaying target rather than assigned to it —
  entry used to jump ~200 → 900 in a single tick, the most violent transition in
  the plugin. Heading/boost come off rolled-back move-data; decay on the synced
  clock; SFX/stamina server-only.
* **slam** — air slam down-impulse, now keeping part of the horizontal so it
  arcs forward-down instead of dropping straight out of the sky, and stacking
  onto an existing fall (clamped) so a faster drop lands harder. `SlamUsed`
  (per-airtime gate) and `SlamArmTick` (the 0.25s post-jump arm window) are
  predicted DTVars, so a re-predicted firing command re-fires naturally, and
  sh_dodge reads `SlamUsed` straight off the DTVar to suppress the landing roll.
  The post-land bounce was cut, so a slam now simply ends on the ground and the
  **landing** module scrubs whatever horizontal the slam left.
* **mantle** — vault + mantle traversal: geometry probes decide (thin low lip
  → vault over with momentum; thick/tall ledge → climb onto). Start/end/clock
  seized on both realms so the arc predicts; SFX + gesture server-only. The
  networked `ixTraversal` flag drives the lean camera and animation side pick.

  **The scripted path rises clear, glides over, descends late — and every origin
  write is a swept hull trace, never a teleport.** The original straight lerp with
  a mid-arc bulge was measured against seven recorded vaults on `rp_crisis_ivent`:
  every one put the hull *inside* the ledge for the first third of the arc (up to
  30u deep) — the gate validates the start and the landing, never the path, and the
  obstacle a vault crosses tops out *above* the landing (a rim onto lower ground),
  so no ease along that line can clear it. The engine then saw a hull-in-solid
  player, and its stuck resolution is NOT predicted state (static per-realm
  throttle tables) — client and server could resolve the penetration on different
  ticks. That was the intermittent mantle/climb "pred error": a pure single-axis
  origin split that grew ~2.8u per command while the arc scripted on, and collapsed
  at the exit.

  `TraversalPath` was tuned against those seven arcs live until they traced
  0-in-solid (the raw lerp: 104/287 samples in solid): rise to
  `max(start.z, end.z) + arcHeight` by `RISE_END`, plateau, descend after
  `DESC_START` — and during the rise the hips **pull back up to `PULL_BACK` (8u)**,
  because the measured rims have overhanging caps, so a straight vertical rise at
  the start clips them. `SweepTo` clamps every write against static brushes
  (`MASK_SOLID_BRUSHONLY`, so both realms clamp identically; a corner-blocked exit
  takes a rise-then-over two-leg). Verified in-vivo after the change: 2100+
  traversal commands, zero hull-in-solid samples, zero latch resets.

  The old per-kind ease rationale (vault linear for a velocity-continuous exit,
  mantle smoothstepped) is superseded: both kinds ride the same path with a
  `Smoothstep(Smoothstep())` horizontal. The vault's explicit exit velocity
  (`(end-start)/duration`) still hands momentum back at the end; if the entry feels
  interrupted at speed, `RISE_END`/`PULL_BACK` are the knobs.
* **wallrun** — side/diagonal probes attach a run (longer anchor reach once
  attached so uneven walls don't drop you); refuses inside corners (normal
  dot), walls you face head-on, and dangling right above the floor; a brief
  grace covers one-tick trace misses along seams. Timeout → slip; jump off →
  reattach cooldown (`WALLJUMP_COOLDOWN` + `REATTACH_DELAY` chain corridors).
  Both the along-wall speed and the vertical now *converge* rather than being
  hard-set: attaching at 900 used to drop you to a flat 380 in one tick, and
  attaching mid-fall was an instant −400 → +5 stop. The wall-jump keeps its
  designed launch vector and only scales the magnitude when you were already
  carrying more (bounded, z re-clamped). All pure in the rolled-back velocity, so
  none of it needs a capture. Predicted DTVars + `client.ixWallRunning` mirror
  for camera/anim/others.
* **wallbounce** — air jump near any wall (probed all around, no need to
  face it) kicks off: tangential momentum kept, push along the normal, upward
  boost; bounded kicks per airtime. `PLAYER:CanWallBounce` carries the full
  gate and is shared with the double jump's deferral so they always agree.
  Vertical is `max()`ed — kicking off while already rising used to clip the
  ascent back down to the bounce's own lift.
* **wallclimb** — one-shot sharp upward boost when airborne low against a
  tall wall (long cooldown) — a kick onto a ledge, not an elevator. Impulse
  sized from replicated gravity, `max()`ed against the climb you already had,
  and it keeps three quarters of the approach speed (was half) so the kick
  carries you onto the ledge rather than pinning you to the wall.
* **levitation** — float; eased into the hang rather than dropping 90% of the
  velocity in one tick. Seeds in SetupMove off `mv:GetVelocity()` onto
  rolled-back DTVars (`LevEndTick`/`LevSavedVel`), so the exit restore is
  guard-free now — the restore stays an exact one-shot, deliberately *not*
  damped. StartCommand only juggles gravity off the same DTVars.
* **grapple** — a thrown hook on a hand-rolled rope, ported from *Grappling Hook
  Extreme*. **Hold** the grapple key to wind up (cone scan + trajectory preview),
  **release** to throw, **press again** to recall. The throw is a projectile with
  real travel time: the anchor is picked at the release, the tether engages only
  when the hook lands, and `LandTick` is a synced deadline both realms derive from
  the same command (`dist / THROW_SPEED`, clamped) — so the flight needs no
  networking to stay in sync.

  **Targeting is crosshair-first.** The centre ray answers on its own; the cone
  (3×6 probes over a 0.15 spread) is pure *miss forgiveness* behind it, ranked by
  nearness to the crosshair and only for the closest `CONE_TRIES` candidates. It
  started as the addon's scored cone and that was wrong twice over: the score
  *penalised distance*, so a nearer off-axis surface could out-score the thing under
  your crosshair and the preview landed somewhere you were not pointing; and the arc
  check sat inside the comparison, running once per improving candidate — up to 855
  traces a scan. The centre path is now ~11 traces, **measured live at 0.052 ms
  (0.34% of a frame at 66Hz)**, which is why the aim scan can run every command
  instead of on a 16Hz throttle that visibly stepped.

  A wall whose normal is near-horizontal still gets a second probe over its lip, so
  aiming at the face below a ledge puts you on top of it — the reference addon's
  snap, without its refusal to anchor anything that is not a ledge. Both probes are
  `MASK_SOLID_BRUSHONLY` (this gates a move, so static geometry only). The scan runs
  again on the throw command itself: the cached one the aim preview draws is
  display-only, or the client would fire at a target the server never computed. The
  drawn reticle glides toward the scanned point (`cl_grapple.lua`) and snaps when the
  jump is large enough to be a different surface — interpolating across that gap flies
  the reticle through open air.

  **On the rope**: `IN_JUMP` climbs (reels in, and drives the along-rope speed to
  `CLIMB_PULL`), `IN_DUCK` pays out, WASD adds tangential acceleration off
  `mv:GetMoveAngles()`. `Rope` is the length the reel drives, `Tether` damps toward
  it (`ix.movement.Damp`, per second — the addon's `Lerp(10*dt, …)` was per call and
  so tracked tickrate). When `dist > Tether` the rope is taut: inward speed is
  absorbed at 0.75 and the origin is hull-traced onto the sphere. Reaching 55u
  detaches and pops you up onto the ledge.

  **Everything predicted rides DTVars** — `Anchor` (non-zero = tethered, and the
  flag every other module yields to), `Target` (in flight), `Tether`/`Rope`,
  `FireTick`/`LandTick`/`NextTick`. Nothing needs a re-apply guard: each command
  re-derives from state the engine rolled back. `Anchor` stays zero during flight
  on purpose, so the other modules do not yield to a hook that has not bitten yet.

  Because climb and descend are `IN_JUMP`/`IN_DUCK`, **every module that reads those
  bits yields on `Anchor`**: doublejump, wallbounce, jumpassist, airdash, wallrun,
  slide, mantle, wallclimb, slam and shuffle. Without it a climb press also spends a
  double jump, and a descend press fires a ground slam. If you add a module that
  reads `IN_JUMP` or `IN_DUCK`, it needs the same yield — grep `"grapple", "Anchor"`
  for the shape.

  A press while the hook is out **recalls** it, and a `Latched` DTVar swallows the
  release that necessarily follows that press — without it one tap recalled the hook
  and immediately threw it again.

  **Ground release is for a swing that ended, and nothing else.** Two separate
  "the hook vanished" reports came from this one rule. A single tick of `OnGround()`
  used to release — and the tether caused that contact itself, since the taut branch
  teleports you onto the rope sphere, which grazes your hull on terrain you are
  swinging over at speed. And releasing on the ground *at all* is wrong until you
  have left it: throw from a standstill, keep standing, and the hook you were setting
  up a climb with retracted under you. Release now needs all of — you have been
  airborne on this rope (`Flown`), contact persisted past `GROUND_SETTLE`, horizontal
  speed under `GROUND_RELEASE_SPEED`, and climb not held (that is someone pulling
  themselves back up). `Swing` is the single owner; the old `OnPlayerHitGround`
  detach was deleted rather than kept in sync.

  There is deliberately **no timeout**. The tether ends by recall, by arrival, or by
  settling after a swing — all three player-driven. A clock is precisely what produces
  "it disappeared for no reason", and the 15s cap it replaced did exactly that on a
  long climb.

  **The arc is checked against the world.** A parabola from the eye to the target
  bulges upward, and a naive one sails straight through ceilings to whatever the
  crosshair happened to rest on. `ix.movement.GrappleBow` walks the arc in ten hops
  and takes the *flattest bow that is clear* from `{1, .55, .3, .12, 0}` — a wide
  throw outdoors, a near-flat line down a corridor — and returns nil when even a
  straight throw is blocked, which is what makes a target behind cover genuinely
  unhookable. The chosen bow rides a DTVar so the flight, the rope and the preview
  all bend identically. Measured live on `rp_crisis_ivent`: of 70 sampled
  directions 51 keep the full arc and 19 flatten, all of them 1000u+ shots.

  The hook itself is `ix_grapple_hook` (`entities/entities/`): a scripted arc rather
  than a physics prop, with the reference addon's damped-sine settle on impact. It
  draws its own rope — a predicted DTVar does not exist on a *remote* player
  clientside (garrysmod-issues #892), so the old DTVar-driven rope in `cl_hooks.lua`
  only ever drew for the local player.

  **The rope is simulated, not a line.** A 32-segment beam with, from the reference:
  a *spring-driven sag* (negative while the hook is in flight so the rope trails the
  throw, a real hanging sag once you are anchored and standing, pulled to zero the
  moment your weight is on it — a lerp here reads as rubber, the spring overshoots
  and settles); *corner wrapping*, pinning up to eight nodes just off any surface
  that blocks the run back to your hand and dropping them again as they clear; a
  *whip wave* along the rope while the hook flies, fading as it lands; a *snap
  shudder* for 0.25s on impact; a *velocity drag spring* so a hard swing throws a
  visible bow into the line; and a ground clamp so it does not sink into the floor.
  Render bounds are stretched to the thrower or the rope culls with the hook model.

  **The throw preview** (`cl_grapple.lua`) draws two layers and nothing else: the
  hook's flight path, ending exactly on the impact point, and a reticle lying *flat
  on the surface it would bite*, oriented by that surface's normal
  (`cam.Start3D2D` in the plane whose normal is `ang:Up()`). The reticle is amber
  with an upward chevron when the target is a ledge that will lift you onto it, cyan
  when it is a plain face you would hang from — red stays reserved for things being
  wrong. A brief corner flare fires on acquisition, and the distance in metres sits
  under it in screen space, reusing the schema's `gcMetreSuffix`.

  Two things it deliberately does **not** do. The line is flat unlit colour, never
  the rope texture — out here a rope texture reads as a physical rope rather than an
  instrument. And nothing is drawn past the impact point: an earlier pass hung a
  dashed plumb line from the anchor to the floor as a height cue, and it read as the
  rope falling away from the thing you were aiming at.

  It registers through **namespaced `hook.Add`, not `function PLUGIN:`** — two files
  in one Helix plugin declaring the same PLUGIN hook silently overwrite each other,
  last include wins. `cl_hooks.lua` already owns a `PLUGIN:HUDPaint` and includes
  after this file, so the label never drew until it moved off the PLUGIN table.

  Arc maths is shared in `libs/sh_grapplearc.lua` — the projectile, the rope, the aim
  preview and the throw's own obstruction walk all have to agree on it exactly.
* **downed** — the last stand crawl (baseline-listed). `gratua_medical` owns the STATE
  — who is down, for how long, who may pick them up — and this module owns only what
  being down does to movement and to the body, so the two are separable: delete the
  medical plugin and the module goes inert, because its visual gate gives up when
  `CHARACTER:GetDowned` does not exist.
  The `Downed` DTVar is written **server-side**, which the no-server-only-writes rule
  in PREDICTION.md §3 would normally forbid. It is correct here because collapsing is
  server-authoritative damage: the client could never have predicted the transition, so
  there is no divergence to fire a latch reset — the DTVar is being used as the
  server→client channel §3 says player DT vars actually are, and what it buys is a value
  `SetupMove` can read on the predicting client, which a netvar (one RTT late) cannot
  give without mispredicting the crawl at both boundaries.
  Suppression of every other technique is **one key-strip in `StartCommand`**, not a
  gate per module: `StartCommand` runs for ALL modules before any `SetupMove` does, so
  clearing `IN_JUMP`/`IN_SPEED`/`IN_GRENADE1`/`IN_GRENADE2` there is seen even by the
  three that sort ahead of `downed` (airdash, dodge, doublejump) and whose spare bits
  were stamped in a `CreateMove` that already ran. Forcing `IN_DUCK` is what stops
  mantle (it refuses while ducking, `sh_mantle.lua:363`) and shrinks the hull to fit the
  crawl. `sh_sprint` is the one module that needed a real yield, added to its
  `IsOwnedElsewhere`: the crawl caps speed in `SetupMove` but sprint re-raises
  `SetMaxClientSpeed` in `Move`, which runs later.
  Animation reads the **character var**, not the DTVar, because `CalcMainActivity` runs
  for remote players and clientside `SetupDataTables` only ever fires for the local one
  (Facepunch #892). Direction comes off velocity for the same reason — a remote client
  has the velocity but not the command. The scripted one-shots (collapse, get-up, revive)
  arrive as a sequence NAME on the `ixDownAnim` netvar so this module keeps no copy of
  the medical plugin's clip list, and they are checked **before** the downed gate: the
  get-up clears the state before it plays, so gating it would suppress the one clip that
  has to run on the way out. Crawl picker + direction mapping are pinned by the `medical`
  suite; the crawl's stateless re-derive by the `prediction` suite.
* **animations** — gesture/sequence side of the moves.
* **cl_movementcamera** — a gratua_camera STAGE (not a raw CalcView hook)
  running after the stock pipeline, leaning/bobbing off the local player's
  PREDICTED flags (`ixWallRunning`/`ixSliding`/`ixThrusting`) — zero lag, no
  extra networking, composes with the rig. Its lean/bob smoothing is `Damp`, not
  `Lerp(ft * k, …)`: the latter closes its fraction per FRAME, so the lean
  settled faster the higher your FPS and overshot outright below ~1/k fps.
* **cl_jumppack** - the nozzle effects, described under **jumppack** above.
  Fuel is read out by the 3D2D HUD (`gratua_3d2dhud`, an arc on the gauge), NOT by
  a screen-space bar; the old `DrawThrustBar` in `cl_hooks.lua` is gone.
  All the Lua layers (beam column, sprites, flamelets, smoke puffs, ground dust and
  debris) share one `flicker` term seeded with the nozzle index so the pair does not
  pulse in lockstep, and the shader ribbon rides the same nozzle slots. A
  `DynamicLight` puts the pack's light on the player and the geometry around them; its
  key is a private base (`LIGHT_KEY_BASE`) plus `EntIndex() % 64`, never a bare entity
  index, because `DynamicLight` shares one key space with the ENGINE's own entity
  lights and a raw index lands right in it.
  **Ground wind** is the LVS repulsorlift downwash (`lvs_base`'s `DoVehicleFX` ->
  `lvs_physics_dust`) rebuilt for a player: one downward trace per player per
  `WIND_INTERVAL`, then a radial dust sheet (negative start size growing to 400, high
  air resistance, slight upward gravity) over an upward debris burst, both tinted from
  `render.GetLightColor` at the impact so the plume matches the map's own lighting.
  The same trace is cached on the trail and drawn every frame as the shader **wash**:
  a `field.wash` disc and a pulsing `field.washring` on the hit surface plus a `haze`
  emitter just above it, scaled by the throttle so it dies with the engine. Strength
  is `1 - trace.Fraction`, so it fades out with altitude and stops at `WIND_RANGE`.
  The surface test is a **deny** set, not a whitelist, and that is the whole lesson:
  as `WIND_SURFACES = {dirt, sand, grass, ...}` the dust vanished on most real maps,
  because `util.GetSurfacePropName` answers `default`/`tile`/`brick`/`wood` far more
  often than the three names LVS lists. Paired with `MASK_SOLID_BRUSHONLY`, which
  cannot see the props people actually stand on, it deleted the effect outright.
  Culls here fail OPEN: unknown surface = draw. The trace is `MASK_SOLID` with a
  hoisted `WindFilter` that rejects players, so it still finds props and displacements
  without putting a dust plume on the head of whoever you are hovering over. LVS's
  own effect could not simply be dispatched: it calls `Ent:GetParticleEmitter`, an LVS
  *vehicle* method a player does not have.
  Both the jet and the wind ride global interval stamps, not per-frame work, because
  this hook fires once per rendered VIEW (water reflections, RT monitors) - per-view
  spawning would multiply the particle count and the traces by the view count; the
  throttle and the parcel push run only when `FrameNumber()` changes for the same
  reason. Its `PostDrawTranslucentRenderables` guard skips arg 1 (depth) and arg 3
  (the real 3D-skybox pass) only: arg 2 is true on the MAIN view whenever skybox
  pixels are VISIBLE, so guarding on it deletes the jets exactly when the camera can
  see sky. Trails are keyed weakly by player and dropped the moment nothing is left
  to draw; a dead player's trail is dropped at once, because a ragdolled player's
  entity is not where the body is.
* **predtrace** — the desync capture tool (baseline-listed, off by default).
  `ix_movement_predtrace 1` prints the exact field that diverged per command,
  client value vs server value — see PREDICTION.md §7b. Opt-in is **per player
  and admin-gated server-side**, deliberately not a replicated convar: one flip
  of a replicated convar would start ~66 snapshots/second for every player at
  once. Off, the cost is one boolean read per command.
* **cl_speedlines** — cosmetic peripheral streaks at speed; FOV feedback
  lives elsewhere.

House rules seen across modules: wall/geometry probes are
`MASK_SOLID_BRUSHONLY` traces (static geometry only, identical on both
realms) — as of the 2026-07 desync pass this is actually enforced everywhere a
probe GATES a move (doublejump's climb check, wallbounce, wallclimb's ground
probe, slam's ground distance, grapple's anchor); mantle/vault keep
`MASK_PLAYERSOLID` so furniture stays vaultable but filter out ALL players,
whose interpolated client positions are the realm-divergent case that matters.
Sounds/particles/stamina are server-only; every cross-module gate reads the
plain mirrors (`ixSliding`, `isvector(ixDodge)`, `ixTraversal`,
`ixWallRunning`) so dispatch order can't matter.

**Clearing a mirror must never sit behind that move's own predicted flag.** The
mirrors are plain fields: they are not rolled back and they do not converge on the
server, so any path that leaves the DTVar false while the mirror is still true —
a rewind, a server-side clear, or the module being gated off mid-move — strands the
mirror with nothing in the plugin able to clear it. Always write
`client.ixFoo = false` *before* the `if (!self:PGet(...)) then return end` guard, the
way `StopWallRun` and `StopThrust` now do, and realign it on the way in the way
`sh_slide`'s `SetupMove` does. This is not cosmetic: `sh_sprint`'s
`IsOwnedElsewhere` yields to those flags, so a stranded `ixWallRunning` stopped the
**client** writing ground velocity every command while the server kept steering —
a permanent `m_vecVelocity` / `m_vecNetworkOrigin` mispredict, visible in
`cl_pdump` and felt as constant jitter. Pinned by the wall-run mirror scenario in
the `prediction` suite.

For **display**, prefer the predicted DTVar over the mirror wherever the reader only
ever looks at the local player — `cl_movementcamera` does, since Facepunch #892 only
denies DT accessors on *remote* players, and the DTVar is networked so it converges
where a mirror cannot.
