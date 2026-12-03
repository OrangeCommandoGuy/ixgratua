# Gra'tua Balance — `!!!gratua_balance`

`/Balance` opens an observatory over the schema's economy, combat and progression. Passive
collectors count what happens, **indicators** turn the counts into a number with a target
band, a confidence interval and a plain-language verdict, **tuners** (config keys) sit next
to the indicators they move, and an **advisor** proposes bounded steps and projects them 24
hours ahead. Nothing in it authors content; it observes, explains and adjusts multipliers.

The plugin is `!!!`-prefixed so `ix.balance` exists before every plugin whose numbers it
scales (`!!!gratua_nextbots` included, "b" sorts before "n").

## Shape

`ix.balance` is **data**: constants, enums, band edges, the field list, the registries and
the two seam functions other plugins call (`Mult`, `PartyShare`). Everything that *does*
something is a `PLUGIN:` method, so a caller reads `ix.balance.BANDS` but calls
`PLUGIN:Evaluate`. Subfolders are hand-included in dependency order by `sh_plugin.lua`.

| file | realm | holds |
|---|---|---|
| `libs/sh_balance.lua` | sh | the library declaration `ix.balance`: every constant and enum (ring sizes, sample gates, `Z95`, `ROLLUP_POWER`, `SCORE_FLOOR`, `BAND_HYSTERESIS`, hook priorities, privileges), `BANDS`, `FIELDS`/`FIELD_INDEX`/`HEADLINE`, the `NEW_TUNERS` / `ADOPTED_TUNERS` catalogues, the empty registries, and `Mult` / `PartyShare` |
| `stats/sh_stats.lua` | sh | the statistics: order statistics and their intervals, Gini, Wilson and count intervals, least-squares slope and trend words, band width / sticky band / score / confidence, power mean, robust z and outliers, downsample and compact |
| `core/sh_state.lua` | sh | rings, reservoirs, bucket encode/decode, decayed maps, the event ring, window derivation, top-row trimming, hour accumulation, series reads, money attribution, snapshot shaping |
| `core/sh_indicators.lua` | sh | `RegisterIndicator`, the 51 indicators, `Evaluate` and `Rollup` |
| `core/sh_tuners.lua` | sh | `RegisterTuner`, `AdoptTuner`, `TunerValue`, `ValidateTuner`, `BandTarget`, `SuggestStep`, `EstimateEffect`, `Advise`, `FlowFactor`, `ProjectSupply` |
| `collect/sv_collect.lua` | sv | the collector helpers the hooks call: pending-hit bookkeeping, weapon and bot keys, first-hit stamps, profiling brackets |
| `runtime/sv_sweep.lua` | sv | the beat and the sweep: samples, supply, item, vendor, quest and weapon sweeps, and the two timers |
| `runtime/sv_history.lua` | sv | `ix_balance_history` — create, save, load, prune, flush |
| `panel/sv_panel.lua` | sv | the CAMI gate, cooldowns, the registry and snapshot payloads, apply, and the four netstream receivers |
| `sv_hooks.lua` | sv | every gamemode hook: the collectors, `DatabaseConnected`, `SaveData`, `InitializedPlugins`, `InitPostEntity` |
| `sv_plugin.lua` | sv | plugin methods that are not hooks: `GetHookCallPriority` |
| `derma/cl_balance_ops.lua` | cl | `ix.balance.ui` (UI constants, tab lists, the client store) plus the UI plugin methods: snapshot merge, series, pending applies, phrase and format helpers, accents, shared paint |
| `derma/cl_balance_parts.lua` | cl | `ixBalanceSpark`, `ixBalanceBars`, `ixBalanceButton`, `ixBalanceTab`, `ixBalanceRow`, `ixBalanceHead`, `ixBalanceTable`, `ixBalanceText` |
| `derma/cl_balance_plots.lua` | cl | the charts: `ixBalanceArea`, `ixBalanceGauge`, `ixBalanceRadar`, `ixBalanceLegend`, `ixBalanceBullet`, `ixBalanceLorenz`, `ixBalanceStack`, `ixBalanceScatter`, `ixBalanceHisto`, `ixBalanceHeat`, `ixBalanceWaterfall` |
| `derma/cl_balance_rows.lua` | cl | `ixBalanceCard`, `ixBalanceTunerRow`, `ixBalanceAdviceRow` |
| `derma/cl_balance_shell.lua` | cl | the `ixGratuaBalance` shell: bar, live strip, rail, detail, signatures, keyboard, PaintOver FX, receivers |
| `sh_commands.lua` | sh | the two privileges and `/Balance` |
| `sh_plugin.lua` | sh | the config keys, the log types, and the hand-includes |
| `languages/` | sh | every label, description, verdict and tuner phrase, english and russian |

The `derma/` files load alphabetically, which is why the charts are `plots` and not `graphs`:
they read `ix.balance.ui` at file scope and that table is created by `cl_balance_ops.lua`.

Load order: Helix auto-includes `languages/` → `libs/` → `derma/`, then `sh_plugin.lua`
hand-includes `stats/` → `core/` → `collect/` → `runtime/` → `panel/`, then `sv_plugin.lua`,
`sv_hooks.lua` and `sh_commands.lua`. Every `PLUGIN:` method therefore exists before Helix
builds `HOOKS_CACHE`.

## What it shows

| Tab | Rail (left) | Detail (right) |
|---|---|---|
| OVERVIEW | domain health scores, then every out-of-band indicator sorted worst first | nine headline cards, the top advice with APPLY |
| ECONOMY / COMBAT / PROGRESSION | every indicator of the domain (P filters to problems, `/` searches) | the indicator card (value, spread, trend, verdict, sparkline of the last 3 h with the band drawn in), its tuners, then its bars, table or lint rows |
| ADVISOR | one row per suggestion | the indicator, the suggestion with its side effects, the tuner, PROJECT 24H (supply projection + estimated indicator moves) |
| EVENTS | tuner changes (who, from, to) and data gaps | the event, and the tuner it touched |

### Indicators

Rates are per **player-hour** over the last 60 closed minutes. Band edges are `BAL.BANDS`
in `libs/sh_balance.lua`.

| id | what | band |
|---|---|---|
| `ecoSupplyOnline` / `ecoSupplyTotal` | credits held online / across the whole database (10 min sweep) | info |
| `ecoFaucet` / `ecoSink` / `ecoNetFlow` / `ecoSources` | credits created / destroyed per hour, net, and by source | info |
| `ecoFaucetSinkRatio` | credits in ÷ credits out | 0.8–1.3 |
| `ecoVelocity` | share of the online supply moving per hour | 0.02–0.3 |
| `ecoGini` | wealth Gini of online characters | 0.2–0.6 |
| `ecoMedianWealth` / `ecoP90Wealth` / `ecoIncomePerPlayerHour` | wealth spread and income | info |
| `ecoAffordability` | median vendor buy price ÷ median wealth | 0.05–0.5 |
| `ecoHoursToAfford` | median price ÷ income per player-hour | 0.25–3 |
| `ecoNegativeBalances` | characters below zero (dialogue takes have no floor) | 0 |
| `vendZeroPriced`, `vendSellScaleHigh`, `vendInfiniteMoney`, `vendSellGeBuy` | vendor lints: free items, sell scale above 1, bottomless buyers, arbitrage loops | lists |
| `questPartyMint` | crew quests minting credits once per party member | list |
| `ecoItemSupply` | most common items across every inventory | table |
| `crewDepotFill` / `crewDecayShare` / `crewRefineRate` / `crewDeadCredits` | crew resource economy | 0.2–0.9 / 0–0.3 / info / list |
| `cmbDmgToPlayersHr` / `cmbFleshToPlayersHr` / `cmbAbsorbShare` | damage aimed at players, damage through, share stopped by shields and armour | info / info / 0.3–0.7 |
| `cmbDmgToBotsHr` / `cmbBotAbsorbShare` | the same for nextbots | info / 0.2–0.6 |
| `cmbPlayerDeathsHr` / `cmbPlayerDownsHr` | deaths and downs per player-hour | 0.3–2 / 0.5–4 |
| `cmbDownToDeath` / `cmbReviveRate` | share of downs ending in death / revive | 0.2–0.6 / 0.4–0.8 |
| `cmbBotKillsHr` / `cmbKD` | bot kills per player-hour, kills per death | 3–30 / 3–15 |
| `cmbKillTimeBots` / `cmbKillTimePlayers` | median seconds from first hit to kill / down | 2–8 / 3–12 |
| `cmbHeadshotShare` / `cmbSustain` / `cmbBotLethality` / `cmbMeleeShare` | headshots, healing ÷ damage through, falls caused per bot-hour, melee share | 0.1–0.4 / 0.3–1 / 0.05–0.5 / info |
| `cmbWeaponTable` / `cmbWeaponOutliers` / `cmbBotClassTable` / `cmbUntunedWeapons` | per-weapon and per-bot-class tables, robust-z outliers, blasters still on template numbers | tables / lists |
| `prgCrewXPHr` / `prgTimeToNextLevel` / `prgLevelSpread` / `prgQuestCompletionsHr` / `prgUnspentTraitPoints` | crew XP rate, hours to the next level, level spread, quests, unspent trait points | info / 1–8 / 0–10 / info / info |

## How a number becomes a verdict

An indicator's `Compute` returns **three** things: the value, the sample count, and an
optional confidence interval. Everything downstream is driven by those.

1. **The interval decides whether the band was really missed.** A proportion
   (revive rate, headshot share, down-to-death) carries a Wilson score interval; a rate over
   an exposure (deaths per player-hour) carries a Poisson-style count interval; a median
   carries an order-statistic interval. `BandOf` reports `ok` when the value sits outside
   the band but the interval still overlaps it, and marks the result *uncertain* — so a
   single unlucky hour cannot paint a card red.
2. **Bands are sticky.** `StickyBand` needs the value to travel `BAND_HYSTERESIS` (8 % of
   the band width) past the edge before the verdict flips back, which stops a value parked
   on an edge from flickering between green and amber every refresh.
3. **The score is a distance, the confidence is a weight.** `ScoreOf` is 100 inside the
   band, falling linearly to 0 one band-width outside. `ConfidenceOf` ramps 0→1 between the
   sample gate and three times the gate; it never changes the score, only how much the score
   counts in the rollup (floored at `MIN_CONFIDENCE_WEIGHT`).
4. **The domain score is a worst-weighted power mean**, not an average.
   `PowerMean(entries, ROLLUP_POWER = -1)` is the weighted harmonic mean over scores floored
   at `SCORE_FLOOR = 10`, so one indicator at 0 drags the domain down hard instead of being
   diluted by a dozen healthy ones. A domain still needs `MIN_ROLLUP_WEIGHT` of **raw**
   indicator weight before it scores at all — the gate reads the unweighted definition
   weights, so low confidence can lower a domain but can never silence one.
5. **A lint with nothing to lint does not pass.** Any indicator that is not a plain value
   gets `minSample = MIN_POPULATION`, so the four vendor lints score nothing on a map with
   no vendors rather than reporting a clean sheet.
6. **Trend is a slope, not a difference.** `TrendOf` least-squares fits the last
   `TREND_POINTS` samples and normalises the slope by the mean, so the arrow reflects the
   whole window instead of the last two points; `TREND_DEADZONE` keeps a flat line flat.

Grey dot = not enough samples yet, and the card says how many more it needs.

## The charts

Every chart is its own panel, paints from data already in the snapshot, and falls back to a
dashed placeholder rather than an error when its data is missing.

| chart | where | reads |
|---|---|---|
| `ixBalanceGauge` | overview, one overall plus one per domain | the rollup scores, drawn as a 270° arc with ticks at the fair and good thresholds |
| `ixBalanceRadar` | overview | the twelve worst scored indicators as a polygon, each vertex tinted by its own band |
| `ixBalanceLegend` | overview, beside the radar | the same axes as named rows with a score bar, so the polygon does not have to carry twelve labels around its rim |
| `ixBalanceBullet` | every banded indicator | the value against its band with the confidence interval drawn as a whisker |
| `ixBalanceArea` | every indicator with a series | the last three hours with a gradient fill, the band as a strip, a min/max envelope behind the mean line, and a hover crosshair with a formatted readout |
| `ixBalanceLorenz` | `ecoGini` | the wealth Lorenz curve against the equality diagonal, the gap hatched, Gini printed |
| `ixBalanceStack` | the flow indicators | a stream of credits created and destroyed per source over the window, faucets above the axis and sinks below |
| `ixBalanceWaterfall` | the flow indicators | each source's net contribution as a floating bar, ending on the net total |
| `ixBalanceScatter` | the weapon table and outlier lint | damage per hit against kills per hundred hits, bubble area is hit count, robust-z outliers ringed and labelled, median crosshairs drawn |
| `ixBalanceHisto` | indicators backed by a reservoir | the sample distribution with the median marked |
| `ixBalanceHeat` | `ecoSupplyTotal` | credits created per hour as a day by hour grid over the last week |

The overview health strip is a row of four gauges, then a square radar, then the legend in
whatever width is left. A gauge sizes its own arc from whichever of width or height binds
first and reports that through `Geometry`, which is what the suite asserts against; the radar
drops its rim labels whenever the legend is showing them instead. Below roughly 150 reference
pixels of spare width the legend hides and the radar takes the room.

The extra payload is small and bounded: a 21-point Lorenz curve, six 12-bin histograms, and
one downsampled 24-point pair per **active** money source. The heatmap ships only on open and
the client keeps it across delta refreshes. A detail pane rebuilds on a chart fingerprint
(sample counts, stack totals, curve length), not on the chart contents, so a moving histogram
does not rebuild the pane under the cursor every two seconds.

## Tuners

A tuner is metadata over an `ix.config` key: domain, range, step, format, and which
indicators it moves with what direction and elasticity. Applying one goes
`ixBalanceApply` → server re-checks `Helix - Manage Balance` → `PLUGIN:ValidateTuner`
(kind, clamp, snap) → `ix.config.Set` (Helix persists and broadcasts it) → log type
`balanceTunerSet` → ack. The КОНФИГ page shows the same keys under the "Balance" category.

**New keys this plugin owns** (`sh_plugin.lua`): `defaultMoney` (Helix's own key, re-homed
under Balance with a range; `gratua_pcs` consumes it unchanged), `economyPrice`, `economySell`,
`economyQuestMoney`, `economyQuestSplitParty`, `economyDialogueMoney`,
`combatPlayerDamageTaken`, `combatBotDamage`, `combatDamageToBots`, `combatBotHealth`,
`combatHealing`, `progressionCrewXP`, `balanceProfile`, `balanceHistoryDays`.

**Adopted keys** are registered in `InitializedPlugins` only when their owner added them:
crew capacities/decay/quota, vendor range/spawn, the medical `Healing*`/`Down*`/`Bleedout*`
keys, shields, stamina, `nbProficiency`/`nbMaxBots`/`nbMaxSpawnPerTick`, crew XP curve,
creation points. `AdoptTuner` copies the owner's range out of `stored.data.data` and infers
`decimals = 0` from an integer default, so an adopted slider matches its own config page.
Missing ones are counted in the footer.

**Seams** — the only edits outside this folder, each one line or two:

| file | reads |
|---|---|
| `gratua_vendor/meta/sh_vendor.lua` `GetPrice` | `economyPrice` on the buy branch, `economySell` on both sell branches (shared, so the client agrees) |
| `gratua_quests/libs/sv_quest.lua` | `economyQuestMoney` on the grant, `PartyShare` on the party loop (a copy of the reward, never the def) |
| `gratua_dialogues/meta/sh_dialogue.lua` `GiveCredits` | `economyDialogueMoney` |
| `!!!gratua_nextbots/.../nb_base/unitClasses.lua` `SelectClass` | `combatBotHealth` |
| `gratua_medical/sv_healing.lua` | `combatHealing` in the heal scale, plus the new `OnMedicalHealed(client, delta)` hook on the tick |
| `gratua_crew/meta/sv_crew.lua` `AddXP` | `progressionCrewXP`, plus the new `OnCrewXPGained(crew, amount)` hook |

Damage to players, bot damage to players and player damage to bots are hook-only
(`CalculatePlayerDamage` / `EntityTakeDamage` at priority 2001, before the shield layer).

## The advisor

For every gated indicator outside its band, each linked number tuner gets a
target-seeking step: `tuner × (target ÷ observed) ^ (dir ÷ elasticity)`, limited to 25 % of
the current value per apply, clamped to the tuner's range and snapped to its step. The
target is the band edge pulled `BAND_TARGET_INSET` inside the band, so a suggestion aims at
comfortable rather than at the cliff. The two strongest tuners per indicator are kept,
ranked by how far out of band the indicator is; the second is flagged as the alternative,
and every other indicator the tuner moves is listed as a side effect. PROJECT 24H steps
the money supply hourly with the tuner's flow factors applied to the observed per-source
rates, and estimates the linked indicators with the same power law. Weapon outliers use a
robust z (`MAD_SCALE` × deviation from the median ÷ MAD, plain z when MAD is 0) at |z| ≥ 2
over weapons with 30+ hits.

## How it measures, and what it costs

Every collector is a `PLUGIN:` hook in `sv_hooks.lua` that adds to the open minute bucket
and returns nothing. A 15 s timer closes the bucket when the wall-clock minute changes
(array of ~65 numbers, ring of 180 minutes ≈ 190 KB), decays the per-weapon / per-bot-class
/ per-item maps, samples players, bots, online wealth and crews, and rolls an hour into the
`ix_balance_history` table (one row per hour, pruned to `balanceHistoryDays`). A 600 s
sweep runs the two SQL reads (money supply, item counts) and the vendor / quest lints.
No `Think`. The panel refreshes every 2 s while open, ships appends rather than series,
and rebuilds only the pane whose content signature changed. `balanceProfile` times the
collectors with `SysTime` and the footer shows collectors ms/min, close ms and snapshot KB.

## Notes

- This plugin loads **before the UI toolkit**. No client file reads `ix.gratua` at file
  scope; every panel resolves it inside its methods.
- `L()` is a `string.format`, so a phrase that carries `%s` cannot be probed for presence by
  calling it without arguments, and a bare `%` in a label throws. `PLUGIN:HasPhrase` reads
  `ix.lang.stored` instead and labels write `%%`.
- Toolkit buttons and toggles are `Focusable`: a click hands them keyboard focus, after
  which TAB walks a focus ring across the bar and ESC no longer reaches the shell. The bar
  and the rows use the plugin's own `ixBalanceButton` (no focus grab), and the shell
  reclaims keyboard focus every frame from any child that is not a text entry.
- The search entry is embedded flat with its own font; a non-flat toolkit entry re-applies
  its height every layout and shifts its docked neighbours.
- Money is observed through Helix's own `CharacterVarChanged` (the generated `SetMoney`
  fires it) and attributed by walking the stack to the first frame outside the framework.
  Nothing is detoured.
- Players never reach `PostEntityTakeDamage` with `took` set, so player damage is read in
  `CalculatePlayerDamage` (pre-layer) and `PlayerHurt` (committed). A downed player at 1 HP
  re-enters `HandlePlayerDeath` on every hit; only hits from above 1 HP count as lethal.
- Runtime toggles are `ix.config`; nothing else is persisted except the hourly history.

## Driving it

- `/Balance` needs `Helix - View Balance` (admin). Applying needs `Helix - Manage Balance`
  (superadmin).
- A fresh install or a change to any `derma/` file needs a map change: client files ride
  the boot datapack.
- Keys: TAB / 1–6 tabs, ↑↓ select, `/` search, P problems only, A auto-refresh, R refresh,
  ESC close (also closes the search field first).

## Tests

- `bash .agents/skills/gratua-dev/verify.sh balance` — `tools/balance_test.lua` (391
  assertions): rings, buckets, derive, gating and bands, the statistics (intervals,
  hysteresis, power mean, slope, Gini, robust z), rollup with confidence weighting and the
  population gate, advisor, projection, tuner registry and adoption, attribution, collectors
  with their priorities, sweeps over string-typed SQL rows, history upsert/prune/load, the
  panel gate, the library shape (data on `ix.balance`, behaviour on `PLUGIN`), and that
  every indicator, verdict and tuner has a phrase in both languages.
- `bash .agents/skills/gratua-dev/verify.sh balanceui` — `tools/balance_layout_test.lua`
  (330 assertions): the real panel in the Derma simulator over a toolkit stub with the exact
  export set, every tab and rail row at three resolutions, painted, plus the signature
  gating, every chart including each one painted with no data at all, and a fitting pass that
  asserts no child of the health strip leaves its box and every gauge arc stays inside its
  own at five awkward aspect ratios.
- The `vendor`, `quest` and `crew` suites load `libs/sh_balance.lua` first, because their
  seams read the multipliers.
