ix.command.Add("CrewLeave", {
	description = "@cmdCrewLeave",
	OnRun = function(self, client)
		local character = client:GetCharacter()
		local crew = client:HasCrew(true)

		if (!crew) then
			return "@crewNotInCrew"
		end

		if (crew:IsDefault()) then
			return "@crewCannotLeaveDefault"
		end

		local crewName = crew:GetName()
		character:SetCrew(ix.crew.defaultID)

		ix.crew:CleanupIfEmpty(crew)

		return "@crewLeftCrew", crewName
	end
})

ix.command.Add("CrewKick", {
	description = "@cmdCrewKick",
	arguments = ix.type.character,
	OnRun = function(self, client, target)
		local _, phrase, name = ix.crew:KickMember(client, target)

		return "@"..phrase, name
	end
})

ix.command.Add("CrewPromote", {
	description = "@cmdCrewPromote",
	arguments = ix.type.character,
	OnRun = function(self, client, target)
		local _, phrase, name = ix.crew:PromoteMember(client, target)

		return "@"..phrase, name
	end
})

ix.command.Add("CrewMembers", {
	description = "@cmdCrewMembers",
	OnRun = function(self, client)
		local crew = client:HasCrew(true)

		if (!crew) then
			return "@crewNotInCrew"
		end

		local names = {}

		for _, ply in ipairs(crew:GetActiveMembers()) do
			local char = ply:GetCharacter()
			if (char) then
				names[char:GetID()] = char:GetName()
			end
		end

		client:ChatPrint(string.format("%s (%d):", crew:GetID(), crew:GetMemberCount()))

		for _, member in pairs(crew:GetMembers()) do
			local name = names[member.characterID] or ("#"..tostring(member.characterID))
			client:ChatPrint(string.format("  %s - %s", name, member.rank))
		end
	end
})

ix.command.Add("CrewSetRank", {
	description = "@cmdCrewSetRank",
	adminOnly = true,
	arguments = {ix.type.character, ix.type.string},
	OnRun = function(self, client, target, rank)
		rank = string.lower(string.Trim(rank))

		if (rank != "leader" and rank != "none") then
			return "@crewInvalidRank"
		end

		local crew = target:HasCrew(true)
		if (!crew) then
			return "@crewTargetNotInCrew"
		end

		crew:SetMemberRank(target:GetID(), rank)

		return "@crewRankSet", target:GetName(), rank
	end
})

ix.command.Add("CrewCreate", {
	description = "@cmdCrewCreate",
	arguments = ix.type.text,
	OnRun = function(self, client, name)
		local character = client:GetCharacter()
		local crew = client:HasCrew(true)

		if (!ix.config.Get("crewAllowCreation", true)) then
			return "@crewCreationDisabled"
		end

		if (crew and !crew:IsDefault()) then
			return "@crewAlreadyInCrew"
		end

		local newCrew, reason = ix.crew:CreateCrew(character, client, name)
		if (!newCrew) then
			return "@"..(reason or "crewNameInvalid")
		end

		return "@crewCreated", newCrew:GetName()
	end
})

ix.command.Add("CrewInvite", {
	description = "@cmdCrewInvite",
	arguments = ix.type.player,
	OnRun = function(self, client, target)
		local _, phrase, name = ix.crew:InviteMember(client, target)

		return "@"..phrase, name
	end
})

ix.command.Add("CrewAccept", {
	description = "@cmdCrewAccept",
	OnRun = function(self, client)
		local invite = client.ixCrewInvite

		if (!istable(invite) or invite.expires < CurTime()) then
			client.ixCrewInvite = nil

			return "@crewNoInvite"
		end

		local crew = ix.crew.list[invite.id]
		if (!crew) then
			client.ixCrewInvite = nil

			return "@crewInviteExpired"
		end

		if (crew:GetMemberCount() >= ix.config.Get("crewMaxMembers", 8)) then
			return "@crewFull"
		end

		local character = client:GetCharacter()
		local oldCrew = client:HasCrew(true)

		character:SetCrew(invite.id)
		client.ixCrewInvite = nil

		if (oldCrew and oldCrew:GetID() != invite.id) then
			ix.crew:CleanupIfEmpty(oldCrew)
		end

		return "@crewJoined", crew:GetName()
	end
})

ix.command.Add("CrewDecline", {
	description = "@cmdCrewDecline",
	OnRun = function(self, client)
		client.ixCrewInvite = nil

		return "@crewInviteDeclined"
	end
})

ix.command.Add("CrewDisband", {
	description = "@cmdCrewDisband",
	OnRun = function(self, client)
		local crew = client:HasCrew(true)

		if (!crew) then
			return "@crewNotInCrew"
		end

		if (crew:IsDefault()) then
			return "@crewCannotManageDefault"
		end

		if (!crew:MemberHasPermission(client:GetCharacter():GetID(), "manageCrew")) then
			return "@crewNoPermission"
		end

		local crewName = crew:GetName()
		ix.crew:DisbandCrew(crew)

		return "@crewDisbanded", crewName
	end
})

ix.command.Add("CrewRank", {
	description = "@cmdCrewRank",
	arguments = {ix.type.character, ix.type.string},
	OnRun = function(self, client, target, rank)
		local _, phrase, name, newRank = ix.crew:SetMemberRankChecked(client, target, rank)

		return "@"..phrase, name, newRank
	end
})

ix.command.Add("CrewPerm", {
	description = "@cmdCrewPerm",
	arguments = {ix.type.string, ix.type.string, ix.type.bool},
	OnRun = function(self, client, rank, perm, bOn)
		local _, phrase = ix.crew:SetRankPermissionChecked(client, rank, perm, bOn)

		if (phrase) then return "@"..phrase end
	end
})

ix.command.Add("CrewLimit", {
	description = "@cmdCrewLimit",
	arguments = {ix.type.string, ix.type.number},
	OnRun = function(self, client, rank, amount)
		local crew = client:HasCrew(true)

		if (!crew) then
			return "@crewNotInCrew"
		end

		if (crew:IsDefault()) then
			return "@crewCannotManageDefault"
		end

		if (!crew:MemberHasPermission(client:GetCharacter():GetID(), "manageCrew")) then
			return "@crewNoPermission"
		end

		rank = string.lower(string.Trim(rank))

		if (!crew:SetRankResourceLimit(rank, amount)) then
			return "@crewLimitFailed"
		end

		return "@crewLimitSet", rank, math.floor(amount)
	end
})
