local WS = ix.gratua.workspace
local BETA = ix.cinematic.workspace
local TL = ix.cinematic.timeline

local function GetMember(timeline, scope, id)
	return (scope == "scene" and TL.GetObject or TL.GetTrack)(timeline, id)
end

local function OpenContextMenu(editor, menu)
	editor.contextMenu = menu
	menu:Open()
end

function ix.cinematic.workspace.methods:ShowTimelineItemMenu(track, item)
	if (!self.timeline or IsValid(self.modal) or !BETA.methods.DeleteItem) then return end

	local document, revision = self.timeline, self.snapshot
	local menu = WS.Menu()
	menu:AddOption(L(track.keys and "cineWDeleteKey" or "cineWDeleteClip"), function()
		if (!IsValid(self) or self.timeline != document or self.snapshot != revision or IsValid(self.modal)) then return end
		BETA.methods.DeleteItem(self, track, item)
	end)
	OpenContextMenu(self, menu)
end

function ix.cinematic.workspace.methods:ToggleTimelineFold(key, folded)
	self.timelineFolds = self.timelineFolds or {}
	self.timelineFolds[key] = !folded
	self:BuildTracks()
end

function ix.cinematic.workspace.methods:NewWorkspaceGroup(scope, member)
	if (!self.timeline or IsValid(self.modal)) then return end

	local document = self.timeline
	local memberID = member and member.id
	self.viewport:ReleaseLook()
	self.lanes:CancelDrag()
	self.modal = ix.gratua.editor.Prompt(L("cineWNewGroup"), "", function(text)
		if (!IsValid(self) or self.timeline != document) then return end
		if (memberID and GetMember(document, scope, memberID) != member) then return end

		self:RequestFocus()
		local group, reason = BETA.CreateGroup(document, scope, text)
		if (!group) then
			self:SetStatus(reason or "cineWGroupNameInvalid")
			return
		end

		if (memberID) then BETA.SetGroup(document, scope, memberID, group.id) end
		self:Change()
	end)
end

function ix.cinematic.workspace.methods:ShowGroupMenu(scope, folder)
	if (!self.timeline or IsValid(self.modal)) then return end

	local document = self.timeline
	local function CurrentGroup()
		return IsValid(self) and self.timeline == document
			and (!folder or BETA.GetGroup(document, scope, folder.id) == folder)
	end

	local menu = WS.Menu()
	menu:AddOption(L("cineWNewGroup"), function()
		if (CurrentGroup()) then self:NewWorkspaceGroup(scope) end
	end)

	if (folder) then
		if (scope == "scene" and #BETA.SceneGroupMembers(document, folder.id) > 0) then
			menu:AddOption(L("cineWSelectFolder"), function()
				if (!CurrentGroup()) then return end

				local members = BETA.SceneGroupMembers(document, folder.id)
				if (#members == 0) then return end

				self:SelectObject(members[1])
				for _, object in ipairs(members) do self.selectedObjects[object.id] = true end
				self:RequestFocus()
			end)
		end
		menu:AddOption(L("cineWRenameGroup"), function()
			if (!CurrentGroup() or IsValid(self.modal)) then return end

			self.modal = ix.gratua.editor.Prompt(L("cineWRenameGroup"), folder.label, function(text)
				if (!CurrentGroup()) then return end

				self:RequestFocus()
				local changed, reason = BETA.RenameGroup(document, scope, folder.id, text)
				if (changed) then self:Change() elseif (reason) then self:SetStatus(reason) end
			end)
		end)
		menu:AddOption(L("cineWRemoveGroup"), function()
			if (!CurrentGroup() or !BETA.RemoveGroup(document, scope, folder.id)) then return end

			local folded = (scope == "scene" and self.sceneGroupFolds) or (scope == "timeline" and self.timelineFolds)
			if (folded) then folded["folder:"..folder.id] = nil end

			self:RequestFocus()
			self:Change()
		end)
	end

	OpenContextMenu(self, menu)
end

function ix.cinematic.workspace.methods:ShowGroupMemberMenu(scope, member)
	if (!self.timeline or IsValid(self.modal)) then return end

	local document, memberID = self.timeline, member.id
	local revision = self.snapshot
	local function CurrentMember()
		return IsValid(self) and self.timeline == document and GetMember(document, scope, memberID) == member
	end

	local menu = WS.Menu()
	menu:AddOption(L("cineWNewGroup"), function()
		if (CurrentMember()) then self:NewWorkspaceGroup(scope, member) end
	end)
	local move = menu:AddSubMenu(L("cineWMoveToGroup"))
	move:AddOption(L("cineWDefaultGrouping"), function()
		if (!CurrentMember() or !BETA.SetGroup(document, scope, memberID, nil)) then return end

		self:RequestFocus()
		self:Change()
	end)

	for _, group in ipairs(BETA.GroupList(document, scope)) do
		if (group.id == member.workspaceGroup) then continue end

		move:AddOption(group.label, function()
			if (!CurrentMember() or BETA.GetGroup(document, scope, group.id) != group) then return end
			if (!BETA.SetGroup(document, scope, memberID, group.id)) then return end

			self:RequestFocus()
			self:Change()
		end)
	end

	if (BETA.methods.DeleteMemberBlock and !BETA.methods.DeleteMemberBlock(self, scope, member)) then
		menu:AddOption(L(scope == "scene" and "cineWDeleteObject" or "cineWDeleteTrack"), function()
			if (!CurrentMember() or self.snapshot != revision or IsValid(self.modal)) then return end
			BETA.methods.DeleteMember(self, scope, member)
		end)
	end

	OpenContextMenu(self, menu)
end
