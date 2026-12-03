ix.log.AddType("companionDeploy", function(client, chassis)
	return string.format("%s unfolded a %s", client:Name(), chassis)
end)

ix.log.AddType("companionModule", function(client, moduleID, chassis)
	return string.format("%s installed module '%s' into their %s", client:Name(), moduleID, chassis)
end)

ix.log.AddType("companionBroken", function(client, chassis)
	return string.format("%s's %s was destroyed", client:Name(), chassis)
end)

function ix.companion.GetDeployed(client)
	local droid = IsValid(client) and client.ixCompanion

	return IsValid(droid) and droid or nil
end

function ix.companion.Deploy(client, item)
	if (!IsValid(client) or !item) then
		return false, "cmpNoCharacter"
	end

	local chassis = ix.companion.GetChassis(item.chassis)

	if (!chassis) then
		return false, "cmpUnknownChassis"
	end

	local existing = ix.companion.GetDeployed(client)

	if (IsValid(existing)) then
		if (existing.ixItemID == item:GetID()) then
			return false, "cmpAlreadyOut"
		end

		existing:Fold()
	end

	local bCan, reason, arg = chassis:CanUnfold(item, os.time(), false)

	if (!bCan) then
		client:NotifyLocalized(reason, arg)

		return false, reason
	end

	local character = client:GetCharacter()
	local bAllowed, classReason = chassis:CanEquipFor(character)

	if (!bAllowed) then
		client:NotifyLocalized(classReason)

		return false, classReason
	end

	local droid = ents.Create(item.chassis)

	if (!IsValid(droid)) then
		return false, "cmpUnknownChassis"
	end

	droid:SetPos(client:GetPos() + client:GetAngles():Right() * 32 + Vector(0, 0, droid.hoverHeight))
	droid:SetAngles(Angle(0, client:EyeAngles().y, 0))
	droid:Spawn()
	droid:Activate()
	droid:BindTo(client, item)

	client.ixCompanion = droid
	droid.ixCharID = character:GetID()

	ix.log.Add(client, "companionDeploy", item.chassis)
	hook.Run("CompanionDeployed", droid, client, item)

	return true
end

function ix.companion.Recall(client, item)
	local droid = ix.companion.GetDeployed(client)

	if (!IsValid(droid)) then
		return false
	end

	if (item and droid.ixItemID and droid.ixItemID != item:GetID()) then
		return false
	end

	droid:Fold()

	return true
end

hook.Add("EntityTakeDamage", "ixCompanionNoRam", function(target, dmginfo)
	local inflictor = dmginfo:GetInflictor()

	if (!IsValid(inflictor) or !inflictor.isCompanion) then return end

	if (dmginfo:IsDamageType(DMG_CRUSH) or dmginfo:IsDamageType(DMG_VEHICLE)) then
		dmginfo:SetDamage(0)
	end
end)

hook.Add("PlayerDisconnected", "ixCompanionCleanup", function(client)
	ix.companion.Recall(client)
end)

hook.Add("PlayerDeath", "ixCompanionCleanup", function(client)
	ix.companion.Recall(client)
end)

hook.Add("CompanionBroken", "ixCompanionLog", function(droid, client)
	if (IsValid(client)) then
		ix.log.Add(client, "companionBroken", droid:GetClass())
	end
end)
