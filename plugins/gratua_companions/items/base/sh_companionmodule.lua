ITEM.name = "Droid Module"
ITEM.description = "A slot-in module for a companion droid."
ITEM.category = "Modules"
ITEM.model = "models/props_lab/reciever01b.mdl"
ITEM.width = 1
ITEM.height = 1
ITEM.isCompanionModule = true

ITEM.moduleID = ""

function ITEM:GetModule()
	return ix.companion.GetModule(self.moduleID)
end

function ITEM:PopulateTooltip(tooltip)
	local module = self:GetModule()

	if (!module or !CLIENT) then return end

	local row = tooltip:AddRow("moduleFits")
	row:SetText(module:GetDescription())
	row:SizeToContents()
end
