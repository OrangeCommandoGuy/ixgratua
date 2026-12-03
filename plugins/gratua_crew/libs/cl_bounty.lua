netstream.Hook("ixCrewBountySync", function(entity, snapshot)
	if (!IsValid(entity) or entity:GetClass() != "ix_crew_bounty_picker" or !istable(snapshot)) then
		return
	end

	local client = LocalPlayer()
	local character = IsValid(client) and client:GetCharacter()

	if (!character or snapshot.characterID != character:GetID() or snapshot.owner == ""
		or snapshot.owner != character:GetCrew() or snapshot.owner != entity:GetOwnerCrew()) then
		return
	end

	local cached = entity.ixBountySnapshot

	if (!isnumber(snapshot.revision) or snapshot.revision != snapshot.revision
		or snapshot.revision <= 0 or snapshot.revision == math.huge
		or snapshot.revision != math.floor(snapshot.revision)
		or cached and snapshot.revision <= cached.revision) then
		return
	end

	entity.ixBountySnapshot = snapshot
	local panel = entity:GetActivePanel("ixGCBountyTerminal")

	if (IsValid(panel)) then
		panel:ApplySnapshot(snapshot)
	end
end)
