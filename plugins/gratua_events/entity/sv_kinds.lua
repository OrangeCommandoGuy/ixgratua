local function BaseCreate(def)
	local ent = ents.Create(def.class)
	if (!IsValid(ent)) then return end

	ent:SetPos(ix.event.DefPos(def))
	ent:SetAngles(ix.event.DefAng(def))

	return ent
end

ix.event.entityKinds.prop.Spawn = function(def)
	local p = def.params or {}
	local ent = BaseCreate(def)
	if (!IsValid(ent)) then return end

	if (p.model) then
		ent:SetModel(p.model)
	end

	ent:Spawn()
	ent:Activate()

	if (p.skin) then
		ent:SetSkin(p.skin)
	end

	local scale = tonumber(def.scale) or tonumber(p.scale)
	if (scale and scale != 1) then
		ent:SetModelScale(scale)
	end

	if (p.frozen) then
		local phys = ent:GetPhysicsObject()
		if (IsValid(phys)) then
			phys:EnableMotion(false)
		end
	end

	return ent
end

ix.event.entityKinds.nextbot.Spawn = function(def)
	if (!ix.nbSpawner) then return end

	local p = def.params or {}

	local bot = ix.nbSpawner.Spawn(def.class, ix.event.DefPos(def), p.faction, {
		friendlyToPlayers = (p.faction == "friendly")
	})
	if (!IsValid(bot)) then return end

	if (p.unitClass and bot.SelectClass) then
		bot:SelectClass(p.unitClass)
	end

	if (p.name) then
		bot:SetNetVar("ixNextbotName", p.name)
	end

	if (p.health) then
		bot:SetMaxHealth(p.health)
		bot:SetHealth(p.health)
	end

	if (bot.SetOrder) then
		local order = ix.event.PostToOrder(p.post, ix.event.DefPos(def), p.postRadius)
		if (order) then
			bot:SetOrder(order)
		end
	end

	return bot
end

ix.event.entityKinds.npc.Spawn = function(def)
	local p = def.params or {}
	local ent = BaseCreate(def)
	if (!IsValid(ent)) then return end

	if (p.model) then
		ent:SetModel(p.model)
	end

	if (p.weapon) then
		ent:SetKeyValue("additionalequipment", p.weapon)
		ent:SetKeyValue("spawnflags", "8192")
	end

	ent:Spawn()
	ent:Activate()

	if (p.health) then
		ent:SetMaxHealth(p.health)
		ent:SetHealth(p.health)
	end

	return ent
end

ix.event.entityKinds.sent.Spawn = function(def)
	local ent = BaseCreate(def)
	if (!IsValid(ent)) then return end

	for k, v in pairs(def.params or {}) do
		if (isstring(k)) then
			ent:SetKeyValue(k, tostring(v))
		end
	end

	ent:Spawn()
	ent:Activate()

	return ent
end

ix.event.entityKinds.maplogic.Spawn = function(def)
	local p = def.params or {}
	local ent = BaseCreate(def)
	if (!IsValid(ent)) then return end

	if (p.targetname) then
		ent:SetName(p.targetname)
	end

	for k, v in pairs(p) do
		if (isstring(k) and k != "targetname") then
			ent:SetKeyValue(k, tostring(v))
		end
	end

	ent:Spawn()
	ent:Activate()

	return ent
end

ix.event.entityKinds.marker.Spawn = function(def)
	local slot = (def.params and def.params.slotType) or "guard"
	if (!ix.event.IsStaffSlot(slot)) then return end

	local ent = ents.Create("gc_nb_idlespot")
	if (!IsValid(ent)) then return end

	ent:SetPos(ix.event.DefPos(def))
	ent:SetAngles(ix.event.DefAng(def))
	ent:Spawn()
	ent:Activate()

	if (ent.SetSpotTag) then
		ent:SetSpotTag(slot)
	end

	return ent
end
