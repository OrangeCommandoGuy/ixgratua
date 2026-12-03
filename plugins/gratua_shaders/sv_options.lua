local PLUGIN = PLUGIN

PLUGIN.stored = PLUGIN.stored or {universal = {}, maps = {}}

function PLUGIN:GetMapKey()
	return string.lower(game.GetMap())
end

function PLUGIN:GetOverrides()
	local out = {}

	for key, value in pairs(self.stored.universal) do
		out[key] = value
	end

	local mapLayer = self.stored.maps[self:GetMapKey()]
	if (mapLayer) then
		for key, value in pairs(mapLayer) do
			out[key] = value
		end
	end

	return out
end

function PLUGIN:GetOption(key, default)
	local mapLayer = self.stored.maps[self:GetMapKey()]
	local value = mapLayer and mapLayer[key]

	if (value == nil) then
		value = self.stored.universal[key]
	end

	if (value == nil) then
		local def = self.optionDefs[key]
		value = def and def.default
	end

	if (value == nil) then
		value = default
	end

	return value
end

function PLUGIN:GetAllOptions()
	return self:ResolveEffective(self.stored.universal, self.stored.maps[self:GetMapKey()])
end

function PLUGIN:SaveStored()
	ix.data.Set("ixShaderConfig", self.stored, false, true)
end

function PLUGIN:LoadStored()
	local stored = ix.data.Get("ixShaderConfig", nil, false, true)

	if (!istable(stored)) then
		local legacy = ix.data.Get("ixShaderOverrides", nil, false, true)
		stored = {universal = istable(legacy) and legacy or {}, maps = {}}
	end

	if (!istable(stored.universal)) then
		stored.universal = {}
	end

	if (!istable(stored.maps)) then
		stored.maps = {}
	end

	local function Scrub(layer)
		for key, value in pairs(layer) do
			if (!self.optionDefs[key]) then
				layer[key] = nil
			else
				layer[key] = self:CoerceOptionValue(key, value)
			end
		end
	end

	Scrub(stored.universal)

	for mapKey, layer in pairs(stored.maps) do
		if (istable(layer)) then
			Scrub(layer)

			if (!next(layer)) then
				stored.maps[mapKey] = nil
			end
		else
			stored.maps[mapKey] = nil
		end
	end

	self.stored = stored
	self:SaveStored()
	self:BroadcastOptions()
end

function PLUGIN:BroadcastOptions(target)
	local payload = {values = self:GetOverrides()}

	if (target != nil) then
		netstream.Start(target, "ixShaderSync", payload)
		return
	end

	local receivers = player.GetAll()
	if (#receivers == 0) then return end

	netstream.Start(receivers, "ixShaderSync", payload)
end

function PLUGIN:SetScopedOption(scope, key, value)
	if (!self.optionDefs[key]) then
		ErrorNoHalt(string.format("[gratua_shaders] SetScopedOption: unknown option '%s'\n", tostring(key)))
		return false
	end

	if (scope != "universal" and scope != "map") then
		return false
	end

	local layer = (scope == "map") and (self.stored.maps[self:GetMapKey()] or {}) or self.stored.universal

	if (value != nil) then
		value = self:CoerceOptionValue(key, value)
	end

	if (layer[key] == value) then
		return false
	end

	layer[key] = value

	if (scope == "map") then
		self.stored.maps[self:GetMapKey()] = next(layer) != nil and layer or nil
	end

	self:SaveStored()
	self:BroadcastOptions()
	self:PushEditorState()

	return true
end

function PLUGIN:ResetScope(scope)
	if (scope == "map") then
		if (!self.stored.maps[self:GetMapKey()]) then return false end
		self.stored.maps[self:GetMapKey()] = nil
	elseif (scope == "universal") then
		if (!next(self.stored.universal)) then return false end
		self.stored.universal = {}
	else
		return false
	end

	self:SaveStored()
	self:BroadcastOptions()
	self:PushEditorState()

	return true
end

function PLUGIN:CanManage(client)
	if (!IsValid(client)) then return false end

	local allowed = client:IsAdmin()

	if (CAMI) then
		CAMI.PlayerHasAccess(client, self.managePrivilege, function(bAccess)
			allowed = bAccess
		end)
	end

	return allowed
end

function PLUGIN:SendEditorState(client, bOpen)
	netstream.Start(client, "ixShaderEditorState", {
		universal = self.stored.universal,
		map = self.stored.maps[self:GetMapKey()] or {},
		mapName = game.GetMap(),
		open = bOpen or nil
	})
end

function PLUGIN:PushEditorState()
	for _, client in ipairs(player.GetAll()) do
		if (client.ixShaderEditorOpen) then
			if (self:CanManage(client)) then
				self:SendEditorState(client)
			else
				client.ixShaderEditorOpen = nil
			end
		end
	end
end

function PLUGIN:LoadData()
	self:LoadStored()
	ix.rift.Load()
	self:LoadColorGrade()
end

netstream.Hook("ixShaderSyncRequest", function(client)
	PLUGIN:BroadcastOptions(client)
end)

netstream.Hook("ixShaderEdit", function(client, payload)
	if (!istable(payload) or !PLUGIN:CanManage(client)) then return end

	local scope = payload.scope
	if (scope != "universal" and scope != "map") then return end

	if (payload.reset) then
		PLUGIN:ResetScope(scope)
		return
	end

	if (!isstring(payload.key)) then return end

	if (payload.clear) then
		PLUGIN:SetScopedOption(scope, payload.key, nil)
	elseif (payload.value != nil) then
		PLUGIN:SetScopedOption(scope, payload.key, payload.value)
	end
end)

netstream.Hook("ixShaderEditorClosed", function(client)
	client.ixShaderEditorOpen = nil
end)
