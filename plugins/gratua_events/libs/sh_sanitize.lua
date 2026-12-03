ix.event = ix.event or {}
ix.event.LIMITS = {
	maxNodes = 256,
	maxEntities = 256,
	maxVerts = 128,
	maxText = 512,
	maxName = 128,
	maxZones = 32,
	maxActive = 12,
	maxRoles = 32,
	maxVars = 64,
	maxConditions = 16
}

local function ClampStr(s, n)
	s = tostring(s or "")
	if (#s > n) then return string.sub(s, 1, n) end
	return s
end

local function ClampCount(t, n)
	if (!istable(t)) then return end

	for i = #t, n + 1, -1 do
		t[i] = nil
	end
end

local function ClampSecs(v)
	v = tonumber(v)
	if (v and v > 0) then return math.min(v, 86400) end
end

function ix.event.Sanitize(def)
	def = def or {}
	local L = ix.event.LIMITS
	def.name = ClampStr(def.name, L.maxName)
	def.suspend = def.suspend and true or nil
	def.oneShot = def.oneShot and true or nil
	def.autoReset = ClampSecs(def.autoReset)
	def.cooldown = ClampSecs(def.cooldown)

	local zones = ix.event.NormalizeZones(def)
	ClampCount(zones, L.maxZones)

	for i = 1, #zones do
		local z = zones[i]
		if (istable(z)) then
			if (istable(z.kickCinematic)) then
				z.kickCinematic.text = ClampStr(z.kickCinematic.text, L.maxText)
			end
			ClampCount(z.regionVerts, L.maxVerts)

			if (istable(z.hazard)) then
				local dps = tonumber(z.hazard.dps)
				if (dps and dps > 0) then
					z.hazard.dps = math.min(dps, 1000)
					z.hazard.type = isstring(z.hazard.type) and ClampStr(z.hazard.type, 32) or nil
				else
					z.hazard = nil
				end
			end
		end
	end

	ix.event.NormalizeLOS(def)

	if (istable(def.variables)) then
		ClampCount(def.variables, L.maxVars)

		for i = 1, #def.variables do
			local v = def.variables[i]
			if (istable(v)) then
				v.key = isstring(v.key) and string.gsub(v.key, "[^%w_]", "_") or nil
				if (v.type == "number") then
					v.default = tonumber(v.default) or 0
				elseif (v.type == "bool") then
					v.default = (v.default == true or v.default == "true") and true or false
				elseif (v.default != nil) then
					v.default = ClampStr(v.default, L.maxText)
				end
			end
		end
	end

	if (istable(def.roles)) then
		ClampCount(def.roles, L.maxRoles)

		for i = 1, #def.roles do
			local role = def.roles[i]
			if (istable(role)) then
				role.name = ClampStr(role.name, L.maxName)
				role.required = role.required and true or nil
				role.fill = role.fill == "nearest" and "nearest" or nil
				local radius = tonumber(role.radius)
				role.radius = radius and math.Clamp(radius, 64, 8192) or nil
			end
		end
	end

	if (istable(def.placedEntities)) then
		local kept = {}
		for i = 1, #def.placedEntities do
			local e = def.placedEntities[i]
			if (istable(e) and e.kind and e.class and ix.event.IsClassAllowed(e.kind, e.class)) then
				local chance = tonumber(e.spawnChance)
				e.spawnChance = (chance and chance > 0) and math.min(chance, 100) or nil
				kept[#kept + 1] = e
			end
		end

		ClampCount(kept, L.maxEntities)
		def.placedEntities = kept
	end

	if (istable(def.graph) and istable(def.graph.nodes)) then
		local nodes = def.graph.nodes
		local keys = {}

		for k in pairs(nodes) do
			keys[#keys + 1] = tostring(k)
		end

		if (#keys > L.maxNodes) then
			table.sort(keys)

			for i = L.maxNodes + 1, #keys do
				nodes[ keys[i] ] = nil
			end
		end

		for id, node in pairs(nodes) do
			if (!istable(node)) then continue end

			if (node.kind == nil and node.type != nil) then
				node.kind = node.type
				node.type = nil
			end

			if (ix.event.NodeKind(node) == "escort") then
				nodes[id] = {
					kind = "escort",
					tag = ix.event.IsEscortTag(node.tag) and node.tag or nil,
					next = isstring(node.next) and #node.next <= L.maxName and node.next or nil,
					desc = node.desc != nil and ClampStr(node.desc, L.maxText) or nil,
					x = isnumber(node.x) and math.abs(node.x) < math.huge and node.x or nil,
					y = isnumber(node.y) and math.abs(node.y) < math.huge and node.y or nil
				}

				continue
			end

			for _, key in ipairs({"desc", "effect", "sound", "track"}) do
				if (node[key] != nil) then
					node[key] = ClampStr(node[key], L.maxText)
				end
			end

			if (istable(node.conditions)) then
				ClampCount(node.conditions, L.maxConditions)
			end
		end
	end

	return def
end
