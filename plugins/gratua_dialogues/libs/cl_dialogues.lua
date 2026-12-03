ix.dialogues = ix.dialogues or {}
ix.dialogues.clientActive = ix.dialogues.clientActive or {}

function ix.dialogues:GetClient(uid)
	return self.clientActive and self.clientActive[uid] or nil
end

local function GetPresentation(id)
	local definition = ix.dialogues:Get(id)

	return definition and definition.presentation or "parley"
end

function ix.dialogues:OpenClientView(payload)
	local previous = ix.gui.dialogueWindow
	if (IsValid(previous)) then
		if (previous.currentDialogue == payload.uid) then
			previous.currentDialogue = nil
		end

		previous:Remove()
	end

	local panel = hook.Run("CreateDialogueView", payload)
	if (!IsValid(panel)) then
		panel = vgui.Create("ixParley")
	end

	panel:SetDialogue(payload.uid)
end

function ix.dialogues:CreateFromPackage(payload)
	if (!istable(payload) or payload.uid == nil) then return end

	local dialogue = ix.meta.dialogue:NewFromPackage(payload)
	self.clientActive[payload.uid] = dialogue

	if (istable(payload.snapshot)) then
		self:ApplyClientUpdate(payload.snapshot)
	end

	return dialogue
end

function ix.dialogues:ApplyClientUpdate(snapshot)
	if (!istable(snapshot)) then return end

	local dialogue = self:GetClient(snapshot.uid)
	if (!dialogue) then return end

	local previousID = dialogue.id
	dialogue:ApplySnapshot(snapshot)

	local window = ix.gui.dialogueWindow
	if (IsValid(window) and window.currentDialogue == dialogue.uid) then
		if (previousID != dialogue.id and GetPresentation(previousID) != GetPresentation(dialogue.id)) then
			self:OpenClientView(snapshot)
		else
			window:RefreshFromDialogue()
		end
	end

	return dialogue
end

function ix.dialogues:GetDecisionRemaining(dialogue)
	if (!dialogue) then return end

	return ix.meta.dialogue.GetDecisionRemaining(dialogue)
end

function ix.dialogues:ApplyResolve(data)
	if (!istable(data)) then return end

	local dialogue = self:GetClient(data.uid)
	if (!dialogue) then return end

	dialogue.lastResolution = data

	local window = ix.gui.dialogueWindow
	if (IsValid(window) and window.currentDialogue == dialogue.uid) then
		window:OnResolve(data)
	end
end

function ix.dialogues:ApplyRollResult(data)
	if (!istable(data)) then return end

	local dialogue = self:GetClient(data.uid)
	if (!dialogue) then return end

	dialogue.lastCheck = data
	if (isnumber(data.regard)) then
		dialogue.regard = data.regard
	end

	local window = ix.gui.dialogueWindow
	if (IsValid(window) and window.currentDialogue == dialogue.uid and isfunction(window.OnRollResult)) then
		window:OnRollResult(data)
	end
end
