local PLUGIN = PLUGIN

--[[
	Feeds the L17 impact unit from real damage: the server sends where a hit
	came from (effects/sv_damageframe.lua) and health is read locally every
	frame. The pass itself early-outs unless a wedge is live, health is below
	the threshold, or a flash is decaying, so this costs nothing when the
	player is healthy and unharried.
]]

netstream.Hook("ixDamageFrame", function(data)
	if (!istable(data) or !ix.shader or !ix.shader.damage) then return end
	if (!PLUGIN:GetOption("damageframe.enabled", true)) then return end

	local severity = math.Clamp(tonumber(data.s) or 0.5, 0, 1)
	local source = data.p

	if (isvector(source)) then
		local client = LocalPlayer()

		if (IsValid(client)) then
			local dir = source - client:EyePos()

			-- the frame is a compass around the border, so height is dropped:
			-- a shooter above and one at eye level share a bearing, and
			-- keeping z would only tilt the wedge off its edge
			dir.z = 0

			if (dir:LengthSqr() > 1) then
				ix.shader.damage.Hit(dir, severity)
			end
		end
	end

	-- world damage with no source still reads: it flashes and drains without
	-- claiming a direction
	if (severity >= 0.6) then
		ix.shader.damage.Flash(severity * 0.75)
	end
end)

-- reused every frame; the pass merges it over the preset
local overrides = {}

PLUGIN:BindToggle("damageframe.enabled", function()
	hook.Add("Think", "ixShaderDamageHealth", function()
		if (!ix.shader or !ix.shader.damage) then return end

		local client = LocalPlayer()
		if (!IsValid(client)) then return end

		local maximum = client:GetMaxHealth()

		ix.shader.damage.health = (maximum > 0)
			and math.Clamp(client:Health() / maximum, 0, 1) or 1
		ix.shader.damage.preset = "standard"

		overrides.ember = PLUGIN:GetOption("damageframe.ember", 1)
		overrides.intensity = PLUGIN:GetOption("damageframe.intensity", 1)
		overrides.lowAt = PLUGIN:GetOption("damageframe.lowAt", 0.45)
		ix.shader.damage.overrides = overrides
	end)
end, function()
	hook.Remove("Think", "ixShaderDamageHealth")

	if (ix.shader and ix.shader.damage) then
		ix.shader.damage.health = 1
		ix.shader.damage.hits = {}
		ix.shader.damage.flashAt = nil
		ix.shader.damage.overrides = nil
	end
end)
