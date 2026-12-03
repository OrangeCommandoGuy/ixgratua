local CHARACTER = ix.meta.character

function CHARACTER:GetCodexOverrides()
	local data = self:GetData("ixCodexOverrides")

	return istable(data) and data or {}
end

function CHARACTER:GetCodexOverride(entryID)
	local value = self:GetCodexOverrides()[tostring(entryID)]

	if (value == "true") then
		return true
	elseif (value == "false") then
		return false
	end

	return value
end

function CHARACTER:HasCodexGrant(entryID)
	return self:GetCodexOverride(entryID) == true
end

function CHARACTER:IsCodexRevoked(entryID)
	return self:GetCodexOverride(entryID) == false
end

function CHARACTER:GetCodexOverrideCount()
	local granted, revoked = 0, 0

	for id in pairs(self:GetCodexOverrides()) do
		if (self:GetCodexOverride(id)) then
			granted = granted + 1
		else
			revoked = revoked + 1
		end
	end

	return granted, revoked
end

if (SERVER) then
	function CHARACTER:SetCodexOverride(entryID, state)
		entryID = tostring(entryID)

		local overrides = self:GetCodexOverrides()

		if (state == nil) then
			overrides[entryID] = nil
		else
			overrides[entryID] = state == true
		end

		self:SetData("ixCodexOverrides", overrides)

		return self
	end

	function CHARACTER:SetCodexOverrideSynced(entryID, state)
		self:SetCodexOverride(entryID, state)

		local entry = ix.codex.Get(entryID)
		local client = self:GetPlayer()

		if (entry and IsValid(client)) then
			entry:SyncTo(client)
		end

		return self
	end

	function CHARACTER:ClearCodexOverrides()
		self:SetData("ixCodexOverrides", nil)

		return self
	end

	function CHARACTER:SyncCodex(filter)
		local overrides = self:GetCodexOverrides()
		local added, pruned = 0, 0

		for id in pairs(overrides) do
			if (!ix.codex.Get(id) and (!filter or filter(id))) then
				overrides[id] = nil
				pruned = pruned + 1
			end
		end

		for id, entry in pairs(ix.codex.GetAll()) do
			if (entry:IsLive() and overrides[id] == nil and (!filter or filter(id))) then
				overrides[id] = true
				added = added + 1
			end
		end

		self:SetData("ixCodexOverrides", overrides)

		return added, pruned
	end

	function CHARACTER:IsCodexStale(entryID)
		local entry = ix.codex.Get(entryID)

		if (!entry) then
			return self:GetCodexOverrides()[tostring(entryID)] != nil
		end

		return entry:IsLive() and self:GetCodexOverride(entryID) == nil
	end
end
