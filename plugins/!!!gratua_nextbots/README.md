# Gra'tua Nextbots

High-performance, squad-aware nextbots for Helix roleplay sessions. The AI is
built the way modern shooter AI is built: a layered perception → decision →
action pipeline, **utility-scored combat tactics** (à la *F.E.A.R.*), peer-to-peer
squad coordination, and a strict per-tick work budget so a firefight full of
bots doesn't tank the server tick.

This document is the map and feature tour. The Lua is kept comment-free by
policy; per-module contracts, invariants and tunables live in
[`docs/INTERNALS.md`](docs/INTERNALS.md) — read that before editing a module.

---

## 1. Architecture at a glance

Bots are plain GMod scripted entities arranged as an **inheritance chain**, so a
new unit is mostly *data*. Each layer adds a concern; you subclass at the layer
that matches how different your unit is.

```
base_nextbot            (GMod engine: loco, pathing primitives)
  └─ nb_core            the SHARED ENGINE — locomotion, animation, the LOD/dormancy
     │                  think model, timers, factions, barks, statement, ragdoll,
     │                  control. Combat-free; every gratua bot inherits it.
     └─ nb_base         the COMBAT ENGINE — perception, memory, combat tactics,
        │               weapons, melee, teamwork, hearing, vision. Adds the fight
        │               on top of nb_core. Has NO brain of its own (no states).
        └─ nb_base_fsm     the standard BRAIN — a small state machine
           │               (idle → encounter → combat → search) that drives the
           │               engine. Override SetupStates only for a different brain.
           └─ nb_darver_boy   an ARCHETYPE — content (models, anims, footsteps,
              │               idle gestures) + a temperament (tacticWeights).
              └─ nb_trooper   a VARIANT — reuses the darver's content, swaps the
                              weapon and dials the temperament. Pure data, no AI.
```

`nb_core` is the combat-free half of the engine, so a non-combat bot can derive
straight from it and skip perception, weapons and teamwork entirely.

| Layer | its `ENT.Base` | You usually write… |
|-------|-----------|------------|
| Shared engine (`nb_core`) | `base_nextbot` | nothing — inherited by every bot |
| Combat engine (`nb_base`) | `nb_core` | nothing — unless adding perception/combat |
| Brain (`nb_base_fsm`) | `nb_base` | nothing — unless a non-standard state machine |
| Archetype | `nb_base_fsm` | models, `locoAnimations`, gestures, `tacticWeights`, `OnEnter*` |
| Variant / class | an archetype | a `unitClasses` entry, or a thin `ENT.Base` subclass |

The rule of thumb: **content and temperament are data; behaviour is inherited.**

---

## 2. The think model & performance

Every bot runs its decision logic inside a **coroutine** (`RunBehaviour` in
`behaviour.lua`) that yields between steps, so a long tactic never blocks the
frame. On top of that, `runtime/sv_nextbot_manager.lua` enforces three per-tick
budgets across *all* bots, mirroring Source's `CNextBotManager`:

| Budget | Config | What it caps |
|--------|--------|--------------|
| Path A\* compute | `nbComputeBudgetMs` (0.4) | wall-clock ms of `PathFollower:Compute` per tick — **including the initial compute** of every walk/chase, not just repaths |
| Vision scans | `nbScanBudget` (8) | LOS scans started per tick; the governor shrinks this count under real load. Vision is a ~1 Hz per-bot timer, so a denied scan retries next second — the count is a generous per-tick spread, not a tight cap |
| Behaviour resumes | `nbBehaveBudgetMs` (2) | wall-clock ms of coroutine resumes per tick |

A bot denied a budgeted action for `nbComputeMaxSlide` ticks in a row is
forced through (anti-starvation) — deferred work just lands a tick or two later,
which is imperceptible. Set a budget `<= 0` to disable it. Acquisition is
**two-phase**: spotting an enemy does the cheap bookkeeping instantly, while the
expensive part (state transition, weapon equip, chain scan, ally fan-out) runs in
each bot's own budgeted slice — a whole squad reacting to one contact can no
longer stack its transitions into a single tick. The only thing that bypasses
every budget is the **danger reflex** (below), on purpose.

Two population caps guard the engine-side cost no Lua budget can shed:
`nbMaxBots` (48) is a global hard cap enforced at the single spawn chokepoint
(commands, directors, zones and squads all route through it), and
`nbMaxSpawnPerTick` (3) trickles big batches across ticks instead of hitching.

On top of the static budgets sits the **frametime governor** (`nbGovernor`,
`runtime/sv_nextbot_governor.lua`): a per-tick sensor tracks how far the real
tick spacing overruns `engine.TickInterval()`, and under sustained overrun a
hysteresis ladder degrades gracefully — step 1 shrinks every budget, step 2 also
widens the unobserved think strides and pauses chain-targeting and zone top-ups,
step 3 force-drops calm bots' coroutines and refuses spawns, step 4 sheds
everything without a live enemy. Recovery walks back one step per ~10 clean
seconds. Bots in a danger reflex are never shed. Step changes print `[nbgov]`
to console.

Three layers of **LOD** keep idle bots cheap:

- **Dormancy** — with no player in PVS and the bot calm (statement 1), the
  behaviour coroutine is dropped entirely (`BehavePVSCheck`). It never sleeps
  mid-fight or mid-search.
- **Distance think** — idle think interval scales with the nearest player's
  distance (`GetThinkInterval`: `thinkNearDistSqr` … `thinkFarDistSqr`); a bot in
  contact near a player beats at `alertThinkInterval` (0.1 s) so tactics chain
  without a visible pause.
- **Observer LOD** — the cosmetic body/head pose work is skipped while no player
  can see the bot (`IsObserved`); movement and thinking are unaffected.

Profile it live with the `nbDebugPerf` config (prints per-phase ms once a second).

---

## 3. Perception & memory (`vision.lua`, `hearing.lua`)

Bots don't cheat. They acquire targets through a vision cone + line-of-sight
scan, remember where a target *was*, and reason about that memory:

- `CanSee(ent)` / `IsLineOfSightClear(ent)` — cone+LOS vs. raw LOS.
- `RegisterSighting`, `GetEntityLastKnownPosition`, `AddEntityLastKnownPosition`
  — the last-known-position store that powers blind-fire and search.
- `GetMemoryConfidence(ent)` — decays over time; widens blind-fire scatter and
  the search sweep radius as a fix goes cold.
- `GetPredictedPosition(ent)` — last-known led by velocity, so a search heads
  where the target was *going*.
- `GetPriorityTargets`, `CalculateTargetThreat`, `CheckPotentialEnemy` — the
  distance-aware threat ranking that drives acquisition and target switching.
- Hearing uses explicit `gunshot` hints from `EntityFireBullets`, the weapon base's
  firing act, and bot weapons. `EntityEmitSound` produces an ordinary `sound` hint
  from a player/NPC or their equipment, with audible radius determined by sound
  level and volume rather than filename substrings. Deaths and explicit explosions
  have their own hints. `runtime/sv_nextbot_hints.lua` coalesces repeated sounds
  per emitter and dispatches only to nearby bots; the spatial grid enforces a
  nearest-recipient cap. `OnHeardSound` records hostile positions even during a
  fight and redirects searches to new sounds without granting visual certainty.

`OnAttacked` (`combat.lua`) records hostile contact before guard/armor can zero
damage, and on a hit fully absorbed by the personal shield. `OnInjured` handles
flinching and provides a fallback when health damage arrives without that hook.
An unseen attacker makes the bot alert and searching; only an actual visual
observation permits immediate target acquisition. A recent heard position can
guide the search, but the impact point never becomes a fabricated shooter position.

**Reaction burst:** the instant a calm bot first acquires a target (by sight,
ally alert or a hit from a visible attacker) it stamps a short `nbReactUntil` window
(`reactionBurstTime`, 1.5 s). While it is set, `BehaveUpdate` skips the observer
stride and the behave-budget gate, so the turn → encounter → open-fire pipeline
runs at full tick rate even for a bot no player can see and even under governor
load — the moment that matters is never throttled. It is *not* re-stamped while
already fighting, so sustained combat still rides the normal budget/stride, and
it deliberately does **not** bypass the path-compute budget (so a squad engaging
at once still spreads its A\*; because the stride is gone, that spread now
resolves in a fraction of a second instead of seconds).

Dangers (grenades, rockets, mines — `combat/sv_nextbot_dangers.lua`) are a
**reflex, not a perception event**: detection runs outside the behaviour
coroutine (instantly on the danger spawning, then a 4 Hz pulse while it lives),
and an affected bot immediately `AddToCoroutine`-resets its brain into a short
flee. The danger reflex (`nbReflexUntil`) is stronger than the reaction burst —
it bypasses **every** budget including path compute, and is exempt from governor
shedding — a bot standing on a grenade never waits for its turn to think.

---

## 4. The brain: states + utility tactics

The standard FSM (`nb_base_fsm/init.lua`) has four states:

- **idle** — wander near home, run idle-spot routines, step a patrol, regroup,
  investigate noises, glance about (`idle.lua`).
- **encounter** — a brief beat: equip, face the threat, then drop into combat.
- **combat** — one generic state that calls `RunCombat()` each think.
- **search** — advance on the last-known position and sweep nearby cover, then
  stand down. A fresh sighting yanks the bot straight back into combat.

`RunCombat` (`combat.lua`) is **utility AI**, not a hand-written if/else: it
builds a context snapshot (`BuildCombatContext`), scores every entry in the
`ENT.combatTactics` registry (`combat_tactics.lua`), and runs the winner — with
a small commit bonus (anti-dither) and proficiency-scaled jitter (a worse bot
literally rolls noisier scores and picks wrong more often). Tactics are
coroutine routines that bail early through `ShouldRethink` the instant danger
escalates, so the bot is **reactive mid-move**, not locked into a plan.

Shipped tactics: `evade`, `takeCover`, `retreat`, `fakeRetreat`, `coverAlly`,
`flank`, `push`, `suppress`, `ambush`, `engage`. Each carries cover-finding,
peeking, strafing, blind-fire and reload-punish logic out of the box.

Every class fights at its weapon's **preferred range** (`preferredRange` on the
weapon def — carbine 450, conc 320, marksman rifle 850, sniper 1400): `engage`
closes to it and strafes around it, `suppress` turns into overwatch while an ally
holds the `advance` role, and `fakeRetreat` is a rare set-piece (30 s per-bot
cooldown, one baiter per squad). A formation advance breaks the moment contact
is made (fire incoming, or the enemy visible inside that range), so the squad
never creeps in a wedge while being shot. Poses follow real velocity, not intent
(`PoseForSpeed` in `nb_core/animation.lua`), and hand-built movement targets are
clamped to the navmesh (`NavClamp`).

Positioning is squad-aware but shapeless: a bot's fighting spot is sampled from
the navmesh around it and scored by line of fire, preferred range, travel, and
where its squadmates are — no closer than `supportMinSpacing`, within
`supportMaxSpacing` of someone, never further ahead of the squad than
`supportLeadMax` unless it holds the `advance` role (`positioning.lua`). Engage
means: bound to that spot, plant, fire, hold 2.5–4.5 s, then re-evaluate; one
element leapfrogs at a time. Actions that must finish (grenade, heal, reload,
melee) open a busy window that defers behaviour resets instead of being cut.

### Tuning the fight

Every knob is an `ENT.<field>` at the top of its module, overridable per unit
class. The ones a designer will reach for first:

| Feel | Fields (file) |
|---|---|
| How far apart / how close a squad fights | `supportMinSpacing`, `supportMaxSpacing`, `supportLeadMax`, `spotSupportBonus`, `spotCrowdPenalty` (positioning.lua) |
| How far a bound goes and how often | `spotSearchRadius`, `spotRecomputeInterval`, `boundRoleTime`, `advancerFraction` (positioning.lua, combat.lua) |
| Standing vs moving | `holdTimeMin/Max`, `holdCrouchChance`, `strafeChance`, `engageStyle` (positioning.lua, combat.lua) |
| Which distance each class wants | weapon `preferredRange`, `preferredRangeSlack` (nb_darver_boy.lua, combat.lua) |
| Leading moving targets | `leadFactor`, `leadMaxTime`, weapon `projSpeed` (combat.lua) |
| Rescuing a hurt squadmate | `rescueHealthCap`, `rescueHealthGap`, `rescueMaxHelpers`, `rescueTime`, `rescueGuardOffset`, `rescueSafeDist` (teamwork.lua) — the covering party suppresses while the ally runs |
| Drones | `droneClass`, `droneChance`, `droneOrder` per class (support.lua); chassis are `nb_drone` (combat) and `nb_drone_medic` (healing) over gratua_companions, sharing `libs/sh_nextbot_drone.lua` |
| Medic | `nb_wep_gybe3` (the GYBE-3 scattergun), `healGesture`, `healSound`, `healReach`, `healAmount` (nb_darver_boy.lua, support.lua) |
| Giving up on a bad position | `whiffMinShots`, `whiffIdleReset`, `whiffTacticBias`, `whiffMoveMin`, `whiffStayPenalty` (weapons.lua, combat_tactics.lua, positioning.lua) — a bot that lands nothing rethinks, re-scores toward moving tactics and re-picks a spot away from where it stands |
| Accuracy | `aimErrorMul` first (lead error vs moving targets, the big one), then weapon `spread` × class `accuracyMul` (nb_darver_boy.lua, weapons.lua, behaviour.lua) |
| Rate of fire | weapon `shotTime` + `shotJitter` for the cycle, `burstCount`/`burstMin`/`burstMax` for how long a burst runs, `burstPauseMin/Max` for the rest between (weapons.lua) |
| Ammo belts | weapon `ammoKind` (the default belt) and `ammoLoadable`; class `canSwitchAmmo`; `ammoKinds`, `ammoSwitchCooldown`, `ammoSwitchMinSpent`, `ammoSwitchSafeRange` (weapons.lua) — a bot must finish a reload to change kind, and the muzzle flash follows what is loaded |
| Reloads | `reloadMinTime`, `reloadSafetyPad`, `reloadStartSound`/`reloadEndSound` (weapons.lua) — `PlayReload` parks the coroutine on the animation and the bot cannot fire until it ends |
| Rarity of set-pieces | `fakeRetreatCooldown`, tactic weights per class, `tacticScores` bands (combat.lua, combat_tactics.lua) |
| Sniper posting | `sniperStandoff`, `sniperTeamSeparation`, `sniperRelocateAfterMin/Max`, `sniperBlindTime`, `sniperLaserDwell` (sniper.lua) |
| Grenades | `grenadeEntity` (the old ASTW2 nade, thrown the same way), `grenadeThrowForce`, `grenadeAimHeight`, `grenadePitchLift`, `grenadeMinRange/MaxRange`, `grenadeArcCheck`, `grenadeFriendlyClear`, `grenadeCooldown` (support.lua) |
| Footsteps | `footstepStrideWalk/Run`, `footstepLevelWalk/Run`, `footstepSounds` (footsteps.lua) |
| Walk-only / pace | `runAllowed`, `moveSpeed`, `moveSpeedMultiplier` (animation.lua, class) |
| Interrupt discipline | `reflexRespectsBusy`, `rethinkInterval`, `minCommit` (behaviour.lua, combat.lua) |
| Shaped marches | `advanceFormationsChance` (0 = off), `formationChance` for patrols (teamwork.lua) |
| Close quarters | `meleeEngageRange`, `meleeReach`, `meleeChance`, `meleeTacticCooldown`, `meleePressureTime`, `keepDistanceTime/Frac` (closequarters.lua); melee `statuses` per attack (nb_darver_boy.lua) |
| Charged shots | `chargedShotChance`, `chargedShotInterval`, `chargedShotRangeMul` (positioning.lua); weapon `charge` (nb_darver_boy.lua) |
| Sniper shot | weapon `damage`, `tracer` / `tracerVariants`, `hitscanForceDiv` (nb_darver_boy.lua, weapons.lua) |
| Stun reactions | `electricStunStacks`, `shockSequences`, `knockdownSequences` (nb_core/statuses.lua); the duration is the status effect's |

The full field list with defaults is the tunables sheet in `docs/INTERNALS.md`;
`nbDebugPerf` (or `ix.nextbotManager.profiling = true`) prints per-phase cost so
a new sampler can be checked before it ships.

---

## 5. Coordination

### Factions (`libs/sh_nextbot_factions.lua`, `faction.lua`)

```lua
-- relations: otherFactionId -> disposition; default applies to anything unlisted.
ix.nbFactions.Register("empire", {rebels = D_NB_ENEMY}, D_NB_NEUTRAL)
```

Dispositions are `D_NB_ALLY`, `D_NB_ENEMY`, `D_NB_NEUTRAL`. `GetDisposition`
resolves most-specific-first: per-entity → per-class → player flag → per-bot
faction override → global registry. Per-bot overrides:
`SetFaction`, `SetFactionRelation`, `SetClassRelation`, `SetEntityRelation`.

### Squads (`meta/sv_nextbot_squad.lua`, `spawning/sv_nextbot_squad.lua`)

A squad is a first-class **metaobject** (`ix.meta.nbSquad`) — the same Helix
convention as `ix.meta.crew` / `depot` / `dialogue`. The spawner assigns one at
`SpawnSquad` time so coordination is deterministic, not purely emergent.

```lua
local sq = ix.nbSquad.Create(maxSize) -- construct + register (maxSize optional)
sq:AddMember(bot)                   -- first member becomes leader; returns false if full
sq:IsFull()                         -- live member count >= maxSize
sq:SetFocus(enemy)                  -- members pile onto one target
sq:GetFocus()                       -- valid for focusTime seconds
sq:Broadcast(enemy, fromBot)        -- squad-wide contact relay (ignores commsRange)
sq:GetCentroid()                    -- centre of mass, for regroup / formations
sq:ForEach(function(bot) ... end)   -- iterate live members
```

**Squad size cap — `ENT.maxSquad`.** Each archetype declares how many bots it
puts in one squad (`nb_base` default 8; `nb_darver_boy` sets `ENT.maxSquad = 6`).
`SpawnSquad` splits a bigger request into several squads of that size — so
`NbSpawn nb_darver_boy 15 empire` yields three squads (6 + 6 + 3), never one
oversized blob. `AddMember` returns `false` once a squad is full (dead members
free their slot, so the cap counts live bots), and a per-spawn `options.maxSquad`
overrides the class field. `ix.nbSquad.Create()` with no arg is uncapped, for
hand-built squads.

Membership self-heals: dead members are pruned, the leader is re-elected, and an
empty squad disbands itself. Squads are **additive** — hand-placed and director
top-up bots have no squad and fall back to the radius-based teamwork below, so
nothing requires a squad to function.

### Teamwork (`teamwork.lua`)

Radius-based comms every bot has, squad or not: ally discovery, contact sharing
with last-known positions, group focus voting, **F.E.A.R.-style role claims**
(`ClaimRole`/`CanClaimRole` cap how many break to flank while the rest hold a
base of fire), separation steering, formations + bounding overwatch (building
blocks), call-for-help, wounded-ally covering, and the ally-down reaction
(`AlertAllyDown`: kill one and the rest converge on the killer).

### Cross-squad intel (`runtime/sv_nextbot_intel.lua`, `ix.nbIntel`)

A light **faction-shared board of last-known enemy positions** that reaches
*beyond* one squad — so a lone bot or a second squad near where someone else saw
an enemy goes to check it out. Deliberately cheap:

- **Write is O(1) and only on a fresh contact.** `BroadcastContact` posts
  `ix.nbIntel.Report(faction, enemy, pos)` keyed by the reporter's faction and
  the enemy entity, so re-reports just overwrite — no growth, no per-tick work.
- **Read is on the idle bot's existing ~1 Hz vision beat.** When a bot scans and
  sees nothing itself, `ConsiderSharedIntel` queries *its own faction's* board
  for the nearest contact within `intelAccessRange` (2000 u — "close enough to
  the previous known enemy location"). A hit is adopted as a last-known position
  and the bot transitions to **search** (investigate, not acquire — it hasn't
  seen the enemy). A per-bot `intelReactCooldown` (8 s) stops it thrashing.
- **Faction-scoped** — only bots of the same faction as the marking squad ever
  read a contact back. Entries expire after `ix.nbIntel.ttl` (20 s) and are
  pruned lazily on read plus a 10 s sweep. `nbShareIntel` config toggles it off.

The result is emergent: shoot one trooper and the squads *around* the fight
drift toward the contact, without any squad-to-squad wiring or a global tick.

---

## 6. Extending — recipes

### Add a new **unit class** (most common)

A class is a data table copied onto the bot at spawn. Declare them in your
archetype's own `ENT.unitClasses` table (see `unitClasses.lua` for the full field
list and `nb_trooper.lua` for a live one):

```lua
ENT.unitClasses = {
    sergeant = {
        rankOrder      = 5,
        nextbotModels  = {"models/.../sergeant.mdl"},
        startHealth    = 160,
        equipInventory = {primary = "nb_wep_e11"},
        moveSpeed      = 80,
        chatNamePrefix = "SERGEANT",
        tacticWeights  = {suppress = 1.2, push = 0.7}, -- COMPOSES with the archetype's
        OnSelectClass  = function(self) self:SetBodygroup(1, 2) end,
    },
}
```

`tacticWeights` on a class **multiply** the archetype's (1 = neutral), so a class
is a temperament tweak, not a reset. (Assign a fresh `ENT.unitClasses` table per
archetype — at file-load time a subclass's `ENT` does not yet see the base's
table, so append to it at runtime if you must extend rather than replace.)

### Add a new **archetype** (a new behaviour family)

```lua
ENT.Base = "nb_base_fsm"          -- inherit the standard brain + full combat kit
ENT.Type = "nextbot"
ENT.PrintName = "My Unit"

ENT.nextbotModels = {"models/.../my_unit.mdl"}
ENT.locoAnimations = { normal = { idle = {...}, walk = {...}, run = {...} } }

ENT.tacticWeights = {flank = 1.5, push = 1.4, takeCover = 0.5} -- aggressive temperament

function ENT:OnEnterIdle(unequipped) end   -- your holster gesture
function ENT:OnEnterCombat(target) end     -- your draw gesture

list.Set("NPC", "nb_my_unit", {Name = "My Unit", Class = "nb_my_unit", Category = "[GC] My Faction"})
```

`nb_trooper.lua` is the canonical minimal example (reuses the darver's content);
`nb_darver_boy.lua` is a full archetype with content. Only override `SetupStates`
if you need a genuinely different brain.

### Low-level scavengers

The **[GC] Scavengers** NPC category has a mixed entry (`nb_scavenger`) and
four fixed loadouts. Use the mixed entry for random roles in a spawn zone or
use a fixed class when an encounter calls for a specific weapon.

| Nextbot class | Base HP | Loadout |
| --- | ---: | --- |
| `nb_scavenger_bryar` | 40 | Bryar pistol |
| `nb_scavenger_pistol` | 60 | Darver-style pistol |
| `nb_scavenger_marksman` | 80 | Marksman rifle, reloads after every shot |
| `nb_scavenger_carbine` | 100 | E-5 carbine |

All four use low proficiency, no armor or shields, and the Kota militia voice
pack. Each bot independently picks one of twelve Human, Zabrak, and Weequay
models and randomizes the selected model's adjustable bodygroups. The bot-health
multiplier applies within the 40–100 HP band.

### Add or override a **combat tactic**

Tactics live in one registry, with no branch logic to touch. To add a brand-new
one, copy the inherited registry onto the bot at init (so you extend it without
mutating the shared base table) and add your entry — `self.combatTactics`
resolves through the base chain at runtime, unlike a load-time `ENT.` read:

```lua
function ENT:PostInit()
    self.combatTactics = table.Copy(self.combatTactics)
    self.combatTactics.berserk = {
        score = function(bot, enemy, ctx)
            return (ctx.health > 0.5 and ctx.range < 400) and 70 or 0  -- 0 = ineligible
        end,
        run = function(bot, enemy) bot:DoPush(enemy) end,
    }
end
```

`ctx` is built by `BuildCombatContext` (range, health, los, underFire, squadSize,
enemyReloading, staleContact, …). See `combat_tactics.lua` for the shipped set.

### Per-bot **subsystem toggles** & **proficiency**

```lua
ENT.subsystems = {flank = true, suppression = true, targetSwitch = false} -- opt-out
ENT.proficiency = NEXTBOT_PROFICIENCY_HIGH   -- 1 low / 2 average / 3 high
```

Proficiency drives reaction time, aim error and decision quality
(`proficiencyProfiles` in `behaviour.lua`); unset bots use the
`nbProficiency` config.

### Give a bot **weakpoints** (`libs/sh_nextbot_weakpoints.lua`, `ix.nbWeakpoint`)

Bone-anchored damage spheres, resolved at the `EntityTakeDamage` choke point —
hitgroups are never consulted (server-side hitbox traces on animated nextbots
are unreliable), only bone positions and radii. Every damage source that sets a
damage position participates: engine hitscan, `gc_melee_base`, `gc_projectile`
(which skips its own hitgroup multiplier for weakpoint targets and stamps its
travel direction into the damage force), beams, chains and blasts. Zero cost
for entities without a `weakpoints` table; compile is lazy on first damage.

```lua
ENT.weakpoints = {
    {
        id = "core",                    -- optional; defaults to the bone name
        bone = "ValveBiped.Bip01_Spine2",  -- or {"try_this", "then_this"} for model variants
        offset = Vector(0, 0, 6),       -- bone-local, rotates with the bone, scales with the model
        radius = 9,                     -- required; scaled by GetModelScale at compile
        multiplier = 3,                 -- damage x multiplier (+ bonus) when matched; 0 = armor
        bonus = 0,                      -- flat damage added after the multiplier
        priority = 0,                   -- overlap tiebreak: higher wins, then nearest sphere
        damageTypes = DMG_BULLET,       -- bitmask filter; nil = every type
        ray = false,                    -- also match the shot ray's closest approach (internal cores)
        arc = {dir = Vector(-1, 0, 0), degrees = 120},  -- bone-local outward facing gate
        health = 100,                   -- destructible pool, drained by the RAW (pre-multiplier) damage
        ignoreArmor = true,             -- this weakpoint pierces the nbArmor pool: direct HP damage
        cooldown = nil,                 -- seconds dormant after each trigger
        maxHits = nil,                  -- triggers this many times, then disables (Restore resets)
        enabled = true,                 -- false = starts dormant until SetEnabled
        hitSound = "npc/scanner/scanner_pain1.wav",
        hitEffect = "cball_bounce",     -- util.Effect at the weakpoint position
        confirm = true,                 -- false = no crit netstream/sound for the attacker
        confirmSound = nil,             -- client-side confirm override (+ confirmPitch)
        CanHit = function(ent, wp, dmginfo) end,        -- return false to veto the match
        OnHit = function(ent, wp, dmginfo, pos, damage) end,  -- return a number to override damage
        OnDestroyed = function(ent, wp, dmginfo) end,   -- pool depleted (fires once)
    },
}
```

Matching rules worth knowing: a damage event with no position (`vector_origin`)
never matches; `ray` and `arc` need a damage direction (from the damage force),
so directionless sources — blasts at the entity, chain zaps — can only match
plain spheres by proximity; `arc.dir` is the OUTWARD facing in bone-local space
and a shot is accepted when its travel direction opposes that facing within
`degrees`. A weakpoint on cooldown, destroyed, disabled or vetoed falls through
to the next-best overlapping candidate.

Runtime API (all shared-safe except `Process`, which is server-only and already
wired): `ix.nbWeakpoint.Get(ent, id)` → live state (`hits`, `hp`, `destroyed`),
`SetEnabled(ent, id, bool)`, `Restore(ent, id)` (full reset: pool, hits,
cooldown), `Invalidate(ent)` (recompile after a model or scale change),
`Resolve(ent, pos, dir, damageType)` (pure query, usable client-side for
indicators). Compositions like "shoot the plate off, then the exposed core"
are two defs: an armor plate (`multiplier = 0, health = N`) whose
`OnDestroyed` calls `SetEnabled(ent, "core", true)` on a def that started
`enabled = false`.

Hooks: `GratuaNextbotWeakpointHit(ent, id, dmginfo, attacker)` and
`GratuaNextbotWeakpointDestroyed(ent, id, dmginfo)` fire server-side (quest
objectives, bespoke reactions). Player attackers get a
`ix.gratuaNB.WeakpointHit` netstream; the client plays the confirm sound and
runs `GratuaWeakpointHitConfirm(ent, id, pos, def)` for HUD markers.
Suite: `verify.sh weakpoint` (`tools/nb_weakpoint_test.lua`).

### Give a bot **armor** (`libs/sh_nextbot_armor.lua`, `ix.nbArmor`)

A soak pool ABOVE health: damage drains armor first and only the overflow
reaches HP. `ENT.startArmor = 150` (or `startArmor` in a unit class — unit
classes copy every key) initializes the pool at spawn; it replicates as the
`nbArmor` netvar and never regenerates on its own
(`ix.nbArmor.Set(ent, value)` refills it). Weakpoint multipliers apply BEFORE
the soak, so crits drain plate faster; a weakpoint with `ignoreArmor = true`
pierces the pool entirely and deals its multiplied damage straight to HP.
Environmental damage (fall/drown/poison/gas/radiation/acid) is never soaked.
Armor hits report through `ix.hitmarker.Report(..., "armor", broke)` — the
attacker's hitmarker turns the armor-layer colour and plays
`hm/breakarmorself.ogg`, or `hm/breakarmorr.ogg` on the hit that breaks the
pool. Server hooks: `GratuaNextbotArmorHit(ent, absorbed, dmginfo, attacker)`,
`GratuaNextbotArmorBroken(ent, dmginfo, attacker)`,
`GratuaNextbotArmorBypassed(ent, wpId, dmginfo)`.
Suite: `verify.sh nbarmor` (`tools/nb_armor_test.lua`).

### Give a bot a **deflector shield** (`gratua_equipment`, `ix.shield`)

The outermost layer, ahead of armour: **shield → armour → health**. The shield
system already accepts any entity, so a bot only needs a ceiling:

```lua
ENT.startShield = 150      -- grants and FILLS the bubble at spawn
ENT.shieldRegen = false    -- optional: opt this bot out of auto-replenish
```

`ENT:InitDefenceLayers()` (nb_core `Initialize`, re-applied by unit classes)
grants the ceiling and fills it — note `SetMaxShield` alone clamps the pool to
what it already held, so a granted bubble without the fill reads as broken.
Auto-replenish is **on by default** for nextbots (players need a deflector
pack; bots have no inventory, so the generator check passes): the pool rebuilds
at `shieldRegen`/sec after `shieldRegenDelay` seconds without a hit, driven by
the shield plugin's tracked registry rather than an entity sweep. Set
`shieldRegen = false` on the class to make a bubble one-shot.

Shield hits report `layer = "shield"` to the hitmarker (blue) and armour hits
report `"armor"` (violet); the same burst that empties a bubble and then bites
plate merges into one marker showing the **outermost** layer it touched.
Suite: `verify.sh nbdefence` (`tools/nb_defence_test.lua`) drives the real
shield lib, entity meta, weakpoints, armour and hitmarker together, because a
stub cannot catch a cross-plugin contract break.

---

## 7. Spawning & direction (`spawning/sv_nextbot_spawner.lua`)

```lua
ix.nbSpawner.Spawn(class, pos, faction, options)
ix.nbSpawner.SpawnSquad(class, center, count, faction, options)  -- forms a squad
ix.nbSpawner.StartDirector(class, faction, cap, anchor)          -- keeps a pop topped up
ix.nbSpawner.StopDirector()
ix.nbSpawner.Clear() / ix.nbSpawner.CountFaction(faction)
```

`options`: `friendlyToPlayers`, `targetsNPCs`, `guardRadius`, `spread`. Spawn
points prefer the navmesh and avoid players' line of sight.

---

## 8. Bot orders (`nb_core/control.lua`)

The scripting surface other systems drive bots through — `gratua_events`
authors orders on event entities, `gratua_vendor` posts its guard:

```lua
bot:SetOrder({type = "guard", target = hospitalEnt, radius = 400})
bot:SetOrder({type = "hold"})
```

Types: `move` (strict: contacts never interrupt the march) · `attackmove`
(fights through and resumes the march after combat via `PendingOrder`) ·
`attack` (pins `nbForcedTarget` through retargeting, sets squad focus,
force-engages an idle bot even against an already-known target) · `hold` /
`stop` (anchor in place; `stop` also aborts a live path by move token) ·
`defendarea` (`pos`, `radius`) · `guard` (`target`, tracked home) · `patrol`
(nearest `ix.nbPatrol` route) · `retreat` (drops targets, refuses engagement
while running to `pos`) · `free` (release back to the autonomous AI).

Orders are authoritative: they wake dormant and deep-sleeping bots
(`OrderWake`), an ordered bot is exempt from PVS deactivation and governor
shedding (`HasOrder`), completed moves anchor (`idleHomePos`, no wander,
`nbOrderAnchored` suppresses the autonomous formation shuffle so hold means
hold), and moves `repath` every 2s while marching.
Suite: `verify.sh orderengine` (`tools/nb_order_test.lua`).

---

## 9. Console reference

**Commands** (admin): `NbSpawn <class> <count> <faction>`, `NbSetFaction
<faction>`, `NbClear`, `NbDirector <class> <faction> <cap>`, `NbDirectorStop`,
`NbIdleSpotSave`, `NbIdleSpotTag <tag>`, `NbIdleSpotClear`, `NbPatrolClear`,
`NbZoneAdd <id> <class> <faction> <radius> <cap>`,
`NbZoneSet <id> <field> <value>`, `NbZoneList`, `NbZoneRemove <id>`, `NbZoneClear`.

Every command string is localised (`languages/sh_english.lua`,
`languages/sh_russian.lua`); returns are `@phrase` keys, so the same command reads
in the caller's own language.

**Config values** (menu category "Gra'tua Nextbots", or via `ix.config.Get`):
`nbProficiency` (default skill), `nbDebug` (AI overlay, needs `developer 1`),
`nbDebugPerf` (budget stats), `nbPerfDynamic` (scale budgets with the live bot
count), `nbComputeBudgetMs`, `nbScanBudget`, `nbBehaveBudgetMs`,
`nbComputeMaxSlide`, `nbMaxBots` (global population cap), `nbMaxSpawnPerTick`,
`nbGovernor` (frametime degradation ladder).

---

## 10. File map

| Area | Files |
|------|-------|
| Plugin / loader | `sh_plugin.lua`, `sv_hooks.lua`, `cl_hooks.lua`, `sh_commands.lua` |
| Shared engine (`nb_core/`) | `init`, `shared`, `cl_init`, `cl_hud`, `movement`, `animation`, `behaviour`, `dialogue`, `timers`, `faction`, `barks`, `statement`, `ragdoll`, `control`, `footsteps`, `statuses` |
| Combat engine (`nb_base/`) | `init`, `shared`, `vision`, `hearing`, `combat`, `combat_tactics`, `positioning`, `closequarters`, `sniper`, `support`, `melee`, `weapons`, `teamwork`, `idle`, `unitClasses` |
| Brain | `nb_base_fsm/` |
| Units | `nb_darver_boy.lua`, `nb_trooper.lua` |
| Metaobjects | `meta/sv_nextbot_squad.lua` (`ix.meta.nbSquad`), `meta/sv_nextbot_zone.lua` (`ix.meta.nbZone`) |
| `libs/` (foundational, pre-entity) | `sh_nextbot_factions`, `sh_nextbot_armor`, `sh_nextbot_weakpoints`, `sv_nextbot_globals` — auto-loaded before the entities that read their globals |
| `runtime/` | `sv_nextbot_manager` (per-tick budgets, registry, spatial grid) |
| `spawning/` | `sv_nextbot_spawner` (+ legacy director), `sv_nextbot_squad`, `sv_nextbot_zones` + `sv_nextbot_zone_shapes` (`ix.nbZone`) |
| `combat/` | `sv_nextbot_dangers`, `sv_nextbot_projectile` |
| `world/` | `sv_nextbot_idlespots`, `sv_nextbot_patrol` |
| `social/` | `sv_nextbot_conversation` (`ix.nbConversation`), `sv_nextbot_dialogue` (player↔bot bridge) |
| `languages/` | `sh_english.lua`, `sh_russian.lua` — every command string is a phrase key |
| Helper entities | `gc_nb_weapon/`, `gc_nb_idlespot/` |

---

## 11. The target HUD — `ix.gratuaNBHud`

A **screen-space** readout above a bot you are looking at (or have hit in the last
5 s). It is drawn in `HUDPaint`, not as a 3D2D billboard, so it is correct under
every camera this schema ships — the killcam, `gratua_cinematictools`, dialogue
framing, `gratua_takedown`, the seamless-ragdoll transition — and stays legible at
range instead of shrinking with distance.

- **Projection**: `Vector:ToScreen()` on the bot's head clearance, which resolves
  against the frame's *rendered* view. Distance drives a scale falloff (1 → 0.62)
  and a fade, never the raw size. Panels are sorted far → near so nearer bots
  overlap correctly, and off-screen or behind-camera bots are skipped.
- **Design**: frameless and deliberately small — no panel, border, backdrop or
  name text. One row: a lit **accent cap** down the left edge, then the **defence
  stack** (shield amber and armour orange as narrow vertical gauges standing
  just left of it, filling bottom-up, in the order damage passes through them),
  then the health value inline to the right. Recent damage shows as a thin
  under-rule along the segments it has not yet drained — not a second fill, which
  reads as health. Below 25 % health the accent goes `redHot` and the cap pulses.
  Status effects are a row of **icon chips** (`STATUS.icon`) with a stack count and
  an amber duration tick beneath each. Legibility over arbitrary terrain comes from
  a hard offset shadow under every element and behind every glyph.
- **Defence layers**: thin rails under the meter show the shield (cyan) and armour
  (violet) pools, matching the hitmarker layer colours (§6) — each rail only
  appears when that layer exists on the bot.
- **Status effects**: a chip row with the icon, a draining duration fill and the
  stack count.
- **Suppression**: the whole overlay is gated on
  `hook.Run("HUDShouldDraw", "CHudHealth")`, so anything that hides the gameplay
  HUD (a cinematic scene) hides it too.

The toolkit (`!gratua_interface_newuitoolkit`) loads *after* this plugin, so
`ix.gratua` is resolved at draw time, never at file scope; with the toolkit absent
the overlay simply does not draw.

## 12. Spawn zones — `ix.nbZone`

A modular, presence-gated population layer for **enemy areas**: bots appear
seamlessly while a player is near and are torn down once nobody is.

- **Zone** (`ix.meta.nbZone`) = a **shape** + a spawn profile (`class`, `faction`,
  `cap`, `spawnPerCycle`, `emptyGrace`, `policy`, `waveRespawnAt`, `guardRadius`)
  + a live roster. It fields any `nb_core`-based class.
- **Shapes are pluggable** (`spawning/sv_nextbot_zone_shapes.lua`) behind
  `ContainsPoint` / `IsNear` / `RandomPointInside`: **sphere** ships; **polygon** is
  interface-ready (XY ray-cast + Z band).
- **One shared director** (`ix.nbZone.Think`, a 1 s timer) steps every zone. While a
  player is within the zone + `activationPad`, the policy tops it up, spawning **out
  of every player's PVS** (`ix.nbSpawner.IsHiddenFromPlayers`) and only on **standable,
  navmesh-backed ground** (`ix.nbSpawner.SnapToGround` — raw volume samples under the
  floor are rejected, never spawned). If every standable spot is currently in view, the
  cycle is **skipped and retried next tick** rather than popping a bot on camera. With
  no player near, the zone tears its bots down after `emptyGrace` and holds **zero live
  entities** — L4D Active-Area-Set style, so idle zones cost only a presence check a
  second.
- **Policies are pluggable** (`ix.nbZonePolicies`): `keepToppedUp` (default) and
  `wave`; drop in an `Update(zone)` for e.g. an L4D-style stress pacing.
- **Authoring**: `NbZoneAdd <id> <class> <faction> <radius> <cap>` drops a sphere at
  your aim point; `NbZoneSet <id> <field> <value>` tunes the rest of the profile
  (`cap`, `spawnPerCycle`, `activationPad`, `emptyGrace`, `guardRadius`,
  `waveRespawnAt`, `policy`) — this is how the `wave` policy is reached;
  `NbZoneList` / `NbZoneRemove` / `NbZoneClear`. Zones persist per-map
  to `data/gratua_nb/zones_<map>.json` and reload on `InitPostEntity`.

Two suites cover this: `verify.sh zones` (`tools/nb_zones_test.lua`) pins the pure
spatial core — both shapes' containment and the activation ring — and
`verify.sh nbzone` (`tools/nb_zone_test.lua`) drives the zone metaobject itself:
the presence gate, the empty-grace teardown, both policies, the roster self-heal,
the spawn-position search and the per-map save/load round trip.

---

## 13. Talking to a bot — `gratua_dialogues`

Any nextbot can be the non-player side of a dialogue. The dialogue engine already
treats the bot as the session `rootEntity` (nextbot-aware for gestures + camera), so:

- **Assign + talk**: tag a bot with `ix.dialogues:AssignEntity(bot, defID)` (or the
  `DialogueAssign` command) and USE it — the dialogue starts with the bot as
  `rootEntity`, `node.gesture` plays on it, and its `class`/`faction` gates read the
  *player's* character.
- **The bridge** (`social/sv_nextbot_dialogue.lua`) adds the bot side: on
  `DialogueBegan` it holds the bot still (drops its behaviour loop; the
  `BehavePVSCheck` reactivation is gated on `nbInDialogue`) and faces the player; on
  `DialogueEnded` it releases the bot back to normal behaviour. Works for any bot —
  a friendly event trooper, a vendor guard. (`gratua_dialogues`'s `BeginSession`
  fires a `DialogueBegan` hook to mirror `DialogueEnded`.)
- **Bot-to-bot chatter** is the *separate*, lighter `ix.nbConversation`
  (`social/sv_nextbot_conversation.lua`): a line-walker that faces two or more bots
  at each other and takes turns with gestures and voice, with no player, voting or
  roll machinery. `ix.nbConversation.Start(bots, script, onFinish)` — use it for
  scripted NPC exchanges anywhere. Suite: `verify.sh conversation`.

---

*Authored by Naast & Legaz. The Lua is comment-free by policy (the `comments`
suite enforces it) — when you add a subsystem, say what it owns in
[`docs/INTERNALS.md`](docs/INTERNALS.md) instead.*
