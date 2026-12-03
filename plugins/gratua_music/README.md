# Gra'tua Music — Soundstream

A layered, beat-synced music orchestration system. Each **client owns** its
Soundstream and renders the audio locally (sample-accurate, via
`IGModAudioChannel`); the **server orchestrates** every client over the network,
can override them, and resyncs late joiners mid-track.

## Mental model

1. **Stream** — the player/conductor object. `ix.music.Soundstream` is the
   default `"main"` stream and exists on **both realms**.
   - Call a method **on the server** → it drives **every client** (or a subset).
   - Call it **on the client** → it affects **that client only**.
2. **Composition** — a named piece of music: one or more **layers** (stems) plus
   metadata (`bpm`, `loop`, `sections`). Register these once.
3. **Client renders, server orchestrates.** Audio plays on each client; the
   server only sends commands.

## 1. Register your music (in a shared `sh_` file)

Registration must run on **both realms** (the client needs the file paths, the
server needs the metadata), so register from a shared file.

```lua
ix.music:RegisterComposition("battle_theme", {
    bpm         = 140,          -- REQUIRED for beat/bar-aligned switches
    beatsPerBar = 4,            -- default 4
    beatOffset  = 0,            -- silent lead-in before beat 1 (seconds)
    volume      = 1,            -- master multiplier for the whole piece
    loop        = true,         -- loop the whole piece (or the active region)
    loopCrossfade = 0,          -- seconds; >0 crossfades the loop seam (below)

    layers = {                  -- stems: mixed independently, kept in sync
        {name = "drums", path = "gratua_music/battle/drums.ogg"},
        {name = "bass",  path = "gratua_music/battle/bass.ogg"},
        {name = "lead",  path = "gratua_music/battle/lead.ogg", volume = 0}, -- starts silent
    },

    sections = {                -- named regions, in SECONDS
        verse  = {start = 0,    finish = 16.0, loop = true}, -- 0s .. 16s
        chorus = {start = 16.0, finish = 33.5, loop = true, loopCrossfade = 1.5}, -- per-section
    },

    lyrics = { {minute = 0, second = 4, text = "..."} }, -- optional overlay
})
```

Legacy one-file songs still work (single-layer composition keyed by its path):

```lua
ix.music:CreateSong("gratua_music/reaps/....wav", { {minute = 1, second = 6, text = "..."} })
```

## 2. Method reference

`stream` = `ix.music.Soundstream`. On the **server**, every method takes an
optional **last** `recipients` argument (a `Player` or table of players;
**defaults to everyone**). On the **client**, the same methods exist without
`recipients` and act locally.

| Method | What it does |
|---|---|
| `stream:Play(id, opts)` | Start a composition, replacing current music (hard replace unless `opts.fade`/`crossfade`). `opts.loopCrossfade` (alias `loopFade`) crossfades its loop seam. |
| `stream:BlendTo(id, opts)` | **Crossfade** to another composition; `opts.onBar`/`onBeat` aligns it to the grid. |
| `stream:Stop(fade)` | Fade everything out and clear the playlist. |
| `stream:SetLayerVolume(name, vol, fade)` | Fade one **stem** in/out. |
| `stream:QueueSection(name, opts)` | Switch to a named section. **Default: at the current section's loop end** (seamless cut). `opts.fade`/`fadeIn`/`fadeOut` **crossfades** between the sections instead; `opts.onBar`/`onBeat` quantise the *timing* to the grid; `opts.immediate` switches now. |
| `stream:SetPlaylist(list, opts)` | Set a playlist; auto-advances with crossfade. |
| `stream:Enqueue(entry)` / `stream:Next()` | Append to / skip within the playlist. |
| `stream:Override(id, opts)` | **Server only.** Authoritative hard cut — ignores client state. |
| `stream:SetMasterVolume(v)` | **Server only.** Master gain (clients can set `stream.masterVolume` locally). |
| `stream:PlaySound(...)` / `stream:StopSound(fade)` | **Server only, legacy.** Unchanged signatures. |

**Client-side queries:** `stream:IsPlaying()`, `stream:GetTime()`,
`stream:GetLength()` (the current voice's end — its section's `finish`, else the
track length; `0` while it is still loading), `stream:GetComposition()`,
`stream:GetSection()`, plus
`stream:SetLoopRegion(startSec, endSec)`.

### `opts` cheatsheet

- Shared: `fadeIn`, `volume`, `loop` (override the comp default), `section`,
  `startTime` (start offset, seconds), `layers = {drums = 1, lead = 0}` (override
  starting stem volumes), `loopCrossfade` (alias `loopFade`) — crossfade this
  voice's loop seam (seconds).
- `Play` extras: `fade` (crossfade from the current track = `fadeIn` + `crossfade`),
  `fadeIn`, `crossfade` (fade the old one out over N s), `bImmediate` (instant cut).
- `Play(path, opts)` with `opts.bFile = true` treats the value as a mounted file
  under `sound/`, not a composition ID. It supports `fadeIn`, `crossfade`,
  `volume`, `loop` and `startTime`. The client keeps its current track until
  the file loads successfully and does not add the file to the music catalogue.
- `BlendTo` extras: `fade` (both directions, default 2), `fadeOut`, `onBeat`, `onBar`.
- `QueueSection`: default = at the current section's loop end; `fade`/`fadeIn`/
  `fadeOut` crossfades the *transition* between the sections (independent of the
  new section's loop seam, which uses its own `loopCrossfade`); `onBeat`/`onBar`
  quantise the *timing* to the grid; `immediate` switches now. (`onBar`/`onBeat`
  only feel musical if section lengths are whole bars/beats of the `bpm`.)
- Playlist `opts`: `loop`, `crossfade`, `autoStart`. Entries are `"id"` strings or
  `{id = "x", opts = {...}, blend = false}`.

## 3. Recipes (run on the server unless noted)

```lua
-- Simple looped ambient, fading in for everyone
ix.music.Soundstream:Play("ambient_calm", {fadeIn = 3})

-- Dynamic intensity with stems
ix.music.Soundstream:Play("battle_theme")           -- lead starts silent
ix.music.Soundstream:SetLayerVolume("lead", 1, 4)   -- swell the lead in over 4s
ix.music.Soundstream:SetLayerVolume("drums", 0, 6)  -- drop drums out over 6s

-- Looped verse -> looped chorus. With no timing option the switch waits for the
-- current section to finish its loop, so it is seamless regardless of tempo:
ix.music.Soundstream:Play("battle_theme", {section = "verse"})
ix.music.Soundstream:QueueSection("chorus")
-- ...crossfade the transition between sections (verse fades out as chorus fades
-- in). this does NOT set the chorus loop seam -- give the chorus its own
-- loopCrossfade for that:
ix.music.Soundstream:QueueSection("chorus", {fade = 3})
-- ...or quantise the timing to the tempo grid for a quicker, gameplay-reactive
-- switch (needs bpm AND sections whose lengths are whole bars, or it lands off-beat):
ix.music.Soundstream:QueueSection("chorus", {onBar = true})

-- Seamless blend between two compositions on the next bar
ix.music.Soundstream:BlendTo("calm_theme", {onBar = true, fade = 4})

-- Playlist with crossfade, looping
ix.music.Soundstream:SetPlaylist({"track_a", "track_b", "track_c"}, {loop = true, crossfade = 3})
ix.music.Soundstream:Next() -- skip on demand

-- Target specific players
ix.music.Soundstream:Play("boss_theme", {fadeIn = 2}, somePlayer)          -- one
ix.music.Soundstream:Play("boss_theme", {fadeIn = 2}, team.GetPlayers(2))  -- a table

-- Force a cut regardless of client state, then stop
ix.music.Soundstream:Override("emergency_alarm")
ix.music.Soundstream:Stop(2) -- fade out over 2s
```

A second, independent stream — create it on **both realms** in a shared file:

```lua
local ambient = ix.music.CreateStream("ambient")
ambient:Play("wind_loop", {fadeIn = 5}) -- on the server
```

## 4. Asset & tempo rules

- **Paths**: register **without** the `sound/` prefix. A file at
  `…/sound/gratua_music/x.ogg` → `path = "gratua_music/x.ogg"`.
- **Format**: use **.ogg / .mp3** for anything that loops, seeks, or has stems —
  those load with `noblock` (fully buffered → memory cost). Plain one-shot single
  tracks block-stream and start instantly.
- **Stems must match**: all layers of a composition should be the **same length
  and start-aligned** — they are synced to layer #1 and drift-corrected each frame.
- **Loop crossfade (for imperfect loops)**: by default a looping section/region
  wraps with a sample-accurate hard cut (gapless when the loop point is clean).
  For loops *without* a clean point, set `loopCrossfade` (seconds) on the
  composition or a section — the voice is **double-buffered** (a 2nd channel per
  layer) and the loop tail crossfades into a fresh head, with no reload. A
  `QueueSection` `fade` also becomes the new section's loop-seam crossfade. Costs
  2× channels for that voice while it loops, so enable it only where you need it.
- **Everything is in seconds**: `sections` `start`/`finish`, `loopStart`/`loopEnd`,
  `beatOffset` and `startTime` are all seconds — they map straight onto the audio
  channel's playback time. They are **not** beats.
- **Beat features need `bpm`**: `onBeat` / `onBar` / beat-aligned `QueueSection`
  only align if the composition has a `bpm` (add `beatOffset` for a silent intro).
  `bpm` only decides *when* a queued switch fires; it never changes what the
  second-based section boundaries mean. Without `bpm`, those calls happen immediately.
- **Late joiners** are handled automatically — a fresh client requests the current
  state on spawn and the server drops it in mid-track.
- The example paths above are **illustrative** — point them at real files in your
  `sound/` content.

## 5. Engine internals (contracts from the implementation)

- `voices` is ordered oldest → newest; the "current" music is the **newest
  voice not fading out** (`_FrontVoice`), and layer #1 of a voice is its
  timing reference (`_LeadChannel`).
- Channels quieter than `SILENCE_EPSILON` (0.001) while fading out are
  considered silent and freed; stem drift beyond `DRIFT_THRESHOLD` (0.05s)
  triggers a hard resync to the lead channel.
- The server conductor drives clients over the `ixSoundstream` net channel;
  late joiners request state via `ixSoundstreamRequest` (throttled to one
  resync per 5s per client server-side).
- An explicit `startTime` (e.g. a late-join resync) wins over a section's own
  entry point, so players drop in mid-section.

## 6. Backwards compatibility

`gratua_cinematictools` (the `soundstreamSwitch` / `bSoundstreamFade` /
`soundstreamDuration` / `soundstreamVolume` / `soundstreamFadeTime` shot fields)
keeps working **unchanged** — it rides on the legacy server-side
`PlaySound`/`StopSound` API, which now drives the client engine under the hood.

## 6b. Self-repair

Two music failures are silent and last the whole session:

- **The director definition never arrived.** `director.active` is filled by one
  `ixMusicActive` reply to a single `ixMusicRequest` sent on `InitPostEntity`. That reply
  rides one Helix hook chain, and any upstream plugin returning non-nil aborts the rest of
  it — so a client can lose it and simply never hear music, with nothing logged.
- **A voice whose channels have all died.** `IsPlaying()` returns true because the voice
  still exists, so the director believes music is playing and never re-establishes it,
  while every channel behind it is invalid.

`timer.Create("ixMusicRepair", REPAIR_INTERVAL, 0, ...)` handles both, client-side only and
an order of magnitude slower than the director's own 0.35 s tick.

`ix.music.ShouldResync` gates the re-ask on `director.replied` rather than on
`director.active` being nil — **"no active definition" is a legitimate answer** and must
not be retried forever. Retries back off (`RESYNC_DELAY` doubling to a cap) and stop after
`RESYNC_MAX`, so a server that genuinely never answers is not pestered for the session.
That is the only part of self-repair that touches the server at all: at most six tiny
netstream messages per client, and only when a reply was actually lost.

`SOUNDSTREAM:Repair()` frees any ready, non-stopping voice with no valid channel left, so
the director re-establishes on its next tick. The same sweep re-links
`ix.music.Soundstream` if a Lua refresh left it pointing at a stream the driver no longer
iterates.

**Measured cost** on the live client: **0.0001 ms** per call. It does nothing when healthy.

## 7. Passive dynamic music — the director

When **nothing scripted is playing**, a per-player **director** takes over and
plays reactive background music that escalates **ambient → tense → combat** and
back down. It is the default/passive behaviour of the `"main"` stream.

**Where it runs.** The director evaluates and renders **entirely on the client**
(each player reacts to their own surroundings and their own damage — the server
is not burdened with scanning or per-player orchestration). The **server** owns
only the data: it persists playlists in SQL and tells each client which playlist
is active for the map. Curation happens client-side; the server never trusts the
client for anything but its own local music.

**A playlist** is a named, reactive profile with three tiers. Each tier holds a
pool of **targets**; a target is one **composition id _or_ a raw sound file
path** (a bare path auto-registers as a single-layer track), optionally pinned to
a `section` and/or a stem mix:

```
playlist "desert" {
  tiers = {
    ambient = { {comp = "desert_calm", section = "intro", layers = {drums = 0}} },
    tense   = { {comp = "desert_calm", section = "bridge"} },   -- same comp -> seamless QueueSection
    combat  = { {comp = "battle_theme", section = "chorus"} },  -- different comp -> BlendTo crossfade
  }
  tuning = { tenseRadius, combatRadius, tenseHold, combatHold, blend, fadeIn }
}
```

A tier with several targets is a **pool**, walked round-robin. A target's **loop**
toggle decides how long it holds the tier:

- **loop on** (default) — the track repeats until the tier changes. The pool
  advances one step each time the tier is re-entered.
- **loop off** — the track plays through **once**, then the pool advances to the
  next target. The handover starts `blend` seconds before the end (halved for a
  track shorter than twice the blend), so the next one **crossfades** in rather
  than following a gap. So a run of ambient tracks that should play one after
  another wants loop **off** on each of them.

Same-composition tiers switch **in place on the next beat** (`QueueSection` with
`onBeat`, no reload — or immediately if the composition has no `bpm`) so an
escalation lands musically instead of waiting for the current section's loop end;
the stem mix (`SetLayerVolume`, every layer driven to its target) and the track
`volume` (`SetVoiceVolume`) both fade over `blend`. Different-composition tiers
**crossfade** (`BlendTo`).

If the decided tier has **no targets**, the director falls back down
combat → tense → ambient to the nearest tier that has one (so a playlist can
define only ambient + combat); if none do, it stops. It only switches sections
in place while the stream is genuinely playing that composition, and re-starts
cleanly otherwise, so activating or switching a playlist always (re)establishes.

**Loop seams.** A looping track (section or whole file) can crossfade its own
seam instead of hard-cutting. Set a track's **loop crossfade** (seconds) — the
per-target row in the editor, or a section's `loopCrossfade` in the composition
definition — and the engine double-buffers that voice: the tail crossfades into a
fresh head with an **equal-power** curve (constant level across the seam). When
any target in the active playlist uses a loop crossfade, the second buffer is
allocated up front so beat-aligned in-place section switches seam correctly too.

**Escalation (per player).** Every ~0.35 s the client:

- scans `ents.FindInSphere(tenseRadius)` for **threats** — non-ambient Gra'tua
  nextbots (`isGratuaNextbot`) and standard `npc_*`. Any
  threat → **tense**.
- treats **combat** as: your own health dropped (you were damaged), or you are
  firing with a threat inside `combatRadius`.
- holds each tier for `tenseHold` / `combatHold` seconds so it decays smoothly
  instead of flickering, then falls back down.

**Map resolution.** The active playlist for a map is chosen in order: the GM's
**selection** for this map → a playlist flagged **default for this map** → the
single **global default** → otherwise **silent**.

**Editing in-game** (admin, CAMI privilege `Helix - Manage Music`). The editor is
built on the `!gratua_interface_newuitoolkit` widgets (`ixGratuaForm` fields,
`ix.gratua.editor.Confirm`/`Prompt` dialogs) — not stock Derma:

- `/MusicDirector` — open the playlist curation editor.
- `/MusicActivate <id>` — set the active playlist for the current map (no id
  clears the override and falls back to the map/global default).
- `/MusicList` — list stored playlists and what is active here.

**Persistence.** Playlists live in `ix_music_playlists`; per-map GM selections in
`ix_music_mapsel`. Both load on `DatabaseConnected`. Nothing is seeded — the
director starts **empty and silent** until a GM creates a playlist and either
flags it a default or activates it for the map.

**Yielding to scripted music.** **Any** stream call the director did not make
itself marks the client stream **manually owned** — a server command over the
`ixSoundstream` channel (cinematics, events, dialogues) *and* a client-local
`:Play`/`:BlendTo`/`:QueueSection`/`:SetLayerVolume`/`:SetVoiceVolume`/`:Stop`.
The director stands down while that music plays (`stream:IsManualActive()`) and
never clears a claim it does not own, so it cannot fight a scene's mix.

A manual `:Stop(fade)` **keeps** the claim for the length of the fade, so the
director cannot start ambient music on top of a scene fading its own music out;
once the fade completes (or the manual track ends on its own) the director
re-establishes the reactive track. The whole system can be toggled with the
`musicDirector` config.

**Interruption recovery (`stopsound`).** The `stopsound` console command stops
every `IGModAudioChannel` — measured: the channel stays **valid** and keeps its
`GetTime()`, it just goes to `GMOD_CHANNEL_STOPPED`. A stopped channel is
therefore **not** treated as a finished track: `ix.music.ClassifyPlayback` compares
the playback position against the track end, and anything stopped more than
`RESUME_MARGIN` (0.25 s) short of it is an **interruption** — the voice is kept and
its channels are re-`Play()`ed, resuming at the exact timecode they stopped at
(retried at most every 0.25 s). Only a channel that actually reached its end is
freed. Without this, one `stopsound` destroyed the voice mid-track and the
director rotated on to the next target from zero.
```
