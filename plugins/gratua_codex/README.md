# Gra'tua Codex

Faction lore archive with GM authoring: code-seeded entries layered under
GM-authored ones, per-block visibility (revealed / hidden / redacted), and a
fullscreen editor on the `ix.gratua` toolkit.

```
gratua_codex/
  sh_plugin.lua            metadata + IncludeDir("meta")
  sh_commands.lua          shared CodexEditor / CodexUnlock / CodexUnlockRadius metadata
  meta/
    sh_codexentry.lua      ix.meta.codexEntry — the entry metaobject
    sh_character.lua       per-character reveal overrides on ix.meta.character
    sv_codexentry.lua       persisted single-player and radius unlocking
  libs/
    sh_codex.lua           registry, categories, block catalogue, seeding
    sh_codex_richtext.lua  the [t=…]…[/t] inline-tooltip parser and wrapper
    sv_codex.lua           persistence + secure networking + authoring (server)
    cl_codex.lua           client mirror of the filtered registry + editor entry
  derma/
    cl_codex_editor.lua    ixCodexEditor — archive list, composer, live preview
    …                      reader/browser panels
  languages/               sh_english · sh_russian
```

`meta/` is **not** auto-included by Helix — `sh_plugin.lua` pulls it in
explicitly, above everything else the plugin needs at runtime.

## Two deliberately separate streams

* **Player sync (everyone).** Each player receives a FILTERED copy of every
  entry they're allowed to see — only revealed blocks, hidden redactions
  reduced to a text-free ████ stub, drafts and out-of-audience entries
  withheld entirely. Secret block text never leaves the server through this
  path.
* **Editor grant (staff only, via `/CodexEditor`).** The whole registry is
  streamed in full — every block, including hidden notes and redaction text —
  so the GM tool can compose and reveal.

## Security

Editor access is the CAMI privilege **`Helix - Manage Codex`**
(`MinAccess = "admin"`, registered in `libs/sh_codex.lua`):

* `ix.codex.CanManage(client)` (server) requires admin status and the CAMI
  privilege. It gates the editor, authoring messages and both unlock paths —
  the command's `adminOnly` flag is not trusted alone.
* `ix.codex.CanEdit()` (client) mirrors the same privilege for UI visibility.
* Authored payloads go through `ix.codex.SanitizeAuthored` before persisting.

## Entry model

An entry's body is an ordered list of **blocks** `{id, type, reveal, …}`:

| type | payload | renders as |
|---|---|---|
| `note` | `{text}` | a paragraph of prose |
| `section` | `{text}` | a header splitting the body |
| `fact` | `{key, value}` | a key → value data row (fact grid) |
| `quote` | `{text, source}` | a pulled quote with attribution |
| `image` | `{image, caption, imageScale/X/Y}` | framed art |
| `redact` | `{text}` | hidden: players get a text-free ████ mask built from word lengths only |
| `link` | `{target, label}` | a cross-link to another entry |

## Where behaviour lives

`ix.codex.Register` is the seam: it validates the raw table, then
`setmetatable`s it to `ix.meta.codexEntry`. From then on the entry answers for
itself.

| `ix.codex.*` (the lib) | `entry:*` (`ix.meta.codexEntry`) |
|---|---|
| `Register` · `Get` · `GetAll` · `Remove` · `GetByCategory` · `GetGrouped` | `GetID` · `GetTitle` · `GetCategory` · `GetAccent` · `GetOrder` · `GetStatus` · `IsDraft` · `IsLive` · `IsPersistent` · `Get` |
| `RegisterCategory` · `GetCategory` · `GetCategories` | `GetBlocks` · `GetContent` · `GetSections` · `EachField` · `GetAudience` · `GetSaveData` |
| `blockTypes` · `blockOrder` · `accentKeys` · `emblems` · `BlockType` · `IsBlockShown` · `NewBlock` · `CloneBlock` | `CanSee(client)` · `FilterForPlayer()` · `SyncTo(client)` · `Sync(targets)` · `GetRecipients()` (server) |
| `EnsureBlocks` · `BuildBlocksFromLegacy` · `SanitizeAuthored` (raw tables, pre-registration) | |
| `Persist` · `SyncAll` · `Author` · `DeletePersistent` · `CanManage` (whole-registry orchestration) | |
| `StripRich` · `ParseRich` · `WrapRich` · `WordLengths` … (pure string helpers) | |

Per-character reveal state hangs off `ix.meta.character`:
`GetCodexOverrides` · `GetCodexOverride` · `HasCodexGrant` · `IsCodexRevoked` ·
`GetCodexOverrideCount`, and server-side `SetCodexOverride` ·
`SetCodexOverrideSynced` · `ClearCodexOverrides` · `SyncCodex` · `IsCodexStale`.

`ix.codex.BuildReader` is the **single renderer** shared by the player's
КОДЕКС tab and the editor's live preview, so the two can never drift. The
client re-wraps the filtered payload via `ix.codex.Register`, so client code
uses the identical entry API the server does — but its registry only ever
holds the player view.

## Persistence

GM-authored entries persist with `ix.data` (global, map-independent) and
layer over the code-seeded faction lore by id. Authored payloads are clamped
server-side (`SanitizeAuthored`): 80 blocks max, text/short/url length caps,
accent whitelist, audience narrowed to `all`, one faction, or `manual`.

## Publishing and unlocking

**Publish updates content; it does not grant access.** The server sets the note
live, saves its shared definition, and immediately refreshes every online
reader's permitted view. Character grants and revocations are unchanged.
Offline readers receive the latest definition when their character next loads,
including after a server restart. No per-character content copies or offline
database rewrites are needed. The full login snapshot also removes entries
deleted or no longer accessible while the reader was away.

The editor waits for a server confirmation before marking a save successful.
Rejected saves and edits made while a request is pending remain unsaved.

Choose **UNLOCKED BY DEFAULT** (`audience.mode = "all"`) for a note every
character should have automatically once published, including new characters
and readers returning after being offline. This is a per-note access policy,
not an individual grant; explicit revocations still take precedence, and drafts
remain hidden. Existing public notes already use this option.

To limit a note to individually unlocked characters, choose **UNLOCKED ONLY**
(`audience.mode = "manual"`), then publish it. Use **UNLOCK FOR PLAYER…** for
one online player's active character, or set the radius and use **UNLOCK IN
RADIUS**. These controls require the selected note to be published and saved.
An **UNLOCKED BY DEFAULT** or faction audience still grants its normal default access; manual
unlocks can also override an explicit revocation or grant access outside a faction.

Staff chat commands use the same server-validated handlers:

* `/CodexUnlock <player> <entryID>`
* `/CodexUnlockRadius <entryID> [radius]`

Radius is measured in Source units around the issuing staff member's current
server-side position. It defaults to **512**, is capped at **8192**, and rejects
non-finite or non-positive values. Only online players with active characters
are affected. Each grant syncs the current filtered note and immediately saves
the character's access state; it survives disconnects and restarts. It does not
unlock the note for other characters on that account. Unlock actions are logged,
and editor unlock requests are rate-limited server-side.

Run `bash .agents/skills/gratua-dev/verify.sh codex` for richtext, runtime
publishing/persistence/security, shared command discovery and editor regressions.
