# Gra'tua Subtitles

One caption stack for the whole schema. Bottom-centre, small, inline speaker name, and
timed against the audio it belongs to rather than against a character count.

Replaces the old `ixCinematicSubtitles` panel, `client:PlaySubtitles`, and the
`{text, m, s}` cue format — none of which survive.

## Quick use

```lua
-- anywhere on the client
ix.subtitles.Add{text = "We are not alone down here.", speaker = "Shysa"}

-- timed against a voice line: the caption splits and types with the delivery
ix.subtitles.Add{text = "I know why you came. Perhaps I owe you an explanation.",
	speaker = "Maldoror", sound = "scenes/maldoror/les chants/va/explanationinreturn.wav"}

-- from the server, to one player
client:AddSubtitle{text = "Contact, bearing two-seven-zero.", speaker = "Comlink"}

-- from the server, to whoever is close enough to hear it
ent:Subtitle("Hold this position.", {sound = "vo/hold_position.wav", range = 900})

-- inside a CScene: caption, play, and hold the scene until the line ends
cscene:Say("A heart of honour and steel.", "scenes/maldoror/va/heartofhonor.wav")
```

## Entry fields

| field     | meaning |
| --------- | ------- |
| `text`    | The caption. Supports the `&` markup below. |
| `phrase`  | A phrase key instead of literal text, resolved with `L()` **on the reader's client** — two players on different languages read the same line in their own. Prefer this over `text` for anything shipped. |
| `speakerPhrase` | Same, for the speaker label. |
| `blocks`  | `{{text = ..., at = seconds}, ...}` — an authored split that overrides the automatic one. |
| `speaker` | Drawn inline as `NAME:` in Gra'tua red, uppercased. Omit for an unattributed line. |
| `speakerColor` | Optional `{r, g, b}` override for the speaker name only. |
| `sound`   | The voice line to time against. **Not played** — pass `bEmit` on `ENTITY:Subtitle` if this call should own the audio too. |
| `dur`     | Explicit length in seconds. Only consulted when there is no audio. |
| `at`      | Delay before the caption appears. |
| `colour`  | `{r, g, b}` base colour for the whole caption. |
| `bSplit`  | `false` keeps a multi-sentence caption whole instead of dealing it across the speech. |
| `source`  | Groups captions so `ix.subtitles.Clear(source)` can take them back. |

## Markup

The same dialect the dialogue editor teaches, cut down to colour:

`&r` red · `&x` scarlet · `&w` white · `&k` black · `&d` grey · `&f` faint · `&b` blue ·
`&c` cyan · `&g` green · `&y` yellow · `&a` amber · `&o` orange · `&p` purple ·
`&e` end span · `&n` line break · `&&` a literal ampersand.

**Every code swallows one following space**, so `&r warning` reads cleanly in source.
That means `&r red&e rest` renders as `redrest` — write `&r red &e rest`. This matches
`ix.dialogues` exactly, so a line copied between the two renders identically.

## How the timing works

With a `sound`, the client reads the file itself — chunk-walked RIFF header for an exact
duration, then a decimated RMS scan at 30 Hz for a speech/silence envelope:

- **Duration** comes from `data` size over `byteRate`. Verified byte-exact against an
  independent decoder on all 334 wavs shipped with this game, and against `SoundDuration`
  in the live client. Unlike `SoundDuration` it never answers 0 for an uncached file.
- **Splitting** — a Schmitt trigger (speech starts above `GATE`, stops only below the
  lower `RELEASE`, with the attack walked back to where the voice began) marks talking;
  silences of 0.32 s or more separate breath groups.
- **Allocation** — everything is computed in **speech time**, the file with its silences
  removed, because that is the coordinate the words live in. Each block gets the share of
  the *talking* its glyph count predicts against the file's own articulation rate, and the
  cut is then nudged on to a real pause when one is within reach — a caption change during
  a breath is invisible, one mid-word is not. There is no separate path for "more captions
  than breath groups": a cut simply lands inside a segment when that is where the words run
  out. Measured over the eight Darver broadcasts: **mean share error 0.40 s**, and 28 of 30
  captions start on a real pause.
- A fragment under `MIN_BLOCK` folds forward into the line that follows it — "He-he." on
  its own makes the reader wait out a chuckle. A block whose slot runs past `MAX_SECONDS`
  is then cut at a clause boundary and redistributed, because a sentence is long in *time*
  because of the delivery, not its length. Each clause mark carries its own floor: a colon
  may leave "Quick heads up:" behind, a comma may not leave "To celebrate,".

Envelope resolution is 30 Hz: 50 Hz was measured at 2x the cost for 13 ms of extra
edge precision, well inside a single frame. Cost is ~2.5 ms mean and ~9 ms for a
62-second file, cached per path including the
negative answer. `ix.subtitles.Prefetch(path)` warms it ahead of a scene.

Without a `sound`, length comes from `glyphs / READ_CPS` plus a beat per full stop,
clamped to `[MIN_READ, MAX_READ]`.

## Two ways in

- **`Add`** — an event. A line was spoken; it runs its course and expires.
- **`Sync(source, list)`** — a state. The caller re-states what it wants every frame and
  the stack diffs. Used where captions are a function of a playhead rather than an event,
  so scrubbing backwards takes them back instead of stacking duplicates.

## Cinematic timeline captions

Timeline `subtitle` clips stay a pure function of `(document, time)` — the artist owns
*when* and *how long*, and nothing here may move an authored clip. This plugin supplies
the look. Editor, monitor and runtime all reach the same painter, so a caption composed
against in the editor is the caption that plays.

## Files

- `libs/sh_markup.lua` — the `&` parser and the run-aware wrapper.
- `libs/sh_wav.lua` — RIFF chunk walk, envelope, speech segmentation.
- `libs/sh_subtitles.lua` — the cue model: splitting, durations, alpha.
- `libs/sh_analyse.lua` — `file.Open` and the per-path cache. Shared: the server times
  scene beats off the same reading the client draws with.
- `libs/cl_stack.lua` — the live stack, `Add` / `Sync` / `Clear`, net receivers.
- `libs/sv_subtitles.lua` — `Broadcast`, and who is close enough to hear a line.
- `meta/` — `PLAYER:AddSubtitle`, `PLAYER:ClearSubtitles`, `ENTITY:Subtitle`.
- `derma/cl_gratua_subtitles.lua` — the painter and the stack panel.

`sh_markup.lua`, `sh_wav.lua` and `sh_subtitles.lua` hold every decision that affects how
a caption reads and are covered headlessly by `verify.sh subtitles` (98 assertions). The
rest needs a running game — `file.Open`, `CurTime`, `netstream`, the theme — and was
verified live against the game on the dev box: RIFF durations matched `SoundDuration`
exactly on every file tried, analysis cost 1.5–9.4 ms, and a three-sentence caption dealt
itself across a real file's speech at 0.00 / 1.40 / 2.42 s.
