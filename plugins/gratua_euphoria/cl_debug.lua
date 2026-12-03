local PLUGIN = PLUGIN

local IsValid = IsValid
local ipairs = ipairs
local pairs = pairs
local Vector = Vector
local Color = Color
local render = render
local draw = draw
local util = util
local GetConVarString = GetConVarString
local color_white = color_white
local CreateClientConVar = CreateClientConVar

local debugCvar = CreateClientConVar(
	"euphoria_debug",
	"0",
	true,
	false,
	"Draw Euphoria rig diagnostics and a live convar readout."
)

local MARKER_BONES = {
	"head",
	"neck",
	"chest",
	"spine2",
	"spine",
	"hipL",
	"kneeL",
	"footL",
	"hipR",
	"kneeR",
	"footR"
}

local FEET = {{hip = "hipL", foot = "footL"}, {hip = "hipR", foot = "footR"}}

local READOUT = {
	"euphoria_smoothing",
	"euphoria_secondary_stiffness",
	"euphoria_secondary_damping",
	"euphoria_secondary_accel",
	"euphoria_secondary_turn",
	"euphoria_secondary_max",
	"euphoria_breath_rate",
	"euphoria_breath_depth",
	"euphoria_footik_ground",
	"euphoria_footik_smoothing",
	"euphoria_footik_lean",
	"euphoria_lookat_maxyaw",
	"euphoria_lookat_maxpitch",
	"euphoria_lookat_yaw",
	"euphoria_lookat_pitch",
	"euphoria_hit_stiffness",
	"euphoria_hit_damping",
	"euphoria_hit_force",
	"euphoria_hit_max",
	"euphoria_hit_refdamage",
	"euphoria_hit_min",
	"euphoria_hit_noise"
}

local groundColor = Color(80, 255, 120)

function PLUGIN:PostDrawTranslucentRenderables(_, skybox)
	if (skybox or !debugCvar:GetBool()) then return end

	render.SetColorMaterial()

	for entity, rig in pairs(ix.euphoria.rigs) do
		if (!IsValid(entity) or !rig.active) then continue end

		local bones = ix.euphoria.ResolveBones(entity)
		if (!bones) then continue end

		for _, key in ipairs(MARKER_BONES) do
			local bone = bones[key]
			local pos = bone and entity:GetBonePosition(bone)

			if (pos) then
				render.DrawWireframeSphere(pos, 1.2, 5, 5, color_white, true)
			end
		end

		for _, leg in ipairs(FEET) do
			local foot = bones[leg.foot]
			local pos = foot and entity:GetBonePosition(foot)

			if (pos) then
				local tr = util.TraceLine({
					start = pos + Vector(0, 0, 24),
					endpos = pos - Vector(0, 0, 24),
					filter = entity,
					mask = MASK_SOLID
				})

				if (tr.Hit) then
					render.DrawLine(pos, tr.HitPos, groundColor, true)
					render.DrawWireframeSphere(tr.HitPos, 1.6, 5, 5, groundColor, true)
				end
			end
		end
	end
end

function PLUGIN:HUDPaint()
	if (!debugCvar:GetBool()) then return end

	local rigCount, activeCount = 0, 0

	for _, rig in pairs(ix.euphoria.rigs) do
		rigCount = rigCount + 1

		if (rig.active) then
			activeCount = activeCount + 1
		end
	end

	local x, y = 24, 140
	local lines = {
		"Euphoria "..(ix.config.Get("euphoriaEnabled", true) and "on" or "off")
			..("  rigs %d  active %d"):format(rigCount, activeCount)
	}

	for _, name in ipairs(READOUT) do
		lines[#lines + 1] = name:gsub("euphoria_", "").."  "..GetConVarString(name)
	end

	for i, text in ipairs(lines) do
		draw.SimpleText(text, "DermaDefault", x, y + (i - 1) * 14, color_white)
	end
end
