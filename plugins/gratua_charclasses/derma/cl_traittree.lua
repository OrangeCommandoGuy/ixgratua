local GC = ix.gratua

local function Ss(px)
	return ix.gratua.Scale(px)
end

local PANEL = {}

function PANEL:Init()
	self.detail = self:Add("ixGratuaLabel")
	self.detail:SetPreset("cond")
	self.detail:SetTextSize(17)
	self.detail:SetWrap(true)
	self.detail:SetContentAlignment(7)
	self.detail:Dock(BOTTOM)
	self.detail:SetTall(Ss(76))
	self.detail:DockMargin(0, Ss(14), 0, 0)

	self.stage = self:Add("EditablePanel")
	self.stage:Dock(FILL)

	ix.gui.traitTree = self

	self:Rebuild()
end

function PANEL:SetHint(text)
	self.detail:SetText(text or "")
end

function PANEL:GetPoints()
	local character = LocalPlayer():GetCharacter()

	return (character and character:GetTraitPoints()) or 0
end

function PANEL:Rebuild()
	if (IsValid(self.tree)) then
		self.tree:Remove()
	end

	local character = LocalPlayer():GetCharacter()

	if (!character) then return end

	local points = self:GetPoints()
	local data = ix.progression.BuildTree(character:GetCharClass(), character)

	self:SetHint(L("progTreeHint", points))

	if (#data.nodes == 0) then
		local empty = self.stage:Add("ixGratuaLabel")
		empty:SetPreset("body")
		empty:SetTextSize(20)
		empty:SetTextColor(GC.colors.txDim)
		empty:SetText(L("progTreeEmpty"))
		empty:Dock(TOP)
		self.tree = empty

		return
	end

	local tree = self.stage:Add("ixGratuaSkillTree")
	tree:Dock(FILL)
	tree:SetViewW(data.viewW)
	tree:SetViewH(data.viewH)
	tree:SetPoints(points)

	for _, node in ipairs(data.nodes) do
		local trait = ix.trait.Get(node.id)

		tree:AddNode({
			id = node.id,
			glyph = node.glyph,
			name = trait and trait:GetName() or node.id,
			desc = trait and trait:GetDescription() or "",
			x = node.x,
			y = node.y,
			state = node.state
		})
	end

	for _, link in ipairs(data.links) do
		tree:AddLink(link.from, link.to)
	end

	tree.NodeClicked = function(_, node)
		if (node:GetState() != "avail") then return end

		if (self:GetPoints() < 1) then
			self:SetHint(L("progNoPoints"))

			return
		end

		netstream.Start("ixProgSpend", node.nodeID)
	end

	tree.OnHover = function(_, name, desc)
		self:SetHint((name and (name:utf8upper().."\n") or "")..(desc or ""))
	end

	tree:InvalidateLayout(true)

	self.tree = tree
end

vgui.Register("ixGratuaTraitTree", PANEL, "EditablePanel")

netstream.Hook("ixProgSync", function()
	if (IsValid(ix.gui.traitTree)) then
		ix.gui.traitTree:Rebuild()
	end
end)
