# Gra'tua Cinematic Suite

An in-game, multi-track cinematic editor for Helix — author camera moves, audio,
subtitles, fades, look-ats and scripted actions on a timeline, preview them live,
then play-test or export them. Built on the `ix.gratua` UI toolkit.

It is a **compatibility layer** over the existing cinematic runtime: a `Timeline`
(tracks + keyframes/clips) *compiles down* to the engine's proven `Shot` model, so
hand-coded scenes in `scenes/` keep working untouched and authored scenes play through
the exact same path (`CINEMASTER:SetScene` → `SceneCoroutine` → `CalcView`).

```
Timeline (JSON, authored)  ──ix.cinematic.timeline.Compile──▶  Shots[]  ──▶  runtime
```

---

## Quick start

All commands are admin-only (privilege: **"Helix - Manage Cinematics"**).

| Command | What it does |
|---|---|
| `/CinematicEditor` | Open the scene editor. |
| `/CinematicEditorNew` | Open the separate, camera-first workspace beta. |
| `/CinematicPlay <id>` | Play a registered scene/timeline (for yourself). |
| `/CinematicStop` | Stop the cinematic you're viewing. |
| `/CinematicDemo` | Generate + play a demo flythrough (pipeline smoke test). Also saves it, so it appears in the editor list. |
| `/CinematicDeleteTimeline <id>` | Delete a saved timeline. |

New here? Run `/CinematicDemo` to see a finished scene, then `/CinematicEditor` and
open **Demo Flythrough** from the left list to inspect how it's built.

### New workspace beta

Use **Work camera** to frame the scene without changing its authored cameras. Hold
right mouse over the viewport and fly with **WASD / Q E**; use **Shift** for fast
movement, **Ctrl** for slow movement and the wheel for the lens. Press **J** to
key the selected camera, **F** to frame the selected object or return to a camera
key, and **+ Shot** to place a cut at the playhead. **Program** previews the cut;
**Space** plays or pauses. Drag the ruler to scrub, drag keys or clips to retime,
and drag a clip’s right edge to trim it. The wheel zooms on the ruler and scrolls
the track list in the gutter; middle-drag pans time. **Alt+wheel** changes track
height and **Ctrl+wheel** zooms time even over the gutter. **F2** focuses the
selection’s name; **Ctrl+Z / Ctrl+Y** undo/redo. **Navigate** jumps between cuts
or between transform keys on the selected camera.

The Outliner shows authored parent-child links and keeps matching descendants
visible when filtering. Right-click an object or track to organize it into a
folder without affecting transform parenting or playback. Click section headers
to fold them; right-click a scene folder to select its contents. In Work view,
click an object, Shift-click to extend the selection, or drag a box over several
objects. **Move** and **Rotate** apply one undoable edit to the selection. A second
click on the active rail hides it on compact screens. **Focus view** leaves the
full viewport on screen. Set an actor’s scale,
skin, bodygroups, tint and default sequence from the Inspector without adding an
action. Drag a slider to preview; release to commit one edit, or type an exact
value and press Enter. Looping defaults use a stable per-scene, per-actor phase
in both the viewport and live playback so actors do not start in lockstep.

Select **Curves** to shape an individual position, angle, lens, or scalar
channel. Drag a key vertically to change its value or pull Bézier handles to
shape the segment; use the lanes for timing. **Original** removes that channel’s
override. For a camera, enable **Composer** to frame or follow subjects on top of
the authored keys. A timed **Look At** takes priority and blends back to the
camera’s regular view as it releases.

Model and sequence previews can orbit, zoom, and reframe with **F**. **Bone
posing** supports multiselect rotation; two-bone IK on a supported ValveBiped
limb is a preview until you bake ordinary bone keys. **+ Animation at playhead**
adds the chosen sequence to the timeline. **+ Actor cue** includes pose holds,
gestures, and timed changes to actor properties. Use **Add cue → Add event** to
search all registered actions, including timed attachment and detachment.
Select an existing cue to edit its settings or
choose **Preview in viewport** when supported. Playback-only cues remain editable
without triggering their server-side effects in the editor. The beta opens and
saves the same scene format as the original, with a 512 KiB transfer limit.
Select an Audio clip to browse and audition a mounted sound locally before
assigning it. Scene settings include frame rate, minimum duration, anchor and
letterbox. The Inspector also supports actor casting, spawn class, and actor
or camera parenting. Light clips have placement and appearance controls, but
their lighting is not previewed in the beta viewport. Particle and subscene
fields accept exact names or IDs rather than opening catalogues. Keep using
the original for archive tools and live server play-testing.

The shared archive still reads existing scenes. On its next verified write, it
stores one JSON string per scene so readers do not parse every scene’s keys in a
single document. An unreadable archive is not treated as empty. Concurrent
updates to an existing scene still use last-writer-wins.

---

## The authoring loop

1. **FLY CAM** (or hold **ALT**) to free-fly. WASD/QE move, **Shift** fast, **Ctrl**
   slow, **[ ]** change FOV. Releasing ALT drops you back to the editor with the shot framed.
2. Position the playhead on the timeline, frame a shot, hit **SET KEY** (or **J**)
   to capture pos+ang+FOV into the camera tracks at that time.
3. Repeat for a few keys. **PLAY** scrubs a live in-editor preview along the path;
   **LOOP**, the speed button, and **SNAP** tune the preview and the fps grid.
4. Fine-tune: drag keys on the timeline to retime, or drag the **in-scene gizmo** to
   move/aim a key. Select a key and edit exact values in the inspector (right) — drag a
   value to scrub, click to type, or **right-click** it for *Add keyframe at playhead*
   (stamp a keyed value at the playhead) and *Reset to default*.
5. Add **ENTITY** props/actors, **look-at** targets, **audio/subtitle/fade/event**
   clips as needed (right-click the timeline → *Add track*).
6. **SAVE** (persists as JSON in server data) and **PLAY TEST** (runs the real
   cinematic). **EXPORT** writes a `scenes/<map>/sv_<id>.lua` you can commit.

---

## Controls

**Camera / scene**
- `FLY CAM` — toggle the free camera · `hold ALT` — free-look (WASD/QE, Shift fast, Ctrl slow, `[ ]` FOV)
- `CAM` — the centre **monitor**: a live `render.RenderView` of the composed shot (camera + look-at + composition + FX) at the playhead, with cinematic bars and rule-of-thirds. On while you're not free-looking; **toggle off** to reveal the see-through scene and the in-world editing gizmos
- `SET KEY` / `J` — capture a camera keyframe at the playhead · **mouse wheel** while flying = FOV (zoom)
- Camera **Transform** opens with separate **Position**, **Rotation** and **FOV** lanes. Drag a key on one lane to retime just that component, or drag on **Transform** to move the whole key. Click a key diamond on any of those lanes or on the collapsed camera row, then click **View from camera key** in the inspector to move the flycam to that camera's position, rotation and FOV at the key's time.
- `drag in scene` — (CAM off) free-move a key · **X/Y/Z** axis-constrain · **amber** handle re-aims · **cyan** handles curve the path
- `F` — frame the flycam on the selected key / entity
- `ENTITY` — add a prop / actor (browse for its model) · click = select · drag = place · `Del` removes
- **entities panel** — with nothing selected, the inspector lists every scene entity; **click a row to select + frame** it (no fishing for gizmos in 3D). The selected entity is **outlined** in the world (amber), and the row you hover is outlined cyan. `‹ scene entities` in an entity's panel returns to the list.
- **dress an entity** — the panel also carries **skin** and **bodygroups** (one value per group), previewed live and applied at play-test.
- **duplicate an actor** — select it in the scene tree, press `Ctrl+C`, then `Ctrl+V`. The copy is selected and keeps the actor's appearance, placement, and its own tracks at their original times. It starts in the same place as the original; use the move gizmo to separate them. Paste again for another copy, or undo with `Ctrl+Z`. The clipboard is local to the open scene.
- **ATTACH (bonemerge / follow bone)** — attach an entity to another from its panel: pick *attach to*, then **bonemerge** (merged skeleton — give an actor a **blaster** by attaching a weapon model whose bones match the hand) or a **bone** with a local offset/rotation. The attachment previews live in the editor and spawns attached at play-test. To add/remove it **during** the scene (holster, drop, hand-off), place an **Actor: parent / attach** event on the timeline — the preview honours the latest such event at the playhead, and *detach* releases it.
- selected entity: the rotation rings sit **around the body** (pitch/yaw/roll) and the move axes at its base — drag the amber **yaw ring** (or `,` `.` for steps, Shift = fine) · `G` drops it to the ground. Moving only keys the **walk path**, turning only keys **facing** (the status line says which)
- **animate an actor** — select it, then in the inspector's *ANIMATE* section add a **pose parameter**, **bone rotation** or **bone position** track (also under the timeline right-click → *Animate actor*). They're ordinary number/angle/vector curves: drag the value in the inspector or the curve editor and the preview poses live; at runtime each actor is driven from the curve client-side. **Key pose here / `K`** snapshots the actor's whole pose (every channel) into keyframes at the playhead in one go
- **bone gizmo** — with a **bone track** selected (CAM off), a rotation-ring / 3-axis gizmo sits on that bone of the actor; drag it to pose the bone in-scene (it keys the offset at the playhead). Pose parameters are edited with the inspector slider
- **onion skin** — with an actor (or one of its keys) selected, the **ONION** toggle ghosts its pose at the neighbouring keyframes (up to two each side) — **blue = past, amber = next** — so you can pose against the surrounding poses. Suppressed inside the shot monitor so the composed shot stays clean.
- **walk-path curves** — a walk path is a Catmull-Rom spline like the camera path: select a waypoint on its timeline lane and drag the in-scene **X/Y/Z axes** to move it or the **cyan tangent handles** to bezier-curve the route (right-click → *Reset tangent* for auto; the *Interp* submenu switches linear/catmullrom).
- **walkframe** — *ANIMATE → walk path* gives the actor an animated position. Build the route by scrubbing the playhead and **dragging the actor in-scene** (each drag keys a waypoint), or *add waypoint here* to click one in the world; the path draws in-scene with waypoint markers. The actor turns to face its travel direction (add *facing* for an explicit one) and blends its locomotion pose params (`move_x/move_y/move_yaw`) from speed — give it a movement/walk **sequence** so the cycle plays. The path is driven **server-side** at runtime (authoritative, networked)
- **look-at virtual camera** — a look-at clip is a Composer (aim) + optional Body-Follow (see below). Edit it in the inspector's **COMPOSER · AIM** and **BODY · FOLLOW** sections. On the **monitor** (CAM on) the screen-target crosshair and the dead/soft-zone rectangles are **draggable** — Cinemachine's "game view"; with the clip selected and CAM **off**, drag the in-scene green **AIM** and red **FOLLOW** handles to set the offsets in 3D. The **PATH** button (`ix_cine_vcam`) draws the clip's **path pattern** in-world: where the follow-camera travels and where it looks as the actor walks (trajectory + aim rays + frustums).

**Timeline**
- `ruler-drag` = scrub · `wheel` = zoom · `middle-drag` = pan
- `keyframe` — click = select · drag = retime (hold **Ctrl** = ignore snap). Drags **snap magnetically** to other keys, clip edges, the playhead and whole seconds (a cyan guide shows the lock)
- `clip edges` — drag the **right** edge to set the length, the **left** edge to trim the start (the end stays put). Look-at clips draw their **blend** ease-in/out and audio clips their **fade** in/out as wedges; audio clips show a **waveform** (uncompressed `.wav`)
- `box-select` — drag an empty patch of the lanes to select many · **Shift** adds · move/`Del` as a group
- `Del` — delete the selected timeline keys or clips
- `Ctrl+D` / `Ctrl+A` — duplicate the selection · select all
- `Left` / `Right` — nudge the selection one frame (**Shift** = ×5)
- `[` / `]` — jump the playhead to the previous/next key or clip edge · `Home` / `End` — to the start / content end · **click the timecode** to type an exact time (`s`, `mm:ss`, or `mm:ss:ff`)
- `M` — drop a named **marker** (bookmark) at the playhead; markers draw a guide line + ruler flag and are `[`/`]` jump targets
- `Ctrl+Z` / `Ctrl+Y` — undo · redo (`Ctrl+Shift+Z` also redoes)
- **actor track groups** — an actor's pose/bone/walk/facing lanes fold under their first lane; click the **▾** in its gutter to collapse (a collapsed head shows a "+N hidden" badge and a **merged dope-sheet** of all the actor's keys)
- `right-click` — add track/key/clip · ease · interp · move track up/down · duplicate · remove · **Retime** (scale the whole scene, or insert/remove time at the clicked point — ripples everything after it)

**Transport / files**
- `PLAY` / `PLAY TEST` — in-editor preview (drives the flycam) · run the real cinematic · **Space** = play/pause
- `LOOP` / speed / `SNAP` — loop the preview · cycle playback speed (0.25–4×) · toggle fps snap (Ctrl inverts)
- `CURVE` — swap the timeline dock for a value-graph of the selected keyed track: drag points (time × value), **Shift-drag** for value only (locks time), **double-click** the graph to fit the range, right-click to add a point / set ease / fit. Vector/angle tracks (`cam.pos`/`cam.ang`) edit one component at a time — pick `X/Y/Z` or `P/Y/R` from the **tab bar** at the top
- `SAVE` / `EXPORT` — persist to data · write a Lua scene file for `scenes/`
- `?` — controls overlay · `Esc` — close the editor (**prompts to save** if there are unsaved edits; the scene chip shows a `*` and turns amber while unsaved)

---

## Tracks & the data model

A timeline is plain, JSON-safe data. The three camera transform tracks always exist;
the rest are added on demand.

| Track | id | kind | Notes |
|---|---|---|---|
| Camera position | `cam.pos` | vector | `interp` = `linear` or `catmullrom` (smooth through keys, **arc-length reparameterised** so motion is constant-speed across a segment). Per-key bezier `tan` override via the in-scene cyan handles. |
| Camera angle | `cam.ang` | angle | |
| Camera FOV | `cam.fov` | number | |
| Look-at | `lookat` | focus | A small **virtual camera** that aims at a scene entity (`entityRef`) — and optionally **follows** it — while active (see *Look-at as a virtual camera* below). Aims like a Cinemachine **Composer** (continuous screen target + dead/soft zones, tracked-object offset, aim damping, lookahead, fov fit, skeleton **bone**); **Follow** drives the camera position to the target + offset with per-axis damping. Both offsets carry a **binding mode** (Local / World-up / World / Simple). The same `timeline.SolveVCam` runs in preview and at runtime, so **PLAY matches PLAY TEST**. Place several clips for framing that changes over time. |
| Shake | `shake` | scalar | Camera shake **intensity** over time — organic multi-octave noise (not a sine), added after the view smoothing so it reads as handheld. |
| Audio | `audio` | audio | A sound clip with a **mode**: `2D · soundstream` (default — plays screen-local for every viewer through **gratua_music**'s soundstream) or `3D · emit at entity` (positional `EmitSound` from a scene entity, the `emitter`). Pick the file with the **sound browser** (searches everything mounted, click to audition). **`length`** (= `dur`) is the play length — `0` plays the file's natural length, `> 0` stops the stream at the bar's end; **drag the bar's right edge** to resize it like a look-at clip. `fade in` ramps the clip in, `fade` fades it out at its end *and* fades out whatever music was already playing when it starts; `loop` re-triggers every `length` seconds; `volume` 0–2. The editor **PLAY auditions audio clips live** (correct offset, fades, loop) so you hear what play-test will play. |
| Subtitles | `subs` | subtitle | `text`, `dur`, `speaker`, `colour`. The clip owns *when* and *how long*. `text` takes the `&` colour markup — see `plugins/!gratua_subtitles/README.md`. Drawn by `ix.subtitles`, so the editor, the monitor and the runtime all use one painter. |
| Events | `events` | event | Fires a registered **action** by id at the clip time. Add named action tracks (one per actor) from *Add track → Action track…*. |
| Fades | `fades` | fade | `IN`/`OUT`, `color`, `time`, `hold`. |
| Particles | `particles` | particle | A named **particle system** that runs exactly while the playhead/scene time is inside the clip's bar (drag the right edge to set `dur`). Attach it to a scene entity (`entityRef`, follows it) or play it at a fixed world `pos` (*pick in world*). Pick the effect with the **particle browser** (every effect the gamemode ships + stock HL2/EP2, or type any system name). The same client driver runs the preview and the runtime, so the editor shows exactly what play-test plays — scrub into the bar and it starts, scrub out and it stops. |
| Markers | `markers` | marker | **Editor-only bookmarks** — name a beat or cue (`label`, `colour`, a point or a range). They draw a full-height guide line + a flag on the ruler and are `[`/`]` jump targets. Not compiled into the runtime. `M` drops one at the playhead. |
| Sub-scenes | `subscenes` | subscene | **Nest another saved scene** here (pick it in the inspector; the length auto-fills from its duration — drag the bar to time-scale). The referenced scene's actors, walk paths, look-ats, audio, particles and events play in this slot, **filmed by THIS scene's camera** (its own camera + global FX/shake are dropped). Entities and every reference are namespaced, so the same scene can be nested more than once. Previews live in the editor and runs in play-test through one shared `timeline.Flatten`. *Re-save the master after editing a referenced scene to pick up its changes; references are validated (missing / self / map-mismatch).* |
| Post-FX | `fx.bloom` · `fx.blur` · `fx.vignette` · `fx.contrast` · `fx.saturation` · `fx.motionblur` · `fx.filmgrain` · `fx.chromatic` · `fx.radialblur` · `fx.depthblur` · `fx.depthblur2` · `fx.fisheye` · `fx.grayscale` · `fx.vhs1` · `fx.videoglitch` | scalar | Compositing channels — keyframe them like any curve; the runtime/editor drive a screen-effect stack (see `libs/cl_postfx.lua`). Contrast/saturation are `1` = neutral; the rest `0` = off. `filmgrain` · `chromatic` · `radialblur` · `depthblur` · `depthblur2` · `fisheye` · `grayscale` · `vhs1` · `videoglitch` render **gratua_shaders'** Merc screenspace layers when that addon is loaded — the keyframe value scales the layer; its own options are left untouched (`grayscale` is an on/off gate at `> 0.5`). |
| Actor pose | `pose:<id>:<param>` | number | Keyframes a **pose parameter** on a scene actor (`target` = the entity id). Neutral `0`. |
| Actor bone | `bonerot:<id>:<bone>` · `bonepos:<id>:<bone>` | angle / vector | Keyframes a **bone manipulation offset** (rotation / position) on a scene actor. Neutral `0` = the bone's animated pose. Driven client-side (`SetPoseParameter` / `ManipulateBone*`) in both the preview and the runtime, so editor and playback match. |
| Actor walk | `move:<id>` · `moveang:<id>` | vector / angle | **Walkframe**: an actor's animated world **position** (spline path) and optional **facing**. Driven **server-side** (authoritative `SetPos`/`SetAngles`) with locomotion pose params blended from velocity. Without a facing track the actor turns to face its travel direction. |

**Music · Play (`soundstream_play`).** Enter a mounted audio path such as `music/intro.mp3`
or `sound/music/intro.mp3` in **Music source**. The file does not need to be registered as
a composition. Use **Browse compositions** to pick a registered track. Both sources support
volume, loop, fade-in and crossfade; start section applies only to compositions.

Easing is per-segment (stored on the destination key, `"Linear"`/false = none) and uses
the full `math.ease` palette — Sine/Quad/Cubic/Quart/Quint/Expo/Circ/Back/Elastic/Bounce
in In/Out/InOut — applied identically in the editor preview, the curve graph, and runtime.

**Nested scenes (shared camera).** A **sub-scene** clip inlines another saved timeline at
its time — build a reusable performance once (a conversation, a dance, an explosion with
its actors/audio/fx) and drop it into any master scene, **filmed by the master's camera**
from a fresh angle. At compile/preview time `timeline.Flatten` inlines the referenced scene:
its non-camera content is time-offset (and scaled to the clip's length) and entity-namespaced
(so the same scene can appear several times without colliding); the sub-scene's *own* camera
and global FX/shake are dropped — the master owns the look. It's the **same flatten** in the
editor preview and at runtime, so nesting is WYSIWYG. Nesting can recurse (depth- and
cycle-guarded). Note this is a one-way inline at build time — re-save the master after editing
a referenced scene to pull its changes in.

---

## Look-at as a virtual camera

A look-at (`focus`) clip is a small virtual camera modelled on Unity's Cinemachine. One
shared solver, **`timeline.SolveVCam`** in `meta/sh_timeline.lua`, runs in *both* the editor
preview and the runtime `CalcView`, so the in-editor **PLAY** (CAM off) matches **PLAY TEST**
frame-for-frame — there is no second implementation to drift. `timeline.NormalizeFocus`
migrates older clips (a single `deadZone`/`damping`, the 3×3 `compose` cell) into the model
below, so existing scenes keep working.

**Composer (aim).** The camera pans/tilts to hold the subject at a continuous **screen
target** (`screen x/y`, −1…1; the rule-of-thirds **frame preset** just writes it):
- **Dead zone** (`dead zone w/h`) — the subject moves freely inside it; the camera holds.
- **Soft zone** (`soft zone w/h`, ≥ dead) — outside the dead zone the camera eases to
  re-frame, smoothed by **aim damping** (seconds). At the soft edge is a **hard limit** the
  subject can't pass, so fast moves stay on-screen.
- **Tracked-object offset** — shifts the aim point off the bone/body centre.
- **Lookahead** (+ smoothing) leads a moving subject; **fov fit** (0–1) auto-zooms so the
  subject fills that fraction of the frame; **bone** picks the aim point on the skeleton.
- **Multiple targets** — *add target* under TARGET to frame a **group**: each target gets its
  own composition cell (e.g. actor 1 top-right, actor 2 top-left), and the camera aims at the
  average of their desired framings so each lands near its cell. Set the FOV to fit the group.
- **Look blend %** — how much the look-at overrides the keyed camera angle: `100%` = full
  look-at, `50%` = halfway between the keyed angle and the aim, `0%` = ignore the target. The
  clip's ease (`blend` seconds) still fades this in/out at the edges.

**Body (follow).** With **follow** on, the camera *position* is driven to the target +
**follow offset**, damped **per-axis** in the *offset-aligned* frame (Cinemachine's
`TrackTarget`): **distance** (along the offset), **lateral** and **vertical** (perpendicular).
A **min distance** (units, default `64`; `0` = off) keeps the camera from ever collapsing onto
the target when the offset is small — it's held that far out along its current bearing, so a
zero-offset follow trails at the min distance instead of locking onto the actor's origin.
With **multiple targets**, follow also **group-frames**: the offset distance is stretched so
the whole group fits the frame (never pulling in closer than your offset), folded into the
follow goal so the same damping eases the dolly. Backing off rather than zooming keeps the
authored FOV — pair it with each target's composition cell to hold the group on-screen.

**Binding modes** (both offsets) decide the coordinate space the offset lives in:
*Local* (locks to the target — rotates with the actor), *World-up* (the target's yaw only),
*World* (fixed world axes), *Simple* (camera-relative; follow only). Axis labels in the
inspector switch to world x/y/z in World mode, forward/right/up otherwise.

**Damping** is Cinemachine's `Damper.Damp`: a damp time is the time to settle to within ~1%
(the residual decays as `e^(ln(0.01)·dt/dampTime)`), so the seconds read as the settling
time, and it's frame-rate independent. `0` = instant.

**Editing.** Inspector sections **COMPOSER · AIM** and **BODY · FOLLOW** hold the numeric
controls. On the **monitor** (CAM on) the screen-target crosshair and the dead/soft-zone
rectangles are **draggable** (drag a corner grip to size a zone). With the clip **selected**
and CAM **off**, in-scene **offset handles** appear — green **AIM** (the aim point) and red
**FOLLOW** (the camera position) — drag them to set the offsets directly in the chosen binding
space. The **PATH** button (`ix_cine_vcam`) draws the clip's **path pattern** in-world — the
follow-camera trajectory, the target's path, and aim rays + framing frustums sampled across
the clip — so you can see where the camera goes and where it looks as the actor walks.

---

## Actions (event clips)

Timelines can't carry Lua functions, so an event clip references a server behaviour by
string id + a params table. Engineers register the behaviour once; authors pick the id
and fill the params in the inspector (the editor builds the fields from the action's
**param schema**).

```lua
ix.cinematic.RegisterAction("my_action", {
    name = "My action",
    description = "What it does.",
    params = {
        {key = "target", type = "entity", label = "Actor"},
        {key = "speed",  type = "number", default = 1, label = "Speed"},
        {key = "mode",   type = "enum",   default = "a", options = {"a", "b"}, label = "Mode"},
    },
    -- server only; client never runs this
    OnRun = function(scene, cinemaster, params, client)
        local ent = scene:GetSceneEntity(params.target)
        -- ...
    end,
})
```

Param types the editor understands: `string`, `number`, `bool`, `vector`, `angle`,
`entity` (a scene-entity id), `enum` (with `.options`), `sequence` (an animation on the
actor's model), `poseparam` (a pose-parameter name on the actor's model).

Drop new actions in `cinematic_actions/` (see `sh_example.lua`). Built-ins:
`spawn_entity`, `emit_sound`, and the actor actions — movement/animation
(`char_gesture`, `char_sequence`, `char_freeze_pose`, `char_moveto`, `char_face`,
`char_poseparam`, `char_setpose`, `char_eyelook`), speech/expression (`char_speak`,
`char_flex`), appearance (`char_bodygroup`, `char_skin`, `char_scale`, `char_color`),
combat (`char_shoot`), attachment & life-cycle (`char_parent`, `char_remove`), the
generic map-I/O `char_input` (fire any entity input), and `dropship_wobble`. Actor
actions resolve their target with `scene:GetSceneEntity(id)` and degrade to universal
engine methods, so they also work on NPCs / animated entities.

**Audio · Voice line** (`audio_subtitled`) plays a mounted voice file for the scene's
viewers without replacing music. Right-click an **Events** lane (or an actor's
**Actions** lane) and pick **Add voice line**. You can also select an existing
event clip and pick **Audio · Voice line** in its action picker.

Browse for a WAV or MP3 or type its path, then enter **Subtitle text** and an
optional **Speaker name**. Both are plain text, not localization keys.
**Speaker color** changes the name only; the default is the usual red accent.
The subtitles use the same pause-based WAV timing as the Darver propagandor;
use **Play Test** to check playback and timing. When scene duration is automatic,
a final voice line extends it if the audio length is available.

**`char_shoot` (Actor: shoot)** fires real travel-time bolts through the **same
`gc_projectile` system the nextbots and player weapons use** — muzzle flash, fire sound,
spread, and bursts (`count` × `interval`), every knob a param on the event clip. Pick a
**projectile preset** (`blaster`/colour variants, `rocket`, `grenade`, `railgun`,
`scatter`, `chain_lightning`, `homing`, …) and optionally override `damage`. Aim at a
scene entity (re-resolved each shot, so bursts track movement) or a fixed position; the
shooter turns to face it (`face`). Set **weapon** to the actor's attached blaster prop and
the bolts leave its **muzzle attachment** — bonemerge a weapon to the hand (below) and the
whole "actor fires their gun" reads correctly from any camera.

**`char_parent` (Actor: parent / attach)** attaches a scene entity to another mid-scene —
**bonemerge** (merged skeleton: the weapon-in-hand), a named **bone** (+ local offset), or
plain parenting — and **detach** undoes it. The editor **previews the latest of these at
the playhead**, so scrubbing shows exactly when the blaster appears in / leaves the hand.

**`char_sequence` (Actor: play sequence) previews in the editor**: while the playhead is at
or after the event, the actor's clientside preview model plays that sequence at the matching
cycle (the latest event wins; one-shots hold the final frame, looping sequences wrap), so you
can scrub a scripted animation in sync — no Play Test needed to see it.

---

## Debug

Console vars (work with or without the editor open):

| ConVar | Shows |
|---|---|
| `ix_cine_gizmos 1` | 3D keyframe + playhead **frustum pyramids**, key index/time labels, look-at rays. |
| `ix_cine_path 1` | The sampled camera **path** with travel-direction arrows. |
| `ix_cine_ghosts 1` | **Onion-skin** ghost frustums sampled along the move (shows how orientation/FOV ease between keys). |
| `ix_cine_vcam 1` | The active look-at clip's **VCam path pattern**: the follow-camera trajectory, the target's path, and aim rays + framing frustums at intervals. The editor's **PATH** button toggles this. |
| `ix_cine_debug 1` | A HUD overlay: live scene/shot/progress, or timeline playhead/pos/ang/fov. |

The editor turns gizmos + path on automatically while it's open.

**Camera feel** (client convars): `ix_cine_smoothing` (seconds, default `0.12`) damps the
whole view (position/angle/FOV). The editor preview applies the **same low-pass while
playing** (scrubbing stays exact), and **both** sides bypass it while a look-at clip is
active — the composer already smooths the aim there — so PLAY == PLAY TEST. Look-at edge
blends are evaluated against the clip's **absolute window**, so easing in/out lands at the
clip's real edges even when they cross camera keys. To kill per-frame bone/animation jitter
without lagging the track, `ix_cine_aimsmooth` (seconds, default `0.05`) adds a light
low-pass on the aim point *inside the shared solver*, so the editor preview and play-test
jitter identically (`0` = off). Angle interpolation always takes the shortest arc.

**Camera shake** is organic multi-octave **noise** (a Perlin-style stand-in via `timeline.CameraShake`),
not a sine wobble, and it's added *after* smoothing so it stays crisp. The `shake` track's value
is the intensity (≈ degrees of angle + a little position bob); the editor preview shows it too.

---

## Persistence & export

- **Live store:** saved timelines live in `ix.data` under `ixCinematicTimelines` and
  survive map changes. They register as scenes on load and play through
  `ix.cinematic:StartScene` just like code scenes.
- **Map binding:** a scene only registers (becomes playable) when its `map` is the
  active map; set `map` to `"nomap"` (the inspector's **binding** row toggles this) to
  make it **local / unbound** — available on every map. A local timeline **relocates at
  playback**: its first key is pivoted onto the triggering player's eye and the whole
  move is rotated to the player's facing, so it plays wherever they are (code scenes do
  this their own way — focus-based + spawned with runtime args, e.g. the dropship).
  Note look-at targets are world entities and aren't relocated, so combine local +
  look-at with care.
  Code scenes get their map from the folder (`scenes/<map>/` vs the root); timelines
  from `tl.map` (the editor defaults it to the current map). Every timeline still loads
  into the editor for editing regardless of map (off-map ones show their map in amber);
  Play Test previews any timeline regardless of binding.
- **Collision rule:** a code-defined scene always wins a `uniqueID` clash (the timeline
  is ignored, and validation warns) so the existing `scenes/` are never shadowed.
- **Export:** **EXPORT** writes a `scenes/<map>/sv_<id>.lua` that emits the compiled
  `self:AddShot{...}` calls — a committable, hand-authored-identical scene file.

---

## Networking & security

- Every editor message in `nets/sv_network.lua` (request/fetch/play-test/stop/
  delete/save/export) is gated by `ix.cinematic.CanManage(client)` — the CAMI
  privilege **`Helix - Manage Cinematics`** (`MinAccess = "admin"`, registered in
  `libs/sh_cinematic_commands.lua`).
- Timeline JSON from the client is size-gated (2 MiB) before it is parsed,
  compiled or persisted — a saved timeline re-loads every map start, so junk is
  rejected at the door. Entity classes an author types are whitelisted through
  `timeline.IsAllowedEntityClass` in the store.
- `ixCineFetchSub` always replies, even for an unknown id (empty json), so the
  client can clear its in-flight flag and retry later instead of leaving a
  sub-scene pending forever.
- Client sub-scene cache (`nets/cl_network.lua`): referenced timelines are
  fetched once on a miss (`false` = in flight), "not found" replies set a short
  cooldown before re-requesting (a typo'd reference can't re-fire every flatten
  at ~4/s, but a scene created later this session still resolves). A save or
  delete drops the whole cache and the miss cooldowns, so flatten/preview
  re-fetches current versions and a just-created reference resolves immediately.
- A local (unbound) scene captures the viewer's anchor (eye pos + yaw) plus the
  authored reference transform when it starts, so CalcView can pivot the whole
  move onto wherever the player is.
- Play Test compiles the editor's CURRENT timeline fresh (not the saved copy),
  registers it without persisting, and plays it for the requesting author only.

---

## File map

```
gratua_cinematictools/
  cl_plugin.lua                 CalcView: flycam + spline + look-at (SolveVCam) + damped smoothing
  meta/
    sh_timeline.lua             ix.meta.timeline (data model, JSON in/out, helpers, SolveVCam/Composer/Follow)
    sh_cinemaster.lua, sv_scene.lua   runtime engine (+ GetSceneEntity)
  libs/
    sh_timeline_compile.lua     Timeline -> Shots compiler
    sh_timeline_eval.lua        Evaluate(tl,t) + SamplePath (editor preview / gizmos)
    sh_timeline_validate.lua    static checks surfaced in the editor
    sh_spline.lua               Catmull-Rom / Hermite tangents
    sh_actions.lua              event-action registry + built-ins
    sv_timeline_store.lua       ix.data persistence, Lua export, scene registration
    sh_cinematic_commands.lua   admin commands + CAMI privilege
    cl_flycam.lua               hold-ALT free-fly authoring camera
    cl_debug.lua                3D gizmos + HUD overlay + convars
  derma/editor/                 ixCineEditor / Timeline / Inspector / Menu / ModelBrowser
  nets/                         CAMI-gated netstream handlers
  cinematic_actions/            drop custom RegisterAction files here (sh_example.lua)
  scenes/                       code-defined + exported scenes
```
