ix.crew = ix.crew or {}

local RANK_EDIT_INTERVAL = 0.25

local function AllowRankRequest(client)
	local now = CurTime()
	if ((client.ixNextCrewRankEdit or 0) > now) then return false end
	client.ixNextCrewRankEdit = now + RANK_EDIT_INTERVAL

	return true
end

local function ResolveActor(client)
	if (!IsValid(client) or !isfunction(client.GetCharacter)) then
		return nil, nil, "crewTargetInvalid"
	end

	local character = client:GetCharacter()
	if (!character) then
		return nil, nil, "crewNotInCrew"
	end

	local crew = client:HasCrew(true)
	if (!crew) then
		return nil, nil, "crewNotInCrew"
	end

	return crew, character
end

function ix.crew:AuthorizeMemberOp(client, perm)
	local crew, character, reason = ResolveActor(client)
	if (!crew) then return nil, nil, reason end

	if (crew:IsDefault()) then
		return nil, nil, "crewCannotManageDefault"
	end

	if (!crew:MemberHasPermission(character:GetID(), perm or "manageMembers")) then
		return nil, nil, "crewNoPermission"
	end

	return crew, character
end

local function AuthorizeRankEdit(client, crew, character, perm)
	local characterID = character:GetID()
	if (!crew:GetMember(characterID)) then return false end

	if (crew:IsDefault()) then
		return client:IsAdmin()
	end

	return crew:MemberHasPermission(characterID, perm)
end

local function MatchesRankContext(crew, character, crewID, characterID)
	return crew:GetID() == crewID and character:GetID() == characterID
end

function ix.crew:SetRankPermissionChecked(client, rank, perm, bValue, crewID, characterID)
	local crew, character, reason = ResolveActor(client)
	if (!crew) then return false, reason end

	if (crewID != nil and !MatchesRankContext(crew, character, crewID, characterID)) then
		return false, "crewNotInCrew"
	end

	if (!AuthorizeRankEdit(client, crew, character, "manageCrew")) then
		return false, "crewNoPermission"
	end

	if (ix.crew.persistenceReady == false or crew.ranksReady == false) then
		return false, "crewRanksLoading"
	end

	if (crew.rankWrite) then return false, "crewPermPending" end

	if (!isstring(rank) or !isstring(perm) or !isbool(bValue)) then
		return false, "crewPermFailed"
	end

	rank = string.lower(string.Trim(rank))
	perm = string.Trim(perm)

	local function NotifySaved(success)
		if (IsValid(client) and client:GetCharacter() == character) then
			client:NotifyLocalized(success and "crewPermUpdated" or "crewPermUnconfirmed")
		end
	end

	if (rank == "" or !crew:SetRankPermission(rank, perm, bValue, NotifySaved)) then
		return false, "crewPermFailed"
	end

	return true
end

local function SameCrewTarget(crew, target)
	if (!target or !isfunction(target.GetID) or !isfunction(target.HasCrew)) then
		return false, "crewTargetInvalid"
	end

	local targetCrew = target:HasCrew(true)
	if (!targetCrew or targetCrew:GetID() != crew:GetID()) then
		return false, "crewTargetNotInCrew"
	end

	return true
end

function ix.crew:KickMember(client, target)
	local crew, character, reason = self:AuthorizeMemberOp(client, "manageMembers")
	if (!crew) then
		return false, reason
	end

	local bValid, why = SameCrewTarget(crew, target)
	if (!bValid) then
		return false, why
	end

	if (target:GetID() == character:GetID()) then
		return false, "crewCannotKickSelf"
	end

	if (crew:IsLeader(target:GetID()) and !crew:IsLeader(character:GetID())) then
		return false, "crewCannotKickLeader"
	end

	local name = target:GetName()
	target:SetCrew(ix.crew.defaultID)

	return true, "crewKicked", name
end

function ix.crew:PromoteMember(client, target)
	local crew, character, reason = ResolveActor(client)
	if (!crew) then
		return false, reason
	end

	if (crew:IsDefault()) then
		return false, "crewCannotManageDefault"
	end

	if (!crew:IsLeader(character:GetID())) then
		return false, "crewNotLeader"
	end

	local bValid, why = SameCrewTarget(crew, target)
	if (!bValid) then
		return false, why
	end

	if (target:GetID() == character:GetID()) then
		return false, "crewAlreadyLeader"
	end

	crew:SetLeader(target:GetID())

	return true, "crewPromoted", target:GetName()
end

local function GetRankCaption(client, crew, rank)
	local phrase = ix.crew.RANK_PHRASES[rank]
	local def = crew:GetRanks()[rank]

	return phrase and L(phrase, client) or (def and def.name) or rank
end

function ix.crew:SetMemberRankChecked(client, target, rank)
	local crew, character, reason = ResolveActor(client)
	if (!crew) then return false, reason end

	if (!AuthorizeRankEdit(client, crew, character, "manageMembers")) then
		return false, "crewNoPermission"
	end

	local bValid, why = SameCrewTarget(crew, target)
	if (!bValid) then return false, why end

	local success, phrase, _, applied = crew:AssignMemberRank(target:GetID(), rank)
	if (!success) then return false, phrase end

	return true, phrase, target:GetName(), GetRankCaption(client, crew, applied)
end

function ix.crew:InviteMember(client, target)
	local crew, _, reason = self:AuthorizeMemberOp(client, "manageMembers")
	if (!crew) then
		return false, reason
	end

	if (crew:GetMemberCount() >= ix.config.Get("crewMaxMembers", 8)) then
		return false, "crewFull"
	end

	if (!IsValid(target) or !isfunction(target.GetCharacter) or !target:GetCharacter()) then
		return false, "crewTargetInvalid"
	end

	if (target == client) then
		return false, "crewCannotInviteSelf"
	end

	local targetCrew = target:HasCrew(true)
	if (targetCrew and targetCrew:GetID() == crew:GetID()) then
		return false, "crewTargetAlreadyMember"
	end

	target.ixCrewInvite = {id = crew:GetID(), name = crew:GetName(), expires = CurTime() + 60}
	target:NotifyLocalized("crewInvited", crew:GetName())

	return true, "crewInviteSent", target:GetName()
end

local function ResolveTargetCharacter(client, characterID)
	characterID = tonumber(characterID)
	if (!characterID) then
		return nil
	end

	local crew = client:HasCrew(true)
	if (!crew or !crew:GetMember(characterID)) then
		return nil
	end

	for _, ply in player.Iterator() do
		local character = isfunction(ply.GetCharacter) and ply:GetCharacter()
		if (character and character:GetID() == characterID) then
			return character
		end
	end

	return nil
end

local function RunMemberOp(client, characterID, fn)
	local target = ResolveTargetCharacter(client, characterID)
	if (!target) then
		return client:NotifyLocalized("crewTargetOffline")
	end

	local _, phrase, a, b = fn(ix.crew, client, target)
	if (phrase) then
		client:NotifyLocalized(phrase, a, b)
	end
end

netstream.Hook("ixCrewMemberKick", function(client, characterID)
	RunMemberOp(client, characterID, ix.crew.KickMember)
end)

netstream.Hook("ixCrewMemberPromote", function(client, characterID)
	RunMemberOp(client, characterID, ix.crew.PromoteMember)
end)

netstream.Hook("ixCrewMemberRank", function(client, targetID, rank, crewID, characterID)
	if (!AllowRankRequest(client)) then return end
	if (!isnumber(targetID) or targetID <= 0 or targetID >= math.huge or targetID != math.floor(targetID)
		or !isstring(rank)) then return end

	local crew, character, reason = ResolveActor(client)
	if (!crew) then return client:NotifyLocalized(reason) end

	if (!MatchesRankContext(crew, character, crewID, characterID)) then
		return client:NotifyLocalized("crewNotInCrew")
	end

	if (crew:IsDefault()) then
		if (!AuthorizeRankEdit(client, crew, character, "manageMembers")) then
			return client:NotifyLocalized("crewNoPermission")
		end
		if (crew.ranksReady == false) then return client:NotifyLocalized("crewRanksLoading") end

		local success, phrase, name, newRank = crew:AssignMemberRank(targetID, rank)
		return client:NotifyLocalized(phrase, name, success and GetRankCaption(client, crew, newRank) or nil)
	end

	RunMemberOp(client, targetID, function(lib, actor, target)
		return lib:SetMemberRankChecked(actor, target, rank)
	end)
end)

netstream.Hook("ixCrewRankPermission", function(client, crewID, characterID, rank, perm, bValue)
	if (!AllowRankRequest(client)) then return end
	if (!isstring(crewID) or !isnumber(characterID)) then return end

	local _, phrase = ix.crew:SetRankPermissionChecked(client, rank, perm, bValue, crewID, characterID)
	if (phrase) then client:NotifyLocalized(phrase) end
end)
