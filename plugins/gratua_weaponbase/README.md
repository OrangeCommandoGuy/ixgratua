# gra'tua weapon base (`gratua_weaponbase`)

The schema's weapon layer: a ranged base (`gc_base`), a unified projectile system
(`ix.projectile` + `gc_projectile`), and the shared client libraries (`ix.fx` VFX
toolkit, `ix.wepModel` world-model renderer, suppression, debug overlay). This file is
the map: what each system does, where its knobs are, and the gotchas to keep in mind
when extending it.

**Debug live with `gc_wep_debug 1`** (client convar) - draws the muzzle spawn point +
fire direction, the eye->aim line (so the muzzle's offset from the sightline is
visible), and a small readout of the weapon's firing mode.

---

## Ranged (`gc_base`)

- **Spread**: bloom per shot (`BloomPerShot/BloomMax/BloomDecay`) with movement / air
  / crouch / ADS multipliers; crosshair ticks open with it.
- **Recoil**: learnable patterns - `RecoilRise/Sway/SwayFreq/Jitter/Kick`, spray index
  resets after `RecoilReset`; optional authored `RecoilPattern` table.
- **World-model kick** (`WorldModelKick*`): the held model jolts on every networked
  muzzle flash (ix.wepModel applies it inside DrawWorldModel).
- **Projectiles** (`gc_projectile`): drawn from the CLIENT muzzle attachment and
  lerped onto the true path over 0.25s (server can't know the real muzzle); LVS-style
  layered bolt VFX with a dynamic-light budget; whiz cracks + suppression vignette
  (`ix.suppress`) for near misses.
- **Charge shots**: muzzle glow + inward motes cue (`PostDrawTranslucentRenderables`).
- Muzzle position: client = attachment, server = hand-bone estimate traced forward
  (`GetMuzzlePos`) - never trust server muzzle for visuals.

## Projectiles (`ix.projectile` + `gc_projectile`)

A projectile is the `gc_projectile` entity driven by a "def" table: movement
(speed/gravity/life), a hit payload (damage/knockback/status) and a stack of
behaviours - bounce, ricochet, pierce, chain, homing, split, returning (boomerang),
and area-of-effect detonation. `ix.projectile.Fire(attacker, origin, dir, defOrName,
overrides)` spawns one. FX styles: `bolt`, `orb`, `rocket` (real model), `arc`,
`thrown` (a real model tumbling end-over-end). Shared with the gratua nextbots.

`ix.projectile.AOE(attacker, pos, opts)` is the area attack: a radius of falloff
damage + knockback + optional status, drawn as **ground-conforming stencil "world
rings"** - each ring stencils a spherical shell against the depth buffer and floods it,
so it snaps onto slopes, stairs and walls instead of floating on one flat plane (the
old `gc_aoe_ring` quad fan, now retired). Net-delivered via `ixGcRing` and registered
client-side into `ix.projectile.rings`, then drawn from `PostDrawTranslucentRenderables`
(`ix.projectile.DrawRings`) like the beams - server `util.Effect` proved unreliable on
this build. Pass `telegraph` for a souls-like ground warning ring that fills, then
detonates; `ringDuration` tunes the impact ring's linger.

## Shared libraries

| Lib | What it is |
|---|---|
| `libs/cl_fx.lua` (`ix.fx`) | the VFX vocabulary: `Glow, Energy, Bolt, Arc, Ribbon` (swept motion trail / swoosh), `WorldRing` (ground-conforming stencil ring), `Sparks, Smoke, ChargeMotes, Light` (managed dlights), colour helpers, additive blend push/pop. Everything draws from this so polish lands everywhere at once. |
| `libs/sh_projectile.lua` (`ix.projectile`) | `Fire, Beam, AOE, SpawnRing, Orbital`, `CanDamage/AreAllies/FindTarget` - shared with the nextbots. |
| `libs/cl_wepmodel.lua` (`ix.wepModel`) | WElements world-model renderer (bones, clientside models, viewmodel bone mods, recoil kick). |
| `libs/cl_suppression.lua` (`ix.suppress`) | the near-miss vignette. |
| `libs/cl_debug.lua` | the `gc_wep_debug` overlay. |

## Net messages

`ixGcBeam` (net-driven beam VFX) and `ixGcRing` (net-driven AOE ring) - both are
delivered as net messages and drawn client-side (each registers into a client list -
`ix.projectile.beams` / `.rings` - that a render hook draws) because a server-only
`util.Effect` proved unreliable here (the beam showed only the muzzle flash; the ring
never showed).

## Hooks

The libs are pure logic + exposed draw functions and hold **no `hook.Add`s of their
own**. The plugin owns the render / HUD hooks in `cl_hooks.lua` (`PLUGIN:HUDPaint`
paints the scope lens, the suppression vignette and the debug readout;
`PLUGIN:PostDrawTranslucentRenderables` draws the beams, the AOE rings and the debug 3D
overlay) and calls into the lib functions (`ix.suppress.Paint`, `ix.projectile.DrawBeams`,
`ix.projectile.DrawRings`, `ix.wepDebug.Draw3D` / `.DrawHUD`). Server hooks live in
`sv_hooks.lua`.

## Ammunition economy

Nothing in the chain is an absolute round count any more — every quantity is relative to
the weapon it ends up in, because the same cell has to serve a 5-round bolt gun and a
150-round repeater.

| | unit | resolves against |
|---|---|---|
| **charge pack** (`base_gcammo`) | fraction of a magazine (`capacityMul`… `charge`, 1.0 = full) | the magazine it is poured into |
| **power cell** (`base_gcmag`) | size class (`capacityMul`: compact 0.5, standard 1, extended 2) | the weapon's `Primary.ClipSize` |
| **magazine contents** (`ix.magcomp`) | ordered FIFO segments of typed rounds | its own `cap` |

So a 100% standard pack fills any magazine exactly once, and a standard cell is exactly one
clip of whatever it is fitted to. `ix.magcomp.Resize` re-fits a cell on insert and returns
`(byKind, previousCap)`; the overflow is handed back as charge packs through
`ix.wepItems.ReturnRounds(client, byKind, capacity)`, so no rounds are ever lost — that is
also what migrates data saved under the old fixed capacities.

**Percentages are the only unit items ever show — there is no round count anywhere in item
text.** The whole point of the model is that one set of cells scales to every blaster
instead of needing an item per clip size, so an absolute count is not just redundant, it is
wrong: it changes meaning the moment the cell moves guns. Cells read `Charge: 50%`, their
size class reads as a share of the clip (`extended (200% clip)`), each composition segment
reports its share, and loading notifies `Loaded 40%`. Real counts live on the **live HUD**
(the reticle's ammo bar reads `Clip1`), which is where they mean something. Splitting a
charge pack asks for a **share of that pack** (1–99%, default 50) rather than a slice of
some magazine — a 40% pack split at 50% gives two 20% packs. The `wepitems` suite fails if
any row on any of the three bases reintroduces a round reference.

**Two ammo systems, chosen by provenance.** A weapon that arrives through an item
(`ITEM:Equip` → `SyncToSWEP`) sets the `MagFed` networkvar and runs the cell economy. One
spawned from the Q menu or a plain `Give` never gets that stamp, so a frame after
`Initialize` it fills its clip, is handed `SpawnClips` worth of reserve and reloads through
`StartAmmoReload` off the stock ammo pool. `ix.wepItems.RecountSpare` reports whichever
reserve applies, so the HUD needs no special case.

The 3D2D panel used to carry a weapon block (name, ammo, charge bar, fire mode). It is gone
— the 2D reticle already shows all of it — and the panel collapsed by the 158 units it
occupied.

## Dual wield (`SWEP.Guns`)

A weapon becomes akimbo by listing its barrels. Each carries its own sound set, pitch range
and damage share; without the list none of it runs.

```lua
SWEP.Guns = {
    {bone = "ValveBiped.Bip01_R_Hand", sound = {"a.wav", "b.wav"}, pitchMin = 102, pitchMax = 112},
    {bone = "ValveBiped.Bip01_L_Hand", sound = {"c.wav"},          pitchMin =  86, pitchMax =  96, damageMul = 1.35},
}
```

- **Which barrel fires is derived from `Clip1`**, not an alternating counter. `Clip1` is a
  predicted field the engine rolls back, so both realms pick the same gun for the same shot
  and a replayed command picks it again — a counter on a plain field would survive the
  rollback and drift the realms onto opposite barrels.
- **It is resolved once per shot** and held in `activeGun`/`activeGunIndex`. `FireShot`
  decrements `Clip1` between emitting the sound and firing the projectile, so re-reading the
  barrel mid-shot would put the bang on one gun and the bolt on the other.
- **Sound and pitch roll on `util.SharedRandom`**, seeded by the barrel index — never
  `math.random`, which is not shared and would give each realm a different sample. Pitch
  precedence is barrel range → barrel fixed → weapon range → weapon fixed.

**Shot sounds: variants and layers.** A `sound` entry is a path, or a table. A table of
paths is **layered** — every entry plays at once, so a report can be built from a body and a
tail instead of one baked file. The two compose, because the random pick returns whichever
entry it lands on:

```lua
sound = "one.wav"                             -- a single file
sound = {"a.wav", "b.wav"}                    -- pick one at random
sound = {{"body.wav", "tail.wav"}}            -- both, layered
sound = {{"body.wav", "tail.wav"}, "c.wav"}   -- pick: the layered pair, or c.wav
```

Layers share the shot's pitch so they stay one sound rather than drifting apart.

**Shots must overlap, and be emitted once.** `CHAN_WEAPON` is a single slot per entity, so it
cut the tail off every previous shot — and on a dual, the second barrel silenced the first.
The default is now `CHAN_STATIC` (`SWEP.SoundChannel`, or `gun.channel` per barrel), which
does not cut itself. That only works once the emission has ONE source, though: `FireShot` is
shared, so on a stacking channel the server's copy and the owner's predicted copy would both
be heard. `SWEP:EmitShot` splits them — the owner plays their own predicted copy (no round
trip), and the server emits to a PAS filter with the owner removed. This is the same split
Source's own `WeaponSound` makes with `filter.UsePredictionRules()`.

**Rendering — no WElements.** The engine already places one world model: it parents the
weapon to the owner's right hand, and `wep:GetPos()/GetAngles()` is the result. So
`ix.wepModel.DrawDual` expresses that transform *relative to the right hand bone* and
re-applies the identical local transform to the left hand, drawing one extra
`ClientsideModel`. Anything the engine does to the primary — animation, lean, the world-model
kick — the offhand inherits for free, with no authored offsets to drift.

> **Why not bonemerge?** These models *are* rigged for it — `cis_blaster.mdl` carries
> `ValveBiped.Bip01_R_Hand`, `weapon_bone`, `flash`, `shelleject`, which is exactly how the
> engine places the primary (that placement is effectively a bonemerge already). But
> `EF_BONEMERGE` matches bones by **name**, and the only hand bone in the model is the right
> one — bonemerging the offhand copy drops it straight back onto the right hand. Mirroring
> the transform is what actually gets a gun into the other hand.

The offhand copy carries the model's own `muzzle_flash` attachment, so the second barrel gets
a real muzzle rather than the hand-bone estimate. `gc_liquidator` is the reference weapon.

## Item tooltips — `ITEM:GetExtendedInfo()`

Ported from ixhl2rp, but structured rather than stringly-typed. There it built one
concatenated block of `"\nLabel: value"` and handed it to `GetColorAppendix` as
`{["red"] = text}`, which the tooltip dumped in as description prose — unaligned, untyped
and unlocalisable. Here it returns **rows**:

```lua
function ITEM:GetExtendedInfo()
    return {
        {L("gcWepDamage"), "20"},
        {L("gcWepRPM"), "1200  (+100%)"},
        "a bare string becomes a description line",
    }
end
```

`cl_gratua_tooltip.lua` renders them through the tooltip's own vocabulary
(`AddGroupLabel` + `AddKeyValue`), so they align and theme like the ITEM INFORMATION block
already does. `extendedInfoGroup` / `extendedInfoAur` / `extendedInfoAccent` title the
group. The old `GetColorAppendix` path still runs for the items that predate this.

Implemented on all three weapon bases, each reading live item data rather than the class
defaults: **weapons** fold their installed attachments into damage/RPM/spread/recoil/reload
and show the delta (`1200  (+100%)`), plus fire mode, cell type, clip and what is loaded;
**cells** show size class, nominal capacity, what they would hold *in the weapon you are
holding*, and a per-kind breakdown of the composition in load order; **charge packs** show
kind, charge percentage, damage modifier and how many real rounds they would yield into the
equipped weapon's magazine.

## Prediction (`gc_base`)

`Deploy`, `PrimaryAttack`, `Reload` and `Think` run inside client prediction, so the
client replays the same command every frame until the server acks it. The weapon's
clip, next-fire time and every `SetupDataTables` networkvar are rolled back before each
replay; **plain Lua fields on the SWEP are not**. Full background:
`gratua_movement/PREDICTION.md` - the same rules, applied to a weapon.

What the engine suppresses on a replay, and what it does not:

| suppressed | `Entity:EmitSound`, `Weapon:SendWeaponAnim`, `Entity:FireBullets` |
|---|---|
| **not** | `util.Effect`, `ParticleEffect`, raw `sound.Play` - once per replay per frame |
| **not** | anything queued on a **timer** - the callback runs later, outside prediction |
| **not** | the realm split - the server pass and the client's first pass both count |

So the rules here:

- **A handling sound belongs to one realm.** Draw, holster and the bolt cycle are
  `if (SERVER)`; the fire sound stays shared because the engine gates it and
  `CHAN_WEAPON` self-replaces anyway. A shared one-shot on `CHAN_AUTO` is the worst
  case - it plays on both realms *and* stacks instead of replacing.
- **Never `timer.Simple` a one-shot from a predicted entry point.** A replayed firing
  command queues another copy; four replays are four plays a frame apart, heard as one
  sound repeated. Use `timer.Create` with a per-entity name (`.. self.EID`) so a replay
  re-arms the single pending timer.
- **Gate manual effects**: `MuzzleFlashFX` returns early on `CLIENT and !IsFirstTimePredicted()`.
- **Gate plain-field accumulators**: `self.bloom` adds and decays only when
  `IsFirstTimePredicted()`, or the client's crosshair opens wider than the spread the
  server actually fired with.
- **Predicted decisions read networked state, not one-shot stamps.** `CanPrimaryAttack`
  refuses off `GetCharging()` (a networkvar, rolled back) rather than relying on the
  `+999` next-fire stamp, which does not survive a replay.
- **Anything that steers predicted state must reach the client.** Attachment mods are
  folded server-side into `ixMods`; the three multipliers that move next-fire time,
  spread and the reload lockout ride networkvars (`RPMMul`/`SpreadMul`/`ReloadMul`, set
  through `ix.wepItems.ApplyMods`) so both realms predict the same numbers.
- **A predicted PLAYER field must be written by both realms, off shared randomness.**
  `DoRecoil`'s view punch (`m_vecPunchAngle`) and the melee lunge (`SetVelocity`, which
  is a *base-velocity* write) are both predicted fields; written server-only, the client
  holds a value it never predicted. The punch is written on both realms from
  `util.SharedRandom` (measured bit-identical across realms for the same command);
  `math.Rand` is **not** shared and must never feed one. The lunge is recorded by
  `SWEP:DoLunge` and spent through move-data by `ix.melee.LungeMove` from `SetupMove`.

  > **The view punch cannot be moved to the client.** Measured on this build: a
  > client-side `SetViewPunchAngles` is stomped back to the server's value within one
  > frame, so routing it through the `gcRecoil` message deletes the punch outright. That
  > message is for the *aim* kick, which lands on the camera plugin's own view angles -
  > a plain Lua channel the engine does not predict - and so stays server-authoritative.

Because `cl_pred_optimize 2` skips re-predicting old commands **while there are no
errors**, a duplicate only appears after some *other* prediction error forces a full
replay - which is why the symptom is intermittent. `bash .agents/skills/gratua-dev/verify.sh wepbase`
replays each entry point offline and counts what the owner hears; it self-validates
with an ungated and a guarded canary.

## Gotchas / invariants

- **Keep render/HUD hooks in the plugin (`cl_hooks.lua`), not in libs** - libs export
  draw functions, the plugin owns the hooks and calls them.
- **Never gate `ClientsideModel` behind `file.Exists(model, "GAME")`** - it returns
  false for many workshop/mounted models that load fine, silently dropping WElements.
  `CreateModels` creates and validity-checks the result instead.
- **Server `util.Effect` is unreliable on this build for non-predicted effects** -
  the beam and the AOE ring both had to move to net-delivered, client-spawned effects.
  Predicted effects (muzzle flash) are fine because the owning client spawns them.
- **Effects PVS**: `util.Effect` filters by `data:GetOrigin()` - it must be a real
  world position, never a colour/payload channel.
- **Clientside entity Initialize runs before the networked position arrives** -
  time-based logic only (see gc_projectile's muzzle blend).
- **`SetVelocity` on players is an impulse** (adds); the gamemode ignores physics
  force on players - that's why knockback uses it.
