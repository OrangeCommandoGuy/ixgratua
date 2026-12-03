# Surface damage: blaster cavities and saber incisions

This is a client-side cosmetic system in `gratua_shaders`. It changes neither BSP/model geometry nor collision. Existing producers supply their actual contact traces; this plugin adds no weapon tracing, damage receiver or particle emitter. The saber consumer lives in `gratua_weaponbase` and is described in `docs/saber-fx.md`.

## Readiness

Implemented prototype, not final visual acceptance. Independent review found a remaining cross-patch continuity defect: a new saber patch can paint its shallower starting cap over an older, deeper groove. Connected endpoints do not establish a continuous recessed surface across spatial, queue or timestamp splits.

The current implementation retains its 32 MiB field layout. A seamless shared-grid replacement has been designed with a conservative 130 MiB logical field-texture cap, but is not implemented or GPU-qualified. The memory/architecture decision remains open; do not describe the present implementation as seamless for long or looping cuts.

## LuaJIT crash containment

Matching local crash reports identify `SanitizeOptions` while creating damage marks, including saber contact and demo impacts. A private Lua state using the installed `lua_shared.dll` reproduces a native access violation when the original sanitizer runs with JIT enabled. Disabling compilation for that function alone completes the same repeated sanitation checks while global JIT remains enabled.

The shared owner therefore calls `jit.off(ix.surfaceDamage.SanitizeOptions)` immediately after defining it, including on reinclusion. It leaves option validation, visual parameters, shaders, render resources and saber effects unchanged. This is a targeted workaround for the native LuaJIT failure, not an engine repair or a GPU-readiness claim. A client reload establishes fresh production loading; a private runtime check does not establish a completed live saber-contact session.

## Try it

In the client console, aim at a broad opaque wall or floor:

```text
ix_surface_damage_demo both
ix_surface_damage_demo wall
ix_surface_damage_demo floor
ix_surface_damage_demo cold
ix_surface_damage_demo live
ix_surface_damage_demo stop
```

The demo searches nearby world surfaces and checks support across its authored footprint. `both` needs a suitable wall and floor. Its impacts have fresh, partly cooled and cold initial ages; curved static grooves, a moving contact and overlapping impacts exercise the same production owners. The moving incision takes six seconds. Walk around the marks: the demo does not move the camera or player.

A startup frame stall can exceed the contact timeout and leave only the initial live stamp. For a timed capture, warm the renderer first, rerun the demo, and record accepted live samples as well as field-update progress. A cooled endpoint is not evidence of a completed progressive-cooling stroke.

`cold` sets only the demo's emission and heat halo to zero without changing depth, geometry, deposition times or global shader settings. `live` restores its emission settings without reheating older sections. `stop` ends its contact handles and removes only demo-owned marks. It does not clear gameplay marks.

## Gameplay API — client realm

Prefer the trace adapters. They require a real hit and reject sky, start/all-solid, nodraw, unsuitable surface flags/materials and unsupported targets.

```lua
local mark = ix.surfaceDamage.CreateBlasterImpact(trace, {
	radius = 4,
	depth = 1.8,
	cooling = 6,
	retention = 180,
	seed = 73
})

local contact = ix.surfaceDamage.BeginSaberContact(trace, {
	width = 2,
	depth = 1.8,
	cooling = 6,
	retention = 180
})

if (contact) then
	contact:ExtendTrace(nextAcceptedTrace)
	contact:End()
end
```

Call `ExtendTrace` as existing blade contact samples arrive; do not fabricate contacts in the surface renderer's draw hook. The saber adapter's actual rendered-blade trace is a presentation producer: its adapter calls only queue CPU-side field segments, while GPU updates and drawing remain in the surface renderer. An invalid trace ends that handle; begin a new one when contact resumes. `End` is idempotent and leaves retained scars. A handle can also end after an interruption timeout; check `contact.ended` before reusing it.

For trusted primitive producers, `Impact(position, normal, entity, options)` and `BeginTrail(position, normal, entity, options)` skip trace metadata filtering. The caller must already have rejected misses, sky, transparent/unsuitable surfaces and unsupported material types. A trail handle exposes `Extend(position, normal, entity)` and `Interrupt()`. There are no client-to-server requests and no server facade: replicate authoritative contacts through an existing trusted gameplay effect owner when needed. Do not install both this mark and a second native scorch at the same producer boundary.

Rigid hosts use entity-local frames; world contacts use a fixed world frame. Players, NPCs, nextbots, ragdolls and scaled models are not supported. Entity-local attachment is not bone deformation.

## Parameters

All scalar inputs are finite-checked and clamped. Options are copied at construction.

| Option | Default | Role |
| --- | ---: | --- |
| `radius` | 4 | Blaster cavity radius in units |
| `width` | 2 | Full saber groove width in units |
| `depth` | 1.8 | Apparent recession in units, not physical excavation |
| `rimWidth` | 0.22 | Melted inner-edge width relative to the cavity radius |
| `irregularity` | 0.16 | Static seeded edge breakup |
| `scorch` | 0.35 | Surrounding char opacity |
| `scorchSpread` | 0.7 | Scorch extension relative to radius |
| `heat` | 1 | Initial local thermal state |
| `emission` | 1.6 | Incandescent material intensity |
| `glow` | 0.35 | Small surface-bound heat halo, not full-screen bloom |
| `cooling` | 6 | Seconds until local heat reaches zero |
| `retention` | 180 | Additional cold-scar lifetime in seconds |
| `coldStrength` | 1 | Cold surface coverage |
| `tileSize` | 96 | Saber patch side in world units |
| `seed` | generated | Deterministic per-impact/stroke variation |

`hotColor`, `warmColor` and `coolColor` accept Colors; defaults are yellow-white, orange and dull red. They control heat, not cold-scar visibility. The sanitizer reduces an oversized groove width when necessary to fit the requested tile and scorch padding.

Groove width is also bounded below by four field texels: `4 * tileSize / 256`. This prevents sub-texel grooves from losing their entire depression between sampled rows; requested widths below that limit are widened.

`/ShaderConfig` exposes server-authoritative `surfaceDamage.enabled`, `maxVisible`, `drawDistance`, `emission` and `glow`. These are not client ConVars. Global emission/glow multipliers of zero provide a system-wide no-emission comparison. No dedicated bloom or dynamic-light pass is installed.

## Rendering contract

A bounded floating-point field atlas records capsule-distance unions, static seeded breakup and interpolated deposition times within each patch. Joins inside one patch share that field; independent patch splits still have the continuity defect noted above. Extending a stroke updates local contact times; it does not reset a trail-wide heat clock.

The surface shader traces down into that field, refines the first intersection, derives recessed-wall normals and applies cavity occlusion, melted-edge shading and independent emission. It draws on a slightly lifted, surface-aligned helper quad. The original depth plane remains intact: there is no `DEPTH0` output and no stencil operation.

Surface materials explicitly enable depth testing and disable depth writes, with a new material identity preventing reuse of older depth-disabled snapshots. A resolved-depth comparison against the helper's support plane rejects off-surface projection. The renderer requests `NeedsDepthPass` while active and warms for one active frame. Readiness also follows the main update path because an earlier `NeedsDepthPass` consumer can return true and prevent later callbacks from executing. Damage draws after opaque geometry, before subsequent translucent geometry. The corrected native foreground-occlusion control remains unverified.

Lighting uses cached scene-light samples in the surface frame, relief normals and a stable world-oriented sculpting approximation. It does not recover the host's exact lightmap, material BRDF, projected-light shadows or internal geometry. Zero scene lighting has no forced luminous cold rim. The small outer scorch is alpha-composited; the interior remains covered independently of heat.

GPU resources and scope bookkeeping are retained by a hidden renderer owner across Lua reinclusion. `GetRenderStats()` exposes detached read-only statistics, not the cache. Cleanup failures are contained; an indeterminate native scope quarantines the renderer without speculative extra pops/ends. `ResetRenderer()` deliberately does not erase that quarantine. This defensive handling is separate from the sanitizer's LuaJIT crash containment.

## Bounds and limitations

- At most 32 retained patches and 16 active trail handles; 16 nearby patches draw by default.
- Two lazily allocated 2048×1024 RGBA16F banks occupy 32 MiB. Slots, meshes and materials are reused. Empty scenes allocate no field atlas.
- At most 16 capsule field updates per frame. New work is queued fairly; a busy contact cannot monopolize every slot.
- Hot and cold use the same ordered bilinear-cell traversal and conservative interval subdivision, avoiding a geometry change when cooling. There is no qualified cheaper cold geometry path. Static SM3 storage and executed work are different: the compiled relief occupies 509/512 documented weighted slots, while grazing cases can execute substantially more texture work.
- The solver has finite cell/interval budgets. Exhaustion keeps the earliest unresolved interval rather than jumping to a later root; that fallback is not an exact first-intersection guarantee. The CPU oracle rejects exhausted cases and is not native GPU acceptance.
- Per-patch deposition spans are limited to 32 seconds to keep half-float timestamps useful. Continued contact starts another patch without resetting older data.
- Depth access limits the configured draw distance to 3500 units. Offscreen, back-facing, distant and secondary-view patches are culled. Extreme grazing views reduce recession and fade coverage.
- Targets must be approximately planar and opaque. Rigid prop collision/render-mesh discrepancies, very tight edges, crossing independently oriented patches and tiny subpixel grooves remain approximation cases.
- Silhouettes, collision, SSAO/SSR and other depth-driven effects still see the original surface. These are apparent cavities, not openings through which the world becomes visible.
- Retention is local to the client session, not saved across map changes/restarts or backfilled to late joiners. Gameplay integration and networking remain opt-in.

## Build and verification

```bash
python -B plugins/gratua_shaders/shadersrc/build_pack.py
bash .agents/skills/gratua-dev/verify.sh surfacedamage shadercfg shaderparams shadermask
```

The pack ships `gratua_damage_ps30`, `gratua_damage_field_ps30` and `gratua_damage_vs30` through the existing version-prefixed mounted-GMA mechanism. Do not hand-rename cached shader names.

The headless suite covers primitive ownership, trace rejection, anchoring, timestamps, split transport, bounds, atlas transactions, cleanup/quarantine, private renderer refresh, localized config captions, pass guards and demo ownership. Source-extracted float32 shader tests cover a finite half-float/bilinear first-intersection corpus. These do not close the cross-patch union defect or establish native appearance, alpha preservation or GPU cost.

Earlier integrated captures on `rp_crisis_ivent` include real wall/floor, front/oblique, emission-zero and heat views. They are bound to their recorded older binaries, not the final reviewed solver. Their foreground comparison failed, and one later capture run had no live field-update progress. Corrected foreground exclusion, final progressive cooling, continuous camera motion, moving-host appearance and practical GPU cost still need a surface-only native acceptance pass. Matching Lua crash reports identify the sanitizer independently of those GPU qualifications; timestamps alone still cannot classify other engine exits.
