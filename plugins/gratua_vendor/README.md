# Gra'tua Vendors (`gratua_vendor`)

NPC vendors in the Helix vendor tradition — per-item buy/sell modes, prices,
stock, faction/class whitelists, finite vendor money — rebuilt on the gratua
toolkit with three things stock `ix_vendor` never had: **type-driven randomized
stock**, **spawn points that repopulate the world with fresh NPCs**, and
**nextbots as first-class vendors** with dialogue-first interaction.

Persistence rides the Willard **saveEnts** plugin (`ix.saveEnts`): every vendor
is one DB row that updates in place and dies with the entity. The plugin is not
vendored here — every persistence call is guarded, so a dev environment without
saveEnts runs fine (vendors just don't survive a restart).

## The moving parts

| Piece | Where | What it is |
| --- | --- | --- |
| `ix.meta.vendor` | `meta/sh_vendor.lua`, `meta/sv_vendor.lua` | the vendor data object: items, money, scales, whitelists, dialogue link and server trade methods |
| `ix.meta.vendorType` | `meta/sh_vendortype.lua`, `meta/sv_vendortype.lua` | type template: normalized construction, randomized stock and server spawning |
| `ix.vendor` | `libs/sh_vendor.lua` | mode enums, type registry, randomized rolls, price maths |
| server core | `libs/sv_vendor.lua` | attach/detach, spawn-from-type, restock sweeps, saveEnts callbacks, dialogue clone/destroy |
| editor plumbing | `libs/sv_editor.lua` | validated edit apply, stored types, spawn helpers — every netstream re-checks CAMI |
| `gc_vendor` | `entities/` | stationary vendor derived from `gc_actor`, with configurable actor behaviour and a separate shop component |
| `gc_vendor_spawn` | `entities/` | admin-only-visible marker that keeps a vendor of its type alive |
| trade UI | `derma/cl_vendor.lua` | the showcase black-market screen with live data (`ixVendorTrade`) |
| vendor editor | `derma/cl_vendor_editor.lua` | `ixGratuaForm` side panel (`ixVendorEditor`) |
| type editor | `derma/cl_vendor_types.lua` | list+form editor for vendor types (`ixVendorTypes`) |

## Using it in game

Everything is reachable from the **context menu (C)** on the entity — that is
the intended workflow:

- **Настроить торговца** — on any vendor or spawn point: opens the editor
  (shop identity, dialogue, trade settings, access
  whitelists, per-item mode/price/stock, move/rotate/delete, re-roll by type).
- **Настроить актёра** or `/ActorEdit` — for a stationary vendor, edit its model,
  pose, animation, look-at, speech, collision, health and respawn. **Actor settings**
  in the vendor editor opens this same panel, and **Vendor settings** in the actor
  editor returns to shop configuration. Applying one panel does not overwrite the
  other. The shop and its dialogue remain the vendor's interaction mode.
- **Сделать торговцем** — on any nextbot: pick a type (or blank) and the bot
  becomes a vendor: friendly, holds its post, named, persisted.
- **Убрать торговца** — on a vendor nextbot: strips the component and deletes
  the DB record; the bot goes back to being a regular bot.

Commands (`Helix - Manage Vendors`, superadmin): `/VendorSpawn [type]`,
`/VendorSpawnPoint [type]`, `/VendorEdit`, `/VendorTypes`.

Players just press **E**: with a dialogue assigned the parley opens first and a
dialogue option flagged `gives.vendor` opens the shop (the trade window waits
for the parley to close); without a dialogue the shop opens directly.

Stationary vendors save actor settings and current stock together. Existing saves
seed the actor appearance and idle animation from the previous vendor record.
Reload the map after updating so existing entities are recreated with actor datatables.
If a spawn point has respawning enabled, it revives a matching dead stationary vendor
in place unless the actor already has its own respawn scheduled. This keeps authored
settings and stock; the point still rolls a new vendor when no matching entity remains.

## Vendor types — randomized vendors

A type is a template: name pool, model pool, spawn class (`static` or any
`nb_*` class), dialogue template, money range, and a stock **pool** where each
entry has a chance and min/max ranges for price and stock. Spawning from a type
rolls all of it — every NPC comes out different.

Types live in two places: Lua (`ix.vendor.RegisterType`) and the in-game type
editor (`/VendorTypes`), which persists to `ix.data` (`ixVendorTypes`) and
overrides same-id Lua types on load.

```lua
ix.vendor.RegisterType("black_market", {
	names = {"Vergo", "Dex", "Quiggs"},
	models = {"models/humans/group01/male_02.mdl"},
	class = "static",                    -- or a nextbot class, e.g. "nb_trooper"
	dialogueID = "vendor_greet",         -- template; see dialogue section
	bCloneDialogue = true,               -- every NPC gets an editable copy
	bDestroyDialogue = true,             -- the copy dies with the NPC
	money = {min = 2000, max = 6000},    -- omit for unlimited funds
	sellScale = 0.4,
	restockTime = 1800,                  -- seconds; 0 = never
	picks = {min = 3, max = 5},          -- how many pool entries to roll; omit = all
	pool = {
		{uniqueID = "bandage", chance = 1, mode = ix.vendor.MODE_BOTH, price = {min = 40, max = 70}, maxStock = {min = 3, max = 6}},
		{uniqueID = "blaster", chance = 0.35, mode = ix.vendor.MODE_SELL, price = {min = 2800, max = 3600}, maxStock = 1},
	},
	factions = {"mando"},                -- player access whitelist; empty = everyone
})
```

The name roll is **collision-free**: `ix.vendor.RollFromType` draws only from the
names no live vendor is already using (`ix.vendor.GetTakenNames` walks
`ix.vendor.active`), so a three-name pool yields three distinct NPCs. Rerolling an
existing vendor excludes its own current name, so the reroll always renames it.
Once every name in the pool is taken the roll falls back to the full pool and
repeats begin — size the pool for the number of vendors you intend to run.

Item modes (`ix.vendor.MODE_*`): `MODE_BOTH` trade both ways, `MODE_SELL`
vendor only sells to players, `MODE_BUY` vendor only buys from players.
Prices: per-item override → `ITEM.price` fallback; player-sell payout is
`price * sellScale` unless a per-item `sellPrice` overrides it.

## Spawn points

`gc_vendor_spawn` (visible to admins only) checks every `vendorSpawnInterval`
seconds: if no living vendor of its type is within its radius, it spawns a
**new** NPC from the type — new name, new stock, new dialogue clone — after
`respawnDelay`. **Респавн** off = the point spawns its vendor once and stays
empty after that vendor dies. Points persist through saveEnts like everything
else.

## Death & persistence semantics

- Static vendors and vendor nextbots persist per-entity through
  `ix.saveEnts` (`RegisterSaveEnts` hook, `bDeleteOnRemove` on).
- A vendor's **record dies with it** — killed bot, removed entity: the row is
  gone (server shutdown is exempt via `ix.shuttingDown`). Spawn points are how
  a spot stays stocked, and they deliberately spawn a *different* vendor.
- Nextbot restores re-apply model, unit class, nb faction, name, hold order and
  vendor data; static restores re-apply model and idle sequence.
- Proactive saves on every trade/edit — a crash loses nothing.

## Dialogue integration

- Vendor `dialogueID` assigns the dialogue to the entity
  (`ix.dialogues:AssignEntity`) — **E** starts the parley instead of the shop.
- The option reward `gives.vendor = true` (toggle "give ТОРГОВЛЯ" in the
  dialogue editor) opens the trade window for that player.
- `bCloneDialogue` on a type stamps each spawned NPC an editable copy
  (`vendor_<type>_<stamp>` in the normal dialogue editor);
  `bDestroyDialogue` removes that copy from the dialogue list when the NPC
  dies. Destroy only ever touches `vendor_`-prefixed clones — shared templates
  are safe.

## Server surface

- Hooks: `CanPlayerTradeWithVendor(client, entity, uniqueID, bSelling)` (return
  `false` to veto), `OnCharacterTradedVendor(client, entity, uniqueID, bSelling)`.
- Logs: `vendorBuy`, `vendorSell`, `vendorEdit`, `vendorSpawn`.
- Config: `vendorUseRange`, `vendorSpawnInterval` (category `vendor`).
- API: `ix.vendor.Attach(entity, data)`, `ix.vendor.SpawnFromType(typeID, pos,
  angles, spawnPoint)`, `ix.vendor.Open(client, entity)`, `ix.vendor.RollFromType(typeID)`.

Trade is fully server-authoritative: receiver tracking from `Open`, range,
whitelist and mode re-checks, stock/money limits, inventory-full refunds, and
an equip-guard so worn gear can't be sold.

## Headless tests

`tools/vendor_runtime_test.lua` (112 assertions) runs the real transpiled
meta/lib/server files over a stubbed surface: rolls, serialize round-trips,
access gates, the trade handler (refund/veto/whitelist/stock paths), restock,
dialogue clone/destroy, saveEnts callbacks and editor sanitisation.

```bash
bash .agents/skills/gratua-dev/verify.sh vendor
```
