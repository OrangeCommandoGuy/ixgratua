ix.dialogues = ix.dialogues or {}

ix.dialogues.editorUI = ix.dialogues.editorUI or {}

local GED = ix.gratua.editor

ix.dialogues.editorUI.NODE_W = 300

ix.dialogues.editorUI.ThickLine = GED.ThickLine
ix.dialogues.editorUI.Bezier = GED.Bezier
ix.dialogues.editorUI.TruncLines = GED.TruncLines
ix.dialogues.editorUI.Ellipsize = GED.Ellipsize
ix.dialogues.editorUI.TextWidth = GED.TextWidth
ix.dialogues.editorUI.WrapLineCount = GED.WrapLineCount
ix.dialogues.editorUI.SortedKeys = GED.SortedKeys
ix.dialogues.editorUI.Menu = GED.Menu
ix.dialogues.editorUI.Prompt = GED.Prompt
ix.dialogues.editorUI.Confirm = GED.Confirm

ix.dialogues.editorUI.palette = { "blue", "cyan", "red", "green", "amber", "purple", "white", "gray" }
ix.dialogues.editorUI.aligns = { "light", "neutral", "dark", "aggressive", "cautious" }
ix.dialogues.editorUI.presentations = { "parley", "comlink" }
ix.dialogues.editorUI.fits = { "cover", "stretch" }

ix.dialogues.editorUI.PORTRAIT_DIRS = {
	"gratua/ui_dialogues/portraits/",
	"gratua/ui_dialogues/",
	"gratua/portraits/"
}

ix.dialogues.editorUI.MEMORY_KEY = "ixDlgEditorRecent"
ix.dialogues.editorUI.MEMORY_MAX = 8

function ix.dialogues.editorUI.EncodeRecents(list)
	local parts = {}

	for _, entry in ipairs(list or {}) do
		if (isstring(entry.id) and entry.id != "") then
			parts[#parts + 1] = entry.id..(entry.node and ("="..entry.node) or "")
		end
	end

	return table.concat(parts, ";")
end

function ix.dialogues.editorUI.DecodeRecents(text)
	local out = {}

	for _, chunk in ipairs(string.Explode(";", tostring(text or ""))) do
		if (chunk != "") then
			local id, node = chunk:match("^([^=]+)=(.+)$")
			out[#out + 1] = {id = id or chunk, node = id and node or nil}
		end
	end

	return out
end

function ix.dialogues.editorUI.TouchRecent(list, id, node)
	if (!isstring(id) or id == "") then return list or {} end

	local out = {{id = id, node = node}}

	for _, entry in ipairs(list or {}) do
		if (entry.id == id) then
			if (node == nil) then
				out[1].node = entry.node
			end
		elseif (#out < ix.dialogues.editorUI.MEMORY_MAX) then
			out[#out + 1] = entry
		end
	end

	return out
end

function ix.dialogues.editorUI.Recents()
	return ix.dialogues.editorUI.DecodeRecents(cookie.GetString(ix.dialogues.editorUI.MEMORY_KEY, ""))
end

function ix.dialogues.editorUI.Remember(id, node)
	local list = ix.dialogues.editorUI.TouchRecent(ix.dialogues.editorUI.Recents(), id, node)
	cookie.Set(ix.dialogues.editorUI.MEMORY_KEY, ix.dialogues.editorUI.EncodeRecents(list))

	return list
end

function ix.dialogues.editorUI.LastOpened()
	local entry = ix.dialogues.editorUI.Recents()[1]
	if (!entry) then return nil end

	return entry.id, entry.node
end

function ix.dialogues.editorUI.LastNode(defID)
	for _, entry in ipairs(ix.dialogues.editorUI.Recents()) do
		if (entry.id == defID) then return entry.node end
	end
end

function ix.dialogues.editorUI.Summary(def)
	local out = {
		nodes = 0,
		decisions = 0,
		endings = 0,
		checks = 0,
		voices = 0,
		group = false,
		badStart = true
	}

	if (!istable(def)) then return out end

	out.group = istable(def.group)

	for id, n in pairs(istable(def.nodes) and def.nodes or {}) do
		out.nodes = out.nodes + 1

		if (id == def.start) then
			out.badStart = false
		end

		if (n.endNode) then
			out.endings = out.endings + 1
		end

		if (istable(n.voices)) then
			out.voices = out.voices + #n.voices
		end

		if (istable(n.options) and #n.options > 0) then
			out.decisions = out.decisions + 1

			for _, opt in ipairs(n.options) do
				if (istable(opt.check)) then
					out.checks = out.checks + 1
				end
			end
		end
	end

	return out
end

function ix.dialogues.editorUI.SummaryLine(def)
	local s = ix.dialogues.editorUI.Summary(def)
	local parts = {L("dlgvSummaryNodes", s.nodes), L("dlgvSummaryDecisions", s.decisions)}

	if (s.checks > 0) then
		parts[#parts + 1] = L("dlgvSummaryChecks", s.checks)
	end

	parts[#parts + 1] = L(s.group and "dlgvSummaryGroup" or "dlgvSummarySolo")

	if (istable(def) and def.presentation == "comlink") then
		parts[#parts + 1] = L("dlgvSummaryComlink")
	end

	return table.concat(parts, " · ")
end

function ix.dialogues.editorUI.NamedColor(name)
	local c = ix.gratua.colors
	local map = {
		red = c.red,
		green = c.green,
		blue = Color(79, 142, 247),
		cyan = c.cyan,
		amber = c.amber,
		yellow = c.amber,
		orange = c.amber,
		purple = Color(190, 120, 255),
		white = c.tx,
		gray = c.txDim,
		grey = c.txDim,
		black = c.ink,
		mainred = c.red,
		backmainred = c.redDim
	}

	return map[string.lower(tostring(name or "blue"))] or c.cyan
end

function ix.dialogues.editorUI.AlignColor(align)
	local c = ix.gratua.colors

	return ({
		light = c.cyan,
		dark = c.red,
		aggressive = c.amber,
		cautious = c.green,
		neutral = c.txDim
	})[tostring(align)] or c.txFaint
end

function ix.dialogues.editorUI.PortraitPaths()
	local out, seen = {}, {}

	local function Add(p)
		if (p and !seen[p]) then
			seen[p] = true
			out[#out + 1] = p
		end
	end

	for _, dir in ipairs(ix.dialogues.editorUI.PORTRAIT_DIRS) do
		for _, ext in ipairs({"png", "vmt", "jpg"}) do
			for _, name in ipairs(file.Find("materials/"..dir.."*."..ext, "GAME") or {}) do
				Add(dir..name)
			end
		end
	end

	table.sort(out)

	return out
end

function ix.dialogues.editorUI.PortraitName(path)
	if (!isstring(path) or path == "" or path == "false") then return L("dlguNone") end

	return (tostring(path):match("([^/]+)$") or path):gsub("%.%w+$", "")
end
