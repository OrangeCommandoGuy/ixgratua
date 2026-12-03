# Class passives — design plan

Status: **Phases 0, 1 and most of 2 done; Phase 3 in progress, Phase 4 planned.** This document is the agreed shape for
the passive layer that ships alongside class abilities. The decisions in §1–§4 are
settled; the catalogue in §5 is a proposal.

## 1. What a passive is, and why it is a trait

A **passive** is an always-on effect a character has because of their class, as
opposed to an **ability**, which occupies one of the three active slots and is fired
with a key.

Passives are built on the existing **trait** substrate (`ix.trait`) rather than a new
registry. Traits already provide, at zero cost:

* the `charstat` provider that folds `modifiers.stats` into `GetStat`,
* the movement-grant union in `CHARACTER:GetMovements()`,
* the innate composition in `CHARACTER:GetTraits()` (`src = "class"`, never stored,
  so a class switch can never orphan a passive),
* persistence through the existing `traitData` char var,
* `requirements` / `excludes` validation via `ix.trait.CheckRequirements`,
* and dialogue gating — `require.trait` / `require.notrait` work on class passives
  the day they land, with no work in `gratua_dialogues`.

A parallel `ix.passive` registry would have to duplicate all six.

### Rules

* **No slot limit.** Passives accumulate. Nothing caps how many a character holds.
* **Flat, not ranked.** A character has a passive or does not. Depth comes from
  holding more passives, not deeper ones.
* **Free.** Passives never spend trait creation points. Innate ones are virtual and
  never stored; unlocked ones are granted after creation, so the creation budget
  never sees them.

Because there is no slot limit, the **per-stat clamps in `libs/sh_stats.lua` become
load-bearing** — they are the only thing standing between a long passive list and a
runaway multiplier. Every new stat must be registered with a deliberate `min`/`max`,
not a placeholder.

## 2. Layout

Class passives live in a folder named for their class, so the folder — which
`ix.trait.LoadTraitsFromDir` uses as the category — doubles as the tree grouping:

```
traits/blademaster/sh_kadsedge.lua      -> category "blademaster"
traits/pyrotech/sh_ashlung.lua          -> category "pyrotech"
traits/operative/sh_softstep.lua        -> category "operative"
traits/gunslinger/sh_quickdraw.lua      -> category "gunslinger"
```

`ix.trait.GetByCategory("blademaster")` is then exactly "the Blademaster tree",
which is what the tree UI will want.

The existing general categories (`background`, `combat`, `mind`) stay as the
class-agnostic point-buy pool.

Every class passive sets `bCreation = false` (so it can never appear in the creation
point-buy list) and `requirements.classes = {"<classID>"}` (so a misaddressed
`GrantTrait` is refused server-side).

## 3. Acquisition

Two paths, distinguished by nothing more than whether the class lists the passive.
No new field.

| Path | How | Storage |
| --- | --- | --- |
| **Innate** | listed in `CHARCLASS.innateTraits` | none — composed at read time |
| **Unlocked** | `CHARACTER:GrantTrait(id, source)` | `traitData`, persisted |

"What can this class still unlock" is therefore derivable: `GetByCategory(classID)`
minus the class's `innateTraits`.

### Unlock triggers

The grant path is already complete and server-side (`meta/sv_character.lua:33`) — it
validates through `ix.trait.CanGrant`, fires `OnGained`, and re-applies passives.
What is missing is callers. Available progression sources:

* **Quests** — `gratua_quests` has an action registry that already ships a `fireHook`
  action. A `grantTrait` action alongside it (~15 lines in
  `plugins/gratua_quests/libs/sv_actions.lua`) lets quest authors unlock a passive
  straight from the editor, with no code per passive.
* **Quest hooks** — `OnQuestCompleted`, `OnQuestNodeCompleted` and
  `OnQuestRewardGranted` all fire with the character.
* **Crew level** — `CREW:GetLevel()` exists, but there is no level-up hook yet, so
  this needs one raised before it is usable.

Use a distinct `source` string per path (`"quest:<id>"`, `"crew:<level>"`) so the
sheet can say why a character has something.

## 4. The two things that must be built first

### 4.1 Phase 0 — the placebo stats — **DONE**

All nine registered stats are now consumed. What follows is the record of what was
wired and where, since the consumption sites are where a passive's number lands.

`ix.charstat` registered nine stats. Before this pass only five were read:

| Stat | Consumed by |
| --- | --- |
| `maxHealth` | `libs/sv_stats.lua` |
| `moveSpeed` | `libs/sv_stats.lua` |
| `cooldownScale` | `meta/sh_ability.lua:187` |
| `staminaRegen` | `gratua_movement/libs/sh_stamina.lua` |
| `staminaMax` | `gratua_movement/libs/sh_stamina.lua` |
| **`meleeDamage`** | **nothing** |
| **`recoilScale`** | **nothing** |
| **`swayScale`** | **nothing** |
| **`reloadSpeed`** | **nothing** |

Three of the four shipped classes and two shipped traits wrote to the dead four, so
Blademaster's melee bonus, Gunslinger's recoil and reload bonuses and Operative's
sway bonus did nothing at all.

**Not folded into `SWEP:GetMods()`,** which was the obvious-looking site: it returns
a *cached* table (`self.ixMods` on the server, a networkvar-keyed cache on the
client), so multiplying into it would compound on every call. The stats are applied
at the consumption sites instead. `swayScale` had no slot in the mods bus in any
case, and its only live consumer turned out to live in `gratua_camera`, not the
weapon base.

**What shipped.** Reads go through `ix.charstat.PlayerStat(client, key, fallback)`,
which memoises per character — passives have no slot limit, so `Resolve` walks a
list that only grows, and sway and recoil read it every frame. The memo is keyed on
the identity of `vars.traitData` and `vars.charClass`: the client receiver for
`ixCharacterVarChanged` assigns a freshly decoded table and runs no `OnSet`, so an
identity mismatch is the only exact change signal that realm has. The server mutates
`traitData` in place, so `GrantTrait` / `RemoveTrait` / `ApplyPassives` call
`ix.charstat.Invalidate` explicitly. `CHARACTER:GetStat` stays uncached and always
fresh for UI and one-shot reads.

Every consumer guards on `ix.charstat` and falls back to `1`, so deleting
`gratua_charclasses` leaves the weapon base working on its own numbers.

| Stat | Site |
| --- | --- |
| `meleeDamage` | `gc_melee_base/hit.lua` — folded into the existing crit multiplier |
| `recoilScale` | `gc_base/recoil.lua` — `GetRecoilStep`, server-only path |
| `reloadSpeed` | `gc_base/reload.lua` — new `SWEP:GetReloadTime()`, replacing the same expression duplicated at four sites |
| `swayScale` | `gratua_camera/meta/cl_input.lua` — `ix.camera.ScopeSway` |

`reloadSpeed` is a **rate** while `reloadTimeMul` is a **duration**, so it divides.
Getting that backwards silently doubles a bonus into a penalty; the `wepbase` suite
pins it.

Verified headless (`trait` 76 → 88, `wepbase` 143 → 152, full harness 72/0) and
against a live gunslinger character carrying `recoilScale 0.81` / `reloadSpeed 1.1`:
reload 2s → 1.818s, recoil step ratio 0.81, melee 40 → 60 at 1.5×, sway pitch and
yaw both 0.5× at `swayScale 0.5`.

### 4.2 A safe trigger surface — **DONE**

`TRAIT.hooks` exists (`libs/sh_trait.lua:122`) and **no trait uses it**. Its shape is
a footgun: it calls `hook.Add` once globally per trait, so the callback fires for
every player on the server, the author must remember to gate on `HasTrait`, and one
stray non-nil return silently beheads the rest of the chain — for everyone.

Since nothing uses it, replace it rather than extend it. A registration names the
event, the method, and which argument carries the player:

```lua
ix.trait.AddTrigger("MeleeHit", "OnMeleeHit", 1)
```

One `hook.Add` per event. It resolves the player from that argument, walks only that
character's traits, calls the method on each trait that defines it, and **returns
nothing, ever**. Authors cannot forget to gate, and cannot break the chain. An event no
trait consumes costs one table lookup (`ix.trait.methodUsed`, set at registration).

Shipped triggers: `OnMeleeHit`, `OnPostureBreak`, `OnMeleeSlam`, `OnProjectileHitGroup`,
`OnTakeDamage`, `OnDowned`, `OnRevived`, `OnFootstep`.

```lua
function TRAIT:OnMeleeHit(character, client, weapon, target, bCrit)
end
```

The ability system has the same globally-registered self-gating shape in
`ABILITY.hooks`, and two abilities do rely on it. That is out of scope here, but the
same fix applies later.

### 4.3 New consumption points the catalogue needs

Ranked by cost. Each is reusable well beyond passives.

| Point | For | Notes |
| --- | --- | --- |
| Status-effect resistance | Ash-Lung, Kindled | `ix.statusEffect` has no resist or immunity concept. Armour will want this too. |
| Ability cooldown refund | Cook-Off, Called Shot | `sh_ability.lua` only scales cooldown at cast time; there is no call to reduce a running timer. |
| "Target is unaware" query | First Blood | Nextbot perception can answer for AI; players need a view-cone test. |
| Footstep volume / perception radius | Softstep, Exfil | `PlayerFootstep` exists in weaponbase; nextbot perception has a suite. |

### 4.4 Triggers that already exist and cost nothing

`MeleeHit`, `MeleePostureBreak`, `MeleeSlam`, `ProjectileHitGroup`,
`PostEntityTakeDamage`, `OnPlayerDowned`, `OnPlayerRevived`, `GetMedicalHealScale`,
`PlayerFootstep`.

## 5. Proposed catalogue

`I` = innate (listed in `CHARCLASS.innateTraits`). `T1` / `T2` = unlock tier; a `T2`
declares its `T1` in `requirements.traits`, which **is** the tree's edge list — so
authoring the prerequisites now leaves the tree UI data-complete when it lands.

Cost column: **free** = uses an existing trigger or a live stat · **P0** = blocked on
Phase 0 · **new** = needs a consumption point from §4.3.

### Blademaster — momentum and the duel

| | Passive | Effect | Cost |
| --- | --- | --- | --- |
| I | **Kad's Edge** | +12% melee damage | P0 |
| I | **Battle Tempo** | a landed melee hit returns 12 stamina | **shipped** |
| T1 | **Unbroken Guard** | spend 35 stamina to refuse a posture break | **shipped** |
| T1 | **Closing Step** | +12% move speed for 2s after a melee hit — *req. Battle Tempo* | **shipped** |
| T2 | **Second Wind** | dropping below 30% health grants stamina and brief damage resistance, on an internal cooldown — *req. Unbroken Guard* | new — no `damageTaken` stat exists |
| T2 | **Slam Artist** | a ground slam stuns everything caught in it — *req. Closing Step* | **shipped** |

### Pyrotech — burn, ash, and standing in it

| | Passive | Effect | Cost |
| --- | --- | --- | --- |
| I | **Slab Plating** | +20 max health, −5% move speed | free (live stats) |
| I | **Ash-Lung** | immune to its own fire and gas status effects | **shipped** |
| T1 | **Ash Discipline** | −10% ability cooldowns | free — **already exists**, migrate from `traits/combat/` |
| T1 | **Cook-Off** | a fire kill takes 4s off ability cooldowns | **shipped** |
| T2 | **Kindled** | taking fire damage grants +20% damage for 5s — *req. Ash-Lung* | **shipped** |
| T2 | **Scorched Earth** | fire status lasts longer and stacks higher — *req. Cook-Off* | new — duration is a `STATUS` field, not per-character |

### Operative — unseen, first, gone

| | Passive | Effect | Cost |
| --- | --- | --- | --- |
| I | **Steady Hands** | −15% sway | P0 — **migrate** from the class `modifiers` block |
| I | **Softstep** | quieter footsteps, smaller nextbot perception radius | new (footstep/perception) |
| T1 | **First Blood** | bonus damage against an unaware target | new (unaware query) |
| T1 | **Ghost Protocol** | Camouflage lasts longer and breaks less easily | free (ability tuning) |
| T2 | **Exfil** | brief move speed burst on breaking line of sight — *req. Softstep* | new (perception) |
| T2 | **Slice** | Data Theft resolves faster — *req. Ghost Protocol* | free (ability tuning) |

### Gunslinger — the draw, the reload, the shot

| | Passive | Effect | Cost |
| --- | --- | --- | --- |
| I | **Quickdraw** | +12% reload speed, faster deploy | P0 |
| I | **Iron Sights** | −10% recoil | P0 — **migrate** from the class `modifiers` block |
| T1 | **Rolling Thunder** | consecutive hits tighten recoil, resets on a miss | P0 + streak tracker |
| T1 | **Last Round** | the final round in a magazine deals bonus damage | new — needs a damage site in `ballistics.lua` |
| T2 | **Fan the Hammer** | brief rate-of-fire boost after a reload — *req. Quickdraw* | new — timed mods are server-only and RPM is read on both realms |
| T2 | **Called Shot** | a headshot refunds ability cooldown — *req. Rolling Thunder* | new (cooldown refund) |

### Migrating the class `modifiers` blocks

Several class stat bonuses today live as anonymous numbers in `CHARCLASS.modifiers`.
Moving them into named innate passives is strictly better: they become visible on the
sheet, tooltip-able, tree-able, and gateable from dialogue. The `modifiers` block
then keeps only what is too small to name.

## 6. Phasing

| Phase | Work | Gate |
| --- | --- | --- |
| ~~**0**~~ | ~~Wire the four dead stats~~ — **done**, see §4.1 | `verify.sh trait wepbase` green |
| ~~**1**~~ | ~~Dispatcher, per-class folders, migrations~~ — **done**, see §4.2 and §8 | `verify.sh trait` green (119) |
| **2** | ~~Query mechanism, status resist, cooldown refund, `damageScale`~~ — **done**, see §10. Remaining: the unaware query and footstep/perception | `verify.sh trait` green (180) |
| **3** | Author the §5 catalogue — 7 of 24 shipped | `verify.sh trait` green (180) |
| **4** | Unlock plumbing: the `grantTrait` quest action and a crew level-up hook; then the sheet UI and the tree | `verify.sh trait quest` |

Phases 0 and 1 are done, so Phase 3 can start on the **free** entries now, without
waiting on Phase 2.

## 7. Settled

* **Respec.** `RemoveTrait` stays functional and keeps refusing to remove innate
  passives. Nothing calls it for passives yet; it is kept for later use.
* **Progression.** Deferred. Crew level-up needs no hook for now — a later pass
  builds progression properly. The `grantTrait` quest action is still the cheap
  first caller when that pass comes.
* **Notification.** Not needed. Passives are acquired through the tree, so the tree
  is the feedback.
* **Suite coverage.** Trigger dispatch and the unlock paths still need cases when
  Phases 1 and 4 land.

## 8. Phase 1 record

**Layout.** Class passives live in `traits/<classID>/`; the general `background`,
`combat` and `mind` categories stay as the class-agnostic point-buy pool.

**Migrated, behaviour-preserving** — the numbers are unchanged, they simply moved out of
anonymous class `modifiers` blocks into named innate passives, so they are now visible,
tooltip-able, tree-able and gateable from dialogue:

| Passive | Class | Was | Now |
| --- | --- | --- | --- |
| Kad's Edge | blademaster | `meleeDamage` +10% in the class block | innate passive |
| Slab Plating | pyrotech | `maxHealth` +15 in the class block | innate passive |
| Steady Hands | operative | `swayScale` −15% in the class block | innate passive |
| Quickdraw | gunslinger | `reloadSpeed` +10% in the class block | innate passive |
| Iron Sights | gunslinger | `recoilScale` −10% in the class block | innate passive |

Gunslinger's `modifiers` block is now empty; the other three keep what was too small to
name (blademaster `moveSpeed`, pyrotech `cooldownScale`, operative `moveSpeed` +
`composure`).

**One deliberate behaviour change.** `ashdiscipline` moved from `traits/combat/` to
`traits/pyrotech/` and is now `bCreation = false` — it is a tree node, not a
creation pick. Characters who already have it keep it (creation validation only runs at
creation); new characters cannot pick it until the tree lands in Phase 4. This is the
plan's intent, not an oversight.

**One bug found and fixed.** Registering a trait or class reuses the existing table, so a
Lua refresh re-ran the file but never removed a field the file had *stopped* setting: the
migrated stats kept applying from the class block AND from the new innate passive.
Measured live at `recoilScale` 0.729 (0.9³) and `reloadSpeed` 1.21 instead of 0.81 / 1.1.
Both registrars now clear what the definition owns before the include — only when given a
path, so a pathless re-register still rescans a table someone else populated. Pinned by
the `re-registering from a file` cases in `verify.sh trait`. Fresh boots were never
affected; live authoring was.

**Verified.** `verify.sh trait` 95 → 119, full harness 73/0. Live: after re-running the
loaders the shipped gunslinger reads `recoilScale 0.81` / `reloadSpeed 1.1` — identical
to before the migration.

## 9. Phase 3 record, and what it revealed

Three passives shipped — Blademaster's whole free branch: **Battle Tempo** (innate),
**Closing Step** (T1) and **Slam Artist** (T2), a real prerequisite chain running through
the dispatcher.

### Timed modifiers

Nothing provided "for N seconds, +X to stat Y". Dead Man's Hand fakes it by gating a
global hook on its own `perform` var, which only an ability can do. `ix.charstat` now has
a third provider:

```lua
ix.charstat.AddTimed(character, id, key, modifier, duration)
ix.charstat.RemoveTimed(character, id)
ix.charstat.HasTimed(character)          -- prunes as it walks
```

**Server-only and never persisted.** A modifier that expires on a clock has no var-identity
change for the memo to invalidate against, so `Cached` bypasses its memo entirely while any
are active — cheap, because they are short and rare. Only use them for a stat the server
reads or applies (`moveSpeed`, `maxHealth`, `meleeDamage`, `recoilScale`, `cooldownScale`).
A timed `reloadSpeed` or `swayScale` would **desync**: those two are also read on the
client, which is never told about the modifier.

### Two findings that change the plan

**Triggers are notifications, not vetoes.** The dispatcher returns nothing by design —
that is what stops a passive aborting a hook chain. The cost is that a passive cannot
*prevent* anything, so every entry phrased "resist / immune to / prevent" needs a
**query** point instead: a call the owning system makes *before* acting, which walks the
character's passives and combines their answers. `ix.trait.Query(client, method, default,
...)` is the symmetric counterpart to `AddTrigger` and is the Phase 2 headline — it
unblocks Unbroken Guard, Ash-Lung, Kindled and First Blood in one piece of work.

**The §5 cost column was optimistic.** Auditing it against the code moved five entries
from *free* to *new*; §5 is now corrected. The honest count is 3 shipped, 21 needing
Phase 2 — not the roughly half the original table implied. The three that shipped needed
only the existing `MeleeHit` / `MeleeSlam` triggers, `ix.stamina.Restore`,
`ApplyStatusEffect` and the new timed provider.

### Verified

`verify.sh trait` 119 → **144**, full harness 74/0, and the CI trait step re-run exactly
as CI runs it (30 files). Live: 14 traits registered, 8 triggers installed with exactly
the two methods the shipped passives define marked used, the `MeleeHit` hook present in
`hook.GetTable()`, and a timed modifier moving `moveSpeed` 1 → 1.5 → 1 with the memo
agreeing throughout.

## 10. Phase 2 record

### The query half

`AddTrigger` could never express "resist". Its counterpart:

```lua
ix.trait.AddQuery(method)                            -- declare, so an unconsumed one is free
ix.trait.QueryAny(client, method, ...)   -> boolean  -- true as soon as any passive says true
ix.trait.QueryScale(client, method, ...) -> number   -- the product of every answer
```

Methods take the same `(character, client, ...)` shape as triggers. `QueryAny` is the veto
form; `QueryScale` is the composing form, so two passives stack instead of overriding. Both
short-circuit on `ix.trait.methodUsed`, so a query nothing consumes costs one table lookup.

Two design corrections fell out of wiring it:

* **`AddTrigger` keyed its `hook.Add` by event name alone**, so a second trigger on the same
  event silently replaced the first. Cook-Off needs `PostEntityTakeDamage` for the *attacker*
  while Kindled needs it for the *victim* — the hook identifier now includes the method.
* **`playerArg` accepts a function**, not just an index, because the attacker is not an
  argument of `PostEntityTakeDamage` — it is behind `damage:GetAttacker()`.

Name a query for what it *asserts*, not for what the caller wants: `QueryAny` returns true
when any passive says true, so `ResistsPostureBreak` is right and `CanBePostureBroken` would
have inverted the veto.

### Consumption points built

| Point | Site |
| --- | --- |
| Status immunity | `gratua_statuseffects/meta/sh_entity.lua` — one veto in `ApplyStatusEffect`, covering every caller |
| Posture-break resistance | `gc_melee_base/crits.lua` — `BreakPosture` zeroes posture but skips the stagger and stun |
| Ability cooldown refund | `meta/sh_ability.lua` — `StartCooldown` / `ClearCooldown` / `ReduceCooldown`, plus `ix.charclass.ReduceCooldowns` across equipped slots |
| Outgoing damage (`damageScale`) | `gc_base/ballistics.lua` — `GetShotDamage`, beside the existing SERVER-gated ammo multiplier |

Starting a cooldown was inline in `ABILITY:Post`; factoring it out is what made shortening a
*running* one possible, and removed the duplicated timer body.

### Shipped

**Ash-Lung** (pyrotech innate), **Cook-Off** (T1), **Kindled** (T2, req Ash-Lung) and
**Unbroken Guard** (blademaster T1). Seven of the catalogue's 24 now exist.

Ash-Lung is deliberately strict: `IsValid(inflictor) and inflictor == client`. Treating an
unattributed source as "own" would have quietly made it immunity to every fire in the game —
`IsValid(Entity(0))` is `false`, so world fire takes that branch.

### Still open in Phase 2

The **unaware-target query** (First Blood) and **footstep volume / perception radius**
(Softstep, Exfil). Both need nextbot perception work rather than a veto point, which is why
they are separated out. Second Wind additionally wants a `damageTaken` stat; `damageScale` is
outgoing only.

### Verified

`verify.sh trait` 144 → **180**, full harness 74/0, CI trait step re-run as CI runs it (34
files). Live: 18 traits, 12 dispatch methods with 6 marked used, both `PostEntityTakeDamage`
triggers installed under distinct hook identifiers, `damageScale` registered, and the
Ash-Lung veto answering correctly for own / other / unrelated.
