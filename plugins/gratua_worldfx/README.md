# Gra'tua World FX (`gratua_worldfx`)

Placeable, persistent, admin-editable **soundscape** and **particle** emitters. They
survive map restarts through `ix.saveEnts`, are addressed by name or tag, and can be
switched on and off from the events node graph and from cinematic actions.

Design doc: `docs/worldfx/PLAN.md`. Headless suite: `verify.sh worldfx` (262 assertions).

## Why the folder is `worldfx` but the API is `ix.ambient`

Helix loads plugin folders **alphabetically**, and this plugin calls
`ix.event.RegisterNode` and `ix.cinematic.RegisterAction` at load time. A folder named
`gratua_ambience` would sort before `gratua_cinematictools` and `gratua_events` and index
a nil table. `gratua_worldfx` sorts after every dependency.

The API stays `ix.ambient` because one addressing space covers both entity classes:
`ix.ambient.SetActive("club_speakers_a", false)` works whether that name belongs to a
soundscape or a particle system.

## The moving parts

| Piece | Where | What it is |
| --- | --- | --- |
| gain maths | `libs/sh_falloff.lua` | **pure**: smoothstep falloff, region-edge distance, occlusion, scatter scheduling, the queue's shuffle bag + handoff |
| schema + trust boundary | `libs/sh_ambient.lua` | preset registry, merge, and every sanitiser |
| the config metaobject | `meta/sh_ambient.lua` | `ix.meta.ambient` — per-instance defaults and every derivation off a config |
| the emitter entity base | `entities/entities/ix_ambient_base.lua` | every per-emitter method — apply, sync, save, toggle, remove. `ix_ambient_sound` / `ix_ambient_particle` derive from it and declare only `ixAmbientKind` + `ixDefaultName` |
| the one global predicate | `meta/sh_entity.lua` | `ENTITY:IsAmbientEmitter()` — the only method that belongs on *every* entity, because a trace result can be anything |
| server core | `libs/sv_ambient.lua` | name index, registry sweeps, toggle dispatch, saveEnts |
| editor plumbing | `libs/sv_editor.lua` | validated netstream receivers — every one re-checks CAMI |
| preset store | `libs/sv_presets.lua` | `ix.data`-backed presets that override same-id Lua ones |
| client orchestrator | `client/cl_ambient.lua` | config mirror, gain tick, ESP registration |
| audio | `audio/cl_channel.lua`, `cl_soundscape.lua` | channel pool; the three generators (beds, queue, scatter) |
| particles | `fx/cl_particle.lua` | `CreateParticleSystem` + control points + LOD |
| entities | `entities/entities/` | `ix_ambient_sound`, `ix_ambient_particle` |
| editor | `derma/cl_ambient_editor.lua` | `ixGratuaForm` drawer |
| integration | `integration/` | the events node and the cinematic action |

**`libs/` auto-loads alphabetically**, so nothing in it may reference another `libs` file
at load time. Helix never auto-loads `meta/` at all, so everything with an ordering
requirement is included by hand from `sh_plugin.lua`, `meta` first:
`meta` → `presets` → `audio` → `fx` → `client` → `integration`.

### Two metaobjects, and what stays a free function

A config is a **thing**, not a bag of fields, so everything derived from one is a method on
it. `ix.ambient.SanitiseSound` / `SanitiseParticle` and `RegisterPreset` are the three seams
that attach `ix.meta.ambient`, and `ix.ambient.Receive` re-attaches it on the client — a
netstream round trip carries the fields, never the metatable. Defaults live on the
metatable (`AMBIENT.volume = 1`, `AMBIENT.maxDistance = 3000`) so `cfg.volume` is always a
number and no reader needs an `or` fallback. `angles` deliberately has **no** default: it
is nil for a sound emitter and `if (clean.angles)` is what decides whether to write the
entity's angles at all.

A placed emitter is an entity, so its per-instance verbs extend the engine `Entity`
metatable: `entity:ApplyAmbient(cfg)`, `:SyncAmbient(recipients)`, `:SaveAmbient()`,
`:SetAmbientActive(bState, fade)`, `:ToggleAmbient(fade)`, `:RemoveAmbient()`,
`:UniqueAmbientName(name)`, `:ApplyAmbientSolidity()`, `:BuildAmbientPayload()`, plus the
`:GetAmbientConfig()` / `:GetAmbientKind()` / `:GetAmbientName()` accessors. Every one
gates on `ix.ambient.IsEmitter(self)`, because a method on `Entity` is reachable from every
prop on the map.

`libs/` keeps four things and nothing else: the registry (`Get`, `GetAll`, `GetByTag`,
`RegisterPreset`) and the sanitisers `Register` runs on a raw table; the catalogue
constants; cross-instance orchestration (`SyncAll`, `SetMarkersSolid`, `Dispatch`,
`SetupSaveEnts`, the preset store); and genuinely receiverless maths — `Falloff`,
`Approach`, `RefillBag`, `ClassifyPlayback`. Three functions look like methods and are
deliberately not: `IsEmitter`, `CanManage` and `OpenEditor` are all specified to answer for
a nil or NULL argument, which a method cannot do.

## Using it in game

Context menu (**C**) on an emitter: **Настроить эмиттер** (editor), **Переключить эмиттер**,
**Удалить эмиттер**. Commands (superadmin, `Helix - Manage World FX`):

- `/AmbientSpawn [preset]` — place a soundscape where you are aiming and open the editor
- `/AmbientParticle [effect]` — same for a particle emitter
- `/ViewSounds` / `/ViewParticles` — **the primary workflow**: a browser of every emitter of
  that kind, nearest first, with live distances, search over name/tag/effect, and per-row
  **Go** (teleport), **Edit** and **on/off**. No hovering required.
- `/AmbientEdit` — edit what you are looking at (aim-based, see Markers below)
- `/AmbientSolid` — hold markers solid across a building session (normally automatic)
- `/AmbientList` — every emitter on the map, with state and tags

Emitters are invisible to players and draw a 2D ESP marker for admins in noclip (`ix.esp`,
`schema/libs/cl_esp.lua`). A switched-off emitter greys out rather than disappearing.

Aiming at a marker brackets it, and **E** opens that emitter's editor — the same panel the
browser's **Edit** button opens, without the browser, the context menu or a trace. The hit
box is the drawn label block, so what you can read is what you can point at, and **E** is
swallowed only while a marker is actually under the crosshair.

### Markers: ghost vs solid

**Measured, not assumed** — no collision group is both hit by the `MASK_SOLID` trace that
the context menu and the physgun use *and* passable by players:

| group | aim trace hits | blocks players | blocks bullets |
| --- | --- | --- | --- |
| `NONE`, `DEBRIS_TRIGGER`, `INTERACTIVE`, `WEAPON`, `PASSABLE_DOOR`, `WORLD` | yes | **yes** | yes |
| `DEBRIS` | no | no | **yes** |
| `IN_VEHICLE` | no | no | no |

`GM:ShouldCollide` does not bridge the gap either — it is not consulted by trace filters.

So it is a mode, not a value to get right. Emitters are **ghosts** by default
(`COLLISION_GROUP_IN_VEHICLE`: blocks nothing at all — an invisible cube must never stop a
player or a bullet) and go **solid** (`COLLISION_GROUP_WEAPON`: traceable, so the context
menu and physgun dragging both work) only while somebody with the privilege has an emitter
panel open. Opening `/ViewSounds` or an editor flips them automatically; closing the last
panel flips them back, so you can drag a marker into place without ever thinking about it
and the map is never left with invisible bullet-blockers. `/AmbientSolid` is a manual
override that holds them solid across a longer building session.

Measured live: idle `group 10`, untraceable, bullets pass. Panel open: `group 11`,
traceable. Panel closed: back to `group 10`.

Because ghost markers cannot be hit by any trace, `/AmbientEdit` falls back to
`ix.ambient.FindByAim` — nearest emitter whose centre lies within a cylinder along your aim
— so aiming at one works in either mode. The browser never needs a trace at all.

## Three generators, one emitter

A sound emitter runs **three independent generators at once**. They are separate lists
because they do separate jobs, and nothing about switching one on switches another off:

| List | Behaviour | Cap |
| --- | --- | --- |
| `beds` | every entry loops forever, **all layered together** | `MAX_BEDS = 4` |
| `queue` | entries **take turns**, one at a time, crossfading into each other | `MAX_QUEUE = 64` |
| `scatter` | random one-shots on their own schedule | `MAX_SCATTER = 12` |

So a market emitter can hold a crowd-murmur bed *under* a queue of rotating vendor-stall
loops *with* occasional cart and door one-shots — one entity, three layers of behaviour.

`role` selects what feeds the sequencer and nothing else: `music` sequences `playlist`
(bare paths), `ambient` sequences `queue` (full entries, with their own volume, pitch and
fade-in, which a playlist path cannot express). Beds and scatter run under both roles.

| Use | Shape |
| --- | --- |
| Street noise | one wide quiet bed plus scatter entries with large `spread` |
| Engine hum | one bed, `spatial="3d"`, tight `falloff` |
| Rotating ambience | several `queue` entries, `order="random"` |
| Club / radio | `role="music"`, `playlist`, `spatial="2d"` to keep the stereo image |

### Two caps, and why neither depends on a flag

`MAX_BEDS` is 4 because it bounds how many streams may play **simultaneously**. `MAX_QUEUE`
is 64 because only one queued entry is ever audible, so the list is a rotation rather than
a mixer load. That is the whole reason the queue is its own list instead of a flag on
`beds`: a cap that changed meaning with a toggle would silently drop entries the moment
somebody flipped the toggle back.

### Order: strict or random

`order` drives the sequencer in both roles.

- **`strict`** — top to bottom, then round again.
- **`random`** — a **shuffle bag**, not an independent roll per play. Every entry is dealt
  once before any repeats, and the bag will not open with the entry that just finished.
  A plain per-play roll clusters and stalls; a plain reshuffle-per-cycle fixes the
  clustering but still lets the last entry of one round open the next, which is the one
  repeat a listener actually notices.

`ix.ambient.RefillBag` / `DrawNext` deliberately mirror `ix.actor.RefillBag` / `Draw` in
`gratua_worldactors` rather than calling them — the same reasoning as the sanitisers below:
ambience must not stop working because another plugin was refactored or deleted.

`loop` ends the sequence after one full pass in either order.

### The transition

The handover is a real crossfade in both directions. The incoming channel starts at zero
and ramps up while the outgoing one ramps down, and — as in `gratua_music`'s soundstream —
the outgoing channel is only told to start fading once the incoming one is actually
**ready**, so a slow file load cannot leave a hole. Ramping only the outgoing channel
leaves both near full through the middle of the handover and the transition audibly bumps.

Per-entry `fadeIn` overrides the ramp-up time. In the sequencer **0 means "inherit
`crossfade`"**, the same convention as `occlude.dsp` and `scaleCP` — leaving it at 0 is what
makes the two halves the same length, which is what makes the crossfade even. Layered beds
have no crossfade to inherit, so there 0 means no extra ramp and the emitter's own gain
fade is the only one.

`fadeIn` and `pitch` work on beds as well as queued entries. Before the queue existed both
were authored in the editor, sanitised, and then silently dropped on the floor.

A sequence whose entries all fail to load stops after one full pass instead of retrying
every frame; a single bad path is skipped and the console carries the load error.

### The engine constraints this is built around

1. **A 3D channel is mono.** The `"3d"` flag is passed with `"mono"`, so a stereo file is
   downmixed. Correct for a vent, ruinous for club music — which is why `spatial` is
   authored per emitter instead of chosen once for the plugin. In `"2d"` the channel is
   plain stereo and the falloff curve drives its volume by hand.
2. **`sound.Play` and `sound.PlayFile` take different path forms.** `PlayFile` wants a
   filesystem path rooted at `garrysmod/`, so game sounds need the `sound/` prefix;
   `sound.Play` wants a game sound path already relative to `sound/`. Handing the second
   the first form yields `sound/sound/...` and fails **silently** — no error, no audio.
   `channel.ResolvePath` and `channel.GamePath` are the two directions; scatter one-shots
   go through `GamePath`.

## Audibility

`falloff` is a sphere with a smoothstep band between `inner` and `outer`. Set `region` to
an `ix.region` id and the polygon replaces the sphere — the gain is then driven by distance
to the **nearest region edge**, not to the centroid, so a long corridor stays at full volume
along its length instead of fading out in the middle. `occlude` multiplies by `factor`
behind geometry, smoothed over `smooth` seconds.

### Ducking the music

`duck` lets an emitter pull the `gratua_music` soundstream down while the listener is near
it: `enabled`, `amount` (how deep at full presence) and `stream` (blank = every stream).

Two things make this safe to add to a volume chain that already has five owners.

**It is driven by presence, not by `gain`.** For a 3D emitter the engine does the distance
attenuation, so `state.gain` deliberately *excludes* distance and reads the same at 10 units
as at 10000 — driving a duck off it would mute the music from across the map. `state.presence`
is tracked alongside it as `volume x occlusion x falloff`, distance always included, smoothed
by the same fade. That is the "proximity **and** the volume of the soundscape in general"
the duck is supposed to follow.

**It is a sixth multiplicative factor that nothing else writes.** The stream's volume is
`masterVolume x voice.masterVol x userVol x layerVol x baseVolume x (1 - duck)`, and each
factor has exactly one owner. The duck is an id-keyed bus — `stream:SetDuck(id, amount)`,
where setting 0 removes the key — so it cannot fight the server's master volume, a
cinematic fade, or a voice envelope, and a future ducking source (a cinematic, a radio)
takes its own key instead of contending for this one.

Where several sources want it at once the **deepest wins** rather than the product: two
overlapping soundscapes at 0.5 duck to 0.5, not to 0.75. `ix.ambient.MergeDucks` does that
across emitters, `ix.music.DuckMix` across bus keys.

`gratua_worldfx` pushes exactly **one** key (`ixAmbient`), rewritten every frame from the
live state list, so an emitter that is deleted, switched off or walked away from simply
stops contributing on the next frame — there is no registration to leak and no lifecycle
that can latch the music quiet. Every call is guarded by `ix.music` existing and the stream
actually having `SetDuck`, so deleting `gratua_music` degrades to no ducking rather than to
an error.

The stream smooths the result itself with an asymmetric envelope — `DUCK_ATTACK = 0.25`,
`DUCK_RELEASE = 1.5` — so the music gets out of the way quickly and comes back gently no
matter how abruptly a caller moves its number. The step runs *before* `_Update`'s
empty-voice bail, so a stream that starts playing mid-duck opens at the right depth instead
of snapping down on its first audible frame.

### Surviving `stopsound`

`stopsound` does not end an `IGModAudioChannel`, it **pauses** it: the state reads
`GMOD_CHANNEL_STOPPED`, but `GetTime` is kept and a bare `:Play()` resumes from where it
was. So `state == GMOD_CHANNEL_STOPPED` never means "finished" on its own, and the naive
read costs more than a dropout:

- a **bed** loops forever, so a stopped one was stopped from outside — left alone it stays
  silent until the emitter is toggled or the listener walks out of range and back;
- a **queued entry** is worse, because the sequencer treats "stopped" as its cue to
  advance. Every `stopsound` would silently eat a track out of the rotation.

`ix.ambient.ClassifyPlayback(bStopped, elapsed, length)` returns `playing` / `ended` /
`interrupted`, deliberately mirroring `ix.music.ClassifyPlayback` rather than calling it —
the same reasoning as the sanitisers: ambience must not stop working because another plugin
was refactored or deleted. An `interrupted` channel is resumed, an `ended` one advances the
queue. The `RESUME_MARGIN` matters: a channel that stops a hair before its reported end is
treated as finished rather than resumed, so the end of a track cannot stutter.

Resumes are rate-limited to one per channel per `RESUME_RATE` (0.25 s), keyed per bed index
plus the track, so a single `stopsound` brings every bed back on the same tick while a
script enforcer holding sounds down cannot turn into a per-frame `:Play()` storm.

A file that reports no length is the one case that cannot be told apart, and it falls back
to "stopped means ended" rather than resuming forever — the same limitation the soundstream
has. The retiring channel of a crossfade is deliberately *not* resumed: it is on its way to
silence anyway, and waking it would be an audible burst.

### Self-repair

Three soundscape failures are silent *and* permanent — the emitter goes quiet for the rest
of the session, nothing errors, and only a toggle or a map change brings it back:

- **A dead bed channel.** `StartBed` refuses to run while the slot is non-nil, so a bed
  whose channel died (audio device change, driver reset) keeps an invalid handle in the
  slot forever. Nothing restarts it; nothing complains.
- **A load whose callback never fired**, leaving the bed slot at `false` or `pendingTrack`
  latched true. The queue stalls with no track and no pending load it will ever finish.
- **`exhausted` latched.** It sets after one full pass of failures, so a transient mount or
  disk hiccup kills the rotation until somebody re-toggles the emitter.

`timer.Create("ixAmbientRepair", REPAIR_INTERVAL, 0, ...)` sweeps for exactly those, in a
`cl_` file, pcall-wrapped so a repair bug cannot kill the timer. `ix.ambient.SlotAction`
holds the decision: `live` is left alone, `dead` and `missing` restart, and `loading` is
given `LOAD_TIMEOUT` before being retried — the timeout deliberately outlasts a sweep, so a
load is never judged by the pass that started it. `EXHAUSTED_RETRY` likewise outlasts the
sweep, so a genuinely bad path is not retried on every pass.

**Measured cost** on the live client, 10 emitters: **0.0006 ms** per sweep, ~0.0001 ms/s
amortised at the 5 s interval — about 0.001% of a frame budget, and zero server cost. The
sweep does nothing at all when the state is healthy.

### Why muffling is only volume

An occluded emitter gets quieter. It does **not** get filtered, and it cannot — measured
against the live build, the `IGModAudioChannel` metatable exposes `SetVolume`, `SetPan`,
`SetPlaybackRate`, `SetTime`, `SetPos`, `Set3DCone`, `Set3DEnabled` and
`Set3DFadeDistance`, and nothing else. There is no BASS FX handle, no filter, no
`sound.SetLowPass`. GMod gives no way to low-pass one channel.

This plugin used to reach for `Player:SetDSP` instead, authored per emitter as
`occlude.dsp`. That was wrong in kind, not in degree: **`SetDSP` is a listener room
effect**, so a single occluded club emitter re-coloured footsteps, voices, weapons and
every other emitter the moment you stepped behind a wall — exactly what an author reaching
for a per-sound muffle does not want. No amount of arbitration between emitters could fix
that, because the leak was to everything *outside* the arbitration. It is removed, and
`ix.ambient.PickDSP` with it.

So `occlude` is `enabled`, `factor` and `smooth`: behind geometry the emitter approaches
`factor` of its volume over `smooth` seconds, and only this emitter changes. A real
per-sound muffle would need a second, pre-filtered copy of the audio to crossfade to —
possible within this schema, but it costs one authored asset per emitter, so it is not
built.

When a region is bound, engine 3D attenuation is pushed out of the way
(`Set3DFadeDistance(32768, 65536)`) and the gain is applied manually, so the region shape
wins while the engine still does the panning.

Activation is manual-only: nothing about proximity flips an emitter on. `falloff`, `region`
and `occlude` gate **audibility**, not state.

## State and persistence

`enabled` is the **authored** default and the only state `saveEnts` stores. Runtime toggles
from events, cinematics or the context menu are transient, so a restart returns the map to
what the admin authored. Editing an emitter preserves its runtime state — retuning the
volume of something an event switched off will not switch it back on — unless the edit
changes `enabled` itself.

## Presets

`ix.ambient.RegisterPreset(id, data)` in Lua, plus in-game presets persisted to the
**`ix_ambient_presets` table** that override same-id Lua presets on load.

### Shipped Lua presets

`presets/` is included by hand from `sh_plugin.lua` (not `libs/`, whose alphabetical
auto-load forbids referencing another `libs` file at load time — and a preset registration
is exactly that). One preset lives there today:

- **`industrial_playlist`** — all 56 `industrialmusic/gratua_industrialplaylist - track N.wav`
  tracks as a queued scape: `role="ambient"` so the **queue** is the sequence,
  `spatial="2d"` because a 3D channel is mono and would downmix the stereo, `order="random"`
  so 56 tracks do not always open on track 1, and a 4-second crossfade. The list is built
  by a loop over the track number rather than written out 56 times, so the range and the
  filename pattern each live in exactly one place.

  These are non-looping queue entries, so the looping-`.wav` bug below does not apply to
  them — but they are uncompressed, around 23 MB each, and stream from disk one at a time.

### Why a table and not `ix.data`

`ix.data` has no row identity. It rewrites the *whole* value on every `Set`, so saving one
preset rewrites all of them, and it cannot express "delete this row" at all —
`ix.data.Set(key, nil)` writes an empty list rather than removing the key. That is the same
reasoning that produced `saveEnts`, and it applies to anything that must survive a restart
*and* be edited one entry at a time.

A preset's own display name is **`title`**, never `name`. `name` is the *emitter's* name —
the addressing space events and cinematics reach it through, and the engine targetname — so
a preset carrying one hands it to every emitter built from it and `UniqueAmbientName`
renumbers the lot: `club_bed`, `club_bed_2`, `club_bed_3`. `RegisterPreset` strips `name` and `tags`
rather than leaving it to the store, because that is the one place every preset passes
through, Lua-authored ones included.

One row per preset: `id` (primary key), `kind`, `title`, `created`, `data` (the JSON blob).
`kind` is a column as well as a blob field because the editor's picker filters by it, and
sqlite hands every column back as a string — so the blob stays the authority and the column
is there to be queryable. Loading happens in the `PLUGIN:DatabaseConnected` create-callback
chain and **never** in `PLUGIN:LoadData` — `GM:DatabaseConnected` runs `RunLoadData` itself,
so `LoadData` can fire before the table exists.

Presets already stored under the legacy `ixAmbientPresets` `ix.data` key are imported once,
**after** the load and only for ids the table did not already return. Migrating first would
race its own inserts against the select that follows them. The cleared key *is* the marker,
so a preset an admin deletes is not resurrected from the file on the next boot. A placed emitter stores only what it overrides,
so retuning `engine_hum` retunes all forty. Lists (`beds`, `scatter`, `playlist`, `tags`,
`controlPoints`) replace wholesale rather than merging element-wise; an **empty** list is
treated as "no override" so it cannot silently wipe a preset's list.

## Exposed API

```lua
ix.ambient.Get(name)                        -- → emitter entity or nil
ix.ambient.GetByTag(tag)                    -- → { entity, ... }
ix.ambient.SetActive(name, bState, fade)    -- runtime only, never written to the DB
ix.ambient.SetActiveByTag(tag, bState, fade)
ix.ambient.Toggle(name, fade)
ix.ambient.ToggleByTag(tag, fade)
ix.ambient.IsActive(name)
ix.ambient.Dispatch(target, scope, state, fade)   -- what the node and the action both call
ix.ambient.Spawn(kind, pos, ang, cfg)
ix.ambient.RegisterPreset(id, data)

entity:GetAmbientConfig()                   -- → ix.meta.ambient instance or nil
entity:SetAmbientActive(bState, fade)
entity:ToggleAmbient(fade)
entity:ApplyAmbient(cfg)                    -- resolve + rename + save-ready + sync
entity:RemoveAmbient()
```

## Integration

**Events** — node `ambientToggle` (category `fx`): `target`, `scope` (`name`/`tag`),
`state` (`on`/`off`/`toggle`), `fade`.

**Cinematics** — action `ambient_toggle` with the same four parameters, droppable on a
timeline like any other action.

Both route through `ix.ambient.Dispatch`, so they cannot drift into meaning different
things by the same words.

## Security

Trust boundaries live in `sv_` files only. Every editor receiver re-checks
`CAMI.PlayerHasAccess`, clamps every number, and sanitises every string: sound paths are
rejected for traversal or absolute roots before they reach `sound.PlayFile`, particle
system names are held to an identifier before reaching `PrecacheParticleSystem`, and
emitter names are held to an identifier because they are mirrored to the engine
targetname and reach `ents.FindByName`.

The sanitisers deliberately mirror `ix.cinematic.audio.Sanitise` / `.particle.Sanitise`
rather than calling them: a security check that silently changes when another plugin is
refactored is not a check you can rely on. Both sets are covered by the suite.

## Particle orientation, scale and control points

`angles` orients the emitter and is pushed to control point 0 via
`SetControlPointOrientation`. The editor exposes pitch/yaw/roll plus **Face where I'm
aiming**, **Copy my view angles** and **Reset**.

Control points 1–8 each take a mode:

- `offset` — a position relative to the emitter that rotates with it, so turning the
  emitter turns the whole rig instead of leaving a beam's far end behind in world space
- `pos` — an absolute world position
- `ref` — an entity resolved by name through `ents.FindByName`

Each has X/Y/Z fields, a **Set from aim** button, and an optional orientation of its own.
While the editor is open, the emitter draws an in-world axis cross, a forward arrow, and a
line to every control point — so you can see what you are editing without a drag gizmo.

**Scale is not what it looks like.** GMod exposes no particle scale: `CNewParticleEffect`
has `SetControlPoint`, `SetControlPointOrientation`, `SetControlPointEntity` and friends,
but nothing for size. So `scale` writes `Vector(s, s, s)` into whichever control point you
nominate in `scaleCP`, and does something **only if that PCF was authored to read its size
from that control point**. `scaleCP = 0` disables it. The editor says so inline.

## Known gaps

- The queue hands over near the end of an entry using `GetLength`/`GetTime`; a stream that
  does not report a length falls back to gapless-on-stop. This is why a looping `.wav`
  (see below) is a bad queue entry as well as a bad bed.
- Particle control points resolve entity references once at creation. An emitter whose
  reference target spawns later needs a toggle to re-resolve.
- Looping `.wav` on a 3D emitter is broken upstream (garrysmod-issues#3259) and is not
  warned about — use `.ogg` for looping 3D beds.
- There is no drag gizmo; orientation and control points are edited numerically with an
  in-world preview and aim-capture buttons.
- The scatter scheduler runs off `math.random` per client, so scattered one-shots are not
  synchronised between players. That is intentional for ambience and wrong for anything
  players must hear together — use a cinematic action for those.
