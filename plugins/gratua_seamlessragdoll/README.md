# Seamless Ragdoll Transition

Makes Helix's ragdoll **get-up** seamless. Instead of the player snapping from
their `prop_ragdoll` straight back to a standing animation, every client blends the
player's bones out of the ragdoll's final pose and into their live animation. The
blend is shaped to read as a *body recovering* — not a crossfade morph — and is
**client-side only**: the server just networks who is ragdolled and when they get up.

The fall *into* a ragdoll is already seamless in Helix (`CreateServerRagdoll` copies
the player's current bone positions and velocities), so for players this plugin only
handles the "out" half of the motion.

The same system is exposed for **any animated entity** — nextbots, NPCs — via a
multi-entity `SetRagdolled`, which builds the pose-matched ragdoll itself and handles
both the fall and the seamless get-up. See [Entities](#entities-nextbots-npcs-) below.

## How it works

1. **Association (server).** Helix tells only the *owning* client about their ragdoll
   (`SetLocalVar("ragdoll", index)` is private). On `OnCharacterFallover`, this plugin
   broadcasts the player ↔ ragdoll pairing to **all** clients, and attaches a
   `CallOnRemove` watcher to the ragdoll (see get-up detection below).
2. **Capture (client, `cl_capture.lua`).** While a player is ragdolled, each client
   snapshots that ragdoll's world-space bone transforms every frame. This is required
   because the `prop_ragdoll` is destroyed on the same frame the get-up happens, so
   the pose has to already be in hand. For the local player it also remembers where
   the camera actually rendered from.
3. **Blend (client, `cl_transition.lua`).** On get-up the server broadcasts the base
   duration. Each client adds a `BuildBonePositions` callback to the player and, every
   frame for the duration, `SetBoneMatrix`es each bone from the captured ragdoll pose
   toward the live animated pose, shaped by the motion model below.

### Get-up detection (why we watch the ragdoll, not the hook)

`OnCharacterFallover(client, nil, false)` is **not** a reliable get-up signal:
Helix only fires it from the explicit `SetRagdolled(false)` branch. The standard
**timed** get-up — what `/CharFallOver` uses — ends with Helix's own `0.33s` timer
calling `entity:Remove()` *directly*, firing no hook at all (verified against Helix
`master` `gamemode/core/meta/sh_player.lua`). What every get-up path *does* share is
that the ragdoll is removed (Helix's own `"fixer"` `CallOnRemove` is what restores
the player). So we attach our own `CallOnRemove` to the ragdoll on fall-over and
treat its removal as the get-up. Anything using Helix's ragdoll API — the
`CharFallOver` command, armor fall-over, `SetRagdolled` — gets the seamless get-up
for free; **no call sites need to change, and no manual integration is required.**

The same removal watcher restores weapon selection from Helix's saved
`ixActiveWeapon` class after its inventory-restoration callbacks have finished.
Timed and manual get-ups reselect the previously held weapon only if the player
still owns it. Death, disconnect, character changes, a newer ragdoll and medical
disarming cancel pending selection; corpse adoption removes the watcher entirely.

Run `bash .agents/skills/gratua-dev/verify.sh ragdoll` for weapon-recovery regressions.

## Motion design

What makes the blend read as a humanoid getting up instead of a *Lego figure
assembling itself*:

- **Forward-kinematics (local-space) blend — the key one.** Lerping every bone's
  **world** transform independently is what produced the "Lego" look: each bone flew
  to its own target on its own path, so joints separated and limbs stretched. Real
  skeletal animation blends in **local (parent-relative)** space, and so do we.
  Because the skeleton is rigid, every bone's length (its offset from its parent) is
  identical in the ragdoll and standing poses — only the local **rotations** differ.
  So each frame we slerp each joint's local rotation, keep the live bone offset, and
  rebuild each bone off its **already-blended parent** down the hierarchy. Limbs stay
  rigid and connected; the body articulates like a real skeleton.
- **Root rights the body.** The root bone blends its whole world transform — rotating
  the body upright and (held back, see height-lag) rising to standing height — while
  the joints un-crumple beneath it. That reads as "push up off the floor", not
  "inflate upward".
- **Shortest-arc rotation (slerp).** Local rotations travel a single axis-angle arc
  (delta `to * fromⁱ`, Rodrigues partial rotation) instead of per-component Euler
  lerping, which swims and corkscrews on the near-90° joint angles a crumpled body is
  full of. Near-180° flips fall back to `LerpAngle` (their arc axis is ambiguous).
- **Root-out stagger.** Deeper bones start a beat later, so the motion ripples from
  the pelvis outwards. In FK this is pure follow-through — children trail their
  parents but, by construction, stay attached.
- **Height lags.** The root's vertical rise is delayed (`frac^1.6`) relative to the
  rest, so the body un-crumples while still low, then comes up to full height last.
- **Adaptive length.** The vertical spread of the captured bones vs. the hull height
  measures how flat the body ended up: a nearly-upright stumble blends in about half
  the configured time, a body flat on the floor takes the full time.
- **First-person continuity.** For the local player, `CalcView` blends the camera
  from the exact point the ragdoll view last rendered at, rising into the standing
  eyes with the same late-vertical feel as the body. The angle target is the live
  view each frame, so the mouse keeps authority and the blend converges onto it.
  If something exotic was rendering (free spectate, scene camera), the view blend
  is skipped automatically.

## Config

| Key | Default | Description |
| --- | --- | --- |
| `ragdollTransitionTime` | `0.65` | Base seconds for the get-up blend; auto-shortened for nearly-upright recoveries. `0` disables it. |

Feel tunables (stagger per depth, max stagger, vertical lag, eye-blend range) are
commented locals at the top of `cl_transition.lua`.

## Testing & debug

Drop in the plugin (it auto-loads with the schema — no integration step) and:

1. In game, run `charfallover 3` — fall over, then auto-get-up after 3 seconds.
   View it in **third person** or watch **another player** get up: in first person
   your own world-model isn't drawn, so you won't see the body blend (the camera
   blend still applies).
2. To trace it, set the debug convars and fall over again:
   - server: `wn7_seamlessragdoll_debug 1` — logs fall-over / get-up broadcasts.
   - client: `wn7_seamlessragdoll_debug 1` — logs `track start` → `first pose
     captured` → `get-up received` → `begin blend` → `blending N bones`.

   Seeing all five client lines means it's running end to end. If it stops at
   `track start` with no `first pose captured`, the ragdoll was out of range or
   dormant (out of PVS) when it was removed.

## Entities (nextbots, NPCs, …)

Helix's `SetRagdolled` is player-only. This plugin adds a multi-entity sibling so any
animated entity can be knocked down and stand back up with the exact same seamless
blend. It's exposed both as a library call and as an `Entity` method:

```lua
-- Knock a nextbot down; it automatically stands back up after 5 seconds.
someNextbot:SetRagdolled(true, 5)
ix.ragdoll.SetRagdolled(someNextbot, true, 5)      -- identical

-- No time = stay down until you stand it up explicitly:
someNextbot:SetRagdolled(true)
someNextbot:SetRagdolled(false)

ix.ragdoll.IsRagdolled(someNextbot)                -- bool

-- Optional 4th arg: { force = Vector, collisionGroup = ..., ixNoReset = true,
--                     freeze = false }
-- force applies a one-shot impulse; freeze=false skips the built-in hide/park so a
-- class can handle its own concealment in OnRagdoll.
```

`Entity:SetRagdolled` never shadows the player version — `player:SetRagdolled` still
resolves to Helix's on the `Player` metatable, and `ix.ragdoll.SetRagdolled` routes
players straight to it, so player ragdolls are completely unchanged.

### Configured entities

Register a class to give it a default get-up time and AI pause/resume callbacks, so
callers don't need to know how the entity works:

```lua
ix.ragdoll.Register("nb_base", {
    time = 5,                                       -- default get-up time
    OnRagdoll = function(ent, ragdoll)              -- server: pause AI
        ent.ixStunned = true
    end,
    OnRestore = function(ent)                       -- server: resume AI
        ent.ixStunned = nil
    end,
})
```

The built-in best-effort `freeze` already hides the entity (the ragdoll is what
shows), makes it non-solid and parks its locomotion, so a stock nextbot won't wander
around invisibly even without callbacks. `OnRagdoll`/`OnRestore` are for the rest
(stopping a behaviour coroutine, hiding a HUD, etc.).

### `OnEntityFallover(entity, ragdoll, bFallenOver)` hook

Fires server-side on every knock-down (`ragdoll` set, `bFallenOver` true) and get-up
(`ragdoll` nil, `bFallenOver` false) — the entity-world parallel of Helix's
`OnCharacterFallover`. Use it for anything not tied to a single class.

## Client API

Exposed on the shared `ix.ragdoll` namespace (and the plugin table) for systems that
drive their own ragdolls — works for any animated entity, not just players:

```lua
-- Track a ragdoll's pose for an entity (player, nextbot, …).
ix.ragdoll.RegisterRagdoll(entity, ragdoll)

-- Blend the entity out of the last captured pose over `duration` seconds
-- (scaled by how upright the body already is).
ix.ragdoll.BeginTransition(entity, duration)

-- Cancel an in-progress blend and remove its bone callback.
ix.ragdoll.StopTransition(entity)
```

## Notes

- The blend is purely visual: hitboxes/collision are the standing player from the
  first frame of the get-up, as in stock Helix.
- The blend is forward-kinematic (local rotations rebuilt down the hierarchy), so
  bone lengths are exactly preserved and limbs stay connected — no stretching or
  "Lego" separation. It assumes the ragdoll and player share a skeleton, which they
  do (the ragdoll is built from the same model).
- Captures are culled by distance and skipped for dormant (out-of-PVS) ragdolls, so
  a player getting up far off-screen simply appears already standing.
- If another `CalcView` (cinematic scenes, camera plugin) wins the hook for a frame,
  only the camera blend yields — the body blend is unaffected.
