# Gra'tua Dialogue — data format

Reference for the dialogue data structure (for tooling / a visual editor).
A dialogue is registered with `ix.dialogues:Register(id, definition)`.

There are exactly three authored shapes: **Definition → Node → Option**, plus a
**GroupConfig** block and the runtime **context** (`ctx`).

---

## TypeScript-style schema

```ts
// A translatable value: EITHER a plain string (the same text for everyone — the
// right shape for a name, a code, a number spoken aloud, and what every
// definition written before RU/EN holds) OR {ru: string, en: string}.
// Resolved per VIEWER, server-side, from the language Helix already knows they
// read (ix.option "language"). A missing half falls through to the other rather
// than blanking the line. Carried by: node.text, node.speaker, option.text,
// voice.tx / voice.txFail, fact.title and each fact row.
type Loc = string | { ru?: string; en?: string };

// Color = a named color or hex. Named: white, black, gray/grey, blue, red,
// green, yellow, orange, purple, mainRed, backMainRed. Hex: "#rrggbb" / "rrggbb".
type Color = string;
type NodeId = string;

interface Definition {
  id: NodeId;            // set by Register(id, ...) — do not author by hand
  start: NodeId;         // REQUIRED. node the conversation begins at
  nodes: Record<NodeId, Node>; // REQUIRED. all nodes, keyed by id
  group?: GroupConfig;   // presence => SWTOR-style multi-player dialogue
  skippable?: boolean;   // default click-to-skip for all nodes (default: true)
  lockMovement?: boolean;// freeze + face participants during the convo (default: true)
  regard?: number;       // seed the NPC disposition meter 0..100 (default 50)
  portraitFit?, portraitZoom?, portraitX?, portraitY?; // portrait framing DEFAULTS,
                         //   applied to every node that does not carry its own
  accent?: Color;        // parley secondary accent — portrait/regard/speaker chrome (default violet)
  presentation?: string; // which view renders this dialogue. "parley" (default) = the in-person
                         //   group window; "comlink" = the in-world MGR-codec plate (gratua_comlink).
                         //   A comlink dialogue should be solo, set lockMovement=false, and be started
                         //   with rootEntity=nil (no cinematic camera); skill checks auto-resolve on
                         //   the codec (no interactive dice). See gratua_comlink.
  contact?: {            // comlink header chrome (presentation="comlink" only); if omitted the codec
                         //   falls back to the start node's speaker / speakerModel.
    name?: string; role?: string; aur?: string;
    freq?: string; channel?: string;
    model?: string;      // the contact's model — rendered as an animated holographic portrait (RT holo),
                         //   NOT a flat image. Players are shown via their own model.
    sequence?: string;   // animation sequence to play (default: first idle found)
    fov?: number; camDist?: number; camHeight?: number; // portrait framing overrides
    typeSound?: string;  // per-glyph typing sound for this contact's lines (node.typeSound overrides per
                         //   node; falls back to ix.comlink.sounds.type)
  };
}

interface Node {
  text: Loc;             // REQUIRED. the line body. Compact `&`-code markup (also in option
                         //   text): a code switches a style ON, codes stack, &e ends ALL.
                         //   &<digit> = animated EFFECT (Katana-ZERO paralanguage, paces the
                         //     typewriter): &1 wave · &2 float · &3 wobble · &4 shake ·
                         //     &5 shiver · &6 scramble · &7 bounce · &8 nod · &9 rainbow · &0 pulse
                         //   &<letter> = COLOUR: &r red · &x red-hot · &w white · &k black ·
                         //     &d gray · &f faint · &b blue · &c cyan · &g green · &y yellow ·
                         //     &a amber · &o orange · &p purple
                         //   &e end all · &n hard break · && literal &
                         //   &h=NAME  one-shot HIT cue at this point, every time it is listed
                         //     (a marker, not a span; ignores &e): e emphasis · sh shatter ·
                         //     sh2 shatter2 · shq shatter-quiet · beep (or a raw .wav)
                         //   &s=NAME  REPLACEMENT typing sound for the text after it, until &e
                         //     (its own category, extensible): blip (or a raw .wav)
                         //   Combine, e.g. &r&4Я УБЬЮ ТЕБЯ&e · &h=sh&4ОСКОЛКИ&e.
  speaker?: Loc;         // display name (default: "ВЫ")
  speakerColor?: Color;  // default: "blue"
  textColor?: Color;     // default: "white"
  type?: string;         // freeform tag, e.g. "thought" / "narration"
  sound?: string;        // VO/sfx path, played when the line is entered.
                         //   A node WITH a sound reveals its text WHOLE instead of
                         //   typing it out: a typewriter is paced by glyph count and
                         //   a performance is not, so any line long enough to matter
                         //   finishes typing well before or after the actor does.
                         //   The type blips and the `&h=` hit cues go with it — both
                         //   mark a point in the reveal, and there is none.
                         //   The line then holds for the sound's real length (the
                         //   client measures the file) plus a beat, so it never cuts
                         //   its own voice off.
  typewriter?: boolean;  // override that rule in either direction. `sound` is also
                         //   how a short SFX is authored, so true keeps the reveal on
                         //   a line that has one; false drops it on a line with none.
                         //   Omit for the automatic behaviour above.
  soundDuration?: number;// OPTIONAL pacing hint. Both sides now MEASURE the file
                         //   (ix.subtitles.Analyse, shared, cached), so this is only
                         //   needed for a sound the reader cannot decode. Whichever
                         //   of the two is longer wins: a hint that undersells the
                         //   file must never cut it off.
  typeSound?: string;    // per-glyph typing blip as the line types out (editor offers a
                         //   dropdown of gratua/bank/katanazero/sound_npc_dialogue_*.wav);
                         //   defaults to …/sound_npc_dialogue_generic_01.wav
  speakerPortrait?: string; // portrait material path (parley plate, 540x779)
  portraitFit?: "cover" | "stretch"; // "cover" (default) keeps the image's aspect and
                         //   crops its long axis; "stretch" fills the plate with the
                         //   whole material (the pre-2026-08 behaviour)
  portraitZoom?: number; // crop tighter, 0.25..4 (default 1 = no extra crop)
  portraitX?: number;    // pan the crop, -1..1 across whatever slack the crop leaves
  portraitY?: number;    //   (so the control means the same at every zoom, and can
                         //    never sample off the material)
  speakerModel?: string; // the speaker's model — used by the comlink codec, which
                         //   renders the START node's speaker as a live holo portrait
  gesture?: string;      // sequence name played on the speaking NPC (rootEntity) on enter
  gestureSpeed?: number; // gesture playback rate (default 1)
  gestureLoop?: boolean; // keep the gesture playing instead of one-shot (default false)
  music?: MusicCue;      // gratua_music soundstream cue, fired server-side on node enter (and
                         //   broadcast to every viewer's own stream). Editor: the МУЗЫКА
                         //   section, with composition / section / layer pickers:
                         //   { op: "play" | "blend" | "section" | "layer" | "stop",
                         //     comp?: string,    // composition id  (play / blend)
                         //     section?: string, // section name    (play/blend start, or section op)
                         //     layer?: string,   // stem name       (layer op)
                         //     volume?: number, fade?: number, loop?: boolean,
                         //     onBeat?: boolean, onBar?: boolean }  // beat/bar-align blend & section
  skippable?: boolean;   // per-node override of click-to-skip
  endNode?: boolean;     // marks a terminal line (no next)
  x?: number; y?: number;// editor-only graph coordinates (ignored at runtime)

  // parley extras (all optional, all rendered in the accumulating log)
  regard?: number;       // set the NPC disposition meter (0..100) on entering this node
  voices?: Voice[];      // skill "voice" interjections shown under the line
  fact?: Fact;           // a discovered-fact card shown under the line

  // LINE node: no options. Auto-advances along `next`.
  next?: NodeId;

  // DECISION node: presence of `options` makes it a choice node.
  options?: Option[];

  // lifecycle callbacks (Lua functions)
  onEnter?: (ctx: Ctx, session: Session) => void;
  onExit?:  (ctx: Ctx, session: Session) => void;
}

// A skill "voice" — flavour commentary from one of the four attributes. Colour +
// names are derived from the skill (or authored). A voice can require the
// floor-holder to hold a minimum skill level to "speak".
interface Voice {
  skill?: string;        // registered skill id — fills sk/aur/attr/colour, enables `require`
  sk?: string;           // RU label (overrides the skill's name)
  aur?: string;          // latin caption (overrides the skill's)
  attr?: "fis"|"mot"|"psy"|"int"; // attribute (overrides the skill's)
  res?: "pass"|"fail"|"both"; // pass/fail tag styling. "both" makes ONE voice cover
                         //   both outcomes of the check that entered this node:
                         //   `tx` is the success body, `txFail` the failure one, and
                         //   the tag is resolved server-side before it is networked.
                         //   Reached without a check, "both" shows `tx` untagged.
  tx?: string;           // body text (alias: text); the success body when res = "both"
  txFail?: string;       // res = "both": body used when the check failed (falls back to tx)
  dc?: number;           // d20 SKILL CHECK. With no dc the voice always speaks. With
                         //   one, the floor-holder rolls d20 + their level in the
                         //   skill against it — a natural 20 always speaks, a natural
                         //   1 never does. Rolled ONCE when the node is entered and
                         //   cached on the session: the snapshot is rebroadcast
                         //   several times a second, and a re-roll would make the
                         //   voice flicker in and out of the log.
  require?: { skill: string; level: number }; // hide unless the floor-holder meets it
}

// A discovered-fact card (codex-style key/value rows).
interface Fact {
  title: string;         // RU heading
  aur?: string;          // latin caption
  rows: [string, string][]; // [key, value] pairs
}

interface Option {
  text: Loc;             // REQUIRED. the answer text ("@phrase" is localized)
  next?: NodeId;         // branch target; "defID:nodeId" jumps to another dialogue; omit => ends
  textColor?: Color;     // default: "white"
  speakerColor?: Color;  // default: "blue"
  align?: string;        // option tone for editor/graph colour-coding (light/neutral/dark/aggressive/cautious); passed to DialogueOptionResolved
  role?: string;         // reserved role tag

  // SKILL CHECK option: when this option wins, the floor-holder rolls 2d6 + skill
  // (+ party assists) vs `target`. `next`/`gives`/`effect` are superseded by the
  // check's own ok/fail branch (gives/effect apply only on success).
  check?: Check;

  // data-driven gates (no Lua) — all must pass for the option to be offered
  class?: string;        // only players of this class
  faction?: string;      // only players of this faction
  requires?: {
    flag?: string; noflag?: string;      // persistent character flags
    item?: string; credits?: number;     // has item / at least N credits
    quest?: string;                      // this quest is active
  };
  // data-driven rewards (no Lua) — applied to the roll winner
  gives?: {
    item?: string; itemAmount?: number;
    credits?: number; takeCredits?: number;
    flag?: string; quest?: string;
    vendor?: boolean;  // open the rootEntity's vendor trade window (gratua_vendor)
  };

  // Lua escape hatches (sandboxed: no file/os/RunString/http/sql/...)
  condition?: (ctx: Ctx, session: Session, client: Player) => boolean;
  effect?:    (ctx: Ctx, session: Session, client: Player) => void;
}

// A 2d6 skill check. The attribute, display names, accent colour and difficulty
// label are derived from the skill (in gratua_charclasses) + the target DC, so a
// check is usually just `{ skill, target, to }`. Authored fields override.
interface Check {
  skill: string;         // REQUIRED. registered skill id (ix.skill) — provides attr/names/colour
  target: number;        // REQUIRED. the DC; 2d6 + modifier must reach it
  base?: number;         // flat modifier added to the roller's skill level (default 0)
  assists?: boolean;     // allow other party members to add +2 (same attr) / +1 (else) (default false)
  to: { ok: NodeId; fail: NodeId }; // REQUIRED. branch by outcome (crit 6-6 always ok, botch 1-1 always fail)
  attr?: "fis"|"mot"|"psy"|"int"; sk?: string; aur?: string; diff?: string; color?: Color; // overrides
}

interface GroupConfig {
  radius?: number;          // pull players within this distance (default 256; 0 = explicit only)
  maxParticipants?: number; // cap incl. initiator (default 4)
  restrictToCrew?: boolean; // only pull same-crew players (default false)
  decisionTime?: number;    // seconds before a decision auto-resolves (default 20)
  lineTime?: number;        // fallback seconds for a line if no client acks (default 6)
  resolveTime?: number;     // seconds the roll result shows before advancing (default 3)
  checkTime?: number;       // seconds a skill check waits for the floor-holder to roll (default 25)
  rollMin?: number;         // default 1
  rollMax?: number;         // default 100
}

// Runtime context, shared across the whole session. Not authored directly, but
// read/written by condition/effect/onEnter/onExit.
interface Ctx {
  flags: Record<string, boolean>; // markers set during the conversation
  vars:  Record<string, any>;     // arbitrary values; seedable via data.vars on start
}
```

---

## Semantics

- **Node kind is implicit:** a node with `options` is a **decision** node; without,
  it is a **line** node (plays, then auto-advances along `next`; ends if no `next`).
- **Branching graph:** `start` is the entry. Edges are `node.next` and each
  `option.next`. Terminals are `endNode = true` or any node/option with no `next`.
- **Per-player options:** `condition` is evaluated per participant, so an option
  can be visible to some players and hidden from others.
- **Group resolution (leader-led):** the **floor-holder** (the party's current
  speaker) decides the reply, and that pick is decisive — their `option.effect`
  runs and their line is spoken for everyone, framed by the camera. Everyone else
  may cast a non-binding **advisory lean** (`ixDialogueChoose`), shown to the party
  as pips so the leader can read the room; it never changes the outcome. The
  floor-holder can hand the floor to a teammate (`ixDialogueFloor`) so another
  member leads, including mid-decision.
- **Skill checks (2d6):** if the chosen option has a `check`, the conversation
  enters the **check** phase instead of branching. The **floor-holder** (the
  "speaker" — transferable mid-conversation) rolls `2d6 + their level in
  check.skill + check.base (+ enabled assists)` vs `check.target`. A double-6 is
  always a success, a double-1 always a failure. The result branches to
  `check.to.ok` / `check.to.fail`; on success the option's `gives`/`effect` apply
  to the roller. Each assisting party member adds **+2** if their lead attribute
  matches the check's attribute, else **+1**. Success nudges the disposition
  meter **+6**, failure **−2**. An idle roller auto-rolls (no assists) after
  `checkTime`. Solo conversations are just a party of one (no assists, you roll).
- **Skip:** click-to-skip is honoured only when the node resolves skippable
  (`node.skippable` ?? `def.skippable` ?? `true`). Decision nodes ignore it.
- **Gesture:** when a node is entered, `node.gesture` (a model sequence name) is
  played as a one-shot overlay on the speaking NPC (`session.rootEntity`).
  Gesture names are per-model — the editor offers a curated list plus free text.
  Common Citizen/HL2 names: `g_wave`, `hg_nod_yes`, `hg_headshake`, `g_shrug`,
  `g_armsout`, `g_palm_out_l`, `g_puncuate`, `g_look`.

## Session API (for Lua hooks)
Hooks get `(ctx, session, client)` (onEnter/onExit have no client — use
`session:GetInitiator()`). Prefer these over raw entity/quest calls; each no-ops
if the backing system is missing:
- flags: `session:SetFlag(c,key[,val])`, `session:GetFlag/HasFlag(c,key)` (persist on the character)
- economy/items: `session:GiveItem(c,id[,n])`, `session:GiveCredits/TakeCredits/HasCredits(c,n)`
- checks: `session:HasFaction(c,name)`, `session:HasClass(c,name)`
- quests: `session:StartQuest(c,id)`, `session:AdvanceQuest(c)`, `session:AddQuestProgress(c,n)`
- misc: `session:Notify(c,text)`

For most cases use the data-driven `requires`/`gives`/`class`/`faction` instead — no Lua.

## Hooks (for schema integration)
- `DialogueOptionResolved(session, winner, option, optionIndex)`
- `DialogueRollBonus(client, session)` → number added to that player's group roll
- `DialogueCheckResolved(session, roller, option, result, check)` — after a 2d6
  check; `result = { d1, d2, sum, total, crit, botch, ok }`
- `DialogueEnded(session, bForced)`

## Localization
Any display string (`speaker` / `text` / option `text`) starting with `@` is
resolved per-client through Helix `L()` (e.g. `text = "@vergo_greet"`).

## Runtime-only (for editor awareness, not authored)
- Session **phase**: `"line"` | `"decision"` | `"check"` | `"resolve"` | `"closed"`.
- **regard**: NPC disposition 0..100 (def `regard` seeds it; nodes set it; checks nudge it).
- **history**: list of `{ node, option, by (SteamID64), roll }` (check entries also carry `{ check, ok }`).

## Editor notes
- Everything except `condition` / `effect` / `onEnter` / `onExit` is plain data
  (string / number / bool) and fully visual-editable. Those four are **Lua
  functions** — represent them as code blocks or a constrained rule builder.
- Treat each node as a graph vertex and each `next` / `option.next` as a directed
  edge for a node-graph layout.

### The editor

`/DialogueEditor` is a four-region window built on the node graph:

| Region | What it is |
| --- | --- |
| command bar | what is open, and what you can do to it |
| left rail | the dialogue browser and the node list, switchable, with one search over both |
| canvas | node cards and their wires |
| right rail | the inspector — collapsible groups, one 30px row per value |

**Every value with a registry behind it opens a browser, not a blank string.**
Skills, classes, factions, items, quests, gestures, models, portraits, sounds,
music compositions/sections/layers, colours, tones and node targets are all
searchable lists (`editor/cl_catalog.lua`); a jump to another dialogue is offered
already in `defID:nodeID` form. Free text stays available on every browser for a
value the client cannot see. Numbers scrub on drag and type on a click; booleans
are toggles; colours are swatches.

The editor remembers the dialogue **and the node** you last had open (a cookie),
so reopening lands where you left off.

**RU / EN.** The command bar carries a `RU`/`EN` switch; every translatable row
edits the half for the language it names and shows which one it is showing, in
green when both halves are filled and amber when only one is. Typing in one
language never touches the other. A value with one language stays a plain string
— it only becomes `{ru, en}` when a second half is actually authored.

**The portrait rides the voice.** When a line plays, the speaker's name, the
pulsing tag and the LIVE CONTACT caption move with the speech envelope measured
from the `.wav` by `ix.subtitles.Analyse` — the same analysis the server times
its beats against, so the plate and the pacing can never disagree. A sound the
envelope reader cannot decode (an mp3, a soundscript) falls back to the
typewriter's own progress; a silent line settles to a slow idle ripple. The
reaction is deliberately small on the name — one reference pixel of lift and the
rest in the glow — because a nameplate that visibly bounces reads as a bug.

**Every row describes itself.** A field is declared with ONE identifier and
resolves both halves of its text from it — `{key = "speaker"}` becomes the label
`L("dlgfSpeaker")` and the hover description `L("dlgfSpeakerD")` — so a row
cannot end up with a translated label and an untranslated tooltip. Groups carry a
description too. A row with no description installs no tooltip at all.

Both languages live in `languages/sh_english.lua` and `sh_russian.lua`, declared
as a global `LANGUAGE` table: Helix names the language from the FILENAME and
calls `ix.lang.AddTable` itself (`sh_language.lua:52`), so the file never says
which language it is. `tools/check_dialogue_l10n.py` fails the build if the two
tables stop matching key-for-key, if a `dlg*` key is looked up but defined
nowhere, or if a Cyrillic display literal reappears inline.

Files: `editor/cl_ops.lua` (design core) → `cl_widgets.lua` (field / grid / row /
button / portrait plate) → `cl_browser.lua` + `cl_catalog.lua` → `cl_markup.lua`
→ `cl_card.lua` (card + canvas) → `cl_inspector.lua` → `cl_editor.lua` (shell).
They are included by hand from `sh_plugin.lua`, in that order. Covered headless
by `verify.sh dlgeditor`.

### Writing markup in `/DialogueEditor`
You never have to memorise the `&`-codes. In any body-text field (node `text`,
each option's `text`, and both skill-voice bodies):

- **Type `&`** — the code picker opens at the caret, filtered as you keep typing,
  every row tinted with the colour or category it produces. Picking one consumes
  the `&` you typed. The **`& разметка`** button on the field's label row does the
  same thing with the mouse. (Right-click stays the engine's Cut/Copy/Paste menu —
  it has no Lua hook, so overriding it would cost you Paste.)
- Colours and effects insert as a **wrapped pair** with the caret parked inside
  (`&r|&e`), so you type straight into the span. `&h=`/`&s=` markers insert bare,
  since they are points rather than spans.
- A **live preview** under the field renders the line through the same code the
  parley window uses — what you see is what plays, effects animating and all.
  Click it to replay the typewriter.
- Under the preview, a **legend** names every code the line actually uses
  (`&y жёлтый · &8 кивок`), and a lint line flags unclosed spans, unknown codes
  and unknown sound names as you type.

The catalogue lives in `libs/sh_markup.lua` (`ix.dialogues.MARKUP`) and is the
single source the parser, the picker and the legend all read — adding a code
there makes it available everywhere at once.

## Client UI — the parley window
The conversation is shown by the **parley** derma (`ixParley`), a Disco-Elysium-
style group window built on the `ix.gratua` toolkit (transparent, so the cinematic
camera renders behind it). It is server-mirrored — every panel reads the snapshot,
all authority is server-side.

| File | Role |
| --- | --- |
| `libs/cl_parley_util.lua` | colour/odds/regard/utf8 helpers (loaded before the derma) |
| `derma/cl_parley.lua` | the `ixParley` window: layout, snapshot→UI, log flow, VO, camera hand-off, vote/floor/skip |
| `derma/cl_parley_log.lua` | `ixParleyEntry` — the speaker / you / voice / fact / system log entries |
| `derma/cl_parley_deck.lua` | `ixParleyDeck` + `ixParleyChoice` — choice deck, vote pips, auto-resolve timer |
| `derma/cl_parley_roll.lua` | `ixParleyRoll` — the 2d6 overlay: dice, live odds, assist toggles, result |
| `derma/cl_parley_roster.lua` | portrait, war-party roster (floor transfer), regard meter, world-view frame |

Net flow (`netstream`): S→C `ixDialogueStart` opens the window; `ixDialogueUpdate`
(snapshot) drives `RefreshFromDialogue`; `ixDialogueResolve` (d100 vote) →
`OnResolve`; `ixDialogueRollResult` (2d6) → `OnRollResult`; `ixDialogueRemoved`
closes it. C→S `ixDialogueChoose` (vote), `ixDialogueReady`/`ixDialogueSkip`
(lines), `ixDialogueRoll` (commit a check with chosen assists),
`ixDialogueCancelCheck` (floor-holder backs out of an un-rolled check → re-decide),
`ixDialogueFloor` (hand the floor to a teammate). The window registers as
`ix.gui.dialogueWindow`.

---

## Minimal example

```lua
ix.dialogues:Register("example", {
    start = "n1",
    skippable = true,
    group = { radius = 320, maxParticipants = 4, decisionTime = 20 },
    nodes = {
        n1 = {
            speaker = "GUIDE", text = "We ready?",
            speakerColor = "yellow", textColor = "white",
            next = "n2",
        },
        n2 = {
            speaker = "GUIDE", text = "Your call.",
            skippable = false, -- force this line to play out
            options = {
                { text = "Go loud.", align = "aggressive", next = "n_loud" },
                {
                    text = "Stay quiet.", next = "n_quiet",
                    condition = function(ctx, session, client) return ctx.flags.stealthUnlocked end,
                    effect = function(ctx, session, client) ctx.flags.choseQuiet = true end,
                },
            },
        },
        n_loud  = { speaker = "GUIDE", text = "Loud it is.",   endNode = true },
        n_quiet = { speaker = "GUIDE", text = "Quietly then.", endNode = true },
    },
})
```

## Skill-check example

```lua
ix.dialogues:Register("checkdemo", {
    start = "n1",
    regard = 20,                          -- seed the disposition meter
    group = { radius = 320, checkTime = 25 },
    nodes = {
        n1 = {
            speaker = "MALDOROR", speakerColor = "red",
            text = "This cage held something. Look, if you dare.",
            voices = {                    -- skill "voices" shown under the line
                { skill = "shivers", res = "pass", tx = "The air is dead. Something was kept here a long, long time." },
            },
            fact = {                      -- a discovered-fact card
                title = "THE HAND", aur = "REDACTED",
                rows = { {"STATUS", "ERASED"}, {"FOUNDED", "PRE-RECORD"} },
            },
            options = {
                { text = "Who are you?", next = "n_who" },
                {
                    text = "[PERCEPTION] Inspect the cage.",
                    -- attribute, names, colour + difficulty come from the skill + DC
                    check = { skill = "perception", target = 8, base = 2, to = { ok = "n_ok", fail = "n_fail" } },
                },
                {
                    text = "[SUGGESTION] Give me a weapon against him.",
                    gives = { flag = "knows_sora_vell" },   -- applied to the roller on success only
                    check = { skill = "suggestion", target = 12, base = 3, assists = true,
                              to = { ok = "n_ok", fail = "n_fail" } },
                },
            },
        },
        n_who  = { speaker = "MALDOROR", text = "Maldoror. I founded the Hand.", endNode = true },
        n_ok   = { speaker = "MALDOROR", regard = 64, text = "A good eye.", endNode = true },
        n_fail = { speaker = "MALDOROR", text = "Don't bother. It keeps its secrets.", endNode = true },
    },
})
```
