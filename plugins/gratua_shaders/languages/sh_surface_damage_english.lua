ix.lang.AddTable("english", {
	surfaceDamageCategory = "Surface Damage",
	surfaceDamageEnabledHelp = "Render bounded blaster cavities and saber grooves. Visual only; geometry and collision stay unchanged.",
	surfaceDamageVisibleHelp = "Maximum nearby damage patches drawn in the main world view.",
	surfaceDamageDistanceHelp = "Maximum distance in units for surface damage. Resolved-depth masking limits this to 3500.",
	surfaceDamageEmissionHelp = "Global heat-emission multiplier. Zero preserves cold relief; also set glow to zero for a depth-only comparison.",
	surfaceDamageGlowHelp = "Global multiplier for the small surface heat halo. This is not a full-screen bloom pass.",
	cmdSurfaceDamageDemo = "Preview damage on nearby walls and floors: both, wall, floor, cold, live or stop.",
	surfaceDamageDemoStarted = "Surface-damage preview created. Walk around the marks; the moving contact cools locally behind its tip.",
	surfaceDamageDemoStopped = "Surface-damage preview removed.",
	surfaceDamageDemoNoSurface = "No suitable flat world surface nearby. Aim at an opaque wall or floor and try again.",
	surfaceDamageDemoModes = "Use: ix_surface_damage_demo both | wall | floor | cold | live | stop.",
	surfaceDamageDemoCold = "Preview emission and heat halo are zero. The remaining relief is unchanged.",
	surfaceDamageDemoLive = "Preview emission restored without resetting deposition times."
})
