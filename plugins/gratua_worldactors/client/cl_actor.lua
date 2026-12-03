ix.actor = ix.actor or {}

local function ActorLabel(entity)
	local label = entity:GetActorDisplayLabel()

	if (label != "") then return label end

	return entity:GetName() != "" and entity:GetName() or L("actorMarker")
end

local function ActorSub(entity)
	if (entity:GetDead()) then return L("actorDead") end
	if (!entity:GetActive()) then return L("actorStateOff") end

	return entity:GetName()
end

local function ActorActive(entity)
	return entity:GetActive() and !entity:GetDead()
end

local function ActorUse(entity)
	netstream.Start("ixActorEditRequest", entity:EntIndex())
end

local function ActorFilter(client)
	if (ix.actor.viewing) then return client:IsAdmin() end

	return ix.esp.DefaultFilter(client)
end

local marker = {
	accent = "amber",
	offset = Vector(0, 0, 76),
	range = 6144,
	label = ActorLabel,
	sub = ActorSub,
	Active = ActorActive,
	Filter = ActorFilter,
	OnUse = ActorUse
}

ix.esp.Register(ix.actor.CLASS, marker)
ix.esp.Register(ix.actor.VENDOR_CLASS, table.Copy(marker))
