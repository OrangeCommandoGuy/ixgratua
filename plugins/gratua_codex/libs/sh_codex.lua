ix.codex = ix.codex or {}
ix.codex.entries = ix.codex.entries or {}
ix.codex.categories = ix.codex.categories or {}
ix.codex.DEFAULT_UNLOCK_RADIUS = 512
ix.codex.MAX_UNLOCK_RADIUS = 8192
ix.codex.UNLOCK_COOLDOWN = 0.5

ix.codex.blockTypes = {
	note    = {ru = "НОТА",   en = "NOTE",       accent = "red"},
	section = {ru = "СЕКЦИЯ", en = "HEADER",     accent = "amber"},
	fact    = {ru = "ФАКТ",   en = "FACT ROW",   accent = "cyan"},
	quote   = {ru = "ЦИТАТА", en = "PULL-QUOTE", accent = "purple"},
	image   = {ru = "КАДР",   en = "IMAGE",      accent = "green"},
	redact  = {ru = "ИЗЪЯТО", en = "REDACTED",   accent = "red"},
	link    = {ru = "ССЫЛКА", en = "CROSS-LINK", accent = "cyan"}
}

ix.codex.blockOrder = {"note", "section", "fact", "quote", "image", "redact", "link"}

ix.codex.accentKeys = {"red", "amber", "cyan", "green", "purple"}

ix.codex.emblems = {
	"diamond",
	"ring",
	"eye",
	"crosshair",
	"reticle",
	"crest",
	"shield",
	"star",
	"hex",
	"triangle",
	"chevron",
	"sun",
	"orbit",
	"bars",
	"tally"
}

function ix.codex.BlockType(t)
	return ix.codex.blockTypes[t] or ix.codex.blockTypes.note
end

function ix.codex.IsBlockShown(b)
	return istable(b) and (b.reveal == true or b.type == "redact")
end

function ix.codex.WordLengths(text)
	local out = {}
	for _, word in ipairs(string.Explode(" ", string.gsub(ix.codex.StripRich(text), "%s+", " "))) do
		if (word != "") then
			out[#out + 1] = utf8.len(word) or #word
		end
	end

	return out
end

function ix.codex.NewBlock(blockType, fields)
	local b = {type = ix.codex.blockTypes[blockType] and blockType or "note", reveal = true}

	if (b.type == "fact") then
		b.key, b.value = "КЛЮЧ", "ЗНАЧЕНИЕ"
	elseif (b.type == "quote") then
		b.text, b.source = "", ""
	elseif (b.type == "image") then
		b.image, b.caption = "", ""
	elseif (b.type == "link") then
		b.target, b.label = "", ""
	elseif (b.type == "redact") then
		b.text, b.reveal = "", false
	else
		b.text = ""
	end

	if (istable(fields)) then
		for k, v in pairs(fields) do
			b[k] = v
		end
	end

	return b
end

function ix.codex.CloneBlock(b)
	local out = {}

	for k, v in pairs(b) do
		if (istable(v)) then
			local t = {}

			for i, vv in ipairs(v) do
				t[i] = vv
			end

			out[k] = t
		else
			out[k] = v
		end
	end

	return out
end

function ix.codex.BuildBlocksFromLegacy(data)
	local blocks = {}

	for _, sec in ipairs(istable(data.sections) and data.sections or {}) do
		if (istable(sec)) then
			if (sec.kind == "header" and sec.text) then
				blocks[#blocks + 1] = {type = "section", reveal = true, text = tostring(sec.text)}
			elseif (sec.kind == "text" and sec.text) then
				blocks[#blocks + 1] = {type = "note", reveal = true, text = tostring(sec.text)}
			end
		end
	end

	local content = data.content and tostring(data.content) or ""
	if (content != "" and content != tostring(data.summary or "")) then
		blocks[#blocks + 1] = {type = "note", reveal = true, text = content}
	end

	local fields = data.fields
	if (istable(fields)) then
		if (fields[1] != nil) then
			for _, f in ipairs(fields) do
				blocks[#blocks + 1] = {
					type = "fact",
					reveal = true,
					key = f.label or f.key or f[1] or "",
					value = f.value or f[2] or ""
				}
			end
		else
			for k, v in SortedPairs(fields) do
				blocks[#blocks + 1] = {type = "fact", reveal = true, key = k, value = v}
			end
		end
	end

	return blocks
end

function ix.codex.EnsureBlocks(data)
	if (!istable(data.blocks) or #data.blocks == 0) then
		data.blocks = ix.codex.BuildBlocksFromLegacy(data)
	end

	return data
end

function ix.codex.RegisterCategory(id, data)
	data = istable(data) and data or {}
	data.id = id
	data.name = data.name or id
	data.order = tonumber(data.order) or 1000

	ix.codex.categories[id] = data

	return data
end

function ix.codex.GetCategory(id)
	return ix.codex.categories[id]
end

function ix.codex.GetCategories()
	local out = {}

	for _, c in pairs(ix.codex.categories) do
		out[#out + 1] = c
	end

	table.sort(out, function(a, b)
		if (a.order == b.order) then return tostring(a.id) < tostring(b.id) end

		return a.order < b.order
	end)

	return out
end

function ix.codex.Register(id, data)
	if (!isstring(id) or id == "") then return end

	data = istable(data) and data or {}
	data.id = id
	if (!istable(data.blocks)) then
		data.blocks = {}
	end

	setmetatable(data, ix.meta.codexEntry)
	ix.codex.entries[id] = data

	local cat = data.category or "misc"
	if (!ix.codex.categories[cat]) then
		ix.codex.RegisterCategory(cat, {name = cat})
	end

	hook.Run("CodexEntryRegistered", data)

	return data
end

function ix.codex.Get(id)
	return ix.codex.entries[id]
end

function ix.codex.GetAll()
	return ix.codex.entries
end

function ix.codex.Remove(id)
	local e = ix.codex.entries[id]
	ix.codex.entries[id] = nil

	if (e) then
		hook.Run("CodexEntryRemoved", id, e)
	end
end

local function SortEntries(a, b)
	if (a:GetOrder() == b:GetOrder()) then return a:GetTitle() < b:GetTitle() end

	return a:GetOrder() < b:GetOrder()
end

function ix.codex.GetByCategory(category)
	local out = {}

	for _, e in pairs(ix.codex.entries) do
		if (e:GetCategory() == category) then
			out[#out + 1] = e
		end
	end

	table.sort(out, SortEntries)

	return out
end

function ix.codex.GetGrouped()
	local byCat = {}
	for _, e in pairs(ix.codex.entries) do
		local c = e:GetCategory()
		byCat[c] = byCat[c] or {}
		byCat[c][#byCat[c] + 1] = e
	end

	local out = {}
	for _, cat in ipairs(ix.codex.GetCategories()) do
		local entries = byCat[cat.id]
		if (entries) then
			table.sort(entries, SortEntries)
			out[#out + 1] = {category = cat, entries = entries}
		end
	end

	return out
end

ix.codex.RegisterCategory("factions", {name = "ФРАКЦИИ",  aur = "FACTIONS",  order = 1})
ix.codex.RegisterCategory("lore",     {name = "ЛЕТОПИСЬ", aur = "CHRONICLE", order = 2})
ix.codex.RegisterCategory("misc",     {name = "ПРОЧЕЕ",   aur = "MISC",      order = 99})

local function SeedFaction(id, order, accent, tag, name, aurn, gmKey, profile, desc)
	if (ix.codex.entries[id]) then return end

	ix.codex.Register(id, {
		category = "factions",
		order = order,
		accent = accent,
		emblem = "crest",
		seed = true,
		persistent = false,
		status = "live",
		tag = tag,
		title = name,
		subtitle = aurn,
		summary = desc,
		gmwaitFaction = gmKey,
		gmwaitProfile = profile,
		blocks = {
			{type = "section", reveal = true, text = "ДОСЬЕ"},
			{type = "note",    reveal = true, text = desc},
			{type = "fact",    reveal = true, key = "ФРАКЦИЯ", value = tag},
			{
				type = "fact",
				reveal = true,
				key = "ИНДЕКС",
				value = string.format("%02d", order)
			}
		}
	})
end

hook.Add("InitPostEntity", "ixCodexSeed", function()
	SeedFaction(
		"faction_clan_ordo",
		1,
		"red",
		"МАНДАЛОРСКИЙ ПРОТЕКТОРАТ",
		"ОТРЯД ВОЗМЕЗДИЯ",
		"VENGEANCE SQUAD",
		"default",
		"gratua/ui_toolkit/gmwait/factions/mandalorians.png",
		"placeholder faction description"
	)
	SeedFaction(
		"faction_empire",
		2,
		"cyan",
		"ИМПЕРИЯ",
		"ОТРЯД РЕЙГЕЛЕРА",
		"IMPERIAL COMMANDOS",
		"allsec",
		"gratua/ui_toolkit/gmwait/factions/allsec.png",
		"placeholder faction description"
	)
	SeedFaction(
		"faction_resistance",
		3,
		"purple",
		"СОПРОТИВЛЕНИЕ",
		"ПОВСТАНЦЫ-РАДИКАЛЫ",
		"RADICAL INSURGENTS",
		"fpd",
		"gratua/ui_toolkit/gmwait/factions/fpd.png",
		"placeholder faction description"
	)
	SeedFaction(
		"faction_hand",
		4,
		"amber",
		"КУЛЬТ",
		"ДЛАНЬ",
		"THE HAND",
		"hunter",
		"gratua/ui_toolkit/gmwait/factions/hunter.png",
		"placeholder faction description"
	)
	SeedFaction(
		"faction_albekor",
		5,
		"green",
		"АЛЬБЕКОР",
		"АЛЬБЕКОР",
		"ALBEKOR",
		"albekor",
		"gratua/ui_toolkit/gmwait/factions/albekor.png",
		"placeholder faction description"
	)
end)

CAMI.RegisterPrivilege({
	Name = "Helix - Manage Codex",
	MinAccess = "admin"
})
