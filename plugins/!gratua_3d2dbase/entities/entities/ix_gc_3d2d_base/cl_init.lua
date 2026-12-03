include("shared.lua")

local PLUGIN = PLUGIN

ENT.shots = {
	[1] = {
		pos = Vector(0.4462583065033, 41.822647094727, 1.5600497722626),
		ang = Angle(1.7158154249191, -90, 0),
		fov = 33,
		associatedPanels = {"ixGC3D2DBase"},
		excludedPanels = {},
		onSwitch = function(self)

		end
	}
}
ENT.storedPanels = {
	["ixGC3D2DBase"] = {
		pos = Vector(4, 1.5, 7),
		ang = Angle(0, 180, 90),
		res = 0.01
	}
}

function ENT:DrawPanels()
	self.activePanels = self.activePanels or {}

	for i = 1, #self.activePanels do
		local pData = self.activePanels[i]

		if (pData.surface) then
			pData.surface:DrawPlane()

			continue
		end

		local panel = pData.panel
		if (!IsValid(panel)) then continue end

		local pos = self:LocalToWorld(pData.pos)
		local ang = self:LocalToWorldAngles(pData.ang)

		vgui.Start3D2D(pos, ang, pData.res)
		local success, err = pcall(panel.Paint3D2D, panel, pData.drawDistance)
		vgui.End3D2D()

		if (!success) then
			ErrorNoHalt(tostring(err).."\n")
		end
	end
end

function ENT:OnRemove(fullUpdate)
	self:PurgeActivePanels(true, fullUpdate)
	if (!fullUpdate) then return end

	for _, entry in ipairs(self:GetActivePanels()) do
		if (entry.surface) then
			entry.surface.rebindMaterial = true
		end
	end
end

function ENT:GetActivePanel(id)
	self.panelByID = self.panelByID or {}

	return self.panelByID[id]
end

function ENT:AddActivePanel(id, data)
	self.activePanels = self.activePanels or {}
	self.panelByID = self.panelByID or {}

	data = data or self.storedPanels[id]
	if (!data) then return end

	local existing = self:GetActivePanel(id)

	if (IsValid(existing) and !existing.bClosing) then return existing end

	if (existing) then
		self:RemoveActivePanel(id, true)
	end

	local pnl = vgui.Create(id)
	if (!IsValid(pnl)) then return end

	local panelSurface

	if (data.submaterial != nil or data.effects != nil or data.curvature != nil
		or data.flipX != nil or data.flipY != nil) then
		local err
		panelSurface, err = ix.worldPanel.Attach(self, pnl, data)

		if (!panelSurface) then
			pnl:Remove()
			ErrorNoHalt("[gratua] world panel '"..id.."': "..tostring(err).."\n")

			return
		end

		panelSurface.ownsPanel = true
	end

	local anchored, anchorError = pcall(pnl.SetAnchorEntity, pnl, self)
	if (!anchored or !IsValid(pnl) or (panelSurface and panelSurface.removed)) then
		if (panelSurface) then
			panelSurface:Remove()
		end

		if (IsValid(pnl)) then
			pnl:Remove()
		end

		if (!anchored) then
			ErrorNoHalt("[gratua] world panel '"..id.."': "..tostring(anchorError).."\n")
		end

		return
	end

	self.panelByID[id] = pnl
	table.insert(self.activePanels, {
		id = id,
		panel = pnl,
		surface = panelSurface,
		pos = data.pos,
		ang = data.ang,
		res = data.res,
		drawDistance = data.drawDistance
	})

	return pnl
end

function ENT:DropPanelEntry(entry)
	self.activePanels = self.activePanels or {}
	self.panelByID = self.panelByID or {}

	if (entry.surface) then
		entry.surface:Remove()
	end

	for i = #self.activePanels, 1, -1 do
		if (self.activePanels[i] == entry) then
			table.remove(self.activePanels, i)
		end
	end

	if (self.panelByID[entry.id] == entry.panel) then
		self.panelByID[entry.id] = nil
	end
end

function ENT:RemoveActivePanel(id, bForce)
	self.activePanels = self.activePanels or {}

	for i = #self.activePanels, 1, -1 do
		local entry = self.activePanels[i]

		if (entry.id == id) then
			if (bForce or !IsValid(entry.panel)) then
				if (IsValid(entry.panel)) then
					entry.panel:Remove()
				end

				self:DropPanelEntry(entry)
			else
				entry.panel:Close(function()
					if (IsValid(self)) then
						self:DropPanelEntry(entry)
					end
				end)
			end
		end
	end
end

function ENT:PurgeActivePanels(bForce, bKeepScreens)
	self.activePanels = self.activePanels or {}
	local retainedPanels, retainedByID = {}, {}

	for i = 1, #self.activePanels do
		local entry = self.activePanels[i]

		if (bKeepScreens and entry.surface and entry.surface.submaterial != nil
			and !entry.surface.removed and IsValid(entry.panel) and !entry.panel.bClosing) then
			entry.surface:Blur()
			retainedPanels[#retainedPanels + 1] = entry
			retainedByID[entry.id] = entry.panel

			continue
		end

		if (IsValid(entry.panel)) then
			if (bForce) then
				entry.panel:Remove()
			else
				entry.panel:Close()
			end
		end

		if (entry.surface) then
			entry.surface:Remove()
		end
	end

	self.activePanels = retainedPanels
	self.panelByID = retainedByID
end

function ENT:GetActivePanels()
	return self.activePanels or {}
end

function ENT:SetCursorPanel(id)
	if (!IsValid(self:GetActivePanel(id))) then return false end
	self.cursorPanelID = id

	return true
end

function ENT:GetCursorSurface()
	local panels = self:GetActivePanels()

	for index = 1, #panels do
		local entry = panels[index]

		if (self.cursorPanelID == entry.id) then
			return entry.surface and entry.surface:IsAvailable() and entry.surface or nil
		end
	end

	for index = 1, #panels do
		local panelSurface = panels[index].surface

		if (panelSurface and panelSurface:IsAvailable()) then
			return panelSurface
		end
	end
end

function ENT:GetShot(shot)
	return self.shots[shot or self:GetCurrentShot()]
end

function ENT:OnShotUpdate(name, old, new)
	local shotData = self:GetShot(new)
	if (shotData and shotData.onSwitch) then
		shotData.onSwitch(self)
	end

	local user = self:GetUser()

	if (shotData and shotData.excludedPanels) then
		for i = 1, #shotData.excludedPanels do
			local panelID = shotData.excludedPanels[i]
			local pnl = self:GetActivePanel(panelID)

			if (IsValid(pnl)) then
				if (user) then
					PLUGIN:OnInteractionEnd(pnl)
				end

				self:RemoveActivePanel(panelID)
			end
		end
	end

	if (shotData and shotData.associatedPanels) then
		for i = 1, #shotData.associatedPanels do
			local panelID = shotData.associatedPanels[i]
			local existing = self:GetActivePanel(panelID)

			if (!IsValid(existing) or existing.bClosing) then
				local pnl = self:AddActivePanel(panelID)

				if (user and pnl) then
					PLUGIN:OnInteractionStart(pnl)
				end
			end
		end
	end

	if (new == 0) then
		self:PurgeActivePanels(false, true)
		return
	end
end

function ENT:VerifyPanels()
	local shotData = self:GetShot()
	if (!shotData or !shotData.associatedPanels) then return end

	for i = 1, #shotData.associatedPanels do
		local panelID = shotData.associatedPanels[i]
		local existing = self:GetActivePanel(panelID)

		if (!IsValid(existing)) then
			if (existing) then
				self:RemoveActivePanel(panelID, true)
			end

			local pnl = self:AddActivePanel(panelID)

			if (pnl and IsValid(self:GetUser()) and self:GetUser() == LocalPlayer()) then
				PLUGIN:OnInteractionStart(pnl)
			end
		end
	end
end

function ENT:Think()
	if ((self.ixNextPanelCheck or 0) > CurTime()) then return end
	self.ixNextPanelCheck = CurTime() + 1

	self:VerifyPanels()
end

function ENT:Draw()
	self:DrawModel()
	self:DrawPanels()
end
