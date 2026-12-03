ix.quest = ix.quest or {}

ix.quest.editorUI = ix.quest.editorUI or {}

local GED = ix.gratua.editor

ix.quest.editorUI.NODE_W = 280

ix.quest.editorUI.ThickLine = GED.ThickLine
ix.quest.editorUI.Bezier = GED.Bezier
ix.quest.editorUI.TruncLines = GED.TruncLines
ix.quest.editorUI.Ellipsize = GED.Ellipsize
ix.quest.editorUI.TextWidth = GED.TextWidth
ix.quest.editorUI.WrapLineCount = GED.WrapLineCount
ix.quest.editorUI.SortedKeys = GED.SortedKeys
ix.quest.editorUI.PickerItems = GED.PickerItems
ix.quest.editorUI.Menu = GED.Menu
ix.quest.editorUI.Prompt = GED.Prompt
ix.quest.editorUI.Confirm = GED.Confirm

function ix.quest.editorUI.NodeColor(nodeType)
	local c = ix.gratua.colors
	local map = {
		objective = c.cyan,
		dialogue = c.purple,
		branch = c.amber,
		complete = c.green,
		fail = c.red
	}

	return map[tostring(nodeType or "objective")] or c.cyan
end

function ix.quest.editorUI.NodeLabel(nodeType)
	return ({
		objective = L("deadeyeStLock"),
		dialogue = L("dlguDialogue"),
		branch = L("questBranching2"),
		complete = L("questFinish3"),
		fail = L("dlgpFailure")
	})[tostring(nodeType or "objective")] or L("deadeyeStLock")
end
