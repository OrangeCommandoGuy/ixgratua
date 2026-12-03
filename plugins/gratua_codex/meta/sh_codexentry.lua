local ENTRY = ix.meta.codexEntry or {}
ENTRY.__index = ENTRY
ENTRY.category = "misc"
ENTRY.accent = "red"
ENTRY.order = 1000
ENTRY.status = "live"

function ENTRY:__tostring()
	return "codexEntry["..tostring(self.id).."]"
end

function ENTRY:GetID()
	return self.id
end

function ENTRY:GetTitle()
	return tostring(self.title or self.id or "—")
end

function ENTRY:GetCategory()
	return self.category
end

function ENTRY:GetSubtitle()
	return self.subtitle and tostring(self.subtitle) or ""
end

function ENTRY:GetTag()
	return self.tag and tostring(self.tag) or ""
end

function ENTRY:GetSummary()
	return self.summary and tostring(self.summary) or ""
end

function ENTRY:GetIcon()
	return self.icon
end

function ENTRY:GetEmblem()
	return self.emblem or self.icon
end

function ENTRY:GetImage()
	return self.image
end

function ENTRY:GetAccent()
	return self.accent
end

function ENTRY:GetOrder()
	return tonumber(self.order) or 1000
end

function ENTRY:GetStatus()
	return self.status
end

function ENTRY:IsDraft()
	return self.status == "draft"
end

function ENTRY:IsLive()
	return self.status != "draft"
end

function ENTRY:IsPersistent()
	return self.persistent != false
end

function ENTRY:GetBlocks()
	return istable(self.blocks) and self.blocks or {}
end

function ENTRY:GetAudience()
	local audience = self.audience

	if (istable(audience)) then
		return audience
	end

	return {mode = "all"}
end

function ENTRY:Get(key, default)
	local value = self[key]

	if (value == nil) then
		return default
	end

	return value
end

function ENTRY:GetContent()
	if (self.content) then
		return tostring(self.content)
	end

	local parts = {}

	for _, block in ipairs(self:GetBlocks()) do
		if (block.type == "note" and ix.codex.IsBlockShown(block) and block.text and block.text != "") then
			parts[#parts + 1] = tostring(block.text)
		end
	end

	return table.concat(parts, "\n\n")
end

function ENTRY:EachField(callback)
	for _, block in ipairs(self:GetBlocks()) do
		if (block.type == "fact" and ix.codex.IsBlockShown(block)) then
			callback(block.key or block.label or "", block.value or "")
		end
	end

	local fields = self.fields

	if (!istable(fields)) then return end

	if (fields[1] != nil) then
		for _, field in ipairs(fields) do
			callback(field.label or field.key or field[1], field.value or field[2])
		end

		return
	end

	for key, value in SortedPairs(fields) do
		callback(key, value)
	end
end

function ENTRY:GetSections()
	return istable(self.sections) and self.sections or {}
end

function ENTRY:GetSaveData()
	local out = {}

	for key, value in pairs(self) do
		out[key] = value
	end

	return out
end

if (SERVER) then
	function ENTRY:CanSee(client)
		local character = IsValid(client) and client:GetCharacter()

		if (!character or self:IsDraft()) then return false end

		local override = character:GetCodexOverride(self:GetID())

		if (override != nil) then
			return override == true
		end

		local audience = self:GetAudience()
		local mode = audience.mode or "all"

		if (mode == "faction") then
			return character:GetFaction() == audience.faction
		end

		return mode == "all"
	end

	function ENTRY:FilterForPlayer()
		local out = {
			id = self:GetID(),
			category = self:GetCategory(),
			title = self:GetTitle(),
			summary = self:GetSummary(),
			subtitle = self:GetSubtitle(),
			tag = self:GetTag(),
			emblem = self:GetEmblem(),
			accent = self:GetAccent(),
			order = self:GetOrder(),
			status = self:GetStatus(),
			gmwaitFaction = self:Get("gmwaitFaction"),
			gmwaitProfile = self:Get("gmwaitProfile"),
			image = self:GetImage(),
			imageScale = self:Get("imageScale"),
			imageX = self:Get("imageX"),
			imageY = self:Get("imageY"),
			emblemImage = self:Get("emblemImage"),
			emblemScale = self:Get("emblemScale"),
			emblemX = self:Get("emblemX"),
			emblemY = self:Get("emblemY"),
			blocks = {}
		}

		for _, block in ipairs(self:GetBlocks()) do
			if (block.reveal == true) then
				out.blocks[#out.blocks + 1] = ix.codex.CloneBlock(block)
			elseif (block.type == "redact") then
				out.blocks[#out.blocks + 1] = {
					id = block.id,
					type = "redact",
					reveal = false,
					mask = ix.codex.WordLengths(block.text)
				}
			end
		end

		return out
	end

	function ENTRY:SyncTo(client)
		if (!IsValid(client)) then return end

		if (self:CanSee(client)) then
			netstream.Start(client, "ixCodexEntry", self:FilterForPlayer())
		else
			netstream.Start(client, "ixCodexRemove", self:GetID())
		end
	end

	function ENTRY:Sync(targets)
		for _, client in ipairs(targets or player.GetAll()) do
			self:SyncTo(client)
		end
	end

	function ENTRY:GetRecipients()
		local out = {}

		for _, client in ipairs(player.GetAll()) do
			if (self:CanSee(client)) then
				out[#out + 1] = client
			end
		end

		return out
	end
end

ix.meta.codexEntry = ENTRY
