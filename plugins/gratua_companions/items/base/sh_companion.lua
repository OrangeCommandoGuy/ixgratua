ITEM.name = "cmpCompanionItem"
ITEM.base = "base_bgclothes"
ITEM.category = "Equipment"
ITEM.outfitCategory = "Hands"
ITEM.model = "models/nada/dio.mdl"
ITEM.width = 1
ITEM.height = 1
ITEM.isCompanion = true

ITEM.chassis = "gc_companion"

local PARENT_BASE = "base_bgclothes"

local function Parent()
	return ix.item.base[PARENT_BASE]
end

function ITEM:GetChassis()
	return ix.companion.GetChassis(self.chassis)
end

function ITEM:ResolveClient(passed)
	if (IsValid(passed) and passed.IsPlayer and passed:IsPlayer()) then
		return passed
	end

	return self.player or self:GetOwner()
end

function ITEM:CanEquipOutfit(client)
	client = self:ResolveClient(client)

	local chassis = self:GetChassis()

	if (!chassis) then
		return false
	end

	local character = IsValid(client) and client:GetCharacter()
	local bAllowed, reason = chassis:CanEquipFor(character)

	if (!bAllowed) then
		if (IsValid(client)) then
			client:NotifyLocalized(reason)
		end

		return false
	end

	return true
end

function ITEM:PopulateTooltip(tooltip)
	local parent = Parent()

	if (parent and parent.PopulateTooltip) then
		parent.PopulateTooltip(self, tooltip)
	end

	local chassis = self:GetChassis()

	if (!chassis or !CLIENT) then return end

	local remaining = chassis:GetRebuildRemaining(self, os.time())
	local row = tooltip:AddRow("companionState")

	if (remaining > 0) then
		row:SetText(L("cmpRebuilding", ix.companion.FormatRemaining(remaining)))
		row:SetBackgroundColor(Color(201, 50, 35))
	else
		row:SetText(L("cmpPowerReading", chassis:GetStoredPower(self), chassis.maxPower))
		row:SetBackgroundColor(Color(95, 201, 76))
	end

	row:SizeToContents()
end

function ITEM:GetInstallableModules(client)
	local character = IsValid(client) and client:GetCharacter()
	local chassis = self:GetChassis()

	if (!character or !chassis) then
		return {}
	end

	local found = {}

	for _, inventory in ipairs(ix.companion.SearchableInventories(character)) do
		for _, other in pairs(inventory:GetItems()) do
			local module = other.isCompanionModule and ix.companion.GetModule(other.moduleID)

			if (module and module:CanInstall(chassis, self)) then
				found[#found + 1] = other
			end
		end
	end

	return found
end

function ITEM:InstallFrom(client, moduleItem)
	local chassis = self:GetChassis()

	if (!chassis) then
		return false, "cmpUnknownChassis"
	end

	if (!moduleItem or !moduleItem.isCompanionModule) then
		return false, "cmpNotAModule"
	end

	local module = ix.companion.GetModule(moduleItem.moduleID)

	if (!module) then
		return false, "cmpNotAModule"
	end

	local bCan, reason, arg = module:CanInstall(chassis, self)

	if (!bCan) then
		return false, reason, arg
	end

	local installed = chassis:GetInstalledModules(self)
	installed[module.id] = true

	self:SetData(ix.companion.DATA_MODULES, installed)
	moduleItem:Remove()

	client:NotifyLocalized("cmpModuleInstalled", module:GetName(client))
	ix.log.Add(client, "companionModule", module.id, self.chassis)

	return true
end

ITEM.functions.Install = {
	name = "cmpInstall",
	icon = "icon16/wrench.png",
	isMulti = true,
	multiOptions = function(item, client)
		local options = {}

		for _, moduleItem in ipairs(item:GetInstallableModules(client)) do
			local module = ix.companion.GetModule(moduleItem.moduleID)

			options[#options + 1] = {
				name = module and module:GetName(client) or moduleItem.uniqueID,
				data = {moduleItem.id}
			}
		end

		return options
	end,
	OnRun = function(item, data)
		local client = item.player
		local moduleItem = data and data[1] and ix.item.instances[ data[1] ]
		local bOk, reason, arg = item:InstallFrom(client, moduleItem)

		if (!bOk and IsValid(client)) then
			client:NotifyLocalized(reason or "cmpNotAModule", arg)
		end

		return false
	end,
	OnCanRun = function(item)
		return !IsValid(item.entity) and IsValid(item.player)
			and #item:GetInstallableModules(item.player) > 0
	end
}

ITEM.functions.combine = {
	OnRun = function(item, data)
		local client = item.player
		local moduleItem = data and data[1] and ix.item.instances[ data[1] ]
		local bOk, reason, arg = item:InstallFrom(client, moduleItem)

		if (!bOk and IsValid(client)) then
			client:NotifyLocalized(reason or "cmpNotAModule", arg)
		end

		return false
	end
}

if (SERVER) then
	function ITEM:OnEquip(client)
		ix.companion.Deploy(self:ResolveClient(client), self)
	end

	ITEM:PostHook("Equip", function(item, passed)
		ix.companion.Deploy(item:ResolveClient(passed), item)
	end)

	function ITEM:RemoveOutfit(client)
		ix.companion.Recall(self:ResolveClient(client), self)

		local parent = Parent()

		if (parent and parent.RemoveOutfit) then
			parent.RemoveOutfit(self, client)
		end
	end

	function ITEM:OnLoadout()
		if (self:GetData("equip")) then
			ix.companion.Deploy(self:ResolveClient(), self)
		end
	end

	function ITEM:OnRemoved()
		ix.companion.Recall(self:ResolveClient(), self)
	end
end
