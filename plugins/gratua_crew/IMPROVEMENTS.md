# Gra'tua Crews — Improvement Plan

A survey of `plugins/gratua_crew` (and its cross-schema integrations) with a
prioritised plan. Baseline: `verify.sh crew` is green (113 passed) at the time of
writing.

## Directive (active build)

Owner picked a concrete slice to build now; the rest of the survey below stays as
the long-term map. Decisions that override §4–§5:

1. **Recipe system — BUILD.** Recipes combine **items + resources (raw / materials
   / hqMaterials / credits)** in their requirements, producing item/resource
   outputs. Pure-data definitions, validated + crafted server-side.
2. **Recipe editor — get READY.** Build the persistence + networking + CRUD server
   seam (mirroring `gratua_quests` `sv_editor.lua`) so an in-game editor UI drops
   straight on top later. No editor derma in this pass.
3. **Crafting station — DO NOT TOUCH.** Owner will build it on the 3D2D base. The
   recipe backend exposes a clean `ix.crew:CraftRecipe` + a `ixCrewCraftRequest`
   net seam for the station to call; we ship neither the station entity nor its UI.
4. **Credits — KEEP.** `DEPOT.credits` becomes a real spendable resource (recipes
   can require/produce it). Add/Take/Has credit API.
5. **Crew management — MAKE FUNCTIONAL.** Crew lifecycle (create / invite /
   accept / disband) plus a **permission layer**: per-rank permissions
   (manage members, manage items, call support, use resources, manage recipes,
   manage crew) and a **per-member resource-use quota**. Gate the existing actions
   (orbital call, depot item request, crafting) on these.

Build order (each step independently green under `verify.sh crew`):
**(1)** depot credits + nil-crew sync guard → **(2)** permission/rank + quota on the
crew meta → **(3)** crew lifecycle commands → **(4)** recipe system + editor seam.

### Delivered (this branch)

All four steps shipped; `verify.sh crew` 196 passed / 0 failed (full suite 15/15).

1. **Credits** — `DEPOT:AddCredits/TakeCredits/HasCredits`; `DEPOT:SyncField`
   factored out (also fixes the P0.1 nil-crew crash in the depot mutators).
2. **Permission layer + quota** — six permission keys held per rank
   (`CREW:MemberHasPermission`), a leader/officer/member default ladder editable
   live (`SetRankPermission` / `SetRankResourceLimit`), and a per-member
   resource-spend quota (`CanSpendResources` / `RecordResourceSpend`, reset on
   `crewResourceQuotaInterval`). Orbital calls + depot item requests now gated.
3. **Crew lifecycle** — `CrewCreate / Invite / Accept / Decline / Disband /
   Rank / Perm / Limit` commands; `ix.crew:CreateCrew` / `DisbandCrew` /
   `CleanupIfEmpty`; caps (`crewMaxCrews` / `crewMaxMembers`); stale-id
   self-heal on load.
4. **Recipe system** — `sh_recipes` registry/validation/`CanCraft`, `sv_recipes`
   `CraftRecipe` (permission + quota gated, spends depot → deposits output, fires
   `OnCrewRecipeCrafted`) + admin editor net seam + `ixCrewCraftRequest` for the
   station, `cl_recipes` sync. Two default refinement recipes give the
   `materials` / `hqMaterials` tiers their first faucet. Crafting station
   deliberately left for the owner's 3D2D build.

### Delivered — round 2 (this branch)

`verify.sh crew` 234 passed / 0 failed (full suite 15/15).

5. **Crew-creation toggle + terminology** — `crewAllowCreation` config gates
   `/CrewCreate` (off → admin/base crews only). Dropped the "sub-crew" misnomer:
   `CreateSubCrew`→`CreateCrew`, `CountSubCrews`→`CountCrews`,
   `crewMaxSubCrews`→`crewMaxCrews`, and the comments/strings/docs to match.
6. **Expanded recipe model** — added `description`, `category`, `craftTime`,
   `xpReward`, `sortOrder`, `enabled` (all validated + normalized). `enabled=false`
   blocks `CanCraft` (`recipeDisabled`); `xpReward` grants crew XP on craft (a new
   progression source); `RECIPE_FIELDS` advertises the editable schema to the
   editor. Defaults carry the new fields.
7. **Recipes + crew settings on real DB queries (no `ix.data`)** — the plugin no
   longer touches the `ix.data` store at all; recipes and crew settings persist in
   MySQL tables `ix_crew_recipes` (scalar columns + JSON `cost`/`output`) and
   `ix_crew_settings` (name column + JSON `ranks`), both created in the
   `DatabaseConnected` chain and loaded async. Upsert via the repo's tracked-id
   Insert/Update split; `RecipeToRow`/`RowToRecipe` row mapping. Test harness gained
   a reversible `util` JSON codec + an in-memory `mysql` mock, so the row round-trip
   and store→load→edit→delete are unit-tested offline.

**Still open for the owner:** the crafting-station entity + recipe-editor UI (this
branch is the backend they sit on); orbital in-world effects (§4 P1.2); listeners
for the now-richer hook set (`OnCrewRecipeCrafted`, `OnCrewDisbanded`,
`OnCrewRanksChanged`, plus the still-dangling level-up / decay hooks, §4 P1.6).

The remainder of this document is the longer-term map and proposal.

---

## 1. Executive summary

The crew plugin is a **well-built skeleton with a non-functional gameplay layer**.
The plumbing — XP curve, level cap, depot capacity scaling, passive decay, member
roster + JSON round-trip, orbital cooldown/points accounting, drop-pod delivery,
the deconstruction minigame loop, chunked client sync — is solid, defensively
written and genuinely well tested at the unit level.

But a large fraction of what the code *describes* never actually happens in-game:

- **You cannot form a sub-crew.** Every player lives in the single base crew
  forever; the entire leader/kick/promote/rank system is unreachable.
- **Orbital support does nothing in-world.** Full UI, gating, cooldowns, points,
  beacon throw — then `OnCrewOrbitalCalled` fires into the void. Zero listeners.
- **Two of the three material tiers can never be filled**, and **nothing ever
  spends any material or credit.** The depot is a sink with no faucet (for
  `materials`/`hqMaterials`) and no drain (for anything).
- **The crafting station — the intended material sink — is a dead stub.**
- **Levelling up has no player-visible effect or reward.** All crew hooks dangle.

So the work splits cleanly into three buckets: **(A)** small correctness fixes,
**(B)** decide build-or-cut on each half-built feature, **(C)** make progression
actually rewarding. Detail and priorities below.

---

## 2. Wired vs. dangling (current state)

| Subsystem | State |
|---|---|
| XP curve, level cap, multi-level `AddXP` | ✅ works, tested |
| Quest → crew XP (`sv_quest.lua:674`) | ✅ works — the **only** XP source |
| Depot capacity scaling by level | ✅ works, tested |
| Deconstruction → `rawMaterials` | ✅ works end-to-end |
| Drop-pod delivery (`CallDropPod`) | ✅ works |
| Member roster, ranks, succession | ✅ works, tested — but unreachable (see below) |
| Orbital gating / cooldown / points | ✅ works, tested |
| Client sync (chunked initial + deltas) | ✅ works |
| Passive decay | ✅ works, tested |
| **Sub-crew creation / invite / join** | ❌ **does not exist** |
| **Orbital in-world effects** | ❌ `OnCrewOrbitalCalled` has no listener |
| **`materials` / `hqMaterials` input** | ❌ no faucet (only `rawMaterials`) |
| **Crafting station** (entity + derma) | ❌ dead stub |
| **Depot `credits`** | ❌ never earned or spent |
| `OnCrewLevelUp` / `OnCrewLeaderChanged` / `OnCrewDepotDecay` | ❌ fire, no listeners |
| Deconstruction → XP | ❌ scavenging gives no progression |

---

## 3. Priority P0 — correctness & robustness (low-risk, ship first)

These are concrete bugs/hazards found while reading. All are small and unit-testable.

### P0.1 — Nil-crew crash in depot mutators
`meta/sv_depot.lua`: `AddMaterials` (line 74), `TakeMaterials` (86), `AddItem`
(145), `RemoveItem` (171) all call `self:GetCrew():GetActiveMembers()` with **no
nil guard**. `ApplyDecay` (line 121) *does* guard (`self:GetCrew() and ...`). A
depot whose crew object hasn't loaded / was removed (orphaned depot row, async
load race) will hard-error on index of nil. **Fix:** factor a
`DEPOT:SyncField(key, bJSON)` helper that resolves members safely and use it
everywhere (also kills the repeated `ix.crew:SyncCrewDepot(self:GetCrew():...)`
boilerplate). Add a regression test driving a depot with no crew.

### P0.2 — Competing `ЭКИПАЖ` tab registrations
Both `plugins/gratua_crew/cl_hooks.lua:131` (old `ixGCCrew`) and
`plugins/!gratua_interface_newuitoolkit/derma/cl_gratua_tabpages.lua:950` (new
toolkit) register a `CreateMenuButtons` tab keyed `ЭКИПАЖ`. Last writer wins on a
keyed table; load order (`!`-prefixed toolkit loads first, crew loads after) means
the **old tab likely clobbers the new one**, or they fight depending on
`ixMenu:PopulateTabs` timing. **Decide one.** Given the new toolkit is the
intended UI (it has a real Support page, resource bars, cart), the old
`derma/cl_crew_tab.lua` + its `CreateMenuButtons` hook are probably **dead/conflicting
code to delete** (476 lines), and its empty `crewCatSupport` stub goes with it.
Verify in-game which renders before deleting.

### P0.3 — `Deconstruct` stale-crew window
`libs/sv_crew.lua:30` captures `crew` then waits `time + 1` (~8s) before granting.
It re-checks `crew` and `crew:GetDepot()` (good) but the captured `crew` can be a
crew the player has since left. Re-resolve from `client:HasCrew(true)` inside the
timer, or accept the design (grant to the crew you were in when you started). Low
severity; document the intended behaviour either way.

---

## 4. Priority P1 — decide build-or-cut on each half-built feature

Each of these is a coherent feature that's ~70% built and 0% reachable/impactful.
For each: either finish it or remove the dead surface. My recommendation in **bold**.

### P1.1 — Sub-crew lifecycle (the biggest structural gap) — **BUILD**
`ix.crew:CreateNew` is only ever called once, to mint the base crew
(`sv_crew.lua:214`). There is **no command or UI to found, name, invite to, or
join a sub-crew.** Consequently `CrewLeave/Kick/Promote/SetRank` all early-return
via `IsDefault()` and can never fire in normal play — the entire roster/rank/
succession system (nicely tested!) is unreachable.

Proposed minimal lifecycle:
- `CrewCreate <name>` — mint a sub-crew (id = slug/uuid, display name stored),
  move founder into it as leader. Needs a `name` column (see P1.4 schema note).
- `CrewInvite <player>` / `CrewJoin` (accept) — or an open `CrewJoin <id>` gated
  by leader approval. Reuse the existing `AddMember` path.
- Caps & rules: max members per crew, max crews, name validation/uniqueness,
  cooldown on leaving/re-creating.
- Disband when the last member leaves a non-default crew (and clean up its depot
  row), routing members back to `defaultID`.
- Persist crew **display name** — currently `CreateNew(id, name)` takes a name and
  **throws it away** (never stored; `ix_crews` has no name column). Commands print
  raw ids today (`crewLeftCrew`, `CrewMembers`).

This unlocks everything already built. Without it the social layer is decorative.

### P1.2 — Orbital support effects — **BUILD** (in a dedicated `sv_` backend)
`OnCrewOrbitalCalled(client, crew, def, pos)` (`sv_orbital.lua:101`) and the veto
`CrewCanCallOrbital` (`:65`) have **no listeners**. All six abilities — supply
drop, turret, reinforcements, strafing, strike, extraction — resolve to nothing.

The seam is deliberately clean, so this is additive: a new
`plugins/gratua_crew/libs/sv_orbital_effects.lua` (server-only) with one
`hook.Add("OnCrewOrbitalCalled", ...)` dispatching on `def.id`:
- `supplydrop` → reuse `ix.crew:CallDropPod` / spawn an `ix_droppod_crate` of
  ammo+medkits at `pos`.
- `turret` / `reinforcements` → spawn an nb squad (the repo already has
  `ix.meta.nbSquad` and the nextbot suites) or a turret entity.
- `strafing` / `orbitalstrike` → timed damage along/at `pos` (telegraph → blast;
  the catalog already advertises "40m blast radius").
- `extraction` → heal/evac wounded crew in radius.
Start with `supplydrop` + `orbitalstrike` (cheapest, highest impact), stub the
rest behind a clear "not yet implemented" notify so the UI never lies.

### P1.3 — Material refinement chain — **BUILD** (resolves the dead tiers)
Only `rawMaterials` has a faucet (`ix_resource_base.resourceType` is hardcoded to
it, `ix_resource_base.lua:12`). `materials` and `hqMaterials` are stored,
capacity-scaled, decayed, and shown in the UI — but **can never be filled.** The
clear intent (the new toolkit literally labels it
"ПЕРЕРАБОТКА … НА КРАФТ-СТАНЦИИ", `cl_gratua_tabpages.lua:431`) is a refinement
ladder: `raw → materials → hqMaterials`, performed at the crafting station,
consuming via the already-built `TakeMaterials`/`HasEnoughMaterials` (today called
**only in tests**). Either build the ladder or hide the two dead tiers until then.

### P1.4 — Crafting station — **BUILD** (the material sink)
`entities/entities/ix_crafting_station.lua/{init,cl_init,shared}.lua` and
`derma/cl_crafting_station.lua` are stubs (physics-only entity; empty derma that's
**never `include`d anywhere**). This is the intended sink that spends depot
materials/credits to produce items (and would host P1.3's refinement and P1.1's
drop-pod withdrawal, per the toolkit README). Needs a recipe registry
(`ix.crew.recipes` keyed by output item → `{raw=, materials=, hqMaterials=,
credits=, minLevel=}`), a server `Use` handler that opens the panel, and a net
path to validate+spend+grant. Pair with P1.3.

### P1.5 — Depot credits — **BUILD or CUT**
`DEPOT.credits` is created, persisted, loaded, and **never incremented or spent.**
If crews are meant to have a shared treasury, wire earning (quest rewards? selling
deconstructed parts?) and spending (crafting/orbital costs). Otherwise drop the
column and the four `GetCredits()` call sites. **Recommend build** — a shared
treasury is the natural currency for P1.2/P1.4 and gives decay something to
pressure besides materials.

### P1.6 — Dangling crew hooks — **BUILD listeners** (cheap, high feel-good)
`OnCrewLevelUp`, `OnCrewLeaderChanged`, `OnCrewDepotDecay` all fire with no
consumer. The repo *just* added Grand Notifications for quests (see git log:
"quests: raise a Grand Notification on quest start / complete / fail") — mirror
that: a crew-wide Grand Notification + `ix.log.Add` (`crewLevelUp` type) on level
up, a notify on leadership change, a subtle warning when decay bites. Also nothing
unlocks at a level besides (broken) orbital tiers and capacity — see P2.1.

---

## 5. Priority P2 — progression & game-feel design

### P2.1 — Make levelling rewarding
Today crew level only raises depot capacity and gates (non-working) orbital tiers.
Tie tangible perks to `OnCrewLevelUp`: unlock recipes (P1.4), raise member cap,
unlock orbital abilities *that work* (P1.2), grant a credit/material stipend, new
cosmetics. Without a payoff, XP is an inert number.

### P2.2 — Let scavenging progress the crew
`Deconstruct` (`sv_crew.lua:11`) grants materials but **no XP**, so the signature
crew activity (collecting scrap) doesn't level the crew — only quests do. Award a
small `crew:AddXP` per successful deconstruction (config-gated, anti-grind
diminishing returns), so there's a moment-to-moment loop, not just quest spikes.

### P2.3 — Close the decay loop
`crewDecayRate` spoils stored materials hourly, but with no sink (P1.3/P1.4) the
only verbs are "fill" and "watch rot." Decay is only fair once there's something
worth spending materials on; sequence P2.3 after P1.3/P1.4 or lower the default
rate until then.

---

## 6. Priority P3 — polish, i18n, consistency

- **Localise hardcoded strings.** Entity `PrintName`s are Russian-only literals
  (e.g. `ix_droppod_crate.lua:5`), the menu tab name is a hardcoded `"ЭКИПАЖ"`
  (`cl_hooks.lua:132`), and the drop-pod storage name is a hardcoded English
  `"Droppod"` (`sv_crew.lua` `CallDropPod` → `ix.storage.Open`). Route through
  `ix.lang`/`L()` (english + russian) like the rest of the plugin already does.
- **Magic numbers → config/constants.** Deconstruct `time = 7` (`sv_crew.lua:17`),
  drop-pod fall height/`dropTime`, signal-nade `rollTime`/`callTime`. Several are
  already configurable for resources — finish the pattern.
- **`CrewMembers` output** mixes online names with `#id` for offline members; fine,
  but once crews have display names (P1.1) print the crew name, not the raw id.

---

## 7. Test strategy (gratua-dev harness)

The unit layer is strong; the **integration layer is untested** (DB load/save,
`EnsureMembership` auto-assign, chunked sync, the `ixCrewOrbitalRequest` handler,
decay scheduling) because those paths are mocked to no-ops. As each P1 feature
lands, extend `tools/crew_runtime_test.lua` (and add fixtures to `gmod_mock.lua`)
to cover its pure logic:

- P1.1: crew create/disband, member caps, name validation, leave→default routing.
- P1.2: `OnCrewOrbitalCalled` dispatch table (per-`def.id` effect selection) as a
  pure function, independent of entity spawning.
- P1.3/P1.4: recipe validation + spend (`HasEnoughMaterials`/`TakeMaterials` are
  already test-friendly), refinement conversions, credit math.
- P1.6: assert each hook has a listener that produces the expected
  notify/log/state (mock `ix.util.Notify`/Grand-Notification surface).

Keep everything green with `bash .agents/skills/gratua-dev/verify.sh crew`.

---

## 8. Suggested sequencing

1. **P0** correctness sweep (nil-crew guard, dead-tab removal, deconstruct window)
   — isolated, no design decisions, keeps the suite green.
2. **P1.1 sub-crew lifecycle** — unlocks the already-built roster system; the
   single highest-leverage change. Pulls in the `name` schema column.
3. **P1.6 hook listeners + P2.1 perks** — cheap, immediately makes levelling feel
   real, and sets up rewards for everything after.
4. **P1.2 orbital effects** — additive backend behind the existing clean seam;
   start with `supplydrop`/`orbitalstrike`.
5. **P1.3 + P1.4 + P1.5** refinement chain, crafting station, credits — the
   economy sink, built together so materials/credits finally have a drain.
6. **P2.2 scavenging XP + P2.3 decay rebalance** — tune the moment-to-moment loop
   once sinks exist.
7. **P3 polish** throughout, opportunistically.

Each step is independently shippable and leaves `verify.sh crew` green.
