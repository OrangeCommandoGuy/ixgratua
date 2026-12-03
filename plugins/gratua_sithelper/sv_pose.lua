ix.pose = ix.pose or {}

ix.log.AddType("posePlace", function(client, act, variant)
	return string.format("%s posed as %s (variant %d).", client:Name(), tostring(act), tonumber(variant) or 1)
end)

function ix.pose.Blocker(client)
	if (!client:Alive() or client:InVehicle() or client:IsRestricted()) then
		return "poseUnavailable"
	end

	if (ix.movement and ix.movement.IsRestricted(client)) then
		return "poseUnavailable"
	end

	if (!client:IsOnGround()) then
		return "poseNoGround"
	end

	if (client:GetNetVar("actEnterAngle")) then
		return "notNow"
	end

	return nil
end

function ix.pose.Command(act)
	if (!isstring(act)) then
		return nil
	end

	return ix.command.list["act"..act:lower()]
end

function ix.pose.Remember(client)
	client.ixPoseReturn = client:GetPos()
end

function ix.pose.Forget(client)
	client.ixPoseReturn = nil
end

function ix.pose.ReturnHome(client)
	local home = client.ixPoseReturn

	ix.pose.Forget(client)

	if (!isvector(home) or !client:Alive() or !util.IsInWorld(home)) then
		return
	end

	if (!ix.pose.IsRoomEnough(client, home)) then
		return
	end

	client:SetPos(home)
	client:SetVelocity(-client:GetVelocity())
end

local definition = ix.pose.BaseDefinition()

definition.CanStart = function(client, context)
	if (!istable(context)) then
		return false, "placementDenied"
	end

	local blocker = ix.pose.Blocker(client)
	if (blocker) then
		return false, blocker
	end

	local modelClass = ix.anim.GetModelClass(client:GetModel())

	if (!ix.pose.CanUse(modelClass, context.act, context.variant)) then
		return false, "modelNoSeq"
	end

	return true
end

definition.OnValidate = function(client, pos, _, _, context)
	if (!istable(context)) then
		return false, "placementDenied"
	end

	local blocker = ix.pose.Blocker(client)
	if (blocker) then
		return false, blocker
	end

	if ((client.ixCommandCooldown or 0) > RealTime()) then
		return false, "poseBusy"
	end

	local modelClass = ix.anim.GetModelClass(client:GetModel())

	if (!ix.pose.CanUse(modelClass, context.act, context.variant)) then
		return false, "modelNoSeq"
	end

	if (!ix.pose.HasContact(client, pos)) then
		return false, "poseNoContact"
	end

	if (!ix.pose.IsRoomEnough(client, pos)) then
		return false, "poseBuried"
	end

	return true
end

definition.OnPlace = function(client, pos, ang, _, context)
	local facing = Angle(0, ang.y, 0)

	ix.pose.Remember(client)

	client:SetPos(pos)
	client:SetVelocity(-client:GetVelocity())

	ix.command.Run(client, "Act"..context.act, {context.variant})

	if (!client:GetNetVar("actEnterAngle")) then
		ix.pose.ReturnHome(client)

		return true
	end

	client:SetPos(pos)
	client:SetNetVar("actEnterAngle", facing)

	ix.log.Add(client, "posePlace", context.act, context.variant)

	return true
end

ix.placement.Register(ix.pose.PLACEMENT_ID, definition)

netstream.Hook("ixPoseBegin", function(client, act, variant, bInstant)
	if ((client.ixNextPoseRequest or 0) > CurTime()) then
		return
	end

	client.ixNextPoseRequest = CurTime() + ix.pose.REQUEST_DELAY

	if (!isstring(act) or !isnumber(variant) or !client:GetCharacter()) then
		return
	end

	variant = math.floor(variant)

	local command = ix.pose.Command(act)
	if (!command) then
		return client:NotifyLocalized("poseUnavailable")
	end

	if (command.OnCheckAccess) then
		local bAllowed, phrase = command:OnCheckAccess(client)

		if (!bAllowed) then
			return client:NotifyLocalized(phrase or "noPerm")
		end
	end

	if (bInstant == true) then
		local blocker = ix.pose.Blocker(client)

		if (blocker) then
			return client:NotifyLocalized(blocker)
		end

		if (!ix.pose.CanUse(ix.anim.GetModelClass(client:GetModel()), act, variant)) then
			return client:NotifyLocalized("modelNoSeq")
		end

		ix.pose.Forget(client)

		return ix.command.Run(client, "Act"..act, {variant})
	end

	local bOk, reason = ix.placement:Begin(client, ix.pose.PLACEMENT_ID, {
		act = act,
		variant = variant
	})

	if (!bOk) then
		client:NotifyLocalized(reason or "placementDenied")
	end
end)

hook.Add("PlayerEnterSequence", "ixPoseActCamera", function(client)
	if (!IsValid(client) or !client:GetNetVar("actEnterAngle")) then
		return
	end

	if (client.ixPoseCameraLock or client:GetNetVar("ixLockCamera")) then
		return
	end

	client.ixPoseCameraLock = true
	client:SetNetVar("ixLockCamera", true)
end)

hook.Add("PlayerLeaveSequence", "ixPoseActEnd", function(client)
	timer.Simple(0, function()
		if (!IsValid(client) or client:GetNetVar("actEnterAngle")) then
			return
		end

		if (client.ixPoseCameraLock) then
			client.ixPoseCameraLock = nil
			client:SetNetVar("ixLockCamera", nil)
		end

		ix.pose.ReturnHome(client)
	end)
end)

hook.Add("PlayerDeath", "ixPoseForget", function(client)
	ix.pose.Forget(client)

	if (client.ixPoseCameraLock) then
		client.ixPoseCameraLock = nil
		client:SetNetVar("ixLockCamera", nil)
	end
end)

hook.Add("PlayerSpawn", "ixPoseForget", function(client)
	ix.pose.Forget(client)
end)

hook.Add("PlayerLoadedCharacter", "ixPoseForget", function(client)
	ix.pose.Forget(client)
end)
