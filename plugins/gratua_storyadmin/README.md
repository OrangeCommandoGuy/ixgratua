# Gra'tua Story Ops

An admin window over the **live** quest and dialogue runtimes, plus the `ix.log`
types for the beats those two systems fire. `/StoryAdmin` (admin, CAMI privilege
`Helix - Manage Story`).

It authors nothing. `/QuestEditor` and `/DialogueEditor` remain the only places
definitions are written; this plugin only reads what is happening right now and
what just happened.

## What it shows

Four tabs, and the two that describe *people* carry sub-tabs:

| Tab | Sub-tab | Contents |
| --- | --- | --- |
| **ИГРОКИ** | ПРОФИЛЬ | Every writable character field, edited in place, plus the manage actions and the delete gate. |
| | КВЕСТЫ | Active quests: node, stage on the spine, per-objective progress with optional/passive/failed tags, walked path — plus the whole action set. |
| | СОСТОЯНИЕ | Quest flags and arbitrary character-data keys. |
| | ПРОВЕРКИ | Their own health checks. |
| **ЭКИПАЖИ** | КВЕСТЫ | The crew's shared quest and finished list. |
| | СОСТАВ | Every member, online or not, with the node and percentage *that member* is on. |
| | ПРОВЕРКИ | The crew health checks — see below. |
| **ДИАЛОГИ** | — | Every open conversation: phase, node, regard, roster with the floor-holder marked, and the choices resolved so far. |
| **ИСТОРИЯ** | — | The last 100 finished dialogues and the last 100 finished quests, newest first. |

The rail lists **accounts** — every steamid that has ever joined, online or not, read
from `ix_players` + `ix_characters` and refreshed automatically; there is no button to
press. Selecting one puts its characters in the detail header as chips. Live sessions,
crew and account facts are cards down the right-hand column.

## Health checks

A crew quest is mirrored onto every member, so its failure modes are all "one member
drifted" — joined after the quest started, finished it on an earlier run, advanced while
the others were offline. **None of them raise an error anywhere**; they just quietly
desync, which is exactly why the panel checks for them:

| Check | Severity | Meaning |
| --- | --- | --- |
| `missingQuest` | error | an **online** member does not have the crew quest at all |
| `alreadyFinished` | warn | an online member already finished it on a previous run |
| `nodeDesync` | warn | members holding the quest sit on more than one node |
| `notTracking` | info | a member has it but is tracking something else |
| `noQuest` / `noMembers` | info | nothing is running / nobody is in the crew |

Per character: `missingDef` (an active quest whose definition is gone), `stalledNode`
(pointing at a node the definition no longer has), `untracked`, `noQuests`.

The worst severity in a row shows as a coloured dot in the list, so a broken crew is
visible without opening it. **СИНХРОНИЗИРОВАТЬ** is the one-click repair for
`missingQuest`: it hands the crew's quest to every online member who lacks it.

Offline members are deliberately never reported as missing the quest — nothing can be
done about them until they connect.

## "How they resolved"

A dialogue session lives only in memory: `ix.dialogues.active[uid]` is deleted in
`ix.dialogues:Remove`, and `session.history` — which option each node resolved to,
who picked it, the 2d6 roll and whether the check passed — dies with it. Nothing
in the shipped systems preserved it.

So `PLUGIN:DialogueEnded` converts the session into a **record** and pushes it into
an in-memory **ring buffer** (`ix.storyadmin.dialogueRing`, 100 entries). Quests get
the same treatment on completion / failure / abandonment, with the node path walked
accumulated from `OnQuestNodeEntered` along the way.

This is deliberately **not** persisted: the rings are wiped by a map change or a
restart. Anything that must outlive the session is in the log table instead.

The snapshot ships record **headers** only — a full record carries up to 60 steps and
there are two full rings of them, far too much to re-send on every 2-second refresh.
The panel asks for one record's body (`ixStoryAdminRecord`) when it is opened.

## Actions

**УПРАВЛЕНИЕ**, on any loaded character:

| Action | Effect |
| --- | --- |
| **ВЫДАТЬ КВЕСТ** | picker over `ix.quest.definitions` → clears any finished/abandoned mark, then `SetActiveQuest` (crew-aware). Crew quests are tagged in the list. |
| **ЗАПУСТИТЬ ДИАЛОГ** | picker over `ix.dialogues.definitions` → starts it on that character, anchored to themselves. |
| **ПЕРЕЙТИ** | teleport yourself to them. |
| **ОТСЛЕЖИВАТЬ** | pins the quest to their HUD. Hidden when it is already tracked. |
| **СЛЕДУЮЩИЙ УЗЕЛ** | `ix.quest:Advance` — walk the graph one node on. |
| **+1 ПРОГРЕСС** | one tick of progress on the first unfinished gating objective. |
| **ВЫПОЛНИТЬ ЗАДАЧУ N** | complete one specific sub-objective; only offered for the unfinished ones. |
| **ПЕРЕЙТИ К УЗЛУ** | jump straight to any node id (validated against the definition). |
| **ЗАДАТЬ ПЕРЕМЕННУЮ** | write a quest variable, coerced through the quest's own declared type, then mirrored to the crew. |
| **ЗАДАТЬ ФЛАГ** | write a character quest flag. `true`/`false`/numbers round-trip as real types so a `flagValue` condition still compares. |
| **СНЯТЬ ЗАВЕРШЕНИЕ** | picker over their finished list — un-finish a quest so it can be run again. |
| **СБРОСИТЬ ВСЁ** | wipe active + finished + abandoned + flags. Confirms first. |
| **ЗАВЕРШИТЬ / ПРОВАЛИТЬ / ОТМЕНИТЬ** | force the outcome. Hazard-hatched and hold-to-confirm. |
| **УДАЛИТЬ ПЕРСОНАЖА** | full cascade — character, data, inventories, items, crew membership. Type the name, *then* hold. |
| **СДЕЛАТЬ ЛИДЕРОМ / ЗАДАТЬ РАНГ / ИСКЛЮЧИТЬ** | crew membership, working for offline members too. |
| **ЗАДАТЬ / СНЯТЬ КВЕСТ ЭКИПАЖА** | set or clear the crew's shared quest. |
| **СИНХРОНИЗИРОВАТЬ** | hand the crew quest to every online member missing it. |
| **ПРЕРВАТЬ ДИАЛОГ** | force-closes a live conversation. Hold-to-confirm. |

The registries are static per boot, so they ride the **open** payload once rather than
every 2-second refresh; the panel keeps its copy across refreshes.

Everything is re-checked server-side — `ix.storyadmin.CanManage`, the quest exists in the
registry, and for the destructive half (`complete`/`fail`/`abandon`/`pin`) that the quest
is still active. `start` and `clearFinished` deliberately skip that last check, since
acting on a quest the character is *not* on is their whole point. The client sends a
character id and a quest id, never a decision. A refusal comes back as a notification and
every action is logged.

**Offline is not read-only.** The characters that need a GM most are the ones stuck on a
broken quest, and their owner will not log in until it is fixed. `sv_detached.lua` gives
every receiver a real character object either way: loaded if someone is playing it, or
built from its `ix_characters_data` row with `ix.meta.character` behind it if not. Because
every quest, flag and data mutation in the schema goes through `GetData`/`SetData`, the
genuine quest code runs in both cases — there is no second implementation to drift. Only
the two actions that need a live *player* (**ПЕРЕЙТИ**, **НАЧАТЬ ДИАЛОГ**) still require
one, and they are gated where they are declared.

The existing `/QuestForceComplete`, `/QuestForceFail`, `/QuestGive` and `/QuestReset`
commands still work; they act on the player you are *looking at*, while the panel acts
on anyone.

## Logging

`sv_hooks.lua` registers the log types and feeds the rings from the same listeners, so
the two can never disagree about what happened.

| Type | Fired on |
| --- | --- |
| `questStarted` / `questCompleted` / `questFailed` / `questAbandoned` | the quest lifecycle hooks |
| `questObjectiveFailed` | `OnQuestObjectiveFailed` (a lost optional objective) |
| `dialogueStarted` / `dialogueEnded` | `DialogueBegan` / `DialogueEnded` |
| `dialogueOption` | `DialogueOptionResolved` — who answered what |
| `dialogueCheck` | `DialogueCheckResolved` — roll vs DC, pass/fail |
| `storyAdminQuest` / `storyAdminDialogue` / `storyAdminDialogueStart` | an admin forcing an outcome from this panel |
| `storyAdminCharEdit` / `storyAdminCharData` / `storyAdminCharDelete` | a character field, data key or the character itself |
| `storyAdminCrew` / `storyAdminCrewMember` / `storyAdminState` / `storyAdminReset` | crew and character state writes |

They are read through the existing logs viewer. The panel has no log tab by design.

## Files

| File | Role |
| --- | --- |
| `libs/sh_storyadmin.lua` | the pure core — ring buffer, record builders, node-path trail, quest view + percentage, utf8-safe truncation. No Derma, no globals from the game; suite-covered. |
| `libs/sv_storyadmin.lua` | orchestration: the trail store, the receiverless sanitisers (`FactionName`, `EntityLabel`, `MissingQuestView`, `FlagList`, `DataList`), the registry sweeps that build each snapshot section, and the read-side netstream. |
| `libs/sv_roster.lua` | the account roster: `ix_players` + `ix_characters` + `ix_characters_data`, cached and invalidated by any write. |
| `libs/sv_actions.lua` | quest, crew and dialogue mutations — the trust boundary, the re-checks, the logging. The crew half dispatches to `CREW:Story*`. |
| `libs/sv_characters.lua` | the `CHAR_FIELDS` registry (`RegisterCharField` / `GetCharField` / `EachCharField` + its validation), character data writes, and the delete cascade. |
| `libs/sh_commands.lua` | CAMI privilege + `/StoryAdmin`. |
| `meta/sv_character.lua` | `ix.meta.character` — `BuildStoryEntry`, `BuildStoryQuestViews`, `BuildStoryQuestInput`, `RecordStoryNode`, `GetStoryTrail`, `GetStoryCrew`, `GetStoryCodex`. |
| `meta/sv_crew.lua` | `ix.meta.crew` — `BuildStoryEntry` / `BuildStoryMembers` / `GetStoryQuestID` and the `Story*` mutators the panel drives (`StorySetQuest`, `StorySyncQuest`, `StoryKickMember`, …). |
| `meta/sv_dialogue.lua` | `ix.meta.dialogue` — a live session describing itself: `BuildStoryEntry`, `BuildStorySteps`, `BuildStoryParticipants`, `BuildStoryRole`, `BuildStoryRecordInput`. |
| `meta/sv_charfield.lua` | `ix.meta.storyField` — one writable character column: `Coerce`, `ApplyLive`, `ApplyStored`. |
| `fields/sv_charfields.lua` | the five writable character fields, registered from the boot **after** `meta/` so the metatable exists at `Register` time. |
| `sv_hooks.lua` | quest + dialogue listeners → rings and `ix.log`. Hand-included from `sh_plugin.lua` because `libs/` auto-loads alphabetically and this needs all of `ix.storyadmin`. |
| `derma/cl_storyadmin.lua` | the shell — command bar, live strip, rail/detail regions, keyboard. Owns the `ix.storyops` namespace. |
| `derma/cl_storyops_parts.lua` | the leaf widgets: button (three variants, hold-to-confirm), rail row, in-place field, card, diagnostic row, toasts. |
| `derma/cl_storyops_tabs.lua` | the detail header and the per-tab views. |
| `derma/cl_storyops_views.lua` | the rail, detail chrome helpers, and the `vgui.Register`. |

## Notes

- **The quest percentage is the journal's formula**, not a second one: spine walk over
  `next` edges, plus the fraction of the current node's gating objectives
  (`cl_quest_view.lua:149`). If the two ever disagree the panel is wrong.
- **`ix.data` was not an option for the history.** It has no row identity and rewrites
  the whole value on every `Set`; SQL was rejected because the user asked for a
  session-scoped view, not a second log store.
- **Offline reads skip loaded characters** — `ix.char.loaded[id]` is authoritative and
  already in the live section, and the row in `ix_characters_data` is only as fresh as
  the last save.
- **Names are resolved from the DB before the panel is built.** A crew's member list
  stores character *ids*, and an offline member has no loaded character to ask — so
  without `ix.storyadmin.RefreshNames` (one `ix_characters` read, cached 60 s, run inside
  `Grant` before the payload is assembled) the roster could only show `#51`.
- **The layout is one rail.** `PAD` is the single content inset shared by the header bar,
  the list rows and the detail column, and it is deliberately larger than `NOTCH_REF` —
  the header band's top-left corner is chamfered, so any inset at or below the notch puts
  the title inside the diagonal and it reads as having no margin at all.
- **`obj` keys come back from JSON as strings** for offline characters, which is why the
  offline path runs them through `ix.quest:NormalizeRuntime` before building a view.

## Driving it

| Input | Effect |
| --- | --- |
| **↑ / ↓** | move the list selection (wraps; recovers from a selection that vanished on a refresh) |
| **Tab / Shift+Tab** | cycle the main tabs |
| **1 – 4** | jump to a sub-tab |
| **Ctrl+F** | focus the search box |
| **Esc** | close |
| **right-click a row** | the two or three actions you actually want, without selecting then scrolling |

Arrows and digits are handed to the search box while it holds the caret, so typing a
name never moves the cursor underneath you.

**Triage.** The list sorts by *who needs attention* (worst severity first, name as the
tiebreak) and **ТОЛЬКО ПРОБЛЕМЫ** hides everything healthy — so "is anything wrong" is
answered without scrolling a roster. Sorting is stable, so rows do not shuffle under the
cursor on the 2-second refresh. **СОРТ** flips back to plain alphabetical.

**Cross-navigation.** A player's crew, a crew's online members, and a conversation's
participants are all one click from the thing they name — chasing "who said that" does
not mean going back to ИГРОКИ and searching.

**It remembers.** Tab, sub-tab, selection, sort mode and the triage filter survive
closing and reopening the panel.

## Visual language

Three rules, and the suite enforces them:

- **Vermilion is the only interactive accent.** Selection, hover, focus, primary action.
  Nothing else is clickable-coloured. Buttons come in exactly three variants — plain,
  `pri`, `dgr` — and the suite fails if a fourth appears.
- **Destructive reads by pattern and by effort, never by hue.** A hazard hatch plus
  hold-to-confirm; deleting a character additionally requires typing its name. A
  destructive button does *not* act on mouse-down, which the suite pins directly.
- **Green and amber are live state only** — online, desync. Never actions.

Structure, top to bottom: command bar (brand · tabs with number keycaps and counts ·
search · auto · refresh · close), a live status strip with the server clock, then a rail
of **accounts** beside a two-column detail. Characters are chips in the detail header
rather than a tree in the rail, so the rail stays one row per account and switching
character never costs a scroll. Fields edit in place. Actions toast.

The derma is four files, loaded in Helix's alphabetical order —
`cl_storyadmin.lua` (shell, owns the namespace) → `cl_storyops_parts.lua` (widgets) →
`cl_storyops_tabs.lua` (views) → `cl_storyops_views.lua` (rail + chrome, and the
`vgui.Register`, so the class is never registered half-built).

## Layout

One rail. `PAD` is the single content inset shared by the header bar, the list rows and
the detail column; label/value pairs put the value at a fixed `LABEL_W` offset rather
than right-aligning it across the whole pane, and no row stretches past `READ_W`.
Everything belonging to one quest sits under a vertical accent rail, and destructive
actions live under their own **НЕОБРАТИМО** heading instead of sitting next to
"+1 прогресс". Buttons size to their own text and wrap.

## Tests

Two suites.

**`verify.sh storyadmin`** (`tools/storyadmin_test.lua`) drives the pure core: ring
wrap/order/cap, record building from a stub session history including option-text
resolution and check tallies, trail accumulation and truncation, the quest view and its
percentage against a stub objective registry, the crew and character health checks, and
the utf8 truncation boundary.

**`verify.sh storyadminui`** (`tools/storyadmin_layout_test.lua`) loads the **real
panel** into `tests/derma_sim.lua`, feeds it a snapshot and **paints every row of every
tab and sub-tab**, plus the empty states and three resolutions. It exists because
nothing else executes a Paint body: `GC.DrawSliderTrack`'s last argument is a 0..1 hover
fraction and was once handed a `Color`, so every objective row threw once a frame while
the pure suite sat green — only opening the game caught it. The toolkit is stubbed to
its **exact** export set (anything outside it raises, so a typo'd draw call fails here),
and the primitives with confusable signatures get real argument checks. Both failure
modes were re-introduced deliberately to confirm the suite still catches them.
