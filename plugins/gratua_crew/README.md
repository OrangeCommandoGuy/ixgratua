# Gra'tua Crews

Persistent player crews: MySQL-backed crew + depot metaobjects
(`ix.meta.crew`, `ix.meta.depot`), XP/levels, ranks with per-member
permissions, shared depot (credits / materials / HQ materials / items),
recipes + crafting stations, orbital support calls, and crew quests.
`IMPROVEMENTS.md` tracks the roadmap; this file records the standing
contracts.

## Security / net contracts

Player-facing receivers are gameplay-scoped — each validates the sender's
character, crew membership and crew-rank permission before acting:

* `ixCrewFabricatorAction` — accepts only revision-bound actions for the
  station's current operator. `ixCrewFabricatorSnapshot` is a rate-limited,
  nearby read-only recovery path for the public screen.
* `ixCrewItemRequest` — needs crew membership + the `manageItems` rank
  permission; the cart is validated server-side (`VerifyCart`).
* `ixCrewOrbitalRequest` — needs a character; `ix.crew:CanCallOrbital`
  decides (type known, crew level, cooldowns) and replies with a
  localized reason.

Recipe authoring is staff surface, gated by the CAMI privilege
**`Helix - Manage Crew Recipes`** (`MinAccess = "admin"`, registered in
`libs/sh_recipes.lua`):

* `ixCrewRecipeEditorRequest` — opens for privilege holders only. Crew ranks
  do not grant editor access; crew members use existing recipes at the Fabricator.
* `ixCrewRecipeEditorSave` / `ixCrewRecipeEditorDelete` — privilege only;
  `StoreRecipe` re-validates id/def shape and recipe contents regardless.

Editor authorization uses CAMI callbacks, including providers that defer their
answer. Actor and session identity are checked again afterward;
duplicate, expired and superseded answers cannot act. Save/delete retain the
received bounded payload and reject intervening changes to their recipe target.

Recipe definitions are plain data persisted in `ix_crew_recipes` and replicated
over the network. `libs/sh_recipes.lua` owns registration, validation and the
shared capability check; `libs/sv_recipes.lua` owns authoring and crafting.

### Fabricator

Use a constructed crew-owned station from the front. The physical screen sits
in the existing bench recess. It shows a recipe catalogue, requirements,
output and progress. The supply tray is built into the back of the worktop;
the shallower assembly slots are toward the operator. Supplies, staged parts
and confirmed output use 3D models, not ingredient cards on the screen.

1. Hover a recipe icon on the catalogue wheel to see its ingredients and output.
   Scroll over the screen or use the arrows to browse; click a recipe icon or
   **Start staging** to open the crafting display.
2. Drag a part from the tabletop tray onto any highlighted pad. Dropping on an
   occupied pad adds to that pile. Clicking a supply well uses the pad with the
   fewest portions; dragging a pile's top part to another pad moves one portion. Right-click
   that top part or drag it back to the tray to return one portion. The four top
   pieces of each pile are visible. **Clear Mat** removes everything. Scroll over
   the tray or use its arrows to page through ingredients.
3. Click **Combine** once the mat is complete. The server waits for the
   recipe's duration and checks eligibility, stock, capacity and quota again
   before applying the recipe. A scan plays over the mat during processing; a
   pulse marks confirmed delivery to the crew depot. Shift exits.

**Recipe catalogue** reopens the wheel during staging; picking the same recipe
keeps the draft, while picking a different recipe clears it. Staging is not a
reservation or a withdrawal. Losing access before commit cancels the run without
spending. The shared snapshot includes pad positions, placed quantities and
progress, not the underlying depot balances or instance IDs.
The entity's networked revision identifies the current snapshot even for late
viewers. A full server/map reload is required to initialize the new datatable
on old stations and retire the old `ixCrewCraftRequest` receiver.

Item delivery is asynchronous and the depot backend is not transactional. A
partial native failure can retain debits or some outputs; the station does not
pretend to roll them back or automatically retry. If the depot never confirms
delivery, the screen shows **Delivery unconfirmed**. Check the depot before a
manual retry. The existing recipe editor transport remains separate.

`verify.sh depot crewmotion` exercises the authoritative craft lifecycle, the
direct 3D2D screen, the worktop render and picking path, and both languages.

## Members & structures

Open **Tab → Crew → Permissions** to view the effective permissions for each
rank. Server admins on a character in Gra'tua Cuun can change its Member and
Officer permissions and assign those ranks in **Members**, including to offline
characters. Leader permissions are fixed. Default crew membership is still
automatic: rank management does not enable invites, kicks or disbanding.
Existing depot, support and resource access remains open until explicitly changed
for a rank. Player-founded crews still use their own `manageCrew` permission for
policy editing. Policy changes are published to members after a confirmed
`ix_crew_settings` write. Rank assignments are stored in `ix_crews.members`.

`CREW:AddMember` caches the character's display name onto the member record and
`EnsureMembership` refreshes it, because nothing else ships a name to the client
— the roster is the only reader and offline members have no player entity. The
roster's promote / set-rank / remove actions go through `libs/sv_members.lua`,
which shares actor authorization with the chat commands. The main crew roster
uses the saved character ID for offline assignments. Permission maths lives in
`ix.crew:DataMemberHasPermission` (`libs/sh_crew.lua`), so the UI mirrors the
server's verdict off synced data — as a display hint only; every receiver
re-authorizes.

Structures are crew-placed persistent entities (`libs/sh_structures.lua`
catalogue + `libs/sv_structures.lua` runtime), placed through
`!gratua_placementapi`. Each def carries a `limit` (default 1): dismantle an
existing instance before placing its replacement. Placement never silently
removes a completed structure. Helix `saveEnts` owns runtime persistence in
`ix_saveents`, with a stable crew structure UID in its versioned custom payload.
Unresolved crews, removed definitions and corrupt rows are retained without
spawning fallback entities; the legacy table is a migration archive only.

A def that names no `class` gets the generic `ix_crew_structure` body — frozen,
networked structure id + owning crew, entity-info panel and the existing
`ix_gc_3d2d_base` panel/shot functions. Concrete placeholders inherit that body;
depot and crate inherit its `ix_crew_container` extension.

### Menu and terminal motion

The Builder circle reveals over 220 ms and retracts over 120 ms. Hover, click,
page and hub-text transitions preserve the fixed vermilion sectors, label bounds
and masked CRT. Logical closure immediately releases input and the menu lock;
the outgoing wheel paints its frozen selection, not a new cursor hit. Confirmation
and placement-preview creation remain single-shot.

All eight crew terminal panels inherit `ixGCCrewTerminal` from the early-loaded
`derma/cl_0_terminal_motion.lua`. It owns a 200 ms entrance, 140 ms disposal fade,
120 ms click pulse and 180 ms discrete content feedback. Interaction start/end
animates the chrome without hiding retained idle screens. Depot rows, selection,
resource/readiness changes and acknowledged results; MOB claim/overview changes;
and bounty filters, pages, rows, dossier and acceptance controls use these methods.
Polling unchanged identities does not restart feedback. Data and authorized
actions update immediately; motion does not delay networking or invent success.

Owned terminal buttons cancel captured input when disabled or closing. Hover,
press and selection smoothing uses elapsed client time, so a repeated RT paint
cannot advance it twice and throttled repaint does not slow the transition.
`verify.sh crewmotion` exercises all eight panels; `buildermenu` exercises the
wheel. Both are also included in CI alongside their gameplay consumer suites.

Storage titles supplied as `@phrase` are resolved by the toolkit storage caption
setter before drawing. `mobTitle` and `mobInventoryTitle` exist in both language
tables; plain authored captions remain unchanged. A real client/schema reload
is needed to establish cold-load acceptance of the new control owner. Disposable
current-source native previews do not establish real transfers, quest acceptance
or final model/UV fit.

### Placeholder entities

| Purpose | Entity class | Build catalogue ID |
| --- | --- | --- |
| Depot access locker | `ix_crew_depot` | `depot` |
| Mobile operating base | `ix_crew_mobile_base` | `mobileBase` |
| Episodic starter crate | `ix_crew_crate` | Not player-buildable |
| Fabricator | `ix_crafting_station` | `craftingStation` |
| Bounty picker | `ix_crew_bounty_picker` | `bountyPicker` |
| Bounty dropoff | `ix_crew_bounty_dropoff` | `bountyDropoff` |
| Bar dispenser | `ix_crew_bar_dispenser` | `barDispenser` |
| Gear station | `ix_crew_gear_station` | `gearStation` |

All eight are staff-spawnable, frozen and initialize their own model. Staff
spawns are staging placeholders; crew ownership and SQL persistence are assigned
by the existing crew placement flow. New catalogue entries have no cost yet;
the fabricator retains its existing 40 materials + 120 raw materials cost.

The mobile base is placed and constructed first. Its replacement can be placed
without another base after the previous base is dismantled.
Other crew structures must have their placement origin inside their own live,
crew-placed mobile base. `crewMobileBaseRadius` defaults to 500 Source units:
the boundary is a 32-sided circular footprint with a vertical band of the same
radius above and below the base. It uses an unregistered `ix.meta.region`
instance, so there is no unrelated region-membership sweep. Position/config
changes rebuild the cached boundary. The server checks both placement validation
and direct `PlaceStructure` calls before displacement, spending or persistence.
Removing/relocating the base does not delete existing structures; it changes
where subsequent placements are allowed. Both realms register the placement
catalogue so the client can construct each ghost.

The ghost uses the same MOB boundary check as the server. Outside positions turn
the preview invalid and supply `structureOutsideMobileBase` to the placement HUD;
a missing, removed or other crew's base supplies `structureNeedsMobileBase`.
The client reads ordinary synced crew data and replicated MOB ownership/position,
not server-only crew methods. Moving the MOB or changing its radius affects the
next preview update, and this check never clears an existing placement veto.

Placement is floor-only by default. A structure definition can explicitly set
`allowWalls = true` and/or `allowCeilings = true`; these boolean flags are forwarded
to its placement definition and enforced in the preview and server commit checks.
They do not waive ground contact: floating final positions are rejected in the
preview, server commit and direct `PlaceStructure` calls before any resources or
persistence change. Crew structure scroll rotation advances in fixed 5-degree steps.

For the depot and crate, call `entity:SetOpen(true/false)` **server-side**;
`GetOpen()` is replicated. Their entity model and physics always remain the
closed model. The client manually draws a separate, non-parented open model,
expands the render bounds to contain both variants and removes its visual on
entity removal. No external `SetModel` calls are needed.

Container datatable setup resolves its parent from the registered SENT table,
independently of the engine's baseclass cache. If an existing container was
created while setup failed, respawn it after applying the fix: source refresh
alone does not rerun datatable initialization.

Most placeholders leave screens, shots, starter-kit contents and gameplay actions
unwired; the bounty and MOB terminals provide their own screens and actions.
Generic crew entities start with `startingShot = 0`, empty client `shots` and empty
`storedPanels`, rather than inheriting the base's sample screen. Configure a
positive `startingShot` shared/server-side and its corresponding client `shots`
and `storedPanels` to enable the standard 3D2D interaction. The inherited
`AddActivePanel`, `GetActivePanel`, `RemoveActivePanel`, `PurgeActivePanels`,
`GetShot`, shot notifications and panel verification are available to every
placeholder. Depot/crate panels draw in both model states; normal removal purges
them, while full updates retain persistent model screens for material rebinding.

`Use` still honors the def's `OnUse` override, otherwise fires
`CrewStructureUsed(entity, client, def)` and enters the standard interaction when
a positive current shot is configured. Returning `false` from the hook vetoes
that interaction. Unwired placeholders do not enter a camera with no shot. The
episodic crate uses the same seam with `def` nil. Future receivers must authorize
the character, owning crew, distance and any reward claims server-side. No `Use`
handler automatically opens a container or awards equipment.

`verify.sh crew` also runs `tools/crew_structures_test.lua`: exact class cold-load,
models/physics, both realms' placement discovery, ownership/boundary rejection,
localization, open/closed visuals, inherited 3D2D lifecycle and client-model cleanup.
A real reload is
required when adding entity classes; native compilation alone does not verify
their in-game registration or GPU drawing.

**Row/entity lifecycle:** normal destruction or deliberate dismantling tombstones
the structure's native save row. Map cleanup and shutdown retain committed rows;
cleanup restores them through `saveEnts`, rather than the old crew SQL loader.
The structure SENT owns binding, snapshot submission and removal, while
`crew.structures` and `ix.crew.structureEntities` remain runtime indexes.

## Persistence

The installed `saveents` plugin must remain enabled with
`SaveEntsOldLoadingEnabled = false` (its native default). The legacy file-loading
option intentionally tombstones active native rows on database connection and
is incompatible with making `saveEnts` the sole runtime owner.

Every distinct build-catalogue entity class registers with native autosave and
restore enabled, but deletion-on-remove disabled. Only validated, crew-bound
structures save. Bare staff-spawned placeholders and the episodic crate remain
transient. The `crewStructure` version-1 payload contains `uid`, `crewID`,
`structureID`, `placedAt`, `blueprint`, `constructionProgress` and
`demolitionProgress`; workers, active sessions and builder weapons are transient.
Native persistence supplies transforms and appearance. The validated catalogue
model is set before spawning; lifecycle progress is applied afterward because
the SENT initializer sets completed defaults.

Restoration waits for `ix.crew.persistenceReady` (crews, settings, pruning and
depots) and the separate `mobInventoriesReady` barrier. Early native restores
return `false, false`, retaining rows, and retry by catalogue class after both
owners are ready. Stable UIDs prevent concurrent native restore requests and
reconnects from creating additional owners. A reconnect rebinds surviving
entities into the current crew instance without resetting their live progress.
The crew-keyed native MOB inventory mapping and its separate SQL table remain
unchanged.

Archive lookup and native owner restoration have separate gameplay barriers.
Placement, builder work and completed-structure interaction remain blocked until
all valid expected native UIDs from the authoritative current-map row read bind
to their saved ID and class. Native restoration itself may pass this second
barrier. Empty classes do not hold it; failed reads or missing class callbacks keep
it closed and retry after the 30-second query timeout, without overlapping retry
requests before that deadline. Stale callbacks cannot bind an earlier expected
snapshot or duplicate a surviving UID.

Legacy migration discovers `ix_crew_structures` through the Helix query builder,
without creating or altering it. Only current-map rows are considered. Missing
lifecycle columns mean a completed legacy structure; malformed identifiers,
nonfinite transforms, unknown crews/definitions and conflicting active native
targets remain archived. Literal SQL `NULL` strings, including unknown nullable
columns, are retained conservatively rather than treated as missing lifecycle
columns or converted into default owners. Import bypasses player placement,
spending, logs and completion effects. Work, dismantling and completed-structure interaction remain
blocked until source retirement is verified.

Archive lookup completes before class restore requests are dispatched; early
native callbacks are vetoed during that lookup. Matching source reservations
are attached before SENT initialization, so an existing native target cannot
briefly become usable before its legacy row is known. Conflicting existing
native owners remain gated and cannot autosave over their quarantined target.

The importer first indexes active native rows, reuses a serialization-equivalent
target or submits a new bound owner, then reads back the native row scoped by ID,
class, map and `deleted = 0`. Identifiers, version, blueprint and integer placement
time match exactly. Transforms compare after the actual native JSON encode/decode
round-trip, which serializes Vector/Angle components to four decimal places.
Only lifecycle progress is compared at native Float32 precision, using the Vector
constructor's component conversion without a general tolerance or transform-string
rounding. Adjacent representable progress values and different persisted transforms
remain conflicts. The original legacy row is deleted only after these checks,
using its unchanged original field values.
That scoped source deletion is read back before interaction resumes. Failed reads
or silent retirement callbacks keep the source and retry; native optimistic CRCs are invalidated
when an owned import target requires resubmission. A restart between native
commit and source retirement reuses the committed UID. A native tombstone alone
is not deletion proof while its recoverable legacy source still exists.

Verified target IDs are recorded in the import reservation before source deletion.
Each current load also refreshes outstanding reservations whose source is already
absent, invalidating the old serial's verification token. Surviving owners retry
scoped native verification and successful empty source readback; ownerless
reservations can restore the same committed native row after cleanup, including
when cleanup and reconnect overlap. Successful SQLite SELECT callbacks return
`nil, true` for no rows; only that driver-specific case normalizes to an empty
collection. Failed statuses and unsupported nil results cannot prove source
absence, and no interaction unlocks on source DELETE alone.

**The legacy table is not dropped or truncated**, even when empty. Other maps
and quarantined rows may still require recovery; schema retirement is deferred
until an operator has reviewed the archive globally. New databases never create
this table.

`saveEnts:SaveEntity` has no acknowledgement and snapshots an INSERT before its
row ID is assigned. One entity-owned monitor flushes edits made during that
INSERT afterward; ordinary builder saves retain their existing interval. Normal
cleanup temporarily preserves pending non-BSP owners using
`EFL_KEEP_ON_RECREATE_ENTITIES`, without removing preexisting flags. Shutdown or
forceful removal before an INSERT callback remains a native limitation: an
invalid original owner is tombstoned by that callback, even during shutdown.
Do not treat a queued save as a durable commit. A native INSERT whose callback
never arrives remains pending until a cold reload; clearing its flag and sending
another INSERT could duplicate an original request that still commits. Legacy
imports keep their source through this case; brand-new uncommitted placement has
no legacy recovery row.

`verify.sh crew` runs `tools/crew_persistence_test.lua` last, after the existing
crew/lifecycle/structure/MOB/depot runners. It loads the complete native saveEnts
library and plugin snapshots plus real SENT initializers, with delayed SQL
fixtures covering restore, import, reconnect, failed verification, callback
omission, cleanup, shutdown and cancellation. Transform fixtures use native-style
four-decimal Vector/Angle strings and Float networkvar setters perform exact
Float32 conversion. Regressions cover fractional retirement, adjacent-value
conflicts, native-only readiness, missing callbacks and combined cleanup/reconnect
between source deletion and retirement readback. Run `verify.sh builder mobinventory
doorlock` for the related owner contracts. These are isolated disk tests, not a
live database migration or a production cold reload. A separate scratch SQLite
probe has also exercised the installed full query builder and native fixtures:
fresh databases do not create the archive, repeated imports reuse one active
native row, scoped retirement keeps the other-map source, and the MySQL catalogue
query uses the installed wrapper's compound identifier spelling. This is not a
real MySQL connection test.

## Bounty terminal

`ixGCBountyTerminal` retains the pickup terminal's authored 1400×1310 logical
canvas, world plane and camera shot. Desktop resolution does not change its
layout or fonts. Four large contract rows per page sit beside a quest dossier;
All / Available / Active filters, paging and selection are local presentation.
Captions resolve in English and Russian, with Unicode uppercase applied only
to displayed text. The quiet grid stays behind the content, without a sweeping
line over the dossier or controls. Primary captions stay red; only the small
briefing uses muted text. Buttons retain dark fills and substantial red outlines.

The board lists existing quest definitions with the literal `bBounty = true`
flag, exposed as **Selectable bounty** in `/QuestEditor` quest options. A bounty
is a contracted quest, not a second task/reward system. Quest requirements,
repeatability and the independent `bCrewQuest` sharing flag retain their normal
meaning. An occupied crew quest slot cannot be overwritten. Active contracts
precede available contracts in the bounded 64-entry snapshot. A contract is
active only when this character has its quest runtime. When another active crew
member holds the shared runtime, **Join crew quest** copies its current stage,
progress, variables and timers without replaying entry effects. An assigned
contract with no online runtime donor is unavailable for joining; it is never
silently restarted. Reconnecting or joining a crew does not automatically start
a bounty.

Abandonment removes only that character's participation. The crew assignment is
released when every current roster member has loaded character state and none
holds the quest runtime. Loaded offline participants retain the slot, and unknown
offline state is not treated as proof of abandonment. A fresh repeatable run can
start only after the assignment is released or explicitly cleared by staff.
Empty assignments are persisted as an empty string, not a boolean stringified to
`"false"`. Literal quest IDs, including `"false"`, remain unchanged. Historical
rows containing `"false"` are ambiguous and remain occupied until explicitly
cleared; neither getters nor hydration guess that they represent empty state.

The dropoff entity is still a structure/presentation shell. Quest objectives and
completion nodes own fulfillment and rewards; building a dropoff does not add an
item turn-in or a second payout path.

Repeatable executions still lack durable run identity. An offline participant
can retain an earlier runtime for the same quest ID and later mirror it into a
new execution. Current-roster inactivity is not historical participant/run proof.
Staff clearing remains assignment-only and does not cancel participant runtimes;
rejected staff repair attempts also retain the existing behavior of clearing
finished/abandoned markers before attempting a start. These lifecycle boundaries
need a separate execution/cancellation policy, not inferred offline cancellation.

`ixCrewBountyRefresh` and `ixCrewBountyAccept` are server-only netstream receivers.
The entity rechecks the living character's membership, owning crew, construction,
demolition/worker state, use distance and ownership of the active 3D2D interaction.
Acceptance also binds the offered quest definition, character and crew instances
to the snapshot revision, rechecks eligibility and rate-limits all acceptance
attempts. It calls the existing character/crew quest start path and never grants
rewards directly. IDs are preserved exactly.

The client accepts only owner/character-matching snapshots, preserves surviving
selection and freezes controls while acceptance is pending. It refreshes during
interaction, displays timeout errors, and clears private contract data on loss of
access or character/crew changes. New panels start offline without demonstration
contracts. The dossier separates identity, personal/shared scope, repeatability,
current stage and individual objective progress from the reward and accept/join
action. Measured dossier pages retain long authored titles, objectives and briefing
paragraphs without covering the action controls; unchanged refreshes preserve the
reader's page. The snapshot contains up to eight current objectives and reports
the full count, pointing to the journal for additional objectives. Branching
rewards are identified as outcome-dependent unless the author supplies a summary.

`verify.sh bounty` checks both languages, fixed canvas sizing across desktop
resolutions, half-size layout, text and hit-zone containment, filtering,
paging, snapshot reconciliation and pending/unavailable actions. It also runs
the real personal and crew quest lifecycles, repeatable abandonment/rejoining,
honest failed-start results, preserved shared progress, unavailable-donor joins,
last-known-participant abandonment, conservative offline ownership, reconnect
opt-in, reward timing, authorization and stale-offer rejection, plus
editor/persistence/client/export flag round-trips.
CI runs this same suite. The directory-based SENT and new receivers require a
real reload for production cold-load verification; client-only previews are not
live contract acceptance tests.

## MOB terminal

The mobile operating base keeps its authored 1200×760 3D2D screen and camera shot.
The red-only display combines a prominent MOB identity, claiming crew and claim
radius with a structure overview. Operational, building and dismantling totals
sit above three structure rows per page; construction/demolition rows include
their progress. Paging preserves access to every placed structure, rather than
clipping the rest. All visible text is Unicode uppercase before wrapping or
truncation. Logical fonts and layout remain independent of desktop resolution.

* Using a completed crew-owned MOB retains the existing interaction lifecycle.
  Its guarded server snapshot and ordinary crew deltas update the owner display
  automatically; the sign never issues manual refresh requests.
* **Show boundary** toggles a local,
  depth-tested wire outline of the real
  polygonal build volume. It clears on character changes, loss of crew access,
  demolition or base removal, and reuses cached geometry until the region changes.
* **Inventory** requests the MOB's dedicated crew-shared 4×3 item stash, separate
  from the resource depot. The server owns access and opens the standard Helix
  storage interface for transfers. The inventory button sends the MOB entity,
  never a client-chosen inventory ID. Action outlines use a pixel-snapped four-unit
  logical stroke; hover/selected states retain the same red palette.

The stash is keyed by crew in `ix_crew_mob_inventories`, pointing to a native
Helix `crewMOB` inventory. Ordinary native item writes preserve item instances
and their data; server restart restores the same inventory. Removing/rebuilding
the base closes access but does not delete its contents. Bags and other items
with nested inventories are rejected to keep the 4×3 stash's authorization
boundary intact.

Opening the stash ends the terminal camera before native storage opens. Access
is rechecked after asynchronous allocation/restoration and for every item action,
deposit, withdrawal and same-grid move. Death, disconnect, character/crew changes,
base removal and a bounded receiver sweep close stale sessions. Requests expire
after 30 seconds; a native database operation that never invokes its callback
leaves that crew's loading state fail-closed until recovery or restart.

Unassigned kiosks show no territory claim; unfinished/dismantling MOBs show an
inactive claim. A foreign sign uses the already-replicated owner identifier and
cannot operate either action or read the crew's structure details, never
borrowing the viewer's crew data.
`verify.sh crew` covers server access, automatic snapshots, localized large-text
layout, structure states/paging, button dispatch and boundary rendering.
`verify.sh mobinventory` exercises persistence, native transfers/actions, access
revocation and stale asynchronous/close races against pinned, unedited Helix
test snapshots. CI runs both suites without a framework download.
Native compilation and headless layout are not
visual acceptance checks for the physical in-world screen.

## Depot terminal

`ixGCDepotTerminal` keeps the authored 1800×1610 world canvas, model plane and
camera. Its stock/inventory browser has seven large selectable rows per page,
with a separate item-detail/transfer area, shared resource readouts and an actual
locker-state control. English/Russian display text is Unicode uppercase before
fitting; logical fonts remain fixed at 42–96px across desktop resolutions.

Item storage is a native, gridless Helix inventory limited only by
`crewItemCapacity`, not item dimensions. Each stored item retains its numeric
instance ID, unique ID, data and ownership metadata. The client stock snapshot
contains one DTO per instance, keyed by the canonical string form of that ID:
`items[tostring(item.id)]` maps to a record with `id`, `uniqueID`, `data`,
`characterID` and `playerID` fields.
Copies of the same item definition remain separate rows. Names and descriptions
resolve the actual instance data; each row and its detail panel identify the
instance ID. Client presentation uses isolated item-like objects, never inserts
depot records into the global item-instance registry.

While `ready` is false, transfers remain disabled and show the depot-sync hint.
Capacity includes resident instances and pending item creations, so asynchronous
creation cannot overfill the depot. The item cart also selects exact instances:
each ID has quantity one, and initial snapshots and stock deltas reconcile stale
or removed selections without substituting another copy of the same definition.

Persistence uses one native inventory per crew, mapped by
`ix_crew_depot_inventories`. On startup, old unique-ID/count stock becomes native
item instances with default data; metadata discarded by the old depot cannot be
recovered. Interrupted migration resumes from the restored native instances,
and the old counts are cleared only after creation and database readback complete.
Invalid legacy stock or a foreign inventory mapping keeps the depot unavailable
without discarding its original source. Existing stock above the configured
capacity is retained, but further additions are blocked.

Crafting consumes real instances and waits for output-creation callbacks before
granting XP or reporting success. Drop-pod carts deliver the selected instances
only after the pod inventory is ready, charging only successful transfers.

Use a completed depot owned by your crew, then **Open locker**. The open/close
buttons send explicit `ixCrewDepotAction` requests bound to that entity. The
server calls its `OpenDepot`/`CloseDepot` methods and changes the existing
replicated `Open` flag. All viewers see the container's existing open/closed
model renderer; its physical model and collisions are not replaced. Closing
the locker disables item transfers without destroying its terminal or changing
the camera. Initial crew sync and stock deltas update the terminal automatically.

* **Depot stock:** select one actual stored instance and withdraw it directly into the
  current character's Helix inventory. No transponder, support ability, drop pod,
  world-item spawn or item-cart flush is involved. `manageItems` permission and
  the member's resource quota are rechecked server-side, charging one point per
  accepted item. The transfer preserves the selected item's ID and data instead
  of creating a fresh copy from its catalogue definition.
* **Your inventory:** donate a selected main-inventory instance directly to the
  shared depot. Capacity, instance ownership and successful removal are checked
  before accepting the item. Custom metadata, ammunition and other item state
  are preserved. Equipped items and bags remain disallowed; nested inventories
  must not bypass the depot's shared-storage authorization boundary.

Both direct-transfer requests send the exact numeric instance ID and amount one.
There are no quantity or plus/minus controls in the depot terminal.

Every action rechecks living character membership, entity ownership, completion,
demolition, range and active interaction. Requests are rate-limited and results
are bound to the same entity/character. `verify.sh depot` covers the direct
transfer and locker protocol independently of other crew work; CI also runs it.
`tools/crew_depot_client_test.lua` covers instance rows/details, single transfers,
loading and capacity gates, cart reconciliation, paging and English/Russian
caption containment on the authored canvas.
Native source compilation and caption measurements do not establish a visual
check of the physical screen or a live database-backed transfer. Reload the
schema to ensure the newly added server/client library receivers are included.

## Builder Tool

`gc_builder_tool` is a spawnable, ammunition-free SWEP using
`models/weapons/star_wars_battlefront/imp_blaster.mdl`. The crews F1 page no
longer has a structures tab; build options belong to the tool's 2D radial menu.

* Hold **RMB** to open the catalogue. Point at a sector and release to request
  placement; release in the centre or outside the ring to cancel. The catalogue
  shows costs, limits and permission/level/MOB failures. Scroll pages if needed.
* **LMB** confirms a valid placement ghost. Release it, then hold LMB while
  aiming at the resulting blueprint to advance construction.
* **R** toggles construct/deconstruct mode only while Helix has the tool raised,
  cancelling the current placement and work. In deconstruct mode, hold LMB on a
  blueprint or completed structure
  to dismantle it. Release pauses progress. Allowed work in the opposite mode
  reverses partial construction/demolition while preserving the remaining built fraction.
  Pressing R while lowered does not cancel placement or queue a later mode switch;
  release R and press again after raising the tool.
* The placement wheel rotates yaw at the definition's rotation step. R is
  reserved for the tool mode, not placement rotation. **Q** cancels placement;
  existing nudge/snap/collision controls remain available.

`crewBuildTime` defaults to 8 seconds, `crewDemolishTime` to 4 seconds, and
`crewBuilderRange` to 200 Source units. Authored `buildTime` / `demolishTime`
can override durations per structure. Costs are debited once when the blueprint
is accepted, not once per work step; demolition does not refund them. Only a
completed MOB with no started demolition provides a build boundary. Unfinished
or dismantling structures cannot enter their normal use/3D2D interaction.

The radial follows the F1 wheel's 300/154/148 annulus and hub proportions,
thin sector dividers and dashed outer orbit. It uses the toolkit's vermilion
palette in both modes, with no icons. Sector names fit measured wedge rectangles;
hub text fits the circular chord at each text block. The tab-menu CRT unit treats
only the circular chrome through a local render target and disc stencil. Text
stays crisp, hit zones stay unwarped and no full-screen UI effect is installed.

The server owns membership, permission, tool/mode, aim/range, work timing and
single-worker arbitration. Menu, placement, death, character/weapon changes and
work timeouts release the worker. Construction/demolition progress is replicated
and saved periodically, on interruption and at completion. SQL migration adds
the three progress columns while treating existing rows as completed structures.

Construction/demolition presentation is sampled once per frame on the entity and
smoothed between replicated checkpoints. Direction changes rebase the cached
channels from their current physical remainder before interpolation, avoiding a
temporary reveal jump. Completion finishes the remaining reveal before returning
to the normal model, open-container visual and 3D2D panels.

The work beam resolves `muzzle_flash` on the rendered Builder viewmodel or worldmodel;
missing attachments do not fall back to the owner's head. Its endpoint is the current
eye trace's exact hit position, and the effects pass draws it after translucent models.
It reuses weaponbase charging motes, energy, glows and throttled contact sparks even
without the custom shader pack. Contacts add a small normal-aligned scorch with a
vermilion heat layer and dark centre. All vertices are entity-local for moving props;
the queue is capped at 64 contacts and marks expire within 0.75 seconds. No LSCS addon,
persistent decal or additional particle emitter is required by the scorch renderer.

The client uses the existing `ix.shader` ghost, holo, field and beam units:
cyan blueprints fill bottom-up into their solid model; demolition removes the
solid portion with a red seam. Container open visuals and 3D2D panels resume
only after the structure is complete and not being dismantled. No new shader
binary or global screenspace pass is required. Native fixture checks do not
establish a complete equipped-tool gameplay or database migration test.

`verify.sh builder` exercises the shipped lifecycle, SWEP, radial geometry/menu,
building-info HUD, progress/reversal presentation, shader adapters, bounded surface
scorches and placement/completed-dismantle impacts;
`verify.sh placement` covers reserved R and ghost cleanup. The rounded HUD displays
the targeted building's localized name, actual work state and progress, without
ammunition or tool instructions. Placement emits an expanding vermilion confirmation
ring; completed dismantling emits a contracting ring and a denser finite spark burst.
These events use server-derived primitives, a capped client queue and native fallbacks
when custom shaders are unavailable. Interrupted work and restored structures emit no impact.
After installing the new entity datatables, reload the map/restart before testing
production structures. Source refresh does not initialize added datatables on
old instances.

## Persistence

Crews/depots/recipes/settings live in `ix_crews`, `ix_crew_depots`,
`ix_crew_recipes`, `ix_crew_settings` (created in `sv_plugin.lua` via the
Helix mysql builder). Every mutator on the metaobjects ends with
`UpdateDB` + a delta `SyncCrew` to clients — the lifecycle template for
persisted stateful metaobjects (see the architecture map).
