local PLUGIN = PLUGIN

PLUGIN:RegisterOptions({
	["surfaceDamage.enabled"] = {
		type = "bool",
		default = true,
		category = "Surface Damage",
		categoryKey = "surfaceDamageCategory",
		helpKey = "surfaceDamageEnabledHelp"
	},
	["surfaceDamage.maxVisible"] = {
		type = "int",
		default = 16,
		min = 1,
		max = 32,
		category = "Surface Damage",
		categoryKey = "surfaceDamageCategory",
		helpKey = "surfaceDamageVisibleHelp"
	},
	["surfaceDamage.drawDistance"] = {
		type = "float",
		default = 2048,
		min = 128,
		max = 3500,
		category = "Surface Damage",
		categoryKey = "surfaceDamageCategory",
		helpKey = "surfaceDamageDistanceHelp"
	},
	["surfaceDamage.emission"] = {
		type = "float",
		default = 1,
		min = 0,
		max = 3,
		category = "Surface Damage",
		categoryKey = "surfaceDamageCategory",
		helpKey = "surfaceDamageEmissionHelp"
	},
	["surfaceDamage.glow"] = {
		type = "float",
		default = 1,
		min = 0,
		max = 3,
		category = "Surface Damage",
		categoryKey = "surfaceDamageCategory",
		helpKey = "surfaceDamageGlowHelp"
	}
})
