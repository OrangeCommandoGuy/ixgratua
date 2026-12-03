# Footsteps

The core every footstep sound in the schema goes through. It replaces the engine's
distance-based step timer with one driven by the player's actual foot bone animation,
and owns the registry that lets any other plugin change what a step sounds like.

Loads as `!!` so the registry exists before `gratua_armor`, `gratua_charclasses`,
`gratua_equipment` and the schema factions register into it.

## How a step happens

1. The engine's own footsteps are muted (`PlayerFootstep` returns `true`,
   `PlayerStepSoundTime` returns a large finite millisecond value).
2. Each frame, the **owning client** reads its own foot bones, traces down from each
   foot, and runs `ix.footstep.StepUpdate` to decide whether that foot just planted.
3. On a step the client plays it locally and sends `ixFootstep` to the server.
4. The **server** validates and rate-limits the claim, relays it to everyone in range
   *except* the sender, and fires `PlayerFootstepEmitted` exactly once.
5. Receiving clients resolve the sound from the stepping player's networked set.

Only the owning client runs bone maths, only the server is authoritative, and the
gameplay event fires once per step no matter how many people heard it.

## Sound sets

A set is what a step sounds like. Register one from any plugin's `sets/` folder or at
load time — the registry is shared, so client and server agree.

```lua
ix.footstep.RegisterSet("beskar", {
    name = "fsSetBeskar",
    left = "gratua/footsteps/beskar_left.wav",
    right = {"gratua/footsteps/beskar_right1.wav", "gratua/footsteps/beskar_right2.wav"},
    materials = {
        metal = {sound = "gratua/footsteps/beskar_metal.wav"},
        grass = {sound = "gratua/footsteps/beskar_soft.wav"}
    },
    volume = 1.35,
    pitch = {82, 92},
    level = 82,
    minDelay = 0.26,
    plantHeight = 5.3,
    raiseHeight = 9
})
```

Every field is optional. A set with no `left`/`right`/`sound` falls through to the
world surface's own step sounds, so `volume`, `pitch` and the timing fields on their
own are enough to make a heavier or lighter version of the default. `silent = true`
mutes the player entirely.

Shipped sets: `surface` (the default, world sounds), `heavy`, `light`, `silent`.

## Targeting a set

Highest priority wins. Each layer is one line:

```lua
ix.footstep.SetForModel("models/cuun/male_z1kko.mdl", "heavy")
ix.footstep.SetForFaction(FACTION_MANDALORIAN, "beskar")
ix.footstep.SetForClass("operative", "light")      -- ix.charclass id, not a Helix class
ix.footstep.SetOverride(client, "silent")          -- runtime, server-side
```

For an item, declare it on the item table — it applies while the item is equipped:

```lua
ITEM.footstepSet = "beskar"
ITEM.footstepPriority = 10    -- optional; highest wins when several are worn
```

Order, lowest to highest: `model` → `faction` → `charclass` → `item` → `override`.
A layer naming a set that was never registered is skipped rather than silencing the
player. Anything unmatched lands on `surface`.

Need a rule none of those cover? Register a provider:

```lua
ix.footstep.AddProvider("wounded", 45, function(client)
    return client:GetNetVar("bleeding") and "light" or nil
end)
```

Ties break by provider id so both realms resolve identically.

The resolved set is recomputed on character load, spawn and model change, plus a
one-second sweep that catches equip/unequip (Helix has no generic equip hook). Call
`ix.footstep.Refresh(client)` on the server to force it.

## Hooks

- `PlayerFootstepSuppress(client)` — return `true` to mute this player's steps.
  This is the one to use; `PlayerFootstep` now only reaches the engine's own steps,
  which are muted anyway. `gratua_movement` (slide, restricted, dodge) and
  `gratua_weaponbase` (melee commit) already answer it.
- `PlayerFootstepEmitted(client, position, side, setID)` — server-side, fires exactly
  once per step. This is the one to hang gameplay off; the trait trigger `OnFootstep`
  is wired to it.

## Config

`footstepAnim` (master switch — off restores engine footsteps), `footstepPlant`,
`footstepRaise`, `footstepDelay`. A set's own timing fields override these per player.

## Tests

`bash .agents/skills/gratua-dev/verify.sh footstep` — registry, provider precedence,
sound selection, the volume model, and the foot state machine, including the
frame-rate-independence regression.
