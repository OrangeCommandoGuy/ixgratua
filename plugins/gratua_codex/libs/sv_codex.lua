local PLUGIN = PLUGIN

ix.codex.stored = ix.codex.stored or {}

local MAX_BLOCKS = 80
local MAX_TEXT = 4000
local MAX_SHORT = 200
local MAX_URL = 512

function ix.codex.Persist()
	ix.data.Set("ixCodexEntries", ix.codex.stored, false, true)
end

function PLUGIN:LoadData()
	local stored = ix.data.Get("ixCodexEntries", nil, false, true)
	ix.codex.stored = istable(stored) and stored or {}

	for id, data in pairs(ix.codex.stored) do
		data.persistent = true
		ix.codex.EnsureBlocks(data)
		ix.codex.Register(id, data)
	end

	ix.codex.SyncAll()
end

function ix.codex.SetOverride(character, entryID, state)
	if (!character) then return false end

	character:SetCodexOverrideSynced(entryID, state)

	return true
end

function ix.codex.SyncAll(target)
	local receivers = target and {target} or player.GetAll()
	if (#receivers == 0) then return end

	for _, client in ipairs(receivers) do
		if (!IsValid(client)) then continue end

		local payload = {entries = {}}

		for _, entry in pairs(ix.codex.entries) do
			if (entry:CanSee(client)) then
				payload.entries[entry:GetID()] = entry:FilterForPlayer()
			end
		end

		netstream.Start(client, "ixCodexSync", payload)
	end
end

function ix.codex.Author(id, data)
	data = istable(data) and data or {}
	data.persistent = true
	ix.codex.EnsureBlocks(data)

	local entry = ix.codex.Register(id, data)
	if (entry) then
		ix.codex.stored[id] = entry:GetSaveData()
		ix.codex.stored[id].persistent = nil
		ix.codex.Persist()
		entry:Sync()
	end

	return entry
end

function ix.codex.DeletePersistent(id)
	ix.codex.Remove(id)
	ix.codex.stored[id] = nil
	ix.codex.Persist()
	netstream.Start(player.GetAll(), "ixCodexRemove", id)
end

local function ClampText(v, max)
	v = tostring(v or "")
	if (utf8.len(v) and utf8.len(v) > max) then
		v = string.sub(v, 1, utf8.offset(v, max + 1) and (utf8.offset(v, max + 1) - 1) or max)
	end

	return v
end

local function ValidAccent(a)
	for _, k in ipairs(ix.codex.accentKeys) do
		if (k == a) then return a end
	end

	return "red"
end

function ix.codex.SanitizeAuthored(id, raw)
	raw = istable(raw) and raw or {}

	local out = {
		id = id,
		category = isstring(raw.category) and raw.category != "" and raw.category or "misc",
		title = ClampText(raw.title, MAX_SHORT),
		summary = ClampText(raw.summary, MAX_TEXT),
		subtitle = ClampText(raw.subtitle, MAX_SHORT),
		tag = ClampText(raw.tag, MAX_SHORT),
		image = ClampText(raw.image, MAX_URL),
		imageScale = math.Clamp(tonumber(raw.imageScale) or 1, 0.1, 8),
		imageX = math.Clamp(tonumber(raw.imageX) or 0, -2, 2),
		imageY = math.Clamp(tonumber(raw.imageY) or 0, -2, 2),
		emblem = isstring(raw.emblem) and raw.emblem or "diamond",
		emblemImage = ClampText(raw.emblemImage, MAX_URL),
		emblemScale = math.Clamp(tonumber(raw.emblemScale) or 1, 0.1, 8),
		emblemX = math.Clamp(tonumber(raw.emblemX) or 0, -2, 2),
		emblemY = math.Clamp(tonumber(raw.emblemY) or 0, -2, 2),
		accent = ValidAccent(raw.accent),
		order = tonumber(raw.order) or 1000,
		status = raw.status == "draft" and "draft" or "live",
		gmwaitFaction = isstring(raw.gmwaitFaction) and raw.gmwaitFaction or nil,
		gmwaitProfile = isstring(raw.gmwaitProfile) and raw.gmwaitProfile or nil,
		blocks = {}
	}

	local aud = istable(raw.audience) and raw.audience or {}

	if (aud.mode == "manual") then
		out.audience = {mode = "manual"}
	elseif (aud.mode == "faction" and aud.faction != nil) then
		out.audience = {mode = "faction", faction = tonumber(aud.faction) or aud.faction}
	else
		out.audience = {mode = "all"}
	end

	local n = 0
	for _, b in ipairs(istable(raw.blocks) and raw.blocks or {}) do
		if (istable(b) and ix.codex.blockTypes[b.type] and n < MAX_BLOCKS) then
			n = n + 1
			local clean = {id = "b"..n, type = b.type, reveal = b.reveal == true}

			if (b.type == "fact") then
				clean.key = ClampText(b.key, MAX_SHORT)
				clean.value = ClampText(b.value, MAX_SHORT)
			elseif (b.type == "quote") then
				clean.text = ClampText(b.text, MAX_TEXT)
				clean.source = ClampText(b.source, MAX_SHORT)
			elseif (b.type == "image") then
				clean.image = ClampText(b.image, MAX_URL)
				clean.caption = ClampText(b.caption, MAX_SHORT)
				clean.imageScale = math.Clamp(tonumber(b.imageScale) or 1, 0.1, 8)
				clean.imageX = math.Clamp(tonumber(b.imageX) or 0, -2, 2)
				clean.imageY = math.Clamp(tonumber(b.imageY) or 0, -2, 2)
			elseif (b.type == "link") then
				clean.target = ClampText(b.target, MAX_SHORT)
				clean.label = ClampText(b.label, MAX_SHORT)
			elseif (b.type == "redact") then
				clean.text = ClampText(b.text, MAX_TEXT)
			else
				clean.text = ClampText(b.text, MAX_TEXT)
			end

			out.blocks[#out.blocks + 1] = clean
		end
	end

	return out
end

function ix.codex.CanManage(client)
	return IsValid(client) and client:IsAdmin() and CAMI.PlayerHasAccess(client, "Helix - Manage Codex")
end

function PLUGIN:UnlockCodexPlayer(client, target, entryID)
	if (!ix.codex.CanManage(client)) then return end
	if (!isstring(entryID) or entryID == "") then return end

	local entry = ix.codex.Get(entryID)
	if (!entry) then
		client:NotifyLocalized("codexUnknownEntry")

		return
	end

	if (entry:IsDraft()) then
		client:NotifyLocalized("codexPublishFirst")

		return
	end

	if (!entry:UnlockFor(target)) then
		client:NotifyLocalized("codexTargetUnavailable")

		return
	end

	ix.log.Add(client, "codexUnlock", entryID, target:Name())
	client:NotifyLocalized("codexUnlockedPlayer", entry:GetTitle(), target:Name())

	return true
end

function PLUGIN:UnlockCodexRadius(client, entryID, radius)
	if (!ix.codex.CanManage(client)) then return end
	if (!isstring(entryID) or entryID == "") then return end

	if (!isnumber(radius) or radius != radius or radius <= 0 or radius == math.huge) then
		client:NotifyLocalized("codexInvalidRadius")

		return
	end

	local entry = ix.codex.Get(entryID)
	if (!entry) then
		client:NotifyLocalized("codexUnknownEntry")

		return
	end

	if (entry:IsDraft()) then
		client:NotifyLocalized("codexPublishFirst")

		return
	end

	radius = math.min(radius, ix.codex.MAX_UNLOCK_RADIUS)
	local count = entry:UnlockInRadius(client:GetPos(), radius)

	ix.log.Add(client, "codexUnlockRadius", entryID, radius, count)
	client:NotifyLocalized("codexUnlockedRadius", entry:GetTitle(), count, radius)

	return count
end

function ix.codex.GrantEditor(client)
	if (!ix.codex.CanManage(client)) then return end

	local payload = {entries = {}, categories = {}, factions = {}}

	for id, e in pairs(ix.codex.entries) do
		payload.entries[id] = e:GetSaveData()
	end

	for _, c in ipairs(ix.codex.GetCategories()) do
		payload.categories[#payload.categories + 1] = {id = c.id, name = c.name, aur = c.aur, order = c.order}
	end

	for _, f in ipairs(ix.faction.indices) do
		payload.factions[#payload.factions + 1] = {index = f.index, name = f.name}
	end

	netstream.Start(client, "ixCodexEditorOpen", payload)
end

netstream.Hook("ixCodexEditorSave", function(client, id, raw, bAnnounce, token)
	if (!ix.codex.CanManage(client)) then return end
	if (!isstring(id) or id == "") then return end
	if (token != nil and !isstring(token)) then return end

	if (!istable(raw)) then
		netstream.Start(client, "ixCodexEditorSaved", id, false, token)

		return
	end

	local data = ix.codex.SanitizeAuthored(id, raw)
	if (data.title == "") then
		netstream.Start(client, "ixCodexEditorSaved", id, false, token)
		client:NotifyLocalized("codexNeedTitle")
		return
	end

	bAnnounce = bAnnounce == true

	if (bAnnounce) then
		data.status = "live"
	end

	local entry = ix.codex.Author(id, data)
	if (!entry) then
		netstream.Start(client, "ixCodexEditorSaved", id, false, token)

		return
	end

	netstream.Start(client, "ixCodexEditorSaved", id, entry:GetSaveData(), token)

	if (bAnnounce and entry:IsLive()) then
		local cat = ix.codex.GetCategory(entry:GetCategory())
		ix.gratua.SendGrandNotify(entry:GetRecipients(), {
			type = "codex",
			title = entry:GetTitle(),
			sub = L("codexNewArchiveEntryCategoryS", client, ((cat and cat.name) or entry:GetCategory()))
		})
	end

	ix.log.Add(client, "codexAuthor", entry:GetID(), entry:GetStatus())
	client:NotifyLocalized("codexSavedNotify", entry:GetTitle())
end)

netstream.Hook("ixCodexUnlock", function(client, entryID, mode, value)
	if (!ix.codex.CanManage(client)) then return end
	if (mode != "player" and mode != "radius") then return end
	if ((client.ixCodexNextUnlock or 0) > CurTime()) then return end

	client.ixCodexNextUnlock = CurTime() + ix.codex.UNLOCK_COOLDOWN

	if (mode == "player") then
		PLUGIN:UnlockCodexPlayer(client, value, entryID)
	else
		PLUGIN:UnlockCodexRadius(client, entryID, value)
	end
end)

netstream.Hook("ixCodexEditorDelete", function(client, id)
	if (!ix.codex.CanManage(client)) then return end
	if (!isstring(id) or id == "") then return end

	ix.codex.DeletePersistent(id)
	ix.log.Add(client, "codexDelete", id)
	client:NotifyLocalized("codexDeletedNotify")
end)

hook.Add("PlayerLoadedCharacter", "ixCodexSync", function(client)
	timer.Simple(1.5, function()
		if (IsValid(client)) then
			ix.codex.SyncAll(client)
		end
	end)
end)

ix.log.AddType("codexAuthor", function(client, id, status)
	return string.format("%s authored codex entry '%s' (%s).", client:Name(), id, status)
end, FLAG_NORMAL)

ix.log.AddType("codexDelete", function(client, id)
	return string.format("%s deleted codex entry '%s'.", client:Name(), id)
end, FLAG_WARNING)

ix.log.AddType("codexUnlock", function(client, id, targetName)
	return string.format("%s unlocked codex entry '%s' for %s.", client:Name(), id, targetName)
end, FLAG_NORMAL)

ix.log.AddType("codexUnlockRadius", function(client, id, radius, count)
	return string.format(
		"%s unlocked codex entry '%s' for %d players within %g units.",
		client:Name(),
		id,
		count,
		radius
	)
end, FLAG_NORMAL)
