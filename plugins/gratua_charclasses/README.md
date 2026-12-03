# gratua_charclasses

Combat class system: each character can have a **class** (Blademaster, Pyrotech,
Operative, Gunslinger) that grants three **ability slots** — `first`, `second`
and `ultimate`.

It also hosts the **Disco-Elysium-style skill system** (`ix.skill`) used by the
parley dialogue UI's 2d6 checks and skill "voices", the **trait system**
(`ix.trait`) — point-buy character perks/drawbacks with requirements and
exclusions — and the **character stat pipeline** (`ix.charstat`) that folds
class bonuses and trait modifiers into queryable stats.

## Traits (`ix.trait`) & stats (`ix.charstat`)

A **trait** is a binary badge defined data-only in `traits/<category>/sh_<id>.lua`
(the folder is its category), loaded like skills/abilities:

```lua
TRAIT.nameKey = "traitDuelist"           -- phrases live in languages/
TRAIT.descriptionKey = "traitDuelistDesc"
TRAIT.cost = 2                           -- creation points; negative = drawback (refunds)
TRAIT.bCreation = true                   -- selectable at character creation
TRAIT.requirements = {                   -- all optional
    skills = {finesse = 3},              -- min skill levels
    classes = {"pyrotech"},              -- class whitelist
    factions = {},                       -- faction uniqueID whitelist
    traits = {}                          -- prerequisite traits
}
TRAIT.excludes = {"frail"}               -- mutual exclusivity (checked both ways)
TRAIT.modifiers = {
    skills = {finesse = 1},              -- flat adds to GetSkillModifier
    stats = {meleeDamage = {mult = 0.15}, maxHealth = 25}   -- number = flat, table = {flat, mult}
}
function TRAIT:OnGained(character) end
function TRAIT:OnLost(character) end
function TRAIT:OnMeleeHit(character, client, ...) end   -- see Triggers below
```

**Stats** are declared in `libs/sh_stats.lua` — `ix.charstat.Register(key,
{base, min, max})` — and resolve as `(base + Σflat) × Π(1 + mult)`, clamped.
Contributions come from registered providers: the character's class
(`CHARCLASS.modifiers`) and its traits. Current keys: `maxHealth`, `moveSpeed`,
`staminaRegen` (registered, not yet consumed), `meleeDamage`, `recoilScale`,
`swayScale`, `reloadSpeed` (for `gratua_weaponbase` to consume), `cooldownScale`
(wired into ability cooldowns).

Classes carry the same modifier block plus **virtual innate traits** —
`CHARCLASS.innateTraits = {"id"}` are composed into `GetTraits()` at read time
with `src = "class"`, never stored, so switching class can never orphan them.

```
character:GetTraits()              -- merged stored ∪ class-innate, {[id] = {src, at}}
character:HasTrait(id)
character:GetStat(key)             -- resolved stat value
character:GetStatBreakdown(key)    -- provenance list for UI tooltips
character:GetSkillModifier(id)     -- skill level + trait/class skill bonuses (2d6 checks use this)
character:GrantTrait(id, source, bForce)   -- server; validates via ix.trait.CanGrant unless forced
character:RemoveTrait(id)          -- server; innate traits cannot be removed
ix.trait.Get(id) / GetByCategory(cat)
ix.trait.ValidateSelection(ids, ctx)       -- pure; drives creation UI graying AND server OnValidate
```

**Character creation** (server-validated in the `traitData` / `skillLevels`
char vars, payload keys of the same names): the payload may carry a skill
allocation (`{[skillID] = level}`, budgeted by `skillCreationPoints` /
`skillCreationCap`) and a trait pick list (`{"duelist", "frail"}`, budgeted by
`traitCreationPoints` / `traitCreationMax`; drawbacks refund points). A payload
without them passes untouched, so the current UI keeps working until the new
toolkit creation screen lands. All four budgets are `ix.config` values.

**Dialogue integration:** parley voices and options accept `require.trait` /
`require.notrait`; option `gives.trait` grants a trait (`src = "dialogue"`);
skill gates and 2d6 checks read `GetSkillModifier`, so trait bonuses apply
everywhere automatically.

Tested headless: `verify.sh trait` (registry, validation, point budget, stat
maths, innate composition, creation validators, cooldown scaling).

## Class passives

A **passive** is an always-on effect a character has because of their class, as
opposed to an ability, which occupies one of the three key-fired slots. Passives are
traits, not a separate registry — so they get the stat pipeline, movement grants,
persistence and dialogue `require.trait` gating for free.

They live in a category named for their class (`traits/gunslinger/sh_quickdraw.lua`),
set `bCreation = false` and `requirements.classes = {"<classID>"}`, and never spend
creation points. Two ways to hold one, distinguished only by whether the class lists it:

* **innate** — named in `CHARCLASS.innateTraits`, virtual, never stored;
* **unlocked** — `character:GrantTrait(id, source)`, persisted in `traitData`.

`ix.trait.GetByCategory("gunslinger")` minus the class's `innateTraits` is therefore
"what this class can still unlock". There is no slot limit, so the per-stat `min`/`max`
in `libs/sh_stats.lua` are what stop a long passive list running away.

Full design, the catalogue and the remaining phases: `PASSIVES.md`.

### Triggers

A passive reacts to events by defining a method, not by registering a hook:

```lua
function TRAIT:OnMeleeHit(character, client, owner, weapon, target, bCrit)
end
```

`ix.trait.AddTrigger(eventName, method, playerArg)` installs **one** `hook.Add` per
event. It resolves the player from `playerArg` (default 1), walks only that character's
traits, and **returns nothing, ever** — so a passive cannot abort a hook chain for the
rest of the server, and cannot forget to gate itself on `HasTrait`. The method receives
`(character, client, <every original hook argument>)`. Events with no consumer cost one
table lookup. Registered triggers: `OnMeleeHit`, `OnPostureBreak`, `OnMeleeSlam`,
`OnProjectileHitGroup`, `OnTakeDamage`, `OnDowned`, `OnRevived`, `OnFootstep`.

Re-registering a trait or class **from a file** clears what the definition owns before
the include, so a modifier or trigger deleted from the file stops applying on a live Lua
refresh instead of lingering until the next map load.

A trigger is a **notification, not a veto** — the dispatcher returns nothing. Anything
phrased "resist" or "immune to" is a **query** instead: a question the owning system asks
before acting.

```lua
ix.trait.AddQuery("IsImmuneToStatus")                       -- declare it
ix.trait.QueryAny(client, "IsImmuneToStatus", id, source)   -- true if ANY passive says true
ix.trait.QueryScale(client, "FootstepVolume")               -- the product of every answer
```

Query methods take the same `(character, client, ...)` shape as triggers. Name one for what
it **asserts**: `QueryAny` is true when any passive says true, so `ResistsPostureBreak` reads
correctly and `CanBePostureBroken` would invert the veto. Live queries: `IsImmuneToStatus`
(every `ApplyStatusEffect` call), `ResistsPostureBreak` (`gc_melee_base` `BreakPosture`).

`playerArg` may be a function rather than an index, for a player that is not a hook argument —
`PostEntityTakeDamage` carries the attacker behind `damage:GetAttacker()`. The `hook.Add`
identifier includes the method, so several triggers can share one event.

### Timed modifiers

`ix.charstat` carries a third provider alongside class and traits, for the "for N seconds"
shape:

```lua
ix.charstat.AddTimed(character, "closingstep", "moveSpeed", {mult = 0.12}, 2)
ix.charstat.RemoveTimed(character, id)
ix.charstat.HasTimed(character)
```

**Server-only, never persisted.** `Cached` bypasses its memo while any are active, since a
clock expiry has no var change to invalidate against. Only use them for a stat the server
reads or applies — `moveSpeed`, `maxHealth`, `meleeDamage`, `recoilScale`, `cooldownScale`.
A timed `reloadSpeed` or `swayScale` **desyncs**: both are also read on the client, which is
never told about the modifier.

Ability cooldowns are started through `ABILITY:StartCooldown(client, duration)` and can be
shortened with `ABILITY:ReduceCooldown(client, amount)` or, across every equipped slot,
`ix.charclass.ReduceCooldowns(client, amount)`.

Shipped passives — blademaster: `kadsedge`, `battletempo` (innate), `closingstep`,
`unbrokenguard`, `slamartist` · pyrotech: `slabplating`, `ashlung` (innate), `ashdiscipline`,
`cookoff`, `kindled` · operative: `steadyhands` (innate) · gunslinger: `quickdraw`,
`ironsights` (innate).

## Skills (`ix.skill`)

Four attributes — **ТЕЛО** (`fis`, red), **РЕФЛЕКС** (`mot`, amber), **ПСИХЕ**
(`psy`, purple), **РАССУДОК** (`int`, cyan) — each holding skills, defined data-only
in `skills/<attr>/sh_<id>.lua` on the skill meta (`meta/sh_skill.lua`), loaded like
abilities. A skill file just sets `SKILL.name` (RU), `SKILL.aur` (Latin),
`SKILL.description`, `SKILL.startingLevel`; the folder is its attribute.

A character carries a level per skill in the owner-only, persisted `skillLevels`
char var:

```
character:GetSkillLevel(id)        -- stored level, else the skill's startingLevel
character:GetSkillModifier(id)     -- the +mod on a 2d6 check (= the level)
character:SetSkillLevel(id, n)     -- server; clamped to the skill's maxLevel
character:AddSkillLevel(id, n)     -- server
character:GetLeadAttribute()       -- strongest attribute (roster signature + assist +2/+1)
ix.skill.Get(id) / GetByAttribute(attr) / ATTRIBUTES / ATTR_ORDER
```

**2d6 check maths** (pure, shared with the dialogue runtime + tests):
`ix.skill.Odds(target, mod)` → success %, `ix.skill.AssistBonus(assistAttr, checkAttr)`
(+2 same attribute, else +1), `ix.skill.Resolve(d1, d2, mod, target)` →
`{sum, total, crit, botch, ok}` (crit on 6-6 always wins, botch on 1-1 always loses),
`ix.skill.RollDice()`, `ix.skill.Difficulty(target)` → `{ru, aur}` label band
(8 ЛЕГКО / 10 ОБЫЧНО / 12 СЛОЖНО / 14 ТЯЖКО). A check is `2d6 + the floor-holder's
skill level (+ assists) vs a target DC`. The dialogue runtime
(`gratua_dialogues`) consumes these for its parley skill-check option type. Tested
headless: `verify.sh skill`.

## Using it

* **Keys**: `G` / `H` / `N` fire the first/second/ultimate slot. Players can
  disable these in the options menu ("Default ability keys") and use
  `bind <key> "ix_ability <first|second|ultimate>"` instead. Keypresses are
  acknowledged with an instant local tick; the cast itself is
  server-authoritative.
* **`/CharSetClass <character> <classID>`** (admin) — assigns a class and
  equips its default abilities.
* **`/AbilitySlot <slot> <abilityID>`** — equips one of your class abilities
  into a slot (the ultimate slot only takes `bUltimate` abilities).
* **`/Abilities`** — lists your class abilities and which slots they occupy.

## Layout

| Path | Purpose |
| --- | --- |
| `libs/sh_charclass.lua` | `ix.charclass` registry: class/ability loading, the `charClass` + `abilitySlots` character vars |
| `libs/sh_stats.lua` | `ix.charstat`: stat registry, class/trait providers, `(base + Σflat) × Π(1 + mult)` resolution |
| `libs/sh_trait.lua` | `ix.trait` registry: trait loading, the `traitData` char var, selection/grant validation |
| `libs/sv_stats.lua` | `ix.charstat.ApplyPassives`: maxHealth + move speed application (skips PCS-controlled players) |
| `meta/sh_trait.lua` | Trait meta: definition fields + `OnGained`/`OnLost` |
| `traits/<category>/sh_<id>.lua` | Trait definitions (data only); the folder name is the category |
| `traits/<classID>/sh_<id>.lua` | Class passives — a category named for its class, so it doubles as that class's tree |
| `libs/sh_commands.lua` | `/CharSetClass`, `/AbilitySlot`, `/Abilities` |
| `languages/` | English/Russian phrases (names, descriptions, feedback) |
| `meta/sh_ability.lua` | Ability meta: definition fields + server-side activation lifecycle |
| `meta/sh_charclass.lua` | Class meta (display data + default abilities) |
| `meta/sh_player.lua` | `Player:PerformAbility(id)` entry point (validates + throttles) |
| `meta/sv_character.lua` | `Character:SetAbilitySlot(slot, abilityID)` |
| `meta/sh_character.lua` | `Character:GetClassTable()` |
| `sv_hooks.lua` | Keybinds, net receiver, coroutine pump, disconnect cleanup, legacy ID migration |
| `cl_plugin.lua` | Effect callbacks for active abilities, `ix_ability` concommand, input ticks |
| `charclasses/sh_<id>.lua` | Class definitions (data only) |
| `abilities/<classID>/sh_<id>.lua` | Ability definitions; the folder name binds them to a class |

The ability icon HUD lives in `gratua_3d2dhud`: it reads the
`"<abilityID> perform"` / `"<abilityID> cooldown"` local vars (the cooldown
var holds the `CurTime()` it ends at, which drives the countdown/sweep) and
listens for `ixCharHUDUpdate`. Both vars are networked **only to the owning
client**.

## Ability lifecycle (server)

```
Player:PerformAbility(id)                 -- char/slot/vehicle checks + throttle
  → ABILITY:Init(character, client)      -- cooldown/active/item checks, "perform" var on
    → ABILITY:Handle (coroutine)         -- pumped by PLUGIN:Think every tick
      → ABILITY:CustomHandle             -- may coroutine.wait()/yield(); return true to start the cooldown
    → ABILITY:Post                       -- "perform" var off, useItem consumed, cooldown timer, CustomPost
```

* Only **equipped** abilities can be fired; the net path takes arbitrary IDs
  but `PerformAbility` rejects anything not in the character's slots.
* `CustomInit`/`CustomHandle`/`CustomPost` run on the **server**.
  `CustomHUDPaint`/`CustomRenderScreenspaceEffects` run on the client while
  the `perform` var is set (see the camouflage cloak tint for an example).
* `ABILITY.hooks` (`{[eventName] = callback}`) are registered globally once at
  load. Every callback must validate the entity it receives and gate itself on
  the `"<id> perform"` local var (see `sh_camouflage.lua`, `sh_deadmanshand.lua`).
* Channelled abilities can define `ABILITY:OnRetrigger(character, client)` —
  it runs when the player presses the ability key again mid-perform (both the
  default binds and `ix_ability` funnel through `PerformAbility`). Deadeye
  uses this to fire its volley early.
* If `CustomHandle` errors, the pump logs it, force-runs `Post` and applies
  the cooldown (without consuming the `useItem`), so the player is never left
  stuck "performing".
* An ability's `useItem` is consumed in `Post` after the ability resolves —
  a cast that errors out costs nothing.

## Adding a class / ability

1. `charclasses/sh_myclass.lua` — set `CHARCLASS.nameKey/descriptionKey`
   (phrases live in `languages/`), `icon`, and optionally
   `firstAbility`/`secondAbility`/`ultimateAbility` defaults.
2. `abilities/myclass/sh_myability.lua` — set the `ABILITY` fields and
   override the `Custom*` methods. Use `nameKey`/`descriptionKey` for display
   text; `GetName(client)`/`GetDescription(client)` resolve them per-player.
3. Assign the class with `/CharSetClass` or `character:SetCharClass("myclass")`.

## Granting movement techniques

A class or trait can unlock movement techniques from `gratua_movement` by listing
their module ids — nothing else is needed, and neither side has to know how a
technique is implemented:

```lua
CHARCLASS.movement = {"wallrun", "slide"}   -- charclasses/sh_<class>.lua
TRAIT.movement = {"grapple"}                -- traits/<category>/sh_<trait>.lua
```

Grants are **additive**: class grants, trait grants and the grants of a class's
`innateTraits` are all unioned by `CHARACTER:GetMovements()` (id → `"class"` /
`"trait:<id>"`). `CHARACTER:CanUseMovement(id)` answers the single question.

Everything in `gratua_movement` is **locked by default** — the exceptions live in
`ix.movement.BASELINE` (sprint, dodge, animations, jump assist, mantle, shuffle), so
a character with no class is still mobile. Valid ids are the module filenames under
`plugins/gratua_movement/movement/` (`sh_wallrun.lua` → `"wallrun"`); a typo grants
nothing rather than erroring, so check `MODULES.md` for the list. Losing a technique
resets the owning module, so revoking one mid-move cannot strand its state.

For testing without authoring grants, the `movementUnlockAll` config (category
*Movement*, default **off**) opens every technique to every player.

The gate itself, and why it lives in the movement dispatcher rather than here, is
documented in `plugins/gratua_movement/MODULES.md`. Covered by the `moveunlock` suite.

**Renaming an ability file changes its uniqueID**, which is persisted in
character slots — add the old → new mapping to `legacyAbilityIDs` in
`sv_hooks.lua` (this is how `secondbreath` → `lasso` and `camoflauge` →
`camouflage` were migrated).

## The Deadeye «JATE'KARA» overlay

While the gunslinger channels **Deadeye** its client gets the
«JATE'KARA» focus-execution takeover — the GRA'TUA CUUN concept board
(`screens-deadeye`) rebuilt live on the `ix.gratua` toolkit
(`plugins/!gratua_newuitoolkit`): a focus tint + showdown colour grade,
world-space bracketed-diamond locks that snap shut over each visible target,
the time-dilation banner and the channel countdown bar. When the volley
fires the marks play a staggered nearest-first death-burst sweep.

It is authored entirely in `abilities/gunslinger/sh_deadeye.lua` (the
`if (CLIENT)` block) and driven by three owner-only local vars the server
sets alongside the existing `"<id> perform"`: `"<id> phase"`
(`"focus"`/`"fire"`) and `"<id> focusEnd"` (the `CurTime()` the channel ends
at). It renders from its own `HUDPaint` / `RenderScreenspaceEffects` hooks —
not the perform-gated `CustomHUDPaint` — so the elimination sweep and the
fade-out keep playing after the cast (and the `perform` var) have ended. The
markers are projected client-side by replicating `ABILITY:CanLock`, so no
per-target entity list has to be networked.

## Overview tab

A tab-menu page (`derma/cl_overview.lua`) at row 2, code `OVRV`, registered through the
toolkit's documented `CreateMenuButtons` hook rather than the toolkit's own `PAGES` table —
so the page lives with the systems it reads, and the toolkit stays untouched. Its identity
key is a phrase (`gcTabOverview`), not a Cyrillic literal like the older tabs, which keeps
the `l10n` ratchet at its existing allowance.

Four sub-tabs, each built on first reveal — a docked body that is laid out while invisible
measures zero, and the trait tree positions its nodes against its own size:

* **Dossier** — portrait, a class/faction/crew stat row, then Identity (the name you
  introduce yourself as, plus an editable description), Background and Biometrics cards
  (age, height, eye and hair colour with swatches). The portrait keeps the real name and
  notes the alias underneath when one is set.
* **Abilities** — the three slots as selectable cards, and the class roster below. Click a
  slot to target it, then click an ability to place it there.
* **Traits** — owned traits grouped by category, accented by provenance, plus every stat
  currently off baseline. `recoilScale`, `swayScale` and `cooldownScale` are inverted — a
  reduction is the buff, so it reads green.
* **Progression** — unspent points, and the class tree in a bracketed frame.

Content sits in `ixGratuaPanel` cards (`SetVariant` + notch + brackets) rather than bare
rows; a flat list on the well background does not read as part of this UI. Paragraph heights
are only knowable once there is a width to wrap to, so a paragraph that changes height
invalidates its card's layout — otherwise every card stays sized for one line.

### Trait points and the tree

`libs/sh_progression.lua` is realm-shared and Derma-free, so the layout and the spend gate
run headless (`verify.sh trait`).

```lua
ix.progression.Tiers(classID)              -- prerequisite depth per trait
ix.progression.BuildTree(classID, char)    -- nodes (x/y/state/glyph) + links + view extent
ix.progression.CanSpend(character, id)     -- the gate BOTH realms ask
```

Columns come from prerequisite depth, so a tree is never hand-positioned: a trait with no
prerequisite *inside its own class pool* is tier 0, everything else sits one past its deepest
prerequisite. A prerequisite outside the pool does not shift the tier, and a mis-authored
requirement cycle resolves to tier 0 instead of recursing forever.

`traitPoints` is a character var, owner-networked, and its `OnValidate` returns `0` so the
creation payload can never seed it. Award with `TraitPointGive <player> <amount>` (admin).

Identity edits go through `ixProgIdentity`, which carries the alias and the description
together and validates **both before writing either** — a rejected alias must not leave the
description saved and the field showing something the server never took. The description
reuses Helix's own `description` validator and the receiver honours `OnCharDescRequested`.

Slot changes go through `ixProgSlot`, which adds no gate of its own beyond argument types:
`CHARACTER:SetAbilitySlot` already validates the slot name, that the ability belongs to the
character's class, and the ultimate-only rule, and de-dupes the ability out of any other
slot. The client mirrors that rule by greying a card it cannot place, and both a slot change
and a point spend answer with the same `ixProgSync`, so the page repaints from character data
rather than from what it asked for.

### Aliases and recognition names

`schema/libs/sh_identity.lua`. A name is **per observer**, not global: two people can know
one character under two different names at the same time, and each keeps theirs until that
character introduces themselves again.

`fakeName` is not "what everyone sees" — it is *the name you introduce yourself as the next
time you let someone recognise you*. It is `isLocal`, because nobody resolves a name from it;
they resolve it from what they were told at the time, so broadcasting it would leak an
identity the owner has not handed out yet.

The names live on the **observer**, keyed by the subject's character id, mirroring where
Helix's recognition plugin keeps its `rgn` set. A lookup at draw time is then one read of
data the viewer already owns, with no dependency on the subject's character being loaded.
Character data round-trips through JSON, which has no integer keys, so ids are stored as
strings and `GetKnownName` accepts either form.

Writing hangs off `CharacterRecognized`, which Helix's plugin fires server-side once the
targets are in the subject's recognised set — including targets that already knew them, which
is exactly the case that must *update* rather than be skipped. Using the seam avoids
detouring `character:Recognize`. The write is always an overwrite: introducing yourself again
under a different alias corrects what that person calls you, and introducing yourself with no
alias hands them back your real name.

Display goes through Helix's `GetCharacterName` hook. The handler is deliberately
self-sufficient rather than relying on running after the recognition plugin in the chain: it
answers nil for anyone the viewer does not recognise, so `unknown` / `[description]` stays
that plugin's answer to give whichever order they run in. It also answers nil when the viewer
recognises someone with no name recorded, which is how "recognised under the real name" stays
the real name.

The write path is server-only, so a client cannot forge what it has been told. Covered by
`verify.sh identity` (32 assertions, both realms).

The toolkit's `ixGratuaSkillTree` spends a point and flips a node to owned entirely on the
client, so `ixGratuaTraitTree` replaces `NodeClicked`: a click only sends `ixProgSpend`, and
the panel redraws when the server answers with `ixProgSync`. The server re-runs
`ix.progression.CanSpend` before granting — a hand-made netstream cannot buy a locked trait,
a trait from another class's tree, or a general point-buy trait. Editing the description goes
through `ixProgDesc`, which reuses Helix's own `description` validator and honours
`OnCharDescRequested`; both receivers are throttled.

## Suggested improvements (not done)

* **Cooldowns don't survive map changes** (they do survive reconnects, since
  the timers are keyed by SteamID and keep running). Persisting them in
  character data would close the loophole.
* **Class selection UI** — the commands work, but a proper class-pick screen
  (and drag-to-slot UI in the new toolkit actionbar) is the real fix.
* **Gunslinger numbers are a first pass** (Fast Hands: clip refill, 20s;
  Dead Man's Hand: +25% damage + 20% lifesteal for 6s, 30s; Deadeye: 4s
  lock-on channel at 90 dmg/s per target capped at 300, re-press to fire,
  60s) and its ability icons recycle existing `sith merc arsenal` art — both
  need a design pass. Deadeye's volley fires through `gratua_weaponbase`
  when a `gc_base` gun is equipped (the gun's sound/muzzle/animation, beams
  stay beams, bolts home onto their locked mark, hitscan keeps its tracer),
  falling back to a plain traced bullet otherwise.
* **More feel work**: cast/channel bars for abilities with wind-up
  (lasso, rocket), a distinct ultimate-ready stinger, and gamepad-style
  cooldown pips near the crosshair so the 3D2D bar doesn't have to be glanced
  at. (Deadeye now has its full «JATE'KARA» overlay — see above.)
