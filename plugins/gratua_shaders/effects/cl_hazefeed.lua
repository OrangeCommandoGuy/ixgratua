local PLUGIN = PLUGIN

--[[
	Server-controlled gate and strength for the L16 haze pass.

	Emitters register themselves from wherever the heat is (the onfire status
	does it in its DrawWorld, and explosions can do the same), so this file
	only owns the switch: with the option off the pass drops the frame's
	registrations and draws nothing, which keeps the cost at zero rather than
	drawing a haze of strength zero.
]]

local overrides = {}

PLUGIN:BindToggle("haze.enabled", function()
	if (!ix.shader or !ix.shader.haze) then return end

	ix.shader.haze.enabled = true

	hook.Add("Think", "ixShaderHazeOptions", function()
		if (!ix.shader or !ix.shader.haze) then return end

		local unit = ix.shader.units.haze
		if (!unit) then return end

		-- the option is a multiplier over whatever the active preset asks for
		local preset = ix.shader.GetPreset("haze", ix.shader.haze.preset)
		local base = (preset and preset.strength) or unit.params.strength[2]

		overrides.strength = base * PLUGIN:GetOption("haze.strength", 1)
		ix.shader.haze.overrides = overrides
	end)
end, function()
	hook.Remove("Think", "ixShaderHazeOptions")

	if (ix.shader and ix.shader.haze) then
		ix.shader.haze.enabled = false
		ix.shader.haze.ambient = 0
		ix.shader.haze.overrides = nil
	end
end)
