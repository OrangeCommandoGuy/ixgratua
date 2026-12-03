ix.event = ix.event or {}

local EVENT = ix.meta.event or {}
EVENT.__index = EVENT
EVENT.id = ""
EVENT.name = ""
EVENT.map = ""
EVENT.active = false

function EVENT:New(data)
	data = data or {}

	local ev = setmetatable({
		id = data.id or "",
		name = data.name or data.id or "",
		map = data.map or "",
		author = data.author,
		active = data.active and true or false,
		version = data.version or ix.event.SCHEMA_VERSION,
		variables = data.variables or {},
		graph = data.graph or {nodes = {}},
		placedEntities = data.placedEntities or {},
		areas = data.areas,
		area = data.area,
		losFade = data.losFade,
		roles = data.roles or {},
		_cast = {},
		suspend = data.suspend and true or nil,
		autoReset = tonumber(data.autoReset),
		cooldown = tonumber(data.cooldown),
		oneShot = data.oneShot and true or nil,
		fired = data.fired and true or nil,
		spawned = {},
		doorState = {},
		waitTimers = {}
	}, self)

	ix.event.NormalizeZones(ev)
	ix.event.NormalizeLOS(ev)
	return ev
end

function EVENT:__tostring()
	return "event["..self.id.."]"
end

function EVENT:__eq(other)
	return self.id == other.id
end

function EVENT:GetID()
	return self.id
end

function EVENT:GetName()
	return self.name
end

function EVENT:GetMap()
	return self.map
end

function EVENT:IsActive()
	return self.active and true or false
end

function EVENT:CanActivate()
	if (self.oneShot and self.fired) then return false, "one-shot" end
	if (self.cooldownUntil and CurTime() < self.cooldownUntil) then return false, "cooldown" end

	local cap = ix.event.LIMITS and ix.event.LIMITS.maxActive
	if (cap and cap > 0 and !self.active) then
		local n = 0
		for _, e in pairs(ix.event.stored) do
			if (e.active) then
				n = n + 1
			end
		end

		if (n >= cap) then return false, "max-active" end
	end

	return true
end

function EVENT:GetStartNode()
	return self.graph and self.graph.start
end

function EVENT:GetNode(id)
	return self.graph and self.graph.nodes and self.graph.nodes[id]
end

function EVENT:GetZones()
	return ix.event.NormalizeZones(self)
end

function EVENT:GetArea()
	return self:GetZones()[1]
end

function EVENT:GetLOS()
	return ix.event.NormalizeLOS(self)
end

function EVENT:GetRoles()
	return istable(self.roles) and self.roles or {}
end

function EVENT:GetRole(id)
	return self._cast and self._cast[id]
end

function EVENT:GetSaveData()
	return {
		id = self.id,
		name = self.name,
		map = self.map,
		author = self.author,
		active = self.active and true or false,
		version = self.version,
		variables = self.variables,
		graph = self.graph,
		placedEntities = self.placedEntities,
		areas = self.areas,
		losFade = self.losFade,
		roles = self.roles,
		suspend = self.suspend and true or nil,
		autoReset = self.autoReset,
		cooldown = self.cooldown,
		oneShot = self.oneShot and true or nil,
		fired = self.fired and true or nil
	}
end

ix.meta.event = EVENT
