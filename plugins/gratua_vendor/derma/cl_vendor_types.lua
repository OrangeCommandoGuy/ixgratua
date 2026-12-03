local function Ss(px) return ix.gratua.Scale(px) end

local function ED() return ix.gratua.editor end
local function UI() return ix.vendor.ui end

local function ItemCatalog()
	local out = {}

	for uniqueID, itemTable in pairs(ix.item.list) do
		out[#out + 1] = {uniqueID = uniqueID, name = itemTable:GetName()}
	end

	table.sort(out, function(a, b) return a.uniqueID < b.uniqueID end)

	return out
end

local function FactionItems()
	local out = {}

	for _, faction in ipairs(ix.faction and ix.faction.indices or {}) do
		out[#out + 1] = {
			value = faction.uniqueID,
			label = L(faction.name or faction.uniqueID)
		}
	end

	return out
end

local function ClassIDs()
	local out = {}
	for _, class in ipairs(ix.class and ix.class.list or {}) do
		out[#out + 1] = class.uniqueID
	end
	return out
end

local PANEL = {}

function PANEL:Init()
	local GC = ix.gratua

	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)
	self:MakePopup()
	self:SetAlpha(0)
	self:AlphaTo(255, 0.15, 0)
	GC.DockPadding(self, 40, 26, 40, 26)

	self.dirty = {}
	self.defs = {}
	self.currentID = nil

	self.Paint = function(_, w, h)
		surface.SetDrawColor(GC.WithAlpha(GC.colors.ink, 246))
		surface.DrawRect(0, 0, w, h)
	end

	local bar = UI().CommandBar(self, L("vendorVendorTypes"), "VENDOR TYPES · RANDOMIZED STOCK")

	local info = bar:Add("EditablePanel")
	info:Dock(LEFT)
	info:SetWide(GC.Scale(430))
	GC.DockMargin(info, 22, 0, 0, 0)
	info.Paint = function(_, w, h)
		if (!self.currentID) then
			GC.DrawText(L("vendorNoTypeSelected"), GC.GetFont("disp", 24), GC.Scale(18), h * 0.5 - GC.Scale(10),
				GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			GC.DrawText(L("vendorSelectOnTheLeftOr"), GC.GetFont("label", UI().T.SMALL),
				GC.Scale(18), h * 0.5 + GC.Scale(13), GC.colors.txFaint, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			return
		end

		surface.SetDrawColor(GC.colors.redLine)
		surface.DrawRect(0, h * 0.26, math.max(1, GC.Scale(2)), h * 0.48)

		local tx = GC.Scale(18)
		local name = ED().Ellipsize(self.currentID:utf8upper(), GC.GetFont("disp", 24), w - tx - GC.Scale(12))
		GC.DrawText(name, GC.GetFont("disp", 24), tx, h * 0.5 - GC.Scale(10), GC.colors.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		local bStored = self.stored[self.currentID] != nil
		GC.DrawText(
			bStored and "STORED" or L("vendorLuaSavingCreatesACopy"),
			GC.GetFont("label", UI().T.SMALL),
			tx,
			h * 0.5 + GC.Scale(13),
			bStored and GC.colors.txFaint or GC.colors.amber,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	UI().BarButton(bar, L("codexClose"), {accent = GC.colors.red, onClick = function() self:TryClose() end})
	UI().BarButton(bar, "?", {style = "ghost", onClick = function() self:ShowShortcuts() end})
	UI().BarButton(bar, L("dlgbValidate"), {style = "ghost", onClick = function() self:Validate() end})
	UI().BarButton(bar, L("vendorSaveType"), {accent = GC.colors.red, onClick = function() self:SaveCurrent() end})
	UI().DirtyLamp(bar, 220, function()
		if (!self.currentID) then
			return false, "—"
		end

		local bDirty = self.dirty[self.currentID] == true
		return bDirty, bDirty and L("vendorUnsavedChanges") or L("dlguSaved")
	end)

	local column = self:Add("EditablePanel")
	column:Dock(LEFT)
	column:SetWide(GC.Scale(340))
	column.Paint = function(_, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {border = false})
		surface.SetDrawColor(GC.colors.red)
		surface.DrawRect(w - math.max(1, GC.Scale(3)), 0, math.max(1, GC.Scale(3)), h)
	end

	UI().ColumnHead(column, L("vendorTypes"), function()
		return self._listCount or ""
	end)

	local foot = column:Add("EditablePanel")
	foot:Dock(BOTTOM)
	foot:SetTall(GC.Scale(58))
	GC.DockPadding(foot, 16, 10, 16, 10)
	foot.Paint = function(_, w)
		surface.SetDrawColor(GC.colors.redLine)
		surface.DrawRect(0, 0, w, math.max(1, GC.Scale(2)))
	end

	local newButton = foot:Add("ixGratuaButton")
	newButton:Dock(FILL)
	newButton:SetAccent(GC.colors.redMid)
	newButton:SetActiveText(L("vendorNewType"))
	newButton.DoClick = function()
		ED().Prompt(L("vendorNewTypeIdLatinDigits"), "", function(typeID)
			typeID = string.Trim(typeID or "")
			if (typeID == "" or !typeID:match("^[%w_%-]+$")) then return end

			self.defs[typeID] = {name = typeID, class = "static", pool = {}}
			self.dirty[typeID] = true
			self:SelectType(typeID)
		end)
	end

	self.list = column:Add("ixGratuaScroll")
	self.list:Dock(FILL)

	self.form = self:Add("ixGratuaForm")
	self.form:Dock(FILL)
	GC.DockMargin(self.form, 14, 8, 0, 0)
	self.form.OnChanged = function()
		self:MarkDirty()
	end

	self.form.PaintOver = function(_, w, h)
		if (self.currentID) then return end

		local bAny = (self._listTotal or 0) > 0
		GC.DrawText(bAny and L("vendorNoTypeSelected") or L("vendorNoTypesYet"), GC.GetFont("disp", 28),
			w * 0.5, h * 0.42, GC.colors.txDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		GC.DrawText(bAny and L("vendorSelectATypeInThe") or L("vendorCreateTheFirstOneWith"),
			GC.GetFont("label", UI().T.SMALL), w * 0.5, h * 0.42 + GC.Scale(30),
			GC.colors.txFaint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
end

function PANEL:MarkDirty()
	if (self.currentID) then
		self.dirty[self.currentID] = true
	end
end

function PANEL:TypeSeverity(typeID)
	local def = self.defs[typeID]
	if (!def) then return nil end

	self._lintAt = self._lintAt or {}
	self._lintKind = self._lintKind or {}

	if (!self._lintAt[typeID] or CurTime() - self._lintAt[typeID] > 0.4) then
		local worst
		for _, issue in ipairs(ix.vendor.TypeIssues(def)) do
			if (issue.severity == "error") then
				worst = "error"

				break
			end
			worst = worst or "warn"
		end

		self._lintKind[typeID] = worst
		self._lintAt[typeID] = CurTime()
	end

	return self._lintKind[typeID]
end

function PANEL:Validate()
	local GC = ix.gratua

	if (!self.currentID) then return end

	local issues = ix.vendor.TypeIssues(self.defs[self.currentID])

	if (#issues == 0) then
		surface.PlaySound("buttons/button14.wav")
		chat.AddText(GC.colors.green, "[Vendor] ", color_white, L("vendorTypeSNoErrors", self.currentID))
		return
	end

	surface.PlaySound("buttons/button10.wav")

	local items = {}
	for _, issue in ipairs(issues) do
		local bError = issue.severity == "error"
		items[#items + 1] = {
			text = (bError and "✖ " or "⚠ ")..issue.text,
			accent = bError and GC.colors.red or GC.colors.amber,
			fn = function() end
		}
	end

	ED().Menu(gui.MouseX(), gui.MouseY(), items)
end

function PANEL:TryClose()
	if (next(self.dirty) == nil) then
		self:Remove()
		return
	end

	ED().Confirm(L("vendorThereAreUnsavedTypesClose"), function()
		if (IsValid(self)) then
			self:Remove()
		end
	end)
end

PANEL.shortcuts = {
	{"Ctrl+S", "vendorSaveTheType"},
	{"Ctrl+E", "gcScFoldV"},
	{"F1", "vendorThisList"},
	{"Esc", "vendorCloseAsksAboutUnsavedChanges"}
}

function PANEL:ShowShortcuts()
	ED().ShortcutMenu(self.shortcuts)
end

function PANEL:OnKeyCodePressed(key)
	local ctrl = input.IsKeyDown(KEY_LCONTROL) or input.IsKeyDown(KEY_RCONTROL)

	if (key == KEY_ESCAPE) then
		self:TryClose()
		return true
	elseif (key == KEY_F1) then
		self:ShowShortcuts()
		return true
	elseif (ctrl and key == KEY_S) then
		self:SaveCurrent()
		return true
	elseif (ctrl and key == KEY_E) then
		if (IsValid(self.form)) then
			self.form:ToggleAllSections()
		end
		return true
	end
end

function PANEL:OnRemove()
	if (ix.gui.vendorTypes == self) then
		ix.gui.vendorTypes = nil
	end
end

function PANEL:SetTypes(stored, builtin, dialogues)
	self.stored = stored
	self.builtin = builtin
	self.dialogues = dialogues
	self.dirty = {}
	self.defs = {}
	self.currentID = nil

	self:RefreshList()

	local first = next(stored) or builtin[1]
	if (first) then
		self:SelectType(first)
	end
end

function PANEL:GetWorkingDef(typeID)
	if (self.defs[typeID]) then
		return self.defs[typeID]
	end

	local source = self.stored[typeID]

	if (!istable(source)) then
		local builtin = ix.vendor.GetType(typeID)
		source = builtin and table.Copy(builtin) or {name = typeID, pool = {}}
		source.id = nil
	end

	self.defs[typeID] = table.Copy(source)
	return self.defs[typeID]
end

function PANEL:RefreshList()
	local GC = ix.gratua

	self.list:GetCanvas():Clear()

	local storedIDs = {}
	for typeID in pairs(self.stored) do
		storedIDs[#storedIDs + 1] = typeID
	end

	for typeID in pairs(self.defs) do
		if (self.stored[typeID] == nil and self.dirty[typeID]) then
			local bBuiltin = false

			for _, builtinID in ipairs(self.builtin) do
				if (builtinID == typeID) then
					bBuiltin = true
					break
				end
			end

			if (!bBuiltin) then
				storedIDs[#storedIDs + 1] = typeID
			end
		end
	end

	table.sort(storedIDs)
	self._listTotal = #storedIDs + #self.builtin
	self._listCount = L("vendorSPcs", self._listTotal)

	local function AddRow(typeID, bBuiltin)
		local row = self.list:Add("EditablePanel")
		row:Dock(TOP)
		row:SetTall(GC.Scale(36))
		row:SetMouseInputEnabled(true)
		row:SetCursor("hand")
		row.Paint = function(panel, w, h)
			local bSelected = self.currentID == typeID

			if (bSelected) then
				surface.SetDrawColor(GC.colors.redGhost)
				surface.DrawRect(0, 0, w, h)
				surface.SetDrawColor(GC.colors.red)
				surface.DrawRect(0, 0, GC.Scale(2), h)
			elseif (panel:IsHovered()) then
				surface.SetDrawColor(GC.WithAlpha(GC.colors.red, 25))
				surface.DrawRect(0, 0, w, h)
			end

			local color = bSelected and GC.colors.redHot or (bBuiltin and GC.colors.txDim or GC.colors.tx)
			GC.DrawText(typeID, GC.GetFont("cond", 16), GC.Scale(22), h * 0.5, color, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

			local severity = self:TypeSeverity(typeID)
			if (severity) then
				local bError = severity == "error"
				GC.DrawText(bError and "✖" or "⚠", GC.GetFont("cond", 13), w - GC.Scale(38), h * 0.5,
					bError and GC.colors.red or GC.colors.amber, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			end

			if (self.dirty[typeID]) then
				GC.DrawText("●", GC.GetFont("cond", 14), w - GC.Scale(22), h * 0.5, GC.colors.amber, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			elseif (bBuiltin) then
				GC.DrawText(
					"lua",
					GC.GetFont("cond", UI().T.CAPTION),
					w - GC.Scale(22),
					h * 0.5,
					GC.colors.txDim,
					TEXT_ALIGN_RIGHT,
					TEXT_ALIGN_CENTER
				)
			end
		end
		row.OnCursorEntered = function() GC.PlayHover() end
		row.OnMousePressed = function(_, code)
			if (code != MOUSE_LEFT) then return end

			GC.PlayPress()
			self:SelectType(typeID)
		end
	end

	for _, typeID in ipairs(storedIDs) do
		AddRow(typeID, false)
	end

	for _, typeID in ipairs(self.builtin) do
		if (self.stored[typeID] == nil) then
			AddRow(typeID, true)
		end
	end
end

function PANEL:SelectType(typeID)
	self.currentID = typeID
	self.def = self:GetWorkingDef(typeID)

	self:RefreshList()
	self:BuildForm()
end

function PANEL:SaveCurrent()
	if (!self.currentID or !istable(self.def)) then return end

	netstream.Start("ixVendorTypeSave", self.currentID, self.def)
	self.stored[self.currentID] = self.def
	self.dirty[self.currentID] = nil
	self:RefreshList()
end

function PANEL:AddListRow(index, value, onSet, onRemove)
	local row = UI().Row(self.form.scroll, UI().ROW_SHORT)

	local entry = UI().MiniEntry(row, "· "..index, value, {onSet = onSet})

	UI().RowRemove(row, onRemove)

	row.OnRowLayout = function(w, h)
		entry:SetPos(Ss(UI().PAD), Ss(8))
		entry:SetSize(w - Ss(60), h - Ss(16))
	end
end

function PANEL:AddRangeRow(caption, owner, field)
	local row = UI().Row(self.form.scroll, UI().ROW_SHORT)

	local cell = UI().RangeCell(row, caption, owner, field, {onSet = function() self:MarkDirty() end})

	row.OnRowLayout = function(w, h)
		cell:SetPos(Ss(UI().PAD), Ss(8))
		cell:SetSize(w - Ss(UI().PAD) * 2, h - Ss(16))
	end
end

function PANEL:AddPoolRow(index, entry)
	local itemTable = ix.item.list[entry.uniqueID]
	local def = self.def

	local row = UI().Row(self.form.scroll, UI().ROW_TALL)
	UI().RowTitle(row, itemTable and itemTable:GetName() or tostring(entry.uniqueID), tostring(entry.uniqueID))

	UI().RowRemove(row, function()
		table.remove(def.pool, index)
		self:MarkDirty()
		self:BuildForm()
	end)

	local chips = UI().ModeChips(row, entry.mode, function(value)
		entry.mode = value
		self:MarkDirty()
	end)

	local chance = UI().MiniEntry(row, L("vendorChance01"), entry.chance or 1, {
		numeric = true,
		onSet = function(v)
			entry.chance = math.Clamp(tonumber(v) or 1, 0, 1)
			self:MarkDirty()
		end
	})

	local price = UI().RangeCell(
		row,
		L("vendorPriceEmptyFromItem"),
		entry,
		"price",
		{onSet = function() self:MarkDirty() end}
	)
	local maxStock = UI().RangeCell(
		row,
		L("vendorMaxStockEmptyUnlimited"),
		entry,
		"maxStock",
		{onSet = function() self:MarkDirty() end}
	)

	row.OnRowLayout = function(w, h)
		local pad, gap, cellH = Ss(UI().PAD), Ss(UI().CELL_GAP), Ss(UI().CELL_H)
		chips:SetPos(w - Ss(328), Ss(8))
		chips:SetWide(Ss(280))

		local y = h - Ss(56)
		local chanceW = Ss(144)
		local half = math.floor((w - pad * 2 - chanceW - gap * 2) * 0.5)

		chance:SetPos(pad, y)
		chance:SetSize(chanceW, cellH)
		price:SetPos(pad + chanceW + gap, y)
		price:SetSize(half, cellH)
		maxStock:SetPos(pad + chanceW + gap + half + gap, y)
		maxStock:SetSize(half, cellH)
	end
end

function PANEL:BuildForm()
	local GC = ix.gratua
	local form = self.form
	local def = self.def

	form:Clear()

	if (!istable(def)) then return end

	local bStatic = (def.class or "static") == "static"

	form:AddSection(L("vendorIdentity"), "IDENTITY")
	form:AddField(L("actorName"), def.name, {onSet = function(v) def.name = v end})
	form:AddNote(function()
		return L("vendorNamePoolANewNpc")
	end)

	def.names = istable(def.names) and def.names or {}

	for i = 1, #def.names do
		local index = i

		self:AddListRow(index, def.names[index], function(v)
			def.names[index] = v
			self:MarkDirty()
		end, function()
			table.remove(def.names, index)
			self:MarkDirty()
			self:BuildForm()
		end)
	end

	form:AddButton(L("vendorNameToPool"), "outline", nil, function()
		def.names[#def.names + 1] = ""
		self:MarkDirty()
		self:BuildForm()
	end)

	form:AddField(L("progDescription"), def.description, {
		multiline = true,
		tall = 50,
		maxChars = 256,
		onSet = function(v) def.description = v end
	})

	form:AddSection(L("vendorClassAndAppearance"), "SPAWN CLASS")

	local classes = {"static"}
	for _, class in ipairs(ix.vendor.GetNextbotClasses()) do
		classes[#classes + 1] = class
	end

	form:AddPicker(L("vendorClassStaticStandingNpc"), def.class or "static", classes, function(v)
		def.class = v
		self:MarkDirty()
		self:BuildForm()
	end)

	def.models = istable(def.models) and def.models or {}

	for i = 1, #def.models do
		local index = i

		self:AddListRow(index, def.models[index], function(v)
			def.models[index] = v
			self:MarkDirty()
		end, function()
			table.remove(def.models, index)
			self:MarkDirty()
			self:BuildForm()
		end)
	end

	form:AddButton(L("vendorModelBrowse"), "outline", nil, function()
		if (!ix.cinematic or !ix.cinematic.ModelBrowser) then return end

		ix.cinematic.ModelBrowser(def.models[#def.models] or "", function(model)
			def.models[#def.models + 1] = model
			self:MarkDirty()
			self:BuildForm()
		end)
	end)

	form:AddNumber(L("actorSkin"), def.skin, {min = 0, max = 31, unbounded = true, onSet = function(v) def.skin = v end})

	if (bStatic) then
		local animField = form:AddField(L("vendorAnimationSequence"), def.animation, {onSet = function(v) def.animation = v end})

		local browseAnim = vgui.Create("ixGratuaButton")
		browseAnim:SetButtonStyle("outline")
		browseAnim:SetActiveText(L("gcCrewTabOverview"))
		browseAnim:SetTextSizeRef(UI().T.SMALL)
		browseAnim.DoClick = function()
			if (!ix.cinematic or !ix.cinematic.AnimBrowser) then return end

			ix.cinematic.AnimBrowser(def.models[1] or "", def.animation, function(sequence)
				def.animation = sequence
				self:MarkDirty()
				self:BuildForm()
			end)
		end
		animField:SetAccessory(browseAnim, 90)
	else
		form:AddField(L("vendorBotFactionNbfactionsId"), def.nbFaction, {onSet = function(v) def.nbFaction = v end})
	end

	form:AddSection(L("vendorItemPool"), "STOCK POOL")
	form:AddNote(function()
		return L("vendorOnSpawnTheNpcTakes")
	end)

	self:AddRangeRow(L("vendorHowManyEntriesToTake"), def, "picks")

	def.pool = istable(def.pool) and def.pool or {}

	for i = 1, #def.pool do
		self:AddPoolRow(i, def.pool[i])
	end

	form:AddButton(L("vendorEntryToPool"), "outline", GC.colors.redMid, function()
		local menuItems = {}

		for _, info in ipairs(ItemCatalog()) do
			menuItems[#menuItems + 1] = {
				text = info.uniqueID.." · "..info.name,
				fn = function()
					def.pool[#def.pool + 1] = {uniqueID = info.uniqueID, chance = 1, mode = ix.vendor.MODE_BOTH}
					self:MarkDirty()
					self:BuildForm()
				end
			}
		end

		ED().Menu(gui.MouseX(), gui.MouseY(), menuItems)
	end)

	form:AddSection(L("vendorTrade"), "TRADE")
	self:AddRangeRow(L("vendorNpcFundsEmptyUnlimited"), def, "money")
	form:AddNumber(L("vendorBuybackShareOfPrice"), def.sellScale, {
		min = 0,
		max = 2,
		decimals = 2,
		step = 0.05,
		unbounded = true,
		onSet = function(v) def.sellScale = v end
	})

	form:AddNumber(L("vendorRestockSec0Off"), def.restockTime, {
		min = 0,
		max = 604800,
		unbounded = true,
		format = "duration",
		onSet = function(v) def.restockTime = v end
	})

	form:AddSection(L("vendorAccess"), "ACCESS")

	def.factions = istable(def.factions) and def.factions or {}
	local factionSet = {}
	for _, factionID in ipairs(def.factions) do
		factionSet[factionID] = true
	end

	UI().ChipCloud(form, L("vendorFactionsNothingSelectedAccessFor"), FactionItems(), factionSet, function(id, state)
		factionSet[id] = state or nil

		def.factions = {}
		for factionID in pairs(factionSet) do
			def.factions[#def.factions + 1] = factionID
		end
	end)

	def.classes = istable(def.classes) and def.classes or {}
	local classSet = {}
	for _, classID in ipairs(def.classes) do
		classSet[classID] = true
	end

	UI().ChipCloud(form, L("vendorCharacterClassesNothingSelectedNo"), ClassIDs(), classSet, function(id, state)
		classSet[id] = state or nil

		def.classes = {}
		for classID in pairs(classSet) do
			def.classes[#def.classes + 1] = classID
		end
	end)

	form:AddSection(L("dlguDialogue"), "DIALOGUE")

	local dialogues = {""}
	for _, defID in ipairs(self.dialogues or {}) do
		dialogues[#dialogues + 1] = defID
	end

	form:AddPicker(L("vendorDialogueTemplate"), def.dialogueID, dialogues, function(v)
		def.dialogueID = v
	end)

	form:AddToggle(L("vendorCloneTheDialogueForEvery"), def.bCloneDialogue == true, function(st)
		def.bCloneDialogue = st or nil
	end)

	form:AddToggle(L("vendorRemoveDialogueOnNpcDeath"), def.bDestroyDialogue == true, function(st)
		def.bDestroyDialogue = st or nil
	end)

	form:AddSection(L("dlggActions"), "ACTIONS")

	form:AddButton(L("vendorCreateAVendorAtAim"), "outline", nil, function()
		netstream.Start("ixVendorSpawn", self.currentID, false)
	end)

	form:AddButton(L("vendorPlaceAPointAtAim"), "outline", nil, function()
		netstream.Start("ixVendorSpawn", self.currentID, true)
	end)

	if (self.stored[self.currentID] != nil) then
		form:AddButton(L("vendorDeleteTypeFromSaved"), "outline", GC.colors.red, function()
			ED().Confirm(L("vendorDeleteTypeSFromSaved", self.currentID), function()
				netstream.Start("ixVendorTypeDelete", self.currentID)
				self.stored[self.currentID] = nil
				self.defs[self.currentID] = nil
				self.dirty[self.currentID] = nil
				self.currentID = nil
				self.form:Clear()
				self:RefreshList()
			end)
		end)
	end
end

PANEL.curMul = 0

function PANEL:PaintOver(w, h)
	ix.gratua.DrawEditorChrome(self, w, h)
end

vgui.Register("ixVendorTypes", PANEL, "EditablePanel")
