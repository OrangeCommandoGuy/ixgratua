# Client scenes

Client scenes register from `cscenes/cl_<id>.lua` at plugin load. Server code starts a scene for one player with `client:SetCScene(id)` and ends it with `client:EndCScene(id)`. Only one CSCENE is active per client; starting another ends the previous one.

## Terminal redscape

Scene ID: `redscape_terminal`.

```lua
client:SetCScene("redscape_terminal")
client:EndCScene("redscape_terminal")
```

Use the first call to enter and the second later to leave. These are server-side Player methods, not console commands.

The scene enters the existing `redscape.terminal` anti-force landscape directly: the large sun, burning horizon and terminal flashes. Entry fades in over 0.75 seconds; exit fades out over 0.5 seconds. It remains active until ended or replaced by another CSCENE. It does not run a timed `antiforce_trip` → `terminal` sequence.

The scene owns one priority-100 redscape stack entry. It disables map silhouettes and covers world-space UI so the landscape replaces the view, while retaining the shader manager's focus-shell suppression. Normal 2D HUD is unchanged. Camera orientation, player position, movement and gameplay state are not modified; this is a client-side visual scene, not a physical teleport or invulnerability effect. It adds no audio.

In third person, the actual player model and its visible attached equipment render as solid black silhouettes after the landscape. The pass uses a scoped unlit material override and ignores the replaced world's depth without writing depth or framebuffer alpha. It does not recolor entities or change their materials permanently. First-person views, secondary render targets and focus shells skip the silhouette. The pass remains through exit fade and then removes itself.

The existing `gratua_shaders` plugin and its mounted ps30 pack are required. No new shader compilation or assets are needed. Shader references resolve when the scene starts, after plugins have loaded.

On exit, previously visible entities reappear and previously hidden entities stay hidden. Scene hooks and async work are removed; only this scene's shader stack entry is popped, leaving other effects intact.

## Verification

```bash
bash .agents/skills/gratua-dev/verify.sh clientscene shaderparams
```

The `clientscene` suite loads the real registry, lifecycle, networking, shader manager and presets. It covers both realms, activation, persistent rendering, black player/equipment drawing, view guards, focus suppression, render-state cleanup after draw errors, exit cleanup, restart during fade, scene replacement and hot inclusion. GPU appearance still requires a live game check.
