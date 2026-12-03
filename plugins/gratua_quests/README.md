# Gra'tua Quests

A node-based quest system for the Helix schema, with an in-game graph editor, a
two-way link to `gratua_dialogues`, in-world quest givers, a quest journal, and a
unit-tested runtime.

A quest is a **graph of nodes**, not a flat list of steps. A character can hold
several quests at once; one is "pinned" and tracked on the HUD.

## Data model

```lua
ix.quest:Register("relay_job", {
    name = "СИГНАЛ С РЕЛЕЙНОЙ",
    description = "...",
    bRepeatable = false,
    bCrewQuest  = false,                 -- shared across the whole crew when true
    bBounty = true,                      -- selectable from the crew bounty terminal
    -- presentation (journal / HUD) — all optional, all default gracefully:
    category = "main",                   -- "main" | "sidestory" | "side" (default: sidestory if bCrewQuest, else main)
    code = "Q-017", giver = "ВЕРГО", region = "СЕКТОР КЕТО", difficulty = 4,
    sub = "Верго · сектор Кето",         -- card subtitle (default: "giver · region")
    rewardSum = "12 400 кр",             -- meta-strip summary (default: derived from the complete node)
    rewardChips = {                      -- journal reward block (default: derived from the grants below)
        { kind = "cred", label = "КРЕДИТЫ", value = "12 400" },
        { kind = "item", label = "БЕСКАР-СЛИТОК", value = "× 2" },
        { kind = "xp",   label = "ОПЫТ ЭКИПАЖА", value = "+50" }, -- display only
    },
    requires = { { type = "questFinished", quest = "intro" } },  -- start prerequisites (ANDed)
    start = "clear",
    nodes = {
        clear = {
            type = "objective", title = "ЗАЧИСТИТЬ РЕТРАНСЛЯТОР",
            description = "Устранить охрану [%cur%/%max%]",
            objective = "killnpc", args = { class = "npc_citizen", count = 3 },
            rewards = { money = 50 },    -- optional per-step reward
            next = "report",
        },
        report = { type = "dialogue", title = "ДОЛОЖИТЬ", dialogue = "vergo_heist", next = "decide" },
        decide = { type = "branch", branches = {
            { conditions = { { type = "flag", flag = "accepted" } }, next = "done" },
            { next = "bail" },           -- default branch (no conditions)
        } },
        done = { type = "complete",
            rewards = { money = 500, crewXP = 50, items = { ammo = 2 }, setFlags = { relay_done = true } },
            nextQuest = "relay_followup" },  -- chain a follow-up
        bail = { type = "fail" },
    },
})
```

### Linear quests (`steps`)

Most quests are mostly linear, so a flat `steps` list compiles into the node graph:
each step becomes a node auto-chained to the next, with a terminal `complete` appended
when the last step isn't already terminal — no hand-wired `next`, no id bookkeeping.

```lua
ix.quest:Register("courier", {
    name = "КУРЬЕР",
    steps = {
        { objective = "goto", args = { x = 0, y = 0, z = 0, radius = 160 }, title = "ДОБРАТЬСЯ" },
        { dialogue = "handoff", title = "ПЕРЕДАЧА" },
        { type = "complete", rewards = { money = 200 } },   -- optional; auto-added if omitted
    },
})
```

A step **is** a node table; its `type` is inferred from `objective`/`objectives`/`dialogue`/
`branches` when unset, and it may set `id` / `next` to override the defaults. Drop to
`nodes` directly for branching; `steps` and `nodes` can coexist.

> Registered quests are validated at boot (`ix.quest:ValidateAll`) and any issues —
> dangling `next`, unreachable nodes, soft-locks, unknown objective/condition/item ids,
> misspelled objective args, branches with no default — are logged. The same check
> drives the editor's live validation.

### Selectable bounties

In `/QuestEditor`, select the quest's options and enable **Selectable bounty**
(`bBounty = true`). The flag opts the existing quest into the crew bounty picker;
it does not create a separate bounty definition or change its objectives,
requirements, rewards or repeatability. Missing or false means not listed.
Editor saves reject nonboolean values, and the flag survives persistence,
client definitions and Lua export.

**Crew quest** remains independent: enable it for the normal shared crew quest
lifecycle, or leave it off for a personal contract. The board offers only quests
the interacting character can start and keeps already-active contracts visible.
Finished nonrepeatable quests disappear; repeatable ones become available again.
A crew's occupied quest slot cannot be replaced by contracting another bounty.
Acceptance starts the existing quest runtime; rewards are paid only by normal
quest progression/completion, never by the terminal.

### Presentation (journal & HUD)

Everything between `bCrewQuest` and `requires` above is **optional presentation
metadata** for the КВЕСТЫ journal and the in-world tracker — a quest with none of it
still renders with sensible fallbacks. `category` colours the quest (main = red,
sidestory = cyan, side = amber); `code` / `giver` / `region` / `difficulty` (0–5) / `sub`
fill the card and the detail header + meta strip. The **stage rail**, the
**objective checklist** and the **progress %** are *derived* from the node graph and
the live runtime, not authored. The reward block likewise derives from the terminal
`complete` node's grants — or you can spell it out with `rewardChips`
(`kind` = `cred` | `item` | `xp`) plus a `rewardSum` string; these are **display
only** (the mechanical grants remain the `rewards` on the `complete` node). All of
it is editable in `/QuestEditor` → ⚙ КВЕСТ → ПРЕЗЕНТАЦИЯ.

### Node types

| type        | purpose                                                                   |
|-------------|---------------------------------------------------------------------------|
| `objective` | wait until its objective(s) are satisfied, then follow `next`              |
| `dialogue`  | start `dialogue` (gratua_dialogues) and follow `next` when it ends         |
| `branch`    | route to the first branch whose `conditions` (+ optional Lua) pass         |
| `complete`  | terminal — grant `rewards`, mark finished, optionally chain `nextQuest`     |
| `fail`      | terminal — abandon the quest as failed                                     |

**Parallel multi-objective steps.** An `objective` node may hold a list of
objectives done in *any order*; the step advances when every non-`optional` one is
satisfied (each tracks its own progress, mirrored across a crew):

```lua
gather = {
    type = "objective", title = "ПОДГОТОВКА", next = "strike",
    objectives = {
        { objective = "killnpc", args = { class = "npc_citizen", count = 3 }, description = "Зачистить [%cur%/%max%]" },
        { objective = "collect", args = { tag = "vendor", item = "medkit", count = 2 }, description = "Сдать аптечки [%cur%/%max%]" },
        { objective = "goto",    args = { x = 0, y = 0, z = 0, radius = 160 }, description = "Доп: разведать", optional = true },
    },
},
```

A node authored with a single `objective`/`args` is treated as a one-item list, so
both forms work; the HUD and journal render the checklist (✓ per objective).

A `description` is expanded at render time with four tokens: `%cur%` (progress so
far), `%max%` (the target), `%remain%` (`%max%` − `%cur%`, floored at 0) and
`%name%` (the quest name) — so `"Зачистить [%cur%/%max%]"` and
`"Осталось целей: %remain%"` are both valid.

Any node may define `onEnter(character, ctx)` (`ctx` is the runtime, `ctx.vars` is
free scratch). `complete`/`fail` also take `onComplete`/`onFail`. Objective and
dialogue nodes may carry their own `rewards`. Rewards support `money`, `crewXP`,
`items = {id=qty}` and `setFlags = {flag=value}`.

### Variables, conditions & actions — state without Lua

A quest declares typed **variables** (`def.variables`), a list of
`{ key, type (bool/number/string), default, name }`. They seed `ctx.vars` when the
quest starts (coerced to type). Three declarative pieces read and write that state, so
a whole branching quest needs no Lua:

- **actions** (`node.actions`) run in order when a character enters the node — the
  data alternative to `onEnter`. Types: `setVar` (write a variable; `op` set/add/sub/
  toggle, so `score += 1` accumulates across entries), `setFlag`, `giveItem`, `takeItem`,
  `giveMoney`, `startQuest` (chain into another quest), `setPinned`, `notify`, `grandNotify`.
- **conditions** gate quest starts (`def.requires`) and branches (`branch.conditions`);
  a list is ANDed. Types: `questFinished`, `questActive`, `questNotActive`, `flag`,
  `flagValue` (compare a flag's value), `faction`, `crewLevel`, `hasItem`, `randomChance`,
  `healthPct`, `nearPos`, and `var` (compare a variable with `== ~= >= <= > <`).
- so the loop is: a `setVar` action writes `ctx.vars.x`, a `var` condition on a branch
  routes on it. Raw-Lua escape hatches remain (`def.requiresLua`, `branch.condition`,
  `onEnter`).

An objective node's sub-objectives are ANDed by default; set `objMode = "any"` for an
**OR-group** (the node completes when one required objective is done). Optional and
passive (fail-timer) subs never gate either way. The editor flags a `setVar`/`var` that
references a variable not in `def.variables`.

### Runtime & persistence

A character's quests live in `character:GetData("ixActiveQuests")` (keyed by
questID, each `{ questID, node, progress, vars }`); Helix persists and replicates
them to the owner. Finished quests are in `ixFinishedQuests`, cross-quest flags in
`ixQuestFlags`, the HUD-tracked quest in `ixPinnedQuest`.

## Objectives

Server-only types in `objectives/`, loaded at runtime. Each registers a shared
detector that progresses *whichever* of a character's quests is on it
(`ix.quest:TryProgressObjective`). Shipped types:

- `killnpc` / `killplayer` — kill N NPCs of a class / N players
- `talk` — finish a specific dialogue
- `interact` — generic; `hook.Run("ixQuestInteract", client, tag [, amount])`
- `goto` — reach an X/Y/Z within a radius (draws a world marker; `QuestHere` prints coords)
- `usepoint` — USE an entity tagged `ixQuestUse`
- `useclass` — USE N entities of a given class (no map tagging needed)
- `collect` — turn N of an item in to an NPC tagged `ixQuestTurnin` (items consumed)
- `escort` — keep an entity tagged `ixQuestProtect` alive for a duration; fails if it dies
- `escortToPoint` — lead a placed escort with a matching tag to X/Y/Z. The world marker
  marks the destination; the escort itself must reach it.
- `survive` — stay alive N seconds; completes on elapse, fails the quest on death (a timed
  objective, so the journal/HUD show a countdown; re-arms across relogs)
- `timer` — `fail=false`: a timed *wait* the node sits through, then advances. `fail=true`:
  a *deadline* on the node's other objectives — finish them in time and you advance (the
  clock is moot); let it run out and the quest fails (or, if the timer is marked optional,
  only that objective fails). A `fail=true` timer never gates the node by itself, so pair it
  with a real objective — a lone one has nothing to bound and the editor flags it.

Add your own: drop a file in `objectives/` that sets the global `OBJECTIVE`
(`name`, `arguments`, `GetMax(args)`, optional `GetMarker(args)`,
`OnStart(character, questID, nodeID, subIndex, args)`, `Register()`). A self-
completing objective signals done with `ix.quest:CompleteObjective(character,
questID, subIndex)`. An objective that shouldn't gate node completion (a passive
watcher like the limit-timer) defines `GatesCompletion(args)` returning `false`.

## Quest givers

USE (E) on a tagged entity starts/tracks a quest — the same pattern as the dialogue
plugin's trigger:

```lua
ix.quest:AssignEntity(npc, "relay_job")   -- or: /QuestTag giver relay_job  (looking at it)
```

`QuestTag <giver|use|turnin|protect> <value>` tags the entity you're looking at for
the giver / `usepoint` / `collect` / `escort` objectives.

### Loader delivery and cutscene trigger

1. Open **Utilities → Admin → Escort Editor** from the spawn menu, right-click an existing escort to
   edit it, or use `/EscortEditor`. Give a new escort a stable map-local tag, for
   example `cargo`. Select a model in the inspector and add track points in the
   map viewport. The first point is the start and the last is the finish. Select points
   and attachments in the outliner or viewport; drag track points and Bézier handles
   on the map or edit values in the inspector. Hold Left Alt to navigate the live view.
2. Under **Attachments**, use **Copy a placed prop or effect**. The editor copies its look and
   its transform relative to the escort. Toggle **Remove original after saving**
   to replace the source; a failed save leaves it alone.
   Soundscapes and particles use the same local placement. Copy an existing World FX
   emitter to keep its authored configuration; the original emitter is not removed. Attachments do not
   collide and cannot carry players. **Play** and the scrubber show the full route with terrain height correction.
   **Check clearance** stops at an obstruction, marks the rest in amber, and shows the stop time and
   percentage. This check is advisory; the live escort uses server collision.
   **Focus** hides the rails without hiding playback.
3. Choose the gameplay entry point:
   - **Quest:** In `/QuestEditor`, add **Escort to point**. Select the loader under
     **Saved escorts** (or type its tag for a different map), and choose **Use the track
     finish as the destination**. For an untracked escort, set a delivery sphere; it
     follows the player directly. On the next node, **Enable map trigger** can enable a
     map-authored `trigger_once` or `trigger_multiple` by exact targetname. Set it to start
     disabled and wire its output to the cutscene. The trigger is global, not per-player.
   - **Event:** Add **Escort to Route Finish** after the event beat that should make it
     available and select the saved route. Wire its next edge to the map I/O that starts
     the cutscene or enables its trigger. No quest is required; the loader stays at the
     finish while that event is active. See the [Event Editor guide](../gratua_events/README.md).

For either entry point, an eligible player presses Use and stays near the loader.
The loader follows the route's height and rises automatically when terrain would clip into it.
It can cross gaps, steep ground, and drops without needing a floor beneath it. A wall or ceiling
that blocks the route pauses the loader without completing the delivery. If the leader leaves
range, an eligible player can press Use again to continue from the same position.

Each placed escort is shared and can be delivered once per spawn for quests; normal crew
quest progression applies. **Reset live escort** returns it to the saved start and allows another run;
it does not reset the map trigger. Map cleanup or reload restores the saved track
and attachments, not the current lead or delivery state. The old placement,
decoration and management commands only operate on untracked escorts.

The editor and legacy commands share one map archive. If a write cannot be
verified, the live escort and any source prop stay in place. If recovery is
uncertain, escort editing stops; keep both `ixquestescorts.txt` and
`ixquestescortrecovery.txt` when investigating. A readable primary archive takes
priority on map load. If it is unreadable, the last verified backup can restore
the previous escorts without enabling edits or overwriting the primary file.

## Editor & journal

`/QuestEditor` (admin) opens a fullscreen node-graph editor (drag-to-connect,
multi-select, undo/redo, snap, context menus, auto-layout, copy/paste, **starter
templates**, play-test, Lua export). The inspector exposes objective args, branch
conditions, rewards, chains and start prerequisites — item args are **registry
pickers**, spatial (`goto`) objectives get a **“current position”** button, and
reward item ids are validated against the registry. Numeric fields are sliders:
**drag** to scrub, **click the value** to type an exact number, **Shift/Ctrl-drag**
for fine/coarse, and **Shift/Ctrl + wheel** to nudge by one/ten steps. **Live
validation** runs the
full structural check (plus a Lua-syntax check on hooks); the `ПРОВЕРКА` button
lists the issues and **clicking one jumps to its node**. Quests persist to the data
store (`ixQuestDefs`), compile, and register immediately; saving confirms before
clearing the unsaved marker, and deleting asks first.

The **node list** (left) has a live **search/filter**, marks nodes that have issues
with an amber ◆, and each row **right-clicks** to open / make-start / duplicate /
delete / **play-test from that node** (`▶ ТЕСТ ОТСЮДА` jumps the test straight to a
mid-quest step or branch). The **inspector** sections **fold** (click a header), and
key fields **preview live**: a `%cur%/%max%` description renders as you type, the
reward block summarises what it grants, and a dialogue node shows its opening line —
no opening the dialogue editor. A **minimap** overviews large graphs — **click or
drag** it to pan. The search, collapsible sections and minimap are shared with the
dialogue editor.

A **СТОРИБОРД** toggle (toolbar) shows the quest as a **linear step list** — the spine
of the graph as numbered cards, with off-line nodes (branch targets / unreachable)
listed below. Click a step to edit it in the inspector; **+ ШАГ** appends a step and
**right-clicking** a step moves it up/down or deletes it (the chain re-links along the
visible order). Forks and free wiring stay in the graph. Both are views of the same def.

A **СИМУЛЯТОР** toggle dry-runs the graph **without booting the game**: it walks
start → next, applies declarative actions, auto-routes branches on the live state and
pauses on each objective/dialogue for **ВЫПОЛНИТЬ ЭТАП ▶** to step. **Variables** are
editable mid-run and **assumptions** (offline conditions — `hasItem`, `faction`, … —
and Lua branches) toggle yes/no, so a designer can see exactly which path the logic
takes and read the **trace**. `var`/`flag` conditions evaluate exactly; the rest are
the assumptions. The stepping logic is the pure `ix.quest:Sim*` core
(`libs/sh_simulator.lua`), tested headless.

The **КВЕСТЫ** tab-menu page lists active + completed quests with the current
objective and progress, and lets the player Track (pin) or Abandon a quest. The
tracked quest floats to the top of the active list; `bind <key> ixQuestTrackNext`
cycles which quest the HUD tracks without opening the journal. The crew's shared
(`bCrewQuest`) quests + progress are listed under a **КВЕСТЫ** sub-tab on the
tab-menu ЭКИПАЖ page. Quests with a `chapter` cluster under a header in the journal.

Quest beats raise the toolkit's cinematic **Grand Notification** (start / complete /
fail). Server timers and dialogue sessions are re-established on reconnect
(`ix.quest:ResumeQuests`), so a timed or dialogue-gated quest isn't left stuck by a relog.

## Quest ↔ Dialogue link

- **Quest → dialogue**: a `dialogue` node starts the dialogue and advances when it
  ends (via the `DialogueEnded` hook added to `gratua_dialogues`); the `talk`
  objective listens to the same hook. The node seeds the dialogue with a copy of
  the quest's `ctx.vars`, and on end merges the dialogue's `ctx.vars` **and**
  `ctx.flags` back into the quest — so a later branch can read a choice made
  in-dialogue, e.g. `return ctx.vars.heist_accepted == true` after an option
  whose effect set `ctx.vars.heist_accepted` or `ctx.flags.heist_accepted`.
- **Dialogue → quest**: dialogue node/option Lua hooks run server-side, so e.g. an
  option `effect = function(ctx, s, client) client:GetCharacter():SetActiveQuest("relay_job") end`,
  or a `condition` reading `client:GetCharacter():HasFinishedQuest(...)`.

## Integration hooks

Other systems (codex, global events, crew, achievements, …) integrate by listening to
the gamemode hooks the runtime fires — no quest-plugin changes needed:

| Hook | Args | When |
|------|------|------|
| `OnQuestStarted` | `character, questID, def` | a quest is added |
| `OnQuestNodeEntered` | `character, questID, nodeID, node` | a node is entered |
| `OnQuestProgress` | `character, questID, nodeID, cur, max, subIndex` | a sub-objective ticks |
| `OnQuestNodeCompleted` | `character, questID, nodeID` | a node advances |
| `OnQuestObjectiveFailed` | `character, questID, nodeID, subIndex` | an optional objective is lost |
| `OnQuestRewardGranted` | `character, rewards` | rewards are granted |
| `OnQuestCompleted` | `character, questID, def` | a quest finishes |
| `OnQuestFailed` / `OnQuestAbandoned` | `character, questID` | a quest fails / is abandoned |

e.g. a codex unlock: `hook.Add("OnQuestCompleted", "MyCodex", function(char, id) ... end)`.
Crew quests share node + progress + variables across members (`MirrorToCrew`).

For a **named** signal at a precise node (not just on completion), use the `fireHook`
action: it runs `hook.Run(name, character, value, questID)` when the node is entered, so
codex reveals, global events, achievements or any plugin react to a specific beat —
`hook.Add("OnIntelFound", "Codex", function(char, tag) ix.codex.SyncEntry(...) end)`.
The codex / events plugins expose no per-player unlock API of their own, so this hook
seam is the integration path.

## Commands

Player: `/QuestList`, `/QuestPin <id>`, `/QuestAbandon [id]`.
Admin: `/QuestEditor`, `/QuestStart <id>`, `/QuestProgress [n]`, `/QuestTag`,
`/QuestHere`, `/QuestGive <id>`, `/QuestForceComplete [id]`, `/QuestForceFail [id]`,
`/QuestReset` (the last four act on the player you're looking at).

## Public API (server, questID-scoped)

```
ix.quest:Register(id, def)               character:SetActiveQuest(id)      -- start (crew-aware), adds
ix.quest:Start(character, id)            character:GetActiveQuests()       -- { [id] = runtime }
ix.quest:AddProgress(character, id, n)   character:GetActiveQuest([id])    -- runtime ({} if none / pinned)
ix.quest:Advance(character, id)          character:HasActiveQuest(id)
ix.quest:Complete(character, id)         character:HasFinishedQuest(id)
ix.quest:Fail(character, id)             character:GetPinnedQuestID()
ix.quest:Abandon(character, id)          character:AbandonQuest(id)
ix.quest:Pin(character, id)              character:GetQuestFlag(flag)
ix.quest:SetFlag(character, flag, value)
ix.quest:AssignEntity(ent, id)
```

Hooks: `OnQuestStarted`, `OnQuestNodeEntered`, `OnQuestProgress`,
`OnQuestNodeCompleted`, `OnQuestCompleted`, `OnQuestFailed`, `OnQuestAbandoned`,
`OnQuestRewardGranted`, and client-facing `ShouldHideQuestHUD`.

## Cookbook

A worked quest using the declarative pieces together — no Lua. Clear two targets
(an OR-group: either is enough) under a 90-second deadline, set a variable, then
branch on it:

```lua
ix.quest:Register("strike", {
    name = "ТОЧЕЧНЫЙ УДАР", category = "side",
    variables = { { key = "loud", type = "bool", default = false } },
    start = "hit",
    nodes = {
        hit = { type = "objective", title = "ВЫВЕСТИ ИЗ СТРОЯ", objMode = "any", next = "tag",
            objectives = {
                { objective = "killnpc", args = { class = "npc_turret_floor", count = 1 }, description = "Турель [%cur%/%max%]" },
                { objective = "useclass", args = { class = "func_breakable", count = 1 }, description = "Реактор" },
                { objective = "timer", args = { duration = 90, fail = true } }, -- deadline; miss it -> fail
            } },
        tag = { type = "objective", title = "ОТМЕТИТЬ", next = "out",
            objectives = { { objective = "goto", args = { x = 0, y = 0, z = 0, radius = 160 } } },
            actions = { { type = "setVar", var = "loud", value = "true" }, { type = "setFlag", flag = "ordo_strike", value = true } } },
        out = { type = "branch", title = "ОТХОД", branches = {
            { conditions = { { type = "var", var = "loud", op = "==", value = "true" } }, next = "hot" },
            { next = "clean" }, -- default
        } },
        hot   = { type = "complete", title = "ГОРЯЧИЙ ОТХОД", rewards = { money = 600, crewXP = 40 } },
        clean = { type = "complete", title = "ЧИСТО",         rewards = { money = 900, crewXP = 60 } },
    },
})
```

Author it in `/QuestEditor` instead of by hand; **СИМУЛЯТОР** dry-runs the branches and
**ПРОВЕРКА** flags dangling edges, undeclared variables and unbounded deadlines.

## Tests

`tools/quest_runtime_test.lua` drives the real shipped runtime (transpiled by
`tools/glua2lua.py`) over a stubbed Helix surface — advancement, multi-quest
fan-out, branching, prerequisites, chains, fail, crew sharing, OnStart and
validation. Run in CI alongside the lint, or locally:

```
P=plugins/gratua_quests; mkdir -p /tmp/qtest
for f in libs/sh_quest libs/sv_conditions libs/sv_objectives meta/sh_character libs/sv_quest; do
  python3 tools/glua2lua.py $P/$f.lua > /tmp/qtest/q_$(basename $f).lua; done
lua5.3 tools/quest_runtime_test.lua /tmp/qtest
```
