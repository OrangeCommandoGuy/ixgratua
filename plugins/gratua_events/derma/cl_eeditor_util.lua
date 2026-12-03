ix.event = ix.event or {}
ix.event.editorUI = ix.event.editorUI or {}

local gc = ix.gratua

ix.event.editorUI.hot = gc.colors.hot
ix.event.editorUI.violet = gc.colors.violet
ix.event.editorUI.hotDim = gc.colors.hotDim
ix.event.editorUI.violetDim = gc.colors.violetDim

function ix.event.editorUI.CatColor(cat)
	if (cat == "spawn") then return gc.colors.green end
	if (cat == "map") then return gc.colors.cyan end
	if (cat == "player") then return ix.event.editorUI.hot end
	if (cat == "fx") then return ix.event.editorUI.violet end
	return gc.colors.red
end

function ix.event.editorUI.CatColorDim(cat)
	if (cat == "spawn") then return gc.colors.greenDim end
	if (cat == "map") then return gc.colors.cyanDim end
	if (cat == "player") then return ix.event.editorUI.hotDim end
	if (cat == "fx") then return ix.event.editorUI.violetDim end
	return gc.colors.redLine
end

ix.event.editorUI.categoryLabel = {
	spawn = "eventSpawn2",
	flow = "eventLogic",
	map = "trStatMap",
	player = "storyAdminTabPlayers",
	fx = "eventEffects"
}

ix.event.editorUI.categoryEN = {
	spawn = "SPAWN",
	flow = "FLOW",
	map = "MAP I/O",
	player = "PLAYERS",
	fx = "FX"
}

ix.event.editorUI.kindTitle = {
	start = "gcStart",
	onStop = "eventOnStop",
	["end"] = "eventEnd",
	wait = "dlgpWaiting",
	waitForSignal = "mgSignal",
	waitForCleared = "eventClear",
	escort = "eventEscortFinish",
	branch = "eventBranch",
	setVar = "eventVar",
	fireHook = "eventHook",
	toggleEvent = "eventToggleEvent",
	spawnEntities = "eventSpawn2",
	wave = "eventWaves",
	despawn = "eventDespawn",
	mapIO = "MAP I/O",
	doorControl = "eventDoor",
	kickPlayers = "eventEject",
	music = "dlggMusic",
	particle = "eventParticles",
	sound = "eventSound"
}

ix.event.editorUI.kindCategory = {
	start = "flow",
	onStop = "flow",
	["end"] = "flow",
	wait = "flow",
	waitForSignal = "flow",
	waitForCleared = "flow",
	branch = "flow",
	setVar = "flow",
	fireHook = "flow",
	spawnEntities = "spawn",
	wave = "spawn",
	despawn = "spawn",
	mapIO = "map",
	doorControl = "map",
	kickPlayers = "player",
	music = "fx",
	particle = "fx",
	sound = "fx"
}

ix.event.editorUI.entKindLabel = {
	prop = "eventProp2",
	nextbot = "NEXTBOT",
	npc = "NPC",
	sent = "SENT",
	maplogic = "eventLogic",
	marker = "eventMarker2"
}

function ix.event.editorUI.EntKindColor(kind)
	if (kind == "nextbot") then return gc.colors.green end
	if (kind == "npc") then return gc.colors.cyan end
	if (kind == "sent") then return ix.event.editorUI.hot end
	if (kind == "maplogic") then return gc.colors.cyan end
	if (kind == "marker" or kind == "area") then return ix.event.editorUI.hot end
	return gc.colors.txDim
end

function ix.event.editorUI.CategoryOf(kind)
	local schema = ix.event.clientNodeSchema
	local t = schema and schema[kind]
	return (t and t.category) or ix.event.editorUI.kindCategory[kind] or "flow"
end

function ix.event.editorUI.IsTerminal(kind)
	local schema = ix.event.clientNodeSchema
	local t = schema and schema[kind]
	if (t and t.terminal != nil) then return t.terminal end
	return kind == "end"
end

function ix.event.editorUI.IsBranching(kind)
	local schema = ix.event.clientNodeSchema
	local t = schema and schema[kind]
	if (t and t.branching != nil) then return t.branching end
	return kind == "branch"
end

function ix.event.editorUI.NodeColor(kind)
	return ix.event.editorUI.CatColor(ix.event.editorUI.CategoryOf(kind))
end

function ix.event.editorUI.NodeLabel(kind)
	return L(ix.event.editorUI.categoryLabel[ix.event.editorUI.CategoryOf(kind)] or "dlguNode")
end

function ix.event.editorUI.NodeLabelEN(kind)
	return ix.event.editorUI.categoryEN[ix.event.editorUI.CategoryOf(kind)] or "NODE"
end

function ix.event.editorUI.ChoiceLabel(arg, value)
	for _, choice in ipairs(arg.choices) do
		if (choice.value == value) then return L(choice.label) end
	end
end

function ix.event.editorUI.NodeFields(node, kind, limit)
	local out = {}
	local schema = ix.event.clientNodeSchema and ix.event.clientNodeSchema[kind]
	if (!schema or !istable(schema.arguments)) then return out end

	for _, arg in ipairs(schema.arguments) do
		local value = node[arg.key]
		if (arg.type == "choice") then
			local current = value == nil and arg.default or value
			value = ix.event.editorUI.ChoiceLabel(arg, current) or L("eventControlInvalid")
		end

		if (value == nil or value == "") then continue end
		out[#out + 1] = {k = arg.label and L(arg.label) or arg.key, v = tostring(value)}
		if (#out >= (limit or 3)) then break end
	end

	return out
end

function ix.event.editorUI.KindTitle(kind)
	local phrase = ix.event.editorUI.kindTitle[kind]
	local title = phrase and L(phrase)

	return title or string.upper(tostring(kind or "?"))
end

function ix.event.editorUI.DetailLine(n, kind)
	if (kind == "wait") then return L("eventSS", (n.seconds or 1)) end
	if (kind == "waitForSignal") then return "◇ "..(n.signal and n.signal != "" and n.signal or "—") end
	if (kind == "waitForCleared") then
		return "☠ "..(n.selection and n.selection != "" and n.selection or L("eventAll"))
	end
	if (kind == "wave") then
		return (n.selection and n.selection != "" and n.selection or L("eventAll")).." × "..(n.waves or 3)
	end
	if (kind == "mapIO") then return (n.input or "Trigger").." → "..(n.targetName or "—") end
	if (kind == "doorControl") then return (n.action or "open").." → "..(n.targetName or "—") end
	if (kind == "spawnEntities") then return n.selection and n.selection != "" and n.selection or L("eventAll") end
	if (kind == "despawn") then return n.selection and n.selection != "" and n.selection or L("eventAll") end
	if (kind == "setVar") then return (n.var or "?").." "..(n.op or "set").." "..tostring(n.value or "") end
	if (kind == "music") then return n.track and n.track != "" and n.track or L("eventStop") end
	if (kind == "particle") then
		return (n.loop and "∞ " or "◈ ")..(n.effect and n.effect != "" and n.effect or "—")
	end
	if (kind == "sound") then
		return n.sound and n.sound != "" and string.GetFileFromFilename(n.sound) or "—"
	end
	if (kind == "kickPlayers") then return L("eventEjectFromZone") end
	if (kind == "fireHook") then return n.hook or "" end
	return ""
end

function ix.event.editorUI.Ellipsize(...) return ix.gratua.editor.Ellipsize(...) end

function ix.event.editorUI.TextWidth(...) return ix.gratua.editor.TextWidth(...) end

function ix.event.editorUI.Menu(...) return ix.gratua.editor.Menu(...) end

function ix.event.editorUI.Prompt(...) return ix.gratua.editor.Prompt(...) end

function ix.event.editorUI.Confirm(...) return ix.gratua.editor.Confirm(...) end

function ix.event.editorUI.SortedKeys(t) return ix.gratua.editor.SortedKeys(t) end

function ix.event.editorUI.Bezier(...) return ix.gratua.editor.Bezier(...) end
