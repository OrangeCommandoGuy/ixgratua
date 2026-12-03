netstream.Hook("ixCrewMOBSync", function(entity, crewData, depotData)
	if (!IsValid(entity) or entity:GetClass() != "ix_crew_mobile_base"
		or !istable(crewData) or !istable(depotData)) then
		return
	end

	local client = LocalPlayer()
	local character = IsValid(client) and client:GetCharacter()
	local owner = entity:GetOwnerCrew()

	if (!character or owner == "" or crewData.id != owner
		or depotData.id != owner or character:GetCrew() != owner) then
		return
	end

	local members = crewData.members or {}
	local characterID = character:GetID()

	if (!members[characterID] and !members[tostring(characterID)]) then
		return
	end

	ix.crew.list[owner] = ix.crew.list[owner] or {}
	ix.crew.depotList[owner] = ix.crew.depotList[owner] or {}

	for key, value in pairs(crewData) do
		ix.crew.list[owner][key] = value
	end

	for key, value in pairs(depotData) do
		ix.crew.depotList[owner][key] = value
	end
end)

local BOUNDARY_DISTANCE = 4096

hook.Add("PostDrawTranslucentRenderables", "ixCrewMOBBoundary", function(depth, skybox, skybox3D)
	if (depth or skybox or skybox3D or render.GetRenderTarget()) then return end

	local entity = ix.crew.mobBoundary
	if (!entity) then return end

	local client = LocalPlayer()
	local character = IsValid(client) and client:GetCharacter()

	if (!IsValid(entity) or !character or !client:Alive()
		or character:GetID() != ix.crew.mobBoundaryCharacter or !entity:GetTerminalCrew()
		or !entity:IsConstructed() or entity:GetDemolitionProgress() > 0) then
		ix.crew.mobBoundary, ix.crew.mobBoundaryCharacter = nil, nil

		return
	end

	if (entity:IsDormant() or client:GetPos():DistToSqr(entity:GetPos()) > BOUNDARY_DISTANCE * BOUNDARY_DISTANCE) then
		return
	end

	entity:DrawBuildBoundary()
end)
