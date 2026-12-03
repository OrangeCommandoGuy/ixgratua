ix.ragdoll = ix.ragdoll or {}
ix.ragdoll.netStart = ix.ragdoll.netStart or "ixRagdollTransitionStart"
ix.ragdoll.netStop = ix.ragdoll.netStop or "ixRagdollTransitionStop"
ix.ragdoll.edictBits = ix.ragdoll.edictBits or 13
ix.ragdoll.classes = ix.ragdoll.classes or {}

local entityMeta = FindMetaTable("Entity")

local debugCvar = CreateConVar(
	"wn7_seamlessragdoll_debug",
	"0",
	FCVAR_NONE,
	"Print seamless ragdoll transition stages to the server console."
)

function ix.ragdoll.DebugLog(...)
	if (debugCvar:GetBool()) then
		print("[wn7_seamlessragdoll | sv]", ...)
	end
end

function ix.ragdoll.BroadcastStart(entity, ragdoll)
	netstream.Start(nil, ix.ragdoll.netStart, entity, ragdoll:EntIndex())

	ix.ragdoll.DebugLog("fall-over broadcast:", entity, "ragdoll", ragdoll)
end

function ix.ragdoll.BroadcastGetup(entity, duration)
	netstream.Start(nil, ix.ragdoll.netStop, entity, duration)

	ix.ragdoll.DebugLog("get-up broadcast:", entity, "duration", duration)
end

function ix.ragdoll.CreateFromEntity(entity, data)
	data = data or {}

	local ragdoll = ents.Create("prop_ragdoll")
	if (!IsValid(ragdoll)) then return end

	ragdoll:SetPos(entity:GetPos())
	ragdoll:SetAngles(entity:GetAngles())
	ragdoll:SetModel(entity:GetModel())
	ragdoll:SetSkin(entity:GetSkin() or 0)
	ragdoll:Spawn()
	ragdoll:Activate()
	ragdoll:SetCollisionGroup(data.collisionGroup or COLLISION_GROUP_WEAPON)

	for i = 0, entity:GetNumBodyGroups() - 1 do
		ragdoll:SetBodygroup(i, entity:GetBodygroup(i))
	end

	local velocity = entity:GetVelocity()

	for i = 0, ragdoll:GetPhysicsObjectCount() - 1 do
		local phys = ragdoll:GetPhysicsObjectNum(i)

		if (IsValid(phys)) then
			local pos, ang = entity:GetBonePosition(ragdoll:TranslatePhysBoneToBone(i))

			if (pos) then
				phys:SetPos(pos)
				phys:SetAngles(ang)
			end

			phys:SetVelocity(velocity)
		end
	end

	if (data.force) then
		local phys = ragdoll:GetPhysicsObject()

		if (IsValid(phys)) then
			phys:ApplyForceCenter(data.force)
		end
	end

	return ragdoll
end

function ix.ragdoll.Freeze(entity, bState)
	if (bState) then
		entity:SetNoDraw(true)
		entity:SetNotSolid(true)

		if (entity.loco) then
			entity.ixRagdollSpeed = entity.loco:GetDesiredSpeed()
			entity.loco:SetVelocity(vector_origin)
			entity.loco:SetDesiredSpeed(0)
		else
			entity.ixRagdollMoveType = entity:GetMoveType()
			entity:SetMoveType(MOVETYPE_NONE)
		end

		if (entity:IsNPC()) then
			entity:SetNPCState(NPC_STATE_NONE)
		end
	else
		entity:SetNoDraw(false)
		entity:SetNotSolid(false)

		if (entity.loco) then
			if (entity.ixRagdollSpeed) then
				entity.loco:SetDesiredSpeed(entity.ixRagdollSpeed)
				entity.ixRagdollSpeed = nil
			end
		else
			entity:SetMoveType(entity.ixRagdollMoveType or MOVETYPE_STEP)
		end
	end
end

function ix.ragdoll.Restore(entity, ragdoll, data)
	data = data or {}

	if (!IsValid(entity)) then return end

	timer.Remove("ixEntityRagdoll"..entity:EntIndex())

	if (!data.ixNoReset and IsValid(ragdoll)) then
		entity:SetPos(ragdoll:GetPos())
	end

	if (data.freeze != false) then
		ix.ragdoll.Freeze(entity, false)
	end

	entity.ixRagdoll = nil

	local classData = ix.ragdoll.GetClass(entity)
	if (classData and classData.OnRestore) then
		classData.OnRestore(entity)
	end

	ix.ragdoll.BroadcastGetup(entity, ix.config.Get("ragdollTransitionTime", 0.65))
	hook.Run("OnEntityFallover", entity, nil, false)

	ix.ragdoll.DebugLog("entity restored:", entity)
end

function ix.ragdoll.SetRagdolled(entity, bState, time, data)
	if (!IsValid(entity)) then return end

	if (entity:IsPlayer()) then
		return entity:SetRagdolled(bState, time)
	end

	data = data and table.Copy(data) or {}

	local classData = ix.ragdoll.GetClass(entity)
	if (classData) then
		if (data.time == nil) then
			data.time = classData.time
		end

		if (data.freeze == nil) then
			data.freeze = classData.freeze
		end
	end

	time = time or data.time

	if (bState) then
		if (IsValid(entity.ixRagdoll)) then
			entity.ixRagdoll:Remove()
		end

		local ragdoll = ix.ragdoll.CreateFromEntity(entity, data)
		if (!IsValid(ragdoll)) then return end

		ragdoll.ixRagdollOwner = entity
		entity.ixRagdoll = ragdoll

		if (data.freeze != false) then
			ix.ragdoll.Freeze(entity, true)
		end

		ix.ragdoll.BroadcastStart(entity, ragdoll)

		if (classData and classData.OnRagdoll) then
			classData.OnRagdoll(entity, ragdoll)
		end

		ragdoll:CallOnRemove("ixSeamlessEntityGetup", function(rag)
			ix.ragdoll.Restore(entity, rag, data)
		end)

		local id = "ixEntityRagdoll"..entity:EntIndex()
		local remaining = time

		timer.Create(id, 0.1, 0, function()
			if (!IsValid(entity) or !IsValid(ragdoll) or entity.ixRagdoll != ragdoll) then
				timer.Remove(id)
				return
			end

			entity:SetPos(ragdoll:GetPos())

			if (remaining) then
				remaining = remaining - 0.1

				if (remaining <= 0) then
					timer.Remove(id)
					ragdoll:Remove()
				end
			end
		end)

		hook.Run("OnEntityFallover", entity, ragdoll, true)
		ix.ragdoll.DebugLog("entity ragdolled:", entity, "time", time)
	elseif (IsValid(entity.ixRagdoll)) then
		entity.ixRagdoll:Remove()
	end
end

function ix.ragdoll.IsRagdolled(entity)
	return IsValid(entity) and IsValid(entity.ixRagdoll)
end

function entityMeta:SetRagdolled(bState, time, data)
	if (self:IsPlayer()) then return end

	return ix.ragdoll.SetRagdolled(self, bState, time, data)
end
