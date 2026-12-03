ix.actor = ix.actor or {}

local ents = ents
local ipairs = ipairs
local pairs = pairs
local IsValid = IsValid
local istable = istable
local isstring = isstring
local hook = hook
local math = math

local MAX_NAME_ATTEMPTS = 999

function ix.actor.Get(name)
	name = ix.actor.SanitiseName(name)
	if (name == "") then return nil end

	for _, entity in ipairs(ix.actor.GetAll()) do
		if (entity.ixConfig and entity.ixConfig.name == name) then return entity end
	end

	return nil
end

function ix.actor.GetByTag(tag)
	local out = {}

	tag = ix.actor.SanitiseName(tag)
	if (tag == "") then return out end

	for _, entity in ipairs(ix.actor.GetAll()) do
		for _, entry in ipairs(entity.ixConfig and entity.ixConfig.tags or {}) do
			if (entry == tag) then
				out[#out + 1] = entity
				break
			end
		end
	end

	return out
end

function ix.actor.GetByPrefix(prefix)
	local out = {}

	prefix = ix.actor.SanitisePrefix(prefix)
	if (prefix == "") then return out end

	for _, entity in ipairs(ix.actor.GetAll()) do
		if (ix.actor.MatchPrefix(entity.ixConfig, prefix)) then
			out[#out + 1] = entity
		end
	end

	return out
end

function ix.actor.Prefixes()
	local seen, out = {}, {}

	for _, entity in ipairs(ix.actor.GetAll()) do
		local prefix = ix.actor.SanitisePrefix(entity.ixConfig and entity.ixConfig.prefix)

		if (prefix != "" and !seen[prefix]) then
			seen[prefix] = true
			out[#out + 1] = prefix
		end
	end

	table.sort(out)

	return out
end

function ix.actor.SetPrefix(entity, prefix)
	if (!ix.actor.IsActor(entity) or !entity.ixConfig) then return false end

	prefix = ix.actor.SanitisePrefix(prefix)

	if (entity.ixConfig.prefix == prefix) then return false end

	entity.ixConfig.prefix = prefix

	ix.actor.Save(entity)
	ix.actor.PushAppearance(entity, {prefix = prefix})

	return true
end

function ix.actor.SelectRadius(origin, radius)
	local out = {}

	radius = math.Clamp(tonumber(radius) or ix.actor.PREFIX_RADIUS, 1, ix.actor.MAX_PREFIX_RADIUS)

	for _, entity in ipairs(ix.actor.GetAll()) do
		if (entity:GetPos():DistToSqr(origin) <= radius * radius) then
			out[#out + 1] = entity
		end
	end

	return out, radius
end

function ix.actor.SelectVisible(client)
	local out = {}
	local origin = client:EyePos()
	local forward = client:GetAimVector()

	for _, entity in ipairs(ix.actor.GetAll()) do
		local pos = entity:LocalToWorld(entity:OBBCenter())

		if (!ix.actor.WithinCone(origin, forward, pos, ix.actor.LOS_RANGE, ix.actor.LOS_FOV)) then
			continue
		end

		local trace = util.TraceLine({
			start = origin,
			endpos = pos,
			filter = client,
			mask = MASK_SOLID_BRUSHONLY
		})

		if (!trace.Hit) then
			out[#out + 1] = entity
		end
	end

	return out
end

function ix.actor.ShowSelection(client, entities, origin, radius)
	local points = {}

	for _, entity in ipairs(entities) do
		points[#points + 1] = entity:GetPos()
	end

	netstream.Start(client, "ixActorSelection", origin or client:GetPos(), radius or 0, points)

	return points
end

function ix.actor.ApplyPrefix(client, entities, prefix)
	local count = 0

	for _, entity in ipairs(entities) do
		if (ix.actor.SetPrefix(entity, prefix)) then
			count = count + 1
		end
	end

	return count
end

function ix.actor.Targets(target, scope)
	if (scope == "tag") then return ix.actor.GetByTag(target) end
	if (scope == "prefix") then return ix.actor.GetByPrefix(target) end

	local entity = ix.actor.Get(target)

	return IsValid(entity) and {entity} or {}
end

function ix.actor.UniqueName(entity, name)
	name = ix.actor.SanitiseName(name)
	if (name == "") then
		name = "actor"
	end

	local candidate = name

	for index = 2, MAX_NAME_ATTEMPTS do
		local other = ix.actor.Get(candidate)

		if (!IsValid(other) or other == entity) then return candidate end

		candidate = name.."_"..index
	end

	return name.."_"..entity:EntIndex()
end

function ix.actor.Save(entity)
	if (!istable(ix.saveEnts) or !IsValid(entity)) then return end

	ix.saveEnts:SaveEntity(entity)
end

function ix.actor.ApplyAppearance(entity, cfg)
	if (entity:GetModel() != cfg.model) then
		entity:SetModel(cfg.model)
	end

	entity:SetSkin(cfg.skin)
	entity:SetModelScale(cfg.scale)

	for index = 0, (entity:GetNumBodyGroups() or 1) - 1 do
		entity:SetBodygroup(index, 0)
	end

	for index, value in pairs(cfg.bodygroups) do
		index = tonumber(index)

		if (index) then
			entity:SetBodygroup(index, value)
		end
	end

	ix.actor.ApplyMaterials(entity, cfg)
	ix.actor.ApplyColor(entity, cfg)
	ix.actor.ApplyBones(entity, cfg)
	ix.actor.ApplyPoses(entity, cfg)
end

function ix.actor.ApplyMaterials(entity, cfg)
	entity:SetMaterial(cfg.material or "")

	for index = 0, #(entity:GetMaterials() or {}) - 1 do
		entity:SetSubMaterial(index, "")
	end

	for index, path in pairs(cfg.subMaterials or {}) do
		index = tonumber(index)

		if (index) then
			entity:SetSubMaterial(index, path)
		end
	end
end

function ix.actor.ApplyColor(entity, cfg)
	local color = istable(cfg.color) and cfg.color or ix.actor.DEFAULT_COLOR
	local alpha = color[4] or 255

	entity:SetColor(Color(color[1] or 255, color[2] or 255, color[3] or 255, alpha))
	entity:SetRenderMode(alpha < 255 and RENDERMODE_TRANSALPHA or RENDERMODE_NORMAL)
end

function ix.actor.ApplyPoses(entity, cfg)
	local poses = istable(cfg.poses) and cfg.poses or {}

	for name in pairs(entity.ixPoses or {}) do
		if (poses[name] == nil) then
			entity:SetPoseParameter(name, 0)
		end
	end

	local applied = {}

	for name, value in pairs(poses) do
		entity:SetPoseParameter(name, value)
		applied[name] = true
	end

	entity.ixPoses = applied
end

function ix.actor.ApplyBones(entity, cfg)
	if (entity:HasBoneManipulations()) then
		for index = 0, entity:GetBoneCount() - 1 do
			entity:ManipulateBoneAngles(index, angle_zero)
			entity:ManipulateBonePosition(index, vector_origin)
		end
	end

	for name, bone in pairs(cfg.bones or {}) do
		local index = entity:LookupBone(name)

		if (index) then
			if (bone.a) then
				entity:ManipulateBoneAngles(index, Angle(bone.a[1], bone.a[2], bone.a[3]))
			end

			if (bone.p) then
				entity:ManipulateBonePosition(index, Vector(bone.p[1], bone.p[2], bone.p[3]))
			end
		end
	end
end

function ix.actor.ApplySequence(entity, bPhase, rng)
	local cfg = entity.ixConfig or {}
	local sequence = -1

	if (cfg.sequence != "") then
		sequence = entity:LookupSequence(cfg.sequence)
	end

	if (!sequence or sequence <= 0) then
		sequence = entity:SelectWeightedSequence(ACT_IDLE)
	end

	if (!sequence or sequence <= 0) then return end

	local info = entity:GetSequenceInfo(sequence)

	entity.ixIdleSequence = sequence
	entity.ixIdleLoops = ix.actor.SequenceLoops(istable(info) and info.flags or 0)

	if (!bPhase and entity:GetSequence() == sequence) then return end

	entity:ResetSequence(sequence)
	entity:SetCycle(bPhase and (rng or math.random)() or 0)
	entity:SetPlaybackRate(1)
end

function ix.actor.ApplyBehaviour(entity, cfg)
	entity.randomIdleAnimations = cfg.idleGestures
	entity.idleGestureDelay = cfg.idleEvery
	entity.lookAtPlayers = cfg.lookAtPlayers
	entity.lookRadius = cfg.lookRadius
	entity.lookInterval = cfg.lookInterval
	entity.lookPoseRate = cfg.lookRate
	entity.lookDeadband = cfg.lookDeadband
	entity.lookPoseRange = nil
	entity.lookLocalEye = nil
	entity.lookAim = nil
	entity.lookEngaged = nil
	entity.lookEyeAt = nil

	entity:GesturesInit()
end

ix.actor.WATCH_TIME = 900

function ix.actor.Watch(entity, client)
	if (!IsValid(entity) or !IsValid(client)) then return end

	entity.ixEditors = entity.ixEditors or {}
	entity.ixEditors[client] = CurTime()
end

function ix.actor.PushAppearance(entity, delta)
	local watchers = entity.ixEditors
	if (!watchers) then return end

	local now = CurTime()

	for client, at in pairs(watchers) do
		if (!IsValid(client) or now - at > ix.actor.WATCH_TIME) then
			watchers[client] = nil

			continue
		end

		netstream.Start(client, "ixActorAppearance", entity:EntIndex(), delta)
	end
end

function ix.actor.PushState(entity)
	local watchers = entity.ixEditors
	if (!watchers) then return end

	local now = CurTime()

	for client, at in pairs(watchers) do
		if (!IsValid(client) or now - at > ix.actor.WATCH_TIME) then
			watchers[client] = nil

			continue
		end

		netstream.Start(client, "ixActorState", entity:EntIndex(), {
			active = entity:GetActive(),
			dead = entity:GetDead(),
			health = entity:Health()
		})
	end
end

function ix.actor.ReadAppearance(entity)
	local bodygroups = {}

	for index = 0, (entity:GetNumBodyGroups() or 1) - 1 do
		local value = entity:GetBodygroup(index) or 0

		if (value != 0 and (entity:GetBodygroupCount(index) or 1) > 1) then
			bodygroups[tostring(index)] = math.Clamp(math.floor(value), 0, 63)
		end
	end

	local subMaterials = {}

	for index = 0, #(entity:GetMaterials() or {}) - 1 do
		local path = ix.actor.SanitiseMaterial(entity:GetSubMaterial(index))

		if (path != "") then
			subMaterials[tostring(index)] = path
		end
	end

	local color = entity:GetColor()

	return {
		skin = math.Clamp(math.floor(entity:GetSkin() or 0), 0, 31),
		bodygroups = bodygroups,
		subMaterials = subMaterials,
		material = ix.actor.SanitiseMaterial(entity:GetMaterial()),
		color = {color.r, color.g, color.b, color.a}
	}
end

function ix.actor.AbsorbAppearance(entity)
	local cfg = entity.ixConfig
	if (!cfg) then return false end

	local delta = ix.actor.AppearanceDelta(ix.actor.ReadAppearance(entity), cfg)
	if (!delta) then return false end

	for key, value in pairs(delta) do
		cfg[key] = value
	end

	ix.actor.Save(entity)
	ix.actor.PushAppearance(entity, delta)

	return true
end

function ix.actor.ApplyBindings(entity, cfg)
	if (istable(ix.vendor)) then
		if (cfg.useMode == "vendor" and !entity.ixVendor) then
			ix.vendor.Attach(entity, istable(entity.ixActorVendor) and entity.ixActorVendor or {})
		elseif (cfg.useMode != "vendor" and entity.ixVendor) then
			ix.vendor.Detach(entity)
		end
	end

	if (!istable(ix.dialogues) or cfg.useMode == "vendor") then return end

	local defID = (cfg.useMode == "dialogue") and cfg.dialogueID or ""

	if (defID != "" and ix.dialogues:Has(defID)) then
		ix.dialogues:AssignEntity(entity, defID)
	elseif (entity:GetNetVar("ixDialogue")) then
		ix.dialogues:AssignEntity(entity, nil)
	end
end

function ix.actor.Apply(entity, cfg, bSeed)
	if (!ix.actor.IsActor(entity)) then return nil end

	local previous = entity.ixConfig
	local bFirst = entity.ixApplied != true

	entity.ixApplied = true
	cfg = istable(cfg) and cfg or {}

	local bReseeded = bSeed == true

	if (!bFirst and isstring(cfg.preset) and cfg.preset != "" and cfg.preset != previous.preset) then
		cfg = ix.actor.Reseed(cfg)
		bReseeded = true
	end

	local clean = ix.actor.ResolveConfig(cfg)
	clean.useMode = entity.actorUseMode or clean.useMode

	if (!bFirst and !bReseeded and previous.model != clean.model) then
		clean.bodygroups = {}
	end

	clean.name = ix.actor.UniqueName(entity, clean.name)
	entity.ixConfig = clean
	entity.ixActorConfigRevision = (entity.ixActorConfigRevision or 0) + 1

	entity:SetName(clean.name)
	entity:SetNetVar("ixActorLabel", clean.label != "" and clean.label or nil)
	entity:SetNetVar("ixActorNameplate", clean.bNameplate or nil)
	entity:PublishActorItems(clean.items)

	local bPhase = bFirst or (previous and previous.sequence or "") != clean.sequence

	ix.actor.ApplyAppearance(entity, clean)
	ix.actor.ApplySequence(entity, bPhase)
	ix.actor.ApplyBehaviour(entity, clean)
	ix.actor.ApplyBindings(entity, clean)

	entity:SetMaxHealth(clean.health)

	if (bFirst or previous.health != clean.health or entity:Health() <= 0) then
		entity:SetHealth(clean.health)
	end

	if (bFirst or entity:GetActive() != clean.enabled) then
		ix.actor.SetEntityActive(entity, clean.enabled)
	elseif (!entity:GetNoDraw() and (previous.collision != clean.collision or previous.model != clean.model
		or previous.scale != clean.scale or previous.hullWide != clean.hullWide or previous.hullTall != clean.hullTall)) then
		entity:ApplyCollision(clean.collision)
	end

	ix.actor.ResetSpeech(entity)

	return clean
end

function ix.actor.Reapply(entity)
	if (!ix.actor.IsActor(entity)) then return false end

	local cfg = entity.ixConfig

	if (!istable(cfg) or !ix.actor.GetPreset(cfg.preset)) then return false end

	ix.actor.Apply(entity, ix.actor.Reseed(cfg), true)
	ix.actor.Save(entity)

	return true
end

function ix.actor.ReapplyTargets(target, scope)
	local count = 0

	for _, entity in ipairs(ix.actor.Targets(target, scope)) do
		if (ix.actor.Reapply(entity)) then
			count = count + 1
		end
	end

	return count
end

function ix.actor.Spawn(pos, ang, cfg, bTransient)
	local entity = ents.Create(ix.actor.CLASS)
	if (!IsValid(entity)) then return nil end

	local clean = ix.actor.ResolveConfig(cfg)

	entity.ixActorTransient = bTransient == true

	entity:SetPos(pos)
	entity:SetAngles(ang or angle_zero)
	entity:SetModel(clean.model)
	entity:Spawn()
	entity:Activate()

	ix.actor.Apply(entity, cfg)

	if (!entity.ixActorTransient) then
		ix.actor.Save(entity)
	end

	return entity
end

function ix.actor.Remove(entity)
	if (!ix.actor.IsActor(entity)) then return false end

	if (istable(ix.saveEnts)) then
		ix.saveEnts:DeleteEntity(entity)
	end

	entity:Remove()

	return true
end

function ix.actor.Forget(entity)
	entity.ixSpeech = nil
	entity.ixSounds = nil
end

function ix.actor.SetHidden(entity, bHidden)
	entity:SetNoDraw(bHidden)
	entity:DrawShadow(!bHidden)

	if (bHidden) then
		entity:ApplyCollision("none")

		return
	end

	entity:ApplyCollision(entity.ixConfig and entity.ixConfig.collision or "solid")
end

function ix.actor.SetEntityActive(entity, bState)
	if (!ix.actor.IsActor(entity)) then return false end

	bState = bState == true

	entity:SetActive(bState)
	ix.actor.SetHidden(entity, !bState)

	if (bState and entity:GetDead()) then
		ix.actor.Revive(entity)
	end

	ix.actor.PushState(entity)

	return true
end

function ix.actor.SetActive(target, bState, scope)
	local count = 0

	for _, entity in ipairs(ix.actor.Targets(target, scope)) do
		if (ix.actor.SetEntityActive(entity, bState)) then
			count = count + 1
		end
	end

	return count
end

function ix.actor.Toggle(target, scope)
	local count = 0

	for _, entity in ipairs(ix.actor.Targets(target, scope)) do
		if (ix.actor.SetEntityActive(entity, !entity:GetActive())) then
			count = count + 1
		end
	end

	return count
end

function ix.actor.Dispatch(target, scope, state)
	if (state == "toggle") then return ix.actor.Toggle(target, scope) end

	return ix.actor.SetActive(target, state != "off", scope)
end

function ix.actor.CreateRagdoll(entity, dmginfo)
	local ragdoll = ents.Create("prop_ragdoll")
	if (!IsValid(ragdoll)) then return nil end

	ragdoll:SetModel(entity:GetModel())
	ragdoll:SetPos(entity:GetPos())
	ragdoll:SetAngles(entity:GetAngles())
	ragdoll:Spawn()
	ragdoll:Activate()

	ragdoll:SetSkin(entity:GetSkin())
	ragdoll:SetModelScale(entity:GetModelScale())

	for _, group in ipairs(entity:GetBodyGroups() or {}) do
		ragdoll:SetBodygroup(group.id, entity:GetBodygroup(group.id))
	end

	local force = dmginfo and dmginfo:GetDamageForce() or vector_origin
	local origin = entity:GetPos()

	for index = 0, ragdoll:GetPhysicsObjectCount() - 1 do
		local physics = ragdoll:GetPhysicsObjectNum(index)
		if (!IsValid(physics)) then continue end

		local bone = ragdoll:TranslatePhysBoneToBone(index)

		if (bone and bone >= 0) then
			local pos, ang = entity:GetBonePosition(bone)

			if (pos and ang and pos != origin) then
				physics:SetPos(pos)
				physics:SetAngles(ang)
			end
		end

		physics:SetVelocity(force * 0.05)
	end

	local lifetime = entity.ixConfig and entity.ixConfig.ragdollLife or 0

	if (lifetime > 0) then
		timer.Simple(lifetime, function()
			if (IsValid(ragdoll)) then
				ragdoll:Remove()
			end
		end)
	end

	return ragdoll
end

function ix.actor.PlayDeathSequence(entity)
	local cfg = entity.ixConfig or {}
	local sequence = cfg.deathSequence != "" and entity:LookupSequence(cfg.deathSequence) or -1

	if (!sequence or sequence <= 0) then return false end

	local duration = entity:SetSequence(sequence)

	entity:ResetSequenceInfo()
	entity:SetCycle(0)
	entity:SetPlaybackRate(1)

	timer.Simple(math.max(0.05, duration or 1), function()
		if (IsValid(entity) and entity:GetDead()) then
			entity:SetPlaybackRate(0)
		end
	end)

	return true
end

function ix.actor.Kill(entity, attacker, dmginfo)
	if (!ix.actor.IsActor(entity) or entity:GetDead()) then return false end

	local cfg = entity.ixConfig or {}

	entity:SetDead(true)
	entity:SetHealth(0)
	entity:StopAllGestures(0.1)
	ix.actor.ResetSpeech(entity)

	hook.Run("OnActorKilled", entity, attacker, dmginfo)

	if (cfg.deathMode == "ragdoll") then
		ix.actor.CreateRagdoll(entity, dmginfo)
		ix.actor.SetHidden(entity, true)
	elseif (cfg.deathMode == "remove") then
		ix.actor.SetHidden(entity, true)
	elseif (cfg.deathMode == "anim") then
		ix.actor.PlayDeathSequence(entity)
	end

	entity.ixRespawnAt = cfg.respawn and (CurTime() + cfg.respawnDelay) or nil

	ix.actor.PushState(entity)

	return true
end

function ix.actor.Revive(entity)
	if (!ix.actor.IsActor(entity)) then return false end

	local cfg = entity.ixConfig or {}

	entity.ixRespawnAt = nil
	entity:SetDead(false)
	entity:SetHealth(cfg.health or 100)

	ix.actor.ApplySequence(entity, true)
	ix.actor.SetHidden(entity, !entity:GetActive())
	ix.actor.ResetSpeech(entity)

	hook.Run("OnActorRevived", entity)
	ix.actor.PushState(entity)

	return true
end

function ix.actor.RespawnThink()
	local now = CurTime()

	for _, entity in ipairs(ix.actor.GetAll()) do
		if (entity.ixRespawnAt and now >= entity.ixRespawnAt) then
			ix.actor.Revive(entity)
			ix.actor.SetEntityActive(entity, entity.ixConfig == nil or entity.ixConfig.enabled != false)
		end
	end
end

function ix.actor.SetupSaveEnts()
	if (!istable(ix.saveEnts)) then return 0 end

	ix.saveEnts:RegisterEntity(ix.actor.CLASS, true, true, true, {
		ShouldSave = function(entity)
			return entity.ixActorTransient != true
		end,
		OnSave = function(entity, data)
			data.actor = entity.ixConfig

			if (entity.ixVendor) then
				data.actorVendor = entity.ixVendor:Serialize()
			end

			return data
		end,
		OnRestorePreSpawn = function(entity, data)
			local cfg = istable(data.actor) and data.actor or nil
			local model = cfg and ix.actor.SanitiseModel(cfg.model)

			if (model) then
				entity:SetModel(model)
			end
		end,
		OnRestore = function(entity, data)
			entity.ixActorVendor = istable(data.actorVendor) and data.actorVendor or nil

			ix.actor.Apply(entity, istable(data.actor) and data.actor or {})
		end
	})

	return 1
end
