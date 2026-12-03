local PLUGIN = PLUGIN
local ix = ix

local function OpenTrade(entIndex, snapshot)
	if (IsValid(ix.gui.vendorTrade) and ix.gui.vendorTrade.entIndex == entIndex) then
		ix.gui.vendorTrade:SetSnapshot(entIndex, snapshot)
		return
	end

	if (IsValid(ix.gui.vendorTrade)) then
		ix.gui.vendorTrade:Remove()
	end

	local panel = vgui.Create("ixVendorTrade")
	panel:SetSnapshot(entIndex, snapshot)
	ix.gui.vendorTrade = panel
end

netstream.Hook("ixVendorOpen", function(entIndex, snapshot)
	if (!isnumber(entIndex) or !istable(snapshot)) then return end

	if (IsValid(ix.gui.dialogueWindow)) then
		local deadline = CurTime() + 1.5

		timer.Create("ixVendorOpenWait", 0.1, 0, function()
			if (IsValid(ix.gui.dialogueWindow) and CurTime() < deadline) then return end

			timer.Remove("ixVendorOpenWait")
			OpenTrade(entIndex, snapshot)
		end)

		return
	end

	OpenTrade(entIndex, snapshot)
end)

netstream.Hook("ixVendorSync", function(entIndex, delta)
	if (!istable(delta)) then return end

	local panel = ix.gui.vendorTrade

	if (IsValid(panel) and panel.entIndex == entIndex) then
		panel:ApplyDelta(delta)
	end
end)

netstream.Hook("ixVendorClose", function(entIndex)
	timer.Remove("ixVendorOpenWait")

	local panel = ix.gui.vendorTrade

	if (IsValid(panel) and panel.entIndex == entIndex) then
		panel:Remove()
	end
end)

netstream.Hook("ixVendorEditOpen", function(entIndex, payload, bRerolled)
	if (!isnumber(entIndex) or !istable(payload)) then return end

	local editor = ix.gui.vendorEditor
	local bDraft = IsValid(editor) and (editor.bDirty or editor.bSaveFailed or editor.bSaving)
	local bSameVendor = IsValid(editor) and editor.entIndex == entIndex

	if (bDraft and bSameVendor and !bRerolled) then
		editor:MakePopup()
		editor:MoveToFront()

		return
	end

	local function OpenEditor()
		if (ix.gui.vendorEditor != editor) then return end

		if (IsValid(editor)) then
			editor:Remove()
		end

		local panel = vgui.Create("ixVendorEditor")
		panel:SetPayload(entIndex, payload)
		ix.gui.vendorEditor = panel
	end

	if (bDraft and !bSameVendor) then
		ix.gratua.editor.Confirm(L("vendorThereAreUnsavedChangesClose"), OpenEditor)
		return
	end

	OpenEditor()
end)

netstream.Hook("ixVendorEditAck", function(entIndex, bApplied, requestID)
	local editor = ix.gui.vendorEditor

	if (IsValid(editor) and editor.entIndex == entIndex and editor.OnSaveAck) then
		editor:OnSaveAck(bApplied, requestID)
	end
end)

netstream.Hook("ixVendorTypesOpen", function(stored, builtin, dialogues)
	if (!istable(stored)) then return end

	if (IsValid(ix.gui.vendorTypes)) then
		ix.gui.vendorTypes:Remove()
	end

	local panel = vgui.Create("ixVendorTypes")
	panel:SetTypes(stored, istable(builtin) and builtin or {}, istable(dialogues) and dialogues or {})
	ix.gui.vendorTypes = panel
end)

netstream.Hook("ixVendorMakeMenu", function(entIndex, types)
	if (!isnumber(entIndex) or !istable(types)) then return end

	local ED = ix.gratua and ix.gratua.editor
	if (!ED) then return end

	local items = {
		{
			text = L("vendorMakeBlank"),
			fn = function()
				netstream.Start("ixVendorMake", entIndex, "")
			end
		}
	}

	for _, typeID in ipairs(types) do
		items[#items + 1] = {
			text = typeID,
			fn = function()
				netstream.Start("ixVendorMake", entIndex, typeID)
			end
		}
	end

	ED.Menu(gui.MouseX(), gui.MouseY(), items)
end)
