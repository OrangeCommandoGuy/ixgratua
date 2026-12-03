include("shared.lua")

ENT.storedPanels = {
	["ixGCMOBTerminal"] = {
		pos = Vector(8, 3.5, 44),
		ang = Angle(0, 90, 73),
		res = 0.01
	}
}

ENT.shots = {
	[1] = {
		pos = Vector(42.926929473877, 9.1999578475952, 49.439449310303),
		ang = Angle(14.156378746033, 178.90142822266, 0),
		fov = 45,
		associatedPanels = {"ixGCMOBTerminal"}
	}
}

function ENT:GetTerminalCrew()
	local owner = self:GetOwnerCrew()

	if (owner == "") then
		return nil, "mobUnassigned"
	end

	local client = LocalPlayer()
	local character = IsValid(client) and client:GetCharacter()

	if (!character or character:GetCrew() != owner) then
		return nil, "mobAccessDenied"
	end

	local crew = ix.crew.list[owner]

	if (!crew) then
		return nil, "mobSyncing"
	end

	local members = crew.members or {}
	local characterID = character:GetID()

	if (!members[characterID] and !members[tostring(characterID)]) then
		return nil, "mobAccessDenied"
	end

	return crew
end

local boundaryColor = Color(223, 62, 50)
local BOUNDARY_LIFT = 1

function ENT:DrawBuildBoundary()
	local region = self:GetBuildRegion()

	if (!rawequal(self.boundaryRegion, region)) then
		self.boundaryRegion = region
		self.boundaryBottom, self.boundaryTop, self.boundaryGround = {}, {}, {}
		local ground = self:GetPos().z + BOUNDARY_LIFT

		for index, vertex in ipairs(region.verts) do
			self.boundaryBottom[index] = Vector(vertex.x, vertex.y, region.zMin)
			self.boundaryTop[index] = Vector(vertex.x, vertex.y, region.zMax)
			self.boundaryGround[index] = Vector(vertex.x, vertex.y, ground)
		end
	end

	local color = ix.gratua.colors.red or boundaryColor
	local count = #self.boundaryBottom

	for index = 1, count do
		local nextIndex = index % count + 1
		render.DrawLine(self.boundaryBottom[index], self.boundaryBottom[nextIndex], color, true)
		render.DrawLine(self.boundaryTop[index], self.boundaryTop[nextIndex], color, true)
		render.DrawLine(self.boundaryGround[index], self.boundaryGround[nextIndex], color, true)
		render.DrawLine(self.boundaryBottom[index], self.boundaryTop[index], color, true)
	end
end