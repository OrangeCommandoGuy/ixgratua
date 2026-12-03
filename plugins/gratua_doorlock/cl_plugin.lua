netstream.Hook("ixDoorlockEditorOpen", function(entity, payload)
	if (!ix.doorlock.IsKeypad(entity) or !istable(payload)) then return end

	local editor = ix.gui.doorlockEditor
	if (!IsValid(editor) or editor.closing or editor.sessionClosed) then
		editor = vgui.Create("ixDoorlockEditor")
		ix.gui.doorlockEditor = editor
	end

	if (editor:SetData(entity, payload)) then
		editor:MakePopup()
	end
end)

netstream.Hook("ixDoorlockEditorSaved", function(entity, id, requestID, payload, errorKey)
	local editor = ix.gui.doorlockEditor
	if (IsValid(editor)) then
		editor:ConfirmSave(entity, id, requestID, payload, errorKey)
	end
end)

local contextActions = {
	{action = "Edit", phrase = "doorlockContextEdit", icon = "icon16/key.png"},
	{action = "Select", phrase = "doorlockContextSelect", icon = "icon16/link.png"},
	{action = "Lock", phrase = "doorlockContextLock", icon = "icon16/lock.png"},
	{action = "Unlock", phrase = "doorlockContextUnlock", icon = "icon16/lock_open.png"},
	{action = "Delete", phrase = "doorlockContextDelete", icon = "icon16/delete.png"}
}

for index, definition in ipairs(contextActions) do
	properties.Add("ixDoorlock"..definition.action, {
		MenuLabel = L(definition.phrase),
		Order = 900 + index,
		MenuIcon = definition.icon,
		Filter = function(self, entity, client)
			return IsValid(client) and client:IsAdmin() and ix.doorlock.IsKeypad(entity)
		end,
		Action = function(self, entity)
			if (!self:Filter(entity, LocalPlayer())) then return end

			local function Send()
				if (self:Filter(entity, LocalPlayer())) then
					netstream.Start("ixDoorlockAdminAction", entity, definition.action)
				end
			end

			if (definition.action == "Delete") then
				ix.gratua.editor.Confirm(L("doorlockDeleteConfirm"), Send)
			else
				Send()
			end
		end
	})
end