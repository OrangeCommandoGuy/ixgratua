# Gra'tua PCS — played character sessions

Session-scoped "played characters": a GM force-loads template characters onto
players for an event session, then returns everyone to their real characters.

## The roster-isolation trick (`libs/sv_pcs.lua`)

PCS characters are deliberately kept **out of Helix's normal character
roster**. Helix tracks a player's selectable characters in
`ix.char.cache[steamID]` / `client.ixCharList` and only ever restores rows
whose `schema` column matches `Schema.folder` (see `ix.char.Restore`). PCS
exploits that: every PCS character is written to `ix_characters` under a
**session-qualified schema string** (never equal to `Schema.folder`), so the
base framework never loads it into a roster or the character menu — not even
after a server crash. A PCS character only ever lives in `ix.char.loaded` for
the duration of a session, where it is forced onto the player via
`CHAR:Setup()` (which sets the active `char` netvar).

Other server-side contracts:

* Swapping detaches the player from the previous character's inventories so
  storage receiver lists stay clean.
* Force-load mirrors Helix's own flow (Setup → Spawn → hooks) but never
  registers the character in the player's roster; the player's real character
  id is remembered for the return trip (no character → back to the menu).
* One-time PCS characters are permanently removed on session end together
  with everything they own (owned inventories and their items).
* Server state: `[client] = {id, steamID, template, reusable}` for active
  sessions plus a `[client] = true` restoring set.
