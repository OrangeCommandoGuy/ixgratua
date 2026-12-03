ix.lvs = ix.lvs or {}
ix.lvs.hud3d2d = ix.lvs.hud3d2d or {}

ix.lvs.hud3d2d.vehicles = ix.lvs.hud3d2d.vehicles or {}

local function ValidateConfig(config)
	if (!istable(config) or !istable(config.shots)) then return false end

	local starting = config.startingShot or 1

	if (!istable(config.shots[starting])) then return false end

	return true
end

function ix.lvs.hud3d2d.HasAny()
	return next(ix.lvs.hud3d2d.vehicles) != nil
end

function ix.lvs.hud3d2d.Remove(vehicle)
	if (CLIENT and ix.lvs.hud3d2d.vehicles[vehicle] and isfunction(vehicle.PurgeActivePanels)) then
		vehicle:PurgeActivePanels(true)
	end

	ix.lvs.hud3d2d.vehicles[vehicle] = nil
end

if (SERVER) then
	function ix.lvs.hud3d2d.Setup(vehicle, config)
		if (!IsValid(vehicle) or !ValidateConfig(config)) then return false end

		ix.lvs.hud3d2d.vehicles[vehicle] = true

		return true
	end

	return
end

local MIXIN = {}

function MIXIN:GetCurrentShot()
	return self._ixHudShot or 0
end

function MIXIN:SetCurrentShot(shot)
	local old = self:GetCurrentShot()

	self._ixHudShot = shot

	self:OnShotUpdate("CurrentShot", old, shot)
end

function MIXIN:GetShot(shot)
	return self.shots[shot or self:GetCurrentShot()]
end

function MIXIN:GetActivePanel(id)
	self.panelByID = self.panelByID or {}

	return self.panelByID[id]
end

function MIXIN:AddActivePanel(id, data)
	self.activePanels = self.activePanels or {}
	self.panelByID = self.panelByID or {}

	data = data or self.storedPanels[id]

	if (!data) then return end

	local panel = vgui.Create(id)

	if (!IsValid(panel)) then return end

	panel:SetAnchorEntity(self)

	self.panelByID[id] = panel

	table.insert(self.activePanels, {
		id = id,
		panel = panel,
		pos = data.pos,
		ang = data.ang,
		res = data.res
	})

	return panel
end

function MIXIN:DropPanelEntry(entry)
	self.activePanels = self.activePanels or {}
	self.panelByID = self.panelByID or {}

	for i = #self.activePanels, 1, -1 do
		if (self.activePanels[i] == entry) then
			table.remove(self.activePanels, i)
		end
	end

	if (self.panelByID[entry.id] == entry.panel) then
		self.panelByID[entry.id] = nil
	end
end

function MIXIN:RemoveActivePanel(id, bForce)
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

function MIXIN:PurgeActivePanels(bForce)
	self.activePanels = self.activePanels or {}

	for i = 1, #self.activePanels do
		local entry = self.activePanels[i]

		if (IsValid(entry.panel)) then
			if (bForce) then
				entry.panel:Remove()
			else
				entry.panel:Close()
			end
		end
	end

	self.activePanels = {}
	self.panelByID = {}
end

function MIXIN:GetActivePanels()
	return self.activePanels or {}
end

function MIXIN:OnShotUpdate(_, _, new)
	local shotData = self:GetShot(new)

	if (shotData and shotData.onSwitch) then
		shotData.onSwitch(self)
	end

	if (shotData and shotData.excludedPanels) then
		for i = 1, #shotData.excludedPanels do
			local panelID = shotData.excludedPanels[i]

			if (IsValid(self:GetActivePanel(panelID))) then
				self:RemoveActivePanel(panelID)
			end
		end
	end

	if (shotData and shotData.associatedPanels) then
		for i = 1, #shotData.associatedPanels do
			local panelID = shotData.associatedPanels[i]
			local existing = self:GetActivePanel(panelID)

			if (!IsValid(existing) or existing.bClosing) then
				self:AddActivePanel(panelID)
			end
		end
	end

	if (self:GetCurrentShot() == 0) then
		self:PurgeActivePanels()
	end
end

function MIXIN:DrawPanels()
	self.activePanels = self.activePanels or {}

	for i = 1, #self.activePanels do
		local entry = self.activePanels[i]
		local panel = entry.panel

		vgui.Start3D2D(self:LocalToWorld(entry.pos), self:LocalToWorldAngles(entry.ang), entry.res)
			if (IsValid(panel)) then
				panel:Paint3D2D()
			end
		vgui.End3D2D()
	end
end

function ix.lvs.hud3d2d.Setup(vehicle, config)
	if (!IsValid(vehicle) or !ValidateConfig(config)) then return false end

	for name, method in pairs(MIXIN) do
		vehicle[name] = method
	end

	vehicle.shots = config.shots
	vehicle.storedPanels = config.storedPanels or {}
	vehicle.startingShot = config.startingShot or 1
	vehicle.b3D2DHud = true

	ix.lvs.hud3d2d.vehicles[vehicle] = true

	vehicle:SetCurrentShot(vehicle.startingShot)

	return true
end
