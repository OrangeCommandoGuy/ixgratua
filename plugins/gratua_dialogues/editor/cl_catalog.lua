local GC = ix.gratua

ix.dlgcat = ix.dlgcat or {}

local UI = ix.dialogues.editorUI

local function SortByLabel(items)
	table.sort(items, function(a, b) return tostring(a.label) < tostring(b.label) end)

	return items
end

function ix.dlgcat.Nodes(def, bExcludeSelf, selfID)
	local items = {}
	if (!istable(def) or !istable(def.nodes)) then return items end

	for id, node in pairs(def.nodes) do
		if (!bExcludeSelf or id != selfID) then
			local dec = istable(node.options) and #node.options > 0
			local body = string.Trim(ix.dialogues.StripMarkup(ix.dialogues:LocValue(node.text)))

			items[#items + 1] = {
				value = id,
				label = id,
				sub = ((ix.dialogues:LocValue(node.speaker) != "" and ix.dialogues:LocValue(node.speaker))
					or L("dlgpYou"))..(body != "" and ("  ·  "..body) or ""),
				tag = (id == def.start) and L("dlguTagStart")
					or (node.endNode and L("dlguTagEnd") or (dec and ("◆ "..#node.options) or nil)),
				state = (id == def.start) and "on" or (node.endNode and "bad" or nil),
				group = L(dec and "dlguDecisionsGroup" or "dlguNodesGroup")
			}
		end
	end

	table.sort(items, function(a, b)
		if (a.group != b.group) then return a.group < b.group end
		return a.label < b.label
	end)

	return items
end

function ix.dlgcat.CrossJumps(defs, currentID)
	local items = {}

	for id, def in pairs(istable(defs) and defs or {}) do
		if (id != currentID and istable(def.nodes)) then
			local start = def.start
			if (start and def.nodes[start]) then
				items[#items + 1] = {
					value = id..":"..start,
					label = id..":"..start,
					sub = UI.SummaryLine(def),
					group = L("dlguOtherDialogues")
				}
			end
		end
	end

	return SortByLabel(items)
end

function ix.dlgcat.Skills()
	local items = {}
	if (!ix.skill or !ix.skill.GetByAttribute) then return items end

	for _, attr in ipairs(ix.skill.ATTR_ORDER or {}) do
		local def = ix.skill.ATTRIBUTES and ix.skill.ATTRIBUTES[attr]
		local phrase = "dlgvAttr"..attr:sub(1, 1):upper()..attr:sub(2)
		local group = ix.dlgops.Desc and ix.dlgops.Has(phrase) and L(phrase)
			or (def and def.ru) or string.upper(attr)
		local list = {}

		for id, skill in pairs(ix.skill.GetByAttribute(attr) or {}) do
			list[#list + 1] = {value = id, label = skill:GetName(), sub = id, group = group}
		end

		SortByLabel(list)

		for _, item in ipairs(list) do
			items[#items + 1] = item
		end
	end

	return items
end

function ix.dlgcat.Classes()
	local items = {}

	for _, class in ipairs(ix.class and ix.class.list or {}) do
		items[#items + 1] = {
			value = class.uniqueID,
			label = class.name or class.uniqueID,
			sub = class.uniqueID
		}
	end

	return SortByLabel(items)
end

function ix.dlgcat.Factions()
	local items = {}

	for _, faction in ipairs(ix.faction and ix.faction.indices or {}) do
		items[#items + 1] = {
			value = faction.uniqueID,
			label = L(faction.name or faction.uniqueID),
			sub = faction.uniqueID
		}
	end

	return SortByLabel(items)
end

function ix.dlgcat.Items()
	local items = {}

	for id, def in pairs(ix.item and ix.item.list or {}) do
		if (!def.base and id != "base") then
			items[#items + 1] = {
				value = id,
				label = def.name or id,
				sub = id,
				group = def.category and tostring(def.category) or nil
			}
		end
	end

	table.sort(items, function(a, b)
		local ga, gb = a.group or "", b.group or ""
		if (ga != gb) then return ga < gb end

		return tostring(a.label) < tostring(b.label)
	end)

	return items
end

function ix.dlgcat.Quests()
	local items = {}

	for id, def in pairs(ix.quest and ix.quest.definitions or {}) do
		items[#items + 1] = {value = id, label = def.name or id, sub = id}
	end

	return SortByLabel(items)
end

function ix.dlgcat.Dialogues(defs, currentID)
	local items = {}

	for id, def in pairs(istable(defs) and defs or {}) do
		local summary = UI.Summary(def)
		local tag, state

		if (summary.badStart) then
			tag, state = L("dlguTagNoStart"), "bad"
		elseif (summary.nodes == 0) then
			tag, state = L("dlguTagEmpty"), "warn"
		elseif (id == currentID) then
			tag, state = L("dlguTagOpen"), "on"
		end

		items[#items + 1] = {
			value = id,
			label = id,
			sub = UI.SummaryLine(def),
			tag = tag,
			state = state
		}
	end

	return SortByLabel(items)
end

function ix.dlgcat.Portraits()
	local items = {}

	for _, path in ipairs(UI.PortraitPaths()) do
		items[#items + 1] = {value = path, label = UI.PortraitName(path), sub = path}
	end

	return items
end

function ix.dlgcat.TypeSounds()
	local items = {}

	for _, path in ipairs(ix.dialogues.TypeSounds()) do
		local name = (path:match("([^/]+)$") or path):gsub("%.wav$", ""):gsub("^sound_npc_dialogue_", "")
		items[#items + 1] = {value = path, label = name, sub = path}
	end

	return items
end

ix.dlgcat.GESTURES = {
	{"g_wave", "dlgsWave"},
	{"hg_nod_yes", "dlgsNod"},
	{"hg_headshake", "dlgsShake"},
	{"g_shrug", "dlgsShrug"},
	{"g_armsout", "dlgsArmsOut"},
	{"g_palm_out_l", "dlgsPalmL"},
	{"g_palm_out_r", "dlgsPalmR"},
	{"g_puncuate", "dlgsPunctuate"},
	{"g_point_l", "dlgsPoint"},
	{"g_look", "dlgsLook"},
	{"g_lookatthis", "dlgsLookAtThis"},
	{"g_clap", "dlgsClap"},
	{"signal_advance", "dlgsSignalAdvance"},
	{"signal_halt", "dlgsSignalHalt"},
	{"signal_takecover", "dlgsSignalCover"}
}

function ix.dlgcat.Gestures()
	local items = {}

	for _, entry in ipairs(ix.dlgcat.GESTURES) do
		items[#items + 1] = {value = entry[1], label = entry[1], sub = L(entry[2])}
	end

	return items
end

function ix.dlgcat.MusicOps()
	return {
		{value = "play", label = "play", sub = L("dlgvOpPlay")},
		{value = "blend", label = "blend", sub = L("dlgvOpBlend")},
		{value = "section", label = "section", sub = L("dlgvOpSection")},
		{value = "layer", label = "layer", sub = L("dlgvOpLayer")},
		{value = "stop", label = "stop", sub = L("dlgvOpStop")}
	}
end

function ix.dlgcat.Compositions()
	local items = {}

	for id, comp in pairs(ix.music and ix.music.compositions or {}) do
		items[#items + 1] = {value = id, label = comp.name or id, sub = id}
	end

	return SortByLabel(items)
end

function ix.dlgcat.MusicSections(compID)
	local items = {}
	local comp = ix.music and ix.music.compositions and ix.music.compositions[compID]

	for name in pairs(comp and comp.sections or {}) do
		items[#items + 1] = {value = name, label = name}
	end

	return SortByLabel(items)
end

function ix.dlgcat.MusicLayers(compID)
	local items = {}
	local comp = ix.music and ix.music.compositions and ix.music.compositions[compID]

	for _, layer in ipairs(comp and comp.layers or {}) do
		items[#items + 1] = {value = layer.name, label = layer.name}
	end

	return SortByLabel(items)
end

function ix.dlgcat.Colors()
	local items = {}

	for _, name in ipairs(UI.palette) do
		items[#items + 1] = {value = name, label = name, color = UI.NamedColor(name)}
	end

	return items
end

function ix.dlgcat.Aligns()
	local NAMES = {
		light = "dlgvAlignLight",
		neutral = "dlgvAlignNeutral",
		dark = "dlgvAlignDark",
		aggressive = "dlgvAlignAggressive",
		cautious = "dlgvAlignCautious"
	}
	local items = {}

	for _, name in ipairs(UI.aligns) do
		items[#items + 1] = {value = name, label = L(NAMES[name]), sub = name, color = UI.AlignColor(name)}
	end

	return items
end

function ix.dlgcat.Presentations()
	return {
		{
			value = "parley",
			label = L("dlgvParley"),
			sub = L("dlgvParleySub"),
			color = ix.dlgops.C.violet
		},
		{
			value = "comlink",
			label = L("dlgvComlink"),
			sub = L("dlgvComlinkSub"),
			color = ix.dlgops.C.cyan
		}
	}
end

function ix.dlgcat.Fits()
	return {
		{
			value = "cover",
			label = L("dlgvFitCover"),
			sub = L("dlgvFitCoverSub"),
			color = ix.dlgops.C.green
		},
		{
			value = "stretch",
			label = L("dlgvFitStretch"),
			sub = L("dlgvFitStretchSub"),
			color = ix.dlgops.C.amber
		}
	}
end

function ix.dlgcat.Attributes()
	return {
		{value = "fis", label = "fis", sub = L("dlgvAttrFis")},
		{value = "mot", label = "mot", sub = L("dlgvAttrMot")},
		{value = "psy", label = "psy", sub = L("dlgvAttrPsy")},
		{value = "int", label = "int", sub = L("dlgvAttrInt")}
	}
end

function ix.dlgcat.VoiceResults()
	return {
		{value = "pass", label = L("dlgvResPass"), color = ix.dlgops.C.green},
		{value = "fail", label = L("dlgvResFail"), color = ix.dlgops.C.red},
		{
			value = "both",
			label = L("dlgvResBoth"),
			sub = L("dlgvResBothSub"),
			color = ix.dlgops.C.amber
		}
	}
end

function ix.dlgcat.NodeTypes()
	return {
		{value = "narration", label = "narration", sub = L("dlgvTypeNarration")},
		{value = "thought", label = "thought", sub = L("dlgvTypeThought")},
		{value = "radio", label = "radio", sub = L("dlgvTypeRadio")}
	}
end
