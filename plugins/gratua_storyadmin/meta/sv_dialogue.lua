local DIALOGUE = ix.meta.dialogue or {}
DIALOGUE.__index = DIALOGUE

function DIALOGUE:GetStoryViewerNames()
	local names = {}

	for _, client in ipairs(self:GetViewers()) do
		if (IsValid(client)) then
			names[client:SteamID64()] = ix.dialogues:GetClientName(client)
		end
	end

	return names
end

function DIALOGUE:GetStoryViewerNameList()
	local names = {}

	for _, client in ipairs(self:GetViewers()) do
		if (IsValid(client)) then
			names[#names + 1] = ix.dialogues:GetClientName(client)
		end
	end

	return names
end

function DIALOGUE:BuildStoryParticipants(bFloor)
	local floor = bFloor and self:GetFloorHolder() or nil
	local participants = {}

	for _, client in ipairs(self:GetViewers()) do
		if (IsValid(client)) then
			participants[#participants + 1] = {
				steamID = client:SteamID64(),
				name = ix.dialogues:GetClientName(client),
				role = self:GetRole(client),
				floor = (bFloor and client == floor) or nil
			}
		end
	end

	return participants
end

function DIALOGUE:BuildStorySteps()
	local def = ix.dialogues:Get(self.id)
	local nodes = (def and istable(def.nodes)) and def.nodes or {}
	local names = self:GetStoryViewerNames()

	local steps = {}

	for _, entry in ipairs(istable(self.history) and self.history or {}) do
		local node = nodes[entry.node]
		local option = (node and istable(node.options)) and node.options[entry.option] or nil
		local checkOK

		if (entry.check) then
			checkOK = entry.ok == true
		end

		steps[#steps + 1] = {
			node = entry.node,
			speaker = node and ix.storyadmin.LocText(node.speaker) or nil,
			option = entry.option,
			text = option and ix.storyadmin.Truncate(ix.storyadmin.LocText(option.text)) or nil,
			align = option and option.align or nil,
			by = entry.by,
			byName = entry.by and names[entry.by] or nil,
			roll = tonumber(entry.roll),
			check = entry.check,
			ok = checkOK
		}
	end

	return steps
end

function DIALOGUE:BuildStoryEntry()
	local node = self:GetCurrentNode()
	local def = ix.dialogues:Get(self.id)

	return {
		uid = self.uid,
		id = self.id,
		node = self.nodeID,
		speaker = node and ix.storyadmin.LocText(node.speaker) or nil,
		text = node and ix.storyadmin.Truncate(ix.storyadmin.LocText(node.text)) or nil,
		phase = self:GetPhase(),
		regard = self:GetRegard(),
		presentation = def and def.presentation or nil,
		group = self:IsGroup() or nil,
		entity = ix.storyadmin.EntityLabel(self.rootEntity),
		started = self.ixStoryStarted,
		participants = self:BuildStoryParticipants(true),
		steps = self:BuildStorySteps()
	}
end

function DIALOGUE:BuildStoryRole(client)
	local role = self:GetRole(client)

	if (!role) then
		return nil
	end

	return {
		uid = self.uid,
		id = self.id,
		node = self.nodeID,
		phase = self:GetPhase(),
		role = role,
		floor = (self:GetFloorHolder() == client) or nil
	}
end

function DIALOGUE:BuildStoryRecordInput(bForced)
	local def = ix.dialogues:Get(self.id)

	return {
		id = self.id,
		uid = self.uid,
		def = def,
		at = os.time(),
		duration = math.max(0, CurTime() - (self.ixStoryStarted or CurTime())),
		bForced = bForced == true,
		node = self.nodeID,
		regard = self.regard,
		presentation = def and def.presentation or nil,
		entity = ix.storyadmin.EntityLabel(self.rootEntity),
		participants = self:BuildStoryParticipants(false),
		history = self.history
	}
end

ix.meta.dialogue = DIALOGUE
