include("shared.lua")

ENT.shots = {
	[1] = {
		pos = Vector(16.223264694214, 4.27223777771, 50.914302825928),
		ang = Angle(29.243793487549, 179.8010559082, 0),
		fov = 63.9,
		associatedPanels = {"ixGCWorldPanelTest"},
		excludedPanels = {}
	}
}

ENT.storedPanels = {
	["ixGCWorldPanelTest"] = {
		submaterial = "models/kingpommes/starwars/misc/palp_panel_screen1",
		width = 1536,
		height = 1440,
		atlasWidth = 4096,
		atlasHeight = 4096,
		tint = Color(255, 48, 24),
		fps = 30,
		uv = {
			left = 0.66122372008596997,
			top = 0.0043040956474957558,
			right = 1,
			bottom = 0.27950309608492824
		},
		flipX = true,
		flipY = true,
		effects = {
			{
				unit = "crt",
				preset = "ui_hard",
				overrides = {
					scanPitch = 12,
					scanGlow = 0.002,
					bloomGain = 0.3,
					bloomRadius = 1,
					convergence = 1
				}
			}
		}
	}
}
