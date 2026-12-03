AddCSLuaFile()

ENT.Base = "ix_crew_structure"
ENT.Type = "anim"
ENT.PrintName = "Crew Mobile Operating Base"
ENT.Author = "Naast"
ENT.Category = "[Gra'tua Cuun] Crews"
ENT.Spawnable = true
ENT.AdminOnly = true

ENT.CrewStructureID = "mobileBase"
ENT.NameKey = "structureMobileBase"
ENT.DescriptionKey = "structureMobileBaseDesc"
ENT.Model = "models/niksacokica/tech/tech_bounty_board_kiosk_pickup.mdl"
ENT.startingShot = 1

local BOUNDARY_SEGMENTS = 32
local FULL_CIRCLE = math.pi * 2

function ENT:GetBuildRadius()
	return ix.config.Get("crewMobileBaseRadius", 500)
end

function ENT:GetBuildRegion()
	local pos = self:GetPos()
	local radius = self:GetBuildRadius()

	if (self.buildRegion and self.buildPos == pos and self.buildRadius == radius) then
		return self.buildRegion
	end

	local vertices = {}

	for index = 0, BOUNDARY_SEGMENTS - 1 do
		local angle = FULL_CIRCLE * index / BOUNDARY_SEGMENTS
		vertices[#vertices + 1] = {
			x = pos.x + math.cos(angle) * radius,
			y = pos.y + math.sin(angle) * radius
		}
	end

	self.buildPos = Vector(pos.x, pos.y, pos.z)
	self.buildRadius = radius
	self.buildRegion = ix.meta.region:New("crewMobileBase", {
		shape = "poly",
		verts = vertices,
		zMin = pos.z - radius,
		zMax = pos.z + radius
	})

	return self.buildRegion
end

function ENT:ContainsStructurePosition(pos)
	return self:GetBuildRegion():Contains(pos)
end
