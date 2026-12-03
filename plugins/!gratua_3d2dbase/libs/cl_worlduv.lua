ix.worldPanel = ix.worldPanel or {}

function ix.worldPanel.OpenUVEditor(entity, panelID)
	if (IsValid(ix.worldPanel.uvEditorPending)) then return nil, "UV editor initialization is already in progress" end

	if (!IsValid(entity) or !entity.GetActivePanel) then return nil, "an active world-panel entity is required" end

	local panel = panelID and entity:GetActivePanel(panelID)
	if (panelID == nil and entity.GetActivePanels) then
		for _, entry in ipairs(entity:GetActivePanels()) do
			local candidate = entry.panel
			local attached = IsValid(candidate) and candidate.ixWorldPanelSurface
			if (attached and !attached.removed and !attached.plane) then
				if (!IsValid(panel) or entry.id == entity.cursorPanelID) then
					panel = candidate
				end

				if (entry.id == entity.cursorPanelID) then break end
			end
		end
	end

	local target = IsValid(panel) and panel.ixWorldPanelSurface
	if (!target or target.removed or target.plane) then return nil, "an attached submaterial panel is required" end

	local materialName = entity:GetMaterials()[target.submaterial + 1]
	if (!materialName) then return nil, "the model has no matching screen material" end

	local material = Material(materialName)
	if (material:IsError()) then return nil, "the original screen material could not be loaded" end

	local texture = material:GetTexture("$basetexture")
	if (!texture or texture:IsErrorTexture() or texture:Width() <= 0 or texture:Height() <= 0) then
		return nil, "the screen material has no usable base texture"
	end

	if (IsValid(ix.worldPanel.uvEditor)) then
		ix.worldPanel.uvEditor:Remove()
	end

	local editor
	local success, err = xpcall(function()
		editor = vgui.Create("ixGCWorldPanelUVEditor")
		if (!IsValid(editor) or !editor.uvEditorReady or !IsValid(editor.canvas)) then
			error("UV editor controls failed to initialize")
		end

		editor:SetTarget(entity, target, texture, materialName)
		editor:Center()
		editor:SetVisible(true)
		ix.worldPanel.uvEditor = editor
		editor:MakePopup()
	end, debug.traceback)

	if (!success) then
		local partial = IsValid(editor) and editor or ix.worldPanel.uvEditorPending
		if (IsValid(partial)) then
			partial:SetVisible(false)
			partial:MouseCapture(false)
			partial:Remove()
		end

		if (ix.worldPanel.uvEditor == partial) then
			ix.worldPanel.uvEditor = nil
		end

		ix.worldPanel.uvEditorPending = nil

		return nil, "UV editor initialization failed: "..tostring(err)
	end

	ix.worldPanel.uvEditorPending = nil

	return editor
end
