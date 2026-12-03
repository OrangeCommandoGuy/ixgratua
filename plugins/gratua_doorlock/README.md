# Door locks: GM operation

The GM configuration editor manages persistent `ix_gc_3d2d_keypad` placements
and their compiled-in map-door links. It does not replace the world keypad UI.
All commands and direct admin requests require both administrator status and
CAMI access to **Helix - Manage Door Locks**. Client menu filtering is only a
convenience; the server rechecks permissions, inputs, entity identity and rate
limits. The shared command metadata also supplies chat autocomplete.

CAMI authorization supports deferred providers. Command discovery checks only
admin status; the authoritative server callback checks the privilege and checks
admin status again before mutation. A reply older than 10 seconds is rejected,
and repeated provider callbacks cannot replay an action.

## Create and configure

1. Aim at the intended mounting surface and run `/DoorLockSpawn`. Place it
   within 200 Units of your eye position. The new keypad is selected and
   its configuration editor opens. Spawn requires registered `ix.saveEnts`
   persistence. The map supports at most 256 keypads.
2. Set the display name, four-digit code and security/restart defaults.
3. Under **Choose map doors**, search by map ID, exact targetname, class or
   server-authored label, then **Add link**. Link every leaf of a double door;
   one leaf does not imply the other. Linked-door rows have **Remove link**.
4. Choose **Apply configuration**. Changes and links remain staged locally until
   the matching server confirmation arrives. Do not assume that clicking Apply
   has changed the server.
5. To edit an existing placement, aim at its keypad and run `/DoorLockEdit`, or
   use **Configure keypad** in the entity context menu.

The candidate snapshot contains at most the 16 nearest supported map doors.
For a more distant door, aim at the keypad and use `/DoorLockSelect`, then aim
at the door and use `/DoorLockLink`. These commands apply immediately; reopen
the editor afterward to get the current revision and link snapshot. Selection
is server-side, per-player session state, not a persisted setting.

## Settings

| Field | Rules and effect |
| --- | --- |
| `name` | Optional UTF-8 display name, at most 64 **bytes**, without control characters. |
| `code` | Exactly four decimal digits stored as a **string**, for example `0042`. Leading zeros are significant. Visible only in authorized editor snapshots; do not disclose it in logs or public screenshots. |
| `securityLevel` | Integer 1–5, controlling hacking difficulty. |
| `allowHacking` | Enables or disables hacking through this keypad. |
| `startLocked` | Authored lock default replayed after restore, not an immediate lock/unlock command. |
| `relockDelay` | Finite seconds, 0–300. Default 10 seconds; **0 disables** automatic relocking. |
| `exclusive` | Whether linked doors reject external door-control inputs. See below. |

New keypads start with a random four-digit code, difficulty 5, hacking enabled,
`startLocked = true`, `relockDelay = 10`, `exclusive = true`, an empty name and
no linked doors. The editor's lock indicator is explicitly a **server snapshot**,
not a live subscription. Reopen to refresh it.

## Commands and context actions

Commands take no arguments; selection and aim determine their targets.

| Command | Target and operation |
| --- | --- |
| `/DoorLockSpawn` | Create a keypad at the aimed-at surface and open its editor. |
| `/DoorLockEdit` | Open the aimed-at keypad's authoritative configuration. |
| `/DoorLockSelect` | Select the aimed-at keypad for subsequent door-link commands. |
| `/DoorLockLink` | Link the aimed-at map door to the selected keypad. |
| `/DoorLockUnlink` | Unlink the aimed-at map door from the selected keypad. |
| `/DoorLockLock` | Lock the aimed-at keypad, or the selected keypad if no keypad is aimed at. |
| `/DoorLockUnlock` | Unlock using the same target/fallback rules. |
| `/DoorLockDelete` | Delete the aimed-at or selected keypad and its persistent placement. |

The entity context menu offers Configure, Select, Lock, Unlock and Delete.
Context-menu deletion asks for confirmation; the delete **command** acts
immediately. These operations remain subject to the server's 0.25-second admin
action throttle. A throttled action may be retried after waiting briefly.

## Supported doors and shared controllers

Supported targets are compiled-in map entities of class `func_door`,
`func_door_rotating` or `prop_door_rotating`. Each durable locator stores
`{mapID, class, name}` where `name` is the **exact targetname**, including an
empty string. Entity indices, spawned props, arbitrary classes and Lua callbacks
are not persistent door links. Each keypad supports at most 32 unique links.

Keypads sharing a linked door synchronize their connected lock state, including
transitive overlaps. Put keypads on both sides if needed and link them to the
same leaves. On restore, a connected group is locked if **any** controller's
authored `startLocked` is true. Current transient unlock state does not override
that restart policy.

With `exclusive` enabled, external `Open`, `Close`, `Toggle`, `Lock`, `Unlock`,
brush-door `SetToggleState` and model-door `OpenAwayFrom` inputs to the linked
door are blocked, including map I/O. Inputs from its linked
keypad controllers are allowed. Disable exclusive control if the map's buttons,
triggers or other door-control scripts must keep working. Ordinary player use
is blocked while a controlling keypad is locked even with exclusive disabled.
This is not a security boundary against arbitrary trusted server-side addons.

An unresolved saved target is retained, identified by mapID, targetname and class,
and visibly warned about rather than silently removed or reassigned. Map updates
can remove doors or change their identity. Inspect unresolved rows, then remove
obsolete links and choose the intended current map doors. Apply the resulting
draft. For paired doors, verify every leaf independently.

## Persistence and acknowledgements

Persistence uses **`ix.saveEnts`**, with SQL/MySQL map-scoped rows. The registered
keypad callbacks store authored configuration and links in `data.doorlock`;
saveEnts handles placement transforms and appearance. Edits made while the first
insert is in flight must be flushed by the server after the row ID is available.
Explicit deletion submits deletion of the saved row before removing the keypad.
Map cleanup preserves committed rows and temporarily keeps not-yet-persisted
spawned owners alive with `EFL_KEEP_ON_RECREATE_ENTITIES`, so a pending INSERT
does not lose its owner. The plugin releases only flags it added, resumes the
latest snapshot submission afterward, and rejects duplicate restores by stable
identity. Surviving owners reconnect to recreated map doors; all controllers
are reconciled again after the `PostSaveEntsRestore` barrier.

**“Configuration applied; persistence queued” means exactly that.** The server
has applied the authoritative configuration and submitted or queued persistence.
saveEnts does **not** acknowledge a durable MySQL commit. Check database health
and verify restoration on a controlled restart; the UI cannot establish durable
write completion. Normal lock/unlock state, temporary relock timers and sine
challenges are ephemeral. After restore, authored settings and links survive,
but `startLocked` determines the initial group lock state and challenges reset.

**Do not immediately shut down after spawning a not-yet-persisted keypad.**
During an in-flight first insert, the entity must remain valid until saveEnts
attaches the row ID. Normal map cleanup preserves that owner. If shutdown or
forceful removal by another server script invalidates it first,
the framework can tombstone the inserted row. Deferred edit flushing cannot make
an absent owner durable. The persistence module warns about this condition; it
is an inherent framework limitation, not a confirmed save. Avoid immediate
shutdown or teardown after spawning a new keypad. Check database health
and actual row creation before a controlled restart; neither an editor success
message nor an arbitrary fixed waiting period proves the insert completed.

The editor sends a complete config/link draft with the server's persistent ID,
revision and a fresh request token. Only a matching entity, ID, token and newer
authoritative snapshot can clear the dirty state. All editing controls are
disabled while awaiting that confirmation. Rejections preserve the draft and
restore editing; local validation names the field or locator that needs fixing.

After **15 seconds** without confirmation, retry becomes available and late
responses from that request are ignored. A timeout does not prove the server
failed to apply the request: reopen to inspect current state. Concurrent edits
produce a revision conflict. Copy any needed draft values **before reopening**,
because reopening deliberately replaces the local draft with a fresh snapshot.
Closing unapplied changes asks before discarding them. Closing a pending request
does not cancel its server-side processing.

## Troubleshooting and verification

- **Permission denied:** verify admin status and the CAMI privilege, not just
  whether a client context action is visible.
- **Persistence unavailable:** verify the saveEnts registration, database
  connection and persistence plugin before retrying. Do not replace storage with
  a separate per-map file store.
- **No links / unresolved links:** check exact map identity and every door leaf;
  a keypad with no resolved links cannot control the intended doors.
- **Missing datatable accessors after a hot update:** perform a proper server
  restart and client reconnect. Existing entities cannot acquire newly defined
  datatables safely through autorefresh alone; do not patch live instances.
- **Stale editor snapshot:** reopen after command-based link changes or another
  GM's edits. Preserve wanted local values first.

Run the integrated gate from the repository root:

```bash
bash .agents/skills/gratua-dev/verify.sh doorlock
```

`tools/doorlock_editor_test.lua` consumes the transpiled directory containing
`editor.lua`, `client.lua` and `commands.lua`. It runs the actual toolkit frame,
form, text entry, slider, toggle and wrapping definitions over the Derma simulator.
Coverage includes both command realms, server-confirmed application, rejection,
timeout, reopen/close races, native-child input disabling, link identity and
bounds, missing targets, English/Russian phrases, and 800×600 through ultrawide
3440×1440 layout. Engine drawing and font measurement are mocked; headless
geometry does not establish native pixels, GPU painting, real keyboard/caret
behavior, network delivery or SQL durability. No live mutation is part of the
regression suite. A controlled native UI and restart/database acceptance pass
remains necessary for those boundaries.