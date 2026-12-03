ix.quest = ix.quest or {}
ix.quest.definitions = ix.quest.definitions or {}
ix.quest.list = ix.quest.definitions
ix.quest.clientDefs = ix.quest.clientDefs or {}

local PLUGIN = PLUGIN

function ix.quest:GetClient(id)
	return self.clientDefs[id]
end

function ix.quest:GetClientNode(active)
	if (!istable(active) or !active.questID) then
		return
	end

	local def = self.clientDefs[active.questID]
	if (!def or !istable(def.nodes)) then
		return
	end

	return def, def.nodes[active.node]
end

netstream.Hook("ixQuestDefinition", function(def)
	if (istable(def) and def.id) then
		ix.quest.clientDefs[def.id] = def
		hook.Run("ixQuestDefinitionReceived", def.id)
	end
end)

function ix.quest:RequestPin(questID)
	netstream.Start("ixQuestPin", questID)
end

function ix.quest:RequestAbandon(questID)
	netstream.Start("ixQuestAbandon", questID)
end

function ix.quest:TrackNext()
	local character = LocalPlayer():GetCharacter()
	if (!character) then
		return
	end

	local ids = ix.quest.editorUI and ix.quest.editorUI.SortedKeys(character:GetActiveQuests()) or {}
	if (#ids < 2) then
		return
	end

	local pinned = character:GetPinnedQuestID()
	local at = 0

	for i, id in ipairs(ids) do
		if (id == pinned) then
			at = i
			break
		end
	end

	self:RequestPin(ids[(at % #ids) + 1])
end

concommand.Add("ixQuestTrackNext", function() ix.quest:TrackNext() end)

function ix.quest:RequestJournal()
	netstream.Start("ixQuestJournal")
end

local nextEnsure = 0

function PLUGIN:Think()
	if (CurTime() < nextEnsure) then
		return
	end
	nextEnsure = CurTime() + 1

	local client = LocalPlayer()
	if (!IsValid(client)) then
		return
	end

	local character = client:GetCharacter()
	if (!character) then
		return
	end

	local pinned = character:GetPinnedQuestID()
	if (!pinned or !ix.quest.clientDefs[pinned]) then
		return
	end

	if (!IsValid(ix.gui.questHUD)) then
		vgui.Create("ixGCQuestHUD")
	end
end
