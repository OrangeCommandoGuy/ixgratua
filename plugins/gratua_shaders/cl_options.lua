local PLUGIN = PLUGIN

PLUGIN.serverValues    = PLUGIN.serverValues or {}
PLUGIN.localValues     = PLUGIN.localValues or {}
PLUGIN.optionCallbacks = PLUGIN.optionCallbacks or {}

function PLUGIN:GetOption(key, default)
	local value = self.serverValues[key]
	if (value != nil) then return value end

	value = self.localValues[key]
	if (value != nil) then return value end

	local def = self.optionDefs[key]
	if (def and def.default != nil) then return def.default end

	return default
end

function PLUGIN:IsOptionOverridden(key)
	return self.serverValues[key] != nil
end

function PLUGIN:OnOptionChanged(key, identifier, fn)
	self.optionCallbacks[key] = self.optionCallbacks[key] or {}
	self.optionCallbacks[key][identifier] = fn
end

function PLUGIN:RemoveOptionChanged(key, identifier)
	if (self.optionCallbacks[key]) then
		self.optionCallbacks[key][identifier] = nil
	end
end

function PLUGIN:FireOptionChanged(key, oldValue, newValue)
	local callbacks = self.optionCallbacks[key]
	if (!callbacks) then return end

	for identifier, fn in pairs(callbacks) do
		local ok, err = pcall(fn, newValue, oldValue, key)

		if (!ok) then
			ErrorNoHalt(string.format(
				"[gratua_shaders] option callback '%s' for '%s' failed: %s\n",
				tostring(identifier),
				key,
				err
			))
		end
	end
end

function PLUGIN:SetLocalOption(key, value)
	value = self:CoerceOptionValue(key, value)

	local old = self:GetOption(key)
	self.localValues[key] = value
	local new = self:GetOption(key)

	if (old != new) then
		self:FireOptionChanged(key, old, new)
	end
end

function PLUGIN:ApplyServerSync(payload)
	if (!istable(payload) or !istable(payload.values)) then return end

	for key in pairs(self.optionDefs) do
		local value = payload.values[key]

		if (value != nil) then
			value = self:CoerceOptionValue(key, value)
		end

		local old = self:GetOption(key)
		self.serverValues[key] = value
		local new = self:GetOption(key)

		if (old != new) then
			self:FireOptionChanged(key, old, new)
		end
	end
end

netstream.Hook("ixShaderSync", function(payload)
	PLUGIN:ApplyServerSync(payload)
end)

function PLUGIN:BindToggle(enableKey, onEnable, onDisable, identifier)
	identifier = identifier or "ixShaders.toggle."..enableKey

	self:OnOptionChanged(enableKey, identifier, function(newValue)
		if (newValue) then
			onEnable()
		else
			onDisable()
		end
	end)

	if (self:GetOption(enableKey)) then
		onEnable()
	else
		onDisable()
	end
end

function PLUGIN:BindRenderHook(enableKey, event, name, drawFn)
	self:BindToggle(enableKey, function()
		hook.Add(event, name, drawFn)
	end, function()
		hook.Remove(event, name)
	end, "ixShaders.render."..event.."."..name)
end

function PLUGIN:ReapplyAllOptions()
	for key in pairs(self.optionCallbacks) do
		self:FireOptionChanged(key, nil, self:GetOption(key))
	end
end

function PLUGIN:InitPostEntity()
	netstream.Start("ixShaderSyncRequest")
	ix.rift.RequestSync()
	ix.colorgrade.RequestSync()

	self:ReapplyAllOptions()
end
