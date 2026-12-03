# Gra'tua Medical

Heal-over-time treatment, an animated last stand, and bleedout before death. Ported from
Helix's bundled `medical` plugin (Willard Networks) and rebuilt for this schema.

## The three stages

```
alive ──damage──> LAST STAND ──clock runs out──> BLEEDOUT ──clock runs out──> dead
                  crawls, animated               ragdolled, accept-death        │
                  revivable by anyone            stopped by any bandage         │
                  self-revive costs an item      stands up at WakeupTreshold    │
                       │                              │                         │
                       └──── oversized single hit ────┴────────────────────────>┘
```

Entry point is **`PLUGIN:HandlePlayerDeath`** (`sv_hooks.lua`), which `gratua_statuseffects`
calls the moment it clamps a player's health to 1 (`plugins/gratua_statuseffects/sv_hooks.lua`).
Returning `false` stops it falling through to its own kill. The order inside that hook is
deliberate: an oversized hit kills from **any** state, so a finisher on a crawling character
still works; only then does the current state decide whether this collapse is the first (last
stand) or the second (bleedout).

"Oversized" is judged on the killing blow's raw damage against **max** health
(`DownGibFraction`, default 75%), never on how much health was left — chip damage finishing off
an already-hurt character always earns them their last stand.

## Layout

| File | Realm | Holds |
|---|---|---|
| `libs/sh_medical.lua` | shared | `AdvanceHealing` (pure), passive-regen term, examine wording. No entity surface — this is what the `medical` suite drives. |
| `libs/sh_down.lua` | shared | `IsLethalBlow`, revive range/clock/progress maths, the anim-kind → sequence table. Also pure. |
| `libs/sh_vitals.lua` | shared | The injury-feedback model: shock/flash envelopes, the injury and exhaustion ramps, the heartbeat, hit bearing and edge weights. Pure, and the second thing the `medical` suite drives. |
| `meta/sv_laststand.lua` | server | `ix.meta.lastStand` — one downed player's revive record. Reviver handoff, revive and self-revive ticks, and the `progress`/`selfProgress` defaults. |
| `sv_healing.lua` | server | The 5-second tick, `OnSetHealing`, bleedout countdown, logs, owner-only healing sync. |
| `sv_down.lua` | server | The last stand: enter/revive/expire, weapon holstering, and the 0.1 s sweep over `ix.medical.downed` that drives each record. |
| `sv_vitals.lua` | server | `SendShock` — turns a hurt event into one coalesced `ixMedicalImpact` to the victim only. |
| `sv_hooks.lua` | server | `HandlePlayerDeath` and the spawn/death/damage/character hooks. |
| `cl_hooks.lua` | client | Netstream receivers, `ix.medical.GetInjuredText`, and the per-spawn vitals reset. |
| `cl_vitals.lua` | client | The only place that draws the feedback: the colour grade, the aberration and blur passes, and the edge vignettes. |
| `cl_down.lua` | client | The downed overlay and the revive prompt (drawn, never a panel — the player is still crawling under it). |
| `derma/` | client | `ixMedicalBleedoutScreen`, `ixMedicalDeathScreen`, both on the `ix.gratua` toolkit. |
| `items/base/sh_medical.lua` | shared | `base_medical`. Items live in `plugins/medicalitems/items/medical/`, which Helix binds to this base **by folder name**. |

The crawl itself is **not here** — it is a `gratua_movement` module,
`plugins/gratua_movement/movement/sh_downed.lua`, documented in that plugin's `MODULES.md`.
This plugin owns the state; that module owns what the state does to movement and the body.
Delete this plugin and the module goes inert.

## Getting picked back up

Three ways, and each one is meant to feel different:

- **Someone helps you** — they hold `+use` while looking at you from inside `DownReviveRange`.
  Letting go bleeds the progress back down twice as fast as it built, so an interrupted revive
  costs something rather than being a checkpoint to return to.
  `laststand_startrevive` is the **helper's** kneel-down and plays on them, not on the casualty,
  who stays in their idle until `laststand_standup` takes them up. That works because
  `sh_downed`'s `CalcMainActivity` looks for a scripted clip *before* it checks whether the
  player is down, so the netvar drives a perfectly healthy helper too.
- **You patch yourself** — hold `+reload` for as long as `laststand_selfrevive` runs. It consumes
  one item flagged `ITEM.selfRevive`, re-validated at the moment of use so an item dropped or
  traded during the wind-up does not still count. `DownSelfReviveTime` is only the fallback for a
  model that never shipped that clip.
- **Someone treats you in place** — ordinary healing that carries you past `WakeupTreshold` stands
  you up on its own, so working on a downed casualty is never wasted effort.

The self-revive hold is tracked from the **bind events**, not from `IN_RELOAD`. That bit cannot
reach the server: the client hook returns true to suppress the bind (so a crawling character does
not also reload) which stops `+reload` ever setting it, and `sh_downed`'s `StartCommand` strips
`IN_RELOAD` out of the command on top of that. Reading the bit reset the progress to zero every
tick and the self-revive could never finish.

## Healing model

Four pools on the `healing` character var (persisted, `fieldType = ix.type.text`):

- **bandage** — a reservoir that converts to real HP at `HealingRegenRate`/minute.
- **disinfectant** — a countdown that multiplies that rate by `HealingRegenBoostFactor` while
  it lasts, and burns off at double speed with no bandage to boost.
- **painkillers** — converts to **fake health**: HP you have but have not earned. When
  `HealingPainkillerDuration` expires the fake health decays back out at
  `HealingPainkillerDecayRate`, and enough of it kills.
- **healingAmount** — the bank. Source carries integer HP only, so the per-tick fraction is
  banked here and spent on a later tick rather than rounded away. Round it off and passive
  regen (whose whole term is a small fraction) stops dead and every bandage under-heals.

`ix.medical.AdvanceHealing(healing, ctx)` is the whole model, pure, returning an integer health
delta plus the events the caller must act on (`fullyHealed` / `noHealth` / `overdose`).

## Injury feedback

Two halves that deliberately do not look alike. **Transient** is loud and brief — it punctuates.
**Sustained** is quiet and permanent — it informs. Mixing the two registers is what makes a damage
overlay read as a red filter you fight through rather than as being hit.

- **Transient.** `SendShock` fires from `PlayerHurt` and sends one `ixMedicalImpact` to the victim.
  The client pushes it into two decaying channels: `shock` (chromatic aberration, blur, camera
  trauma) and `flash` (the red edge bloom and the directional wash). Both **accumulate and decay**
  rather than restarting a timed window, which is what stops automatic fire strobing — sustained
  fire holds the level up instead of retriggering it.
- **Sustained.** `injury` ramps from `INJURY_START` (50% health) to `INJURY_FLOOR` (5%) and drives
  desaturation, darkening, the vignette and a heartbeat that beats faster the worse it gets.
  `exhaustion` does the same from 40% stamina, far more weakly. Neither is a threshold: stamina is
  client-predicted and only resyncs on a >5 drift, so a threshold would flicker around the resync
  where a ramp only wobbles.

Health is read raw, so **painkiller fake health suppresses the cue** — the drug masks the pain.
That is the opposite of `GetInjuredKey`, which subtracts fake health on purpose because a bystander
examining you should not be fooled.

### Rules the render layer must not break

- **No drawing when well.** `IsVitalsFXIdle` gates every pass and every vignette, so a healthy,
  rested, unhurt player costs no full-screen pass and no `DrawRect`. The suite asserts the *model*
  returns idle; that the render layer honours it is only provable in-game. It is not literally
  zero — sampling and resolving still run each frame — but it is a few dozen arithmetic ops.
- **Every output is capped** (`MAX_*`). A player being shot has to still be able to see and fight.
  The suite sweeps the whole input space for a breach **and** asserts every cap is reachable — a
  cap the terms cannot hit asserts `x < y` where `x` never approaches `y`, which reads as a
  readability guarantee while guaranteeing nothing. Two of the six were exactly that until the
  sweep started checking it.
- **`medFXScale` 0 is the accessibility opt-out** and has to reach every channel, not most.
  `medFXBlur` separately kills the motion blur for motion sickness. Both are pinned by the suite.
- **Resolve `render.DrawMerc*` at call time, never at file scope.** Plugins load alphabetically, so
  `gratua_medical` loads *before* `gratua_shaders`: a `local DrawCaber = render.DrawMerc…` at the
  top of the file binds `nil` forever and fails silently. `gratua_cinematictools/fx/cl_postfx.lua`
  is the reference for the guarded form.
- **Masking follows what the shader stack already does.** Only motion blur, DDoF, outline and
  posterize call `ix.shadermask` — the shipped chromatic aberration and colour correction do not.
  So the blur pass here is masked and the other two are not. The mask is a *box*, so masking a
  1–2 px RGB split would trade an invisible seam for a visible rectangle around the 3D2D HUD.

### Why this is not an `ix.trip`

`gratua_trips` owns fixed-duration, server-started experiences and would supply the pump, the
envelope and a suite for free. It is still the wrong host: a trip is keyed by id in
`ix.trip.active`, so a second `StartTrip` **restarts** the window — one per bullet is exactly the
sawtooth the accumulate-and-decay model exists to avoid. Its lifecycle is also per-event, and the
sustained half is not an event at all: low health has no start, no end and no duration to give.
What is borrowed is the *idiom* — a `RenderScreenspaceEffects` pump, `DrawColorModify`, and
existence-guarded `render.DrawMerc*` calls.

### What the packet does not carry

`ixMedicalImpact` is `(fraction, dirX, dirY)` to the victim alone. `dirX/dirY` is a **bearing in
the victim's own view space** at the moment of the hit — no position, no range, no attacker
identity, no damage type. Hits inside `IMPACT_WINDOW` (50 ms) coalesce into one message, so a
shotgun is one packet and one heavy punch rather than eight of each.

Camera shake is not reimplemented: the client feeds `ix.camera.AddTrauma`, which the rig already
sums into the view alongside `GetViewPunchAngles` (`gratua_camera/meta/cl_stages.lua`).

## Extension points

- `GetMedicalHealScale(givenBy, healType)` → multiplier. Replaces the source plugin's hardcoded
  WN skill scalars; nothing consumes it yet, so heals apply at face value. Wire a medic skill
  here rather than in the item base.
- `ApplyMedicalBoosts(character, boosts, item)` — the authored `ITEM.boosts` tables (adrenaline,
  morphine) are handed off here instead of to the WN-only `ix.special`. `gratua_statuseffects`
  is the natural consumer.
- `OnPlayerDowned(client)` / `OnPlayerRevived(client, byClient)` / `OnPlayerBleedout(client)`.

## What was dropped from the source plugin

`ix.fights` (turn-based firefights), `ix.action`/`CanDoAction` (action-XP gating),
`ix.special`/`SetSpecialBoost`, `GetSkillScale("bandage_skill"/"disinfectant_skill")`, Combine
tags and vortigaunt kill handling, `willardnetworks/*` materials, the WN font set and
`SScaleMin`, and the `DrawImportantBars`/`DrawAlertBars`/`GetPlayerESPText` HUD contract — none
of which exist in this schema. Raw `net.*` became `netstream` throughout, and the healing sync
now goes to its **owner only**: everyone else learns the coarse state from the networked
`bleedout` character var, and the examine wording degrades to the plain health-fraction
branches without a healing table, which is the right answer for a bystander anyway.

The framework copy is deleted from `helix/plugins/`, and `gamemode/sh_supersede.lua` keeps a
fresh checkout of that separate repository from resurrecting it.

## Configs

`Medical`: `HealthRegenTime`, `HealingRegenRate`, `HealingRegenBoostFactor`,
`HealingPainkillerRate`, `HealingPainkillerDuration`, `HealingPainkillerDecayRate`,
`BleedoutTime`, `WakeupTreshold`, `bleedoutGodmode`.

`Last Stand`: `DownEnabled`, `DownTime`, `DownGibFraction`, `DownCrawlSpeed`, `DownReviveTime`,
`DownReviveRange`, `DownReviveHealth`, `DownSelfReviveTime`, `DownAllowWeapons`.

Client options (`Injury Feedback`): `medFXScale` (0–100, default 100) scales every injury effect
and **0 turns them all off**; `medFXBlur` (default on) is a separate kill switch for the impact
motion blur. Everything else about the feedback is a constant in `libs/sh_vitals.lua` — deliberately
not a convar, since a live refresh already picks up an edited constant and an archived convar value
would outlive it.

`DownAllowWeapons` off (the default) holsters the weapon for the duration, strips
`IN_ATTACK`/`IN_ATTACK2`/`IN_RELOAD` from every command, and uses the unarmed crawl clips. On,
it keeps the weapon and selects the `_wep` crawl variants, falling back to the bare clip on a
model that never shipped them.

## Commands

`/CharGetHealing`, `/CharStopBleedout`, `/CharDown`, `/CharRevive` — all admin-only.

## Tests

```bash
bash .agents/skills/gratua-dev/verify.sh medical prediction
```

`medical` covers the healing bookkeeping, the collapse gate, revive maths and the crawl
direction mapping (a left/right swap there is invisible to every other check). `prediction`
covers the crawl's stateless re-derive across a replayed command.

`medical` also drives the injury-feedback model: that it is idle at full health, that suppression
holds under the last-stand overlay, that no combination of injury, exhaustion and gunfire breaches
a readability cap, that `medFXScale` 0 silences every channel, and that the hit bearing does not
mirror left/right — the same trap as the crawl, and just as invisible without an assertion.

The suite cannot execute a `Paint` or a render pass, so it proves the **model** and nothing about
the pixels. The screen side is verified in-game over `plugins/!!!!gratua_debugtools/BRIDGE.md`:
hook registration by `debug.getinfo` line number, then framebuffer captures of a burst, of low
health, and of the two combined.
