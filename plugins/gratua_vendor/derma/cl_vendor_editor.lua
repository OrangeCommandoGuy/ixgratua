local function Sw(px) return ix.gratua.ScaleW(px) end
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

local EDITOR_WIDE = 640

function PANEL:Init()
	local GC = ix.gratua

	self:SetSize(Sw(EDITOR_WIDE), ScrH())
	self:SetPos(ScrW(), 0)
	self:MoveTo(ScrW() - Sw(EDITOR_WIDE), 0, 0.15, 0, 0.6)
	self:MakePopup()

	self.Paint = function(_, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {alpha = 250, border = GC.colors.red, notch = GC.Notch(Ss(18), "tltr")})
	end

	local header = self:Add("EditablePanel")
	header:Dock(TOP)
	header:SetTall(Ss(74))
	GC.DockPadding(header, 20, 0, 12, 0)
	header.Paint = function(_, w, h)
		GC.DrawHeaderBand(0, 0, w, h, "red", {
			border = GC.colors.red,
			borderT = math.max(1, GC.Scale(3)),
			outline = true,
			notch = GC.Notch(Ss(18), "tltr")
		})
		local inset = Ss(20)
		local title = self.payload and (self.payload.kind == "spawnpoint" and L("vendorVendorPoint") or L("vendorVendor")) or ""
		GC.DrawGlowText(title, GC.GetFont("disp", 26), GC.GetFont("disp", 26, 5), inset, h * 0.5 - Ss(11),
			GC.colors.red, GC.colors.redGlow, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		local context = self.payload and self.payload.kind == "vendor"
			and ((self.payload.name and self.payload.name != "") and self.payload.name or L("vendorUnnamed")) or ""
		GC.DrawAurText("VENDOR EDITOR · "..tostring(context):utf8upper(), GC.GetFont("aur", 11), inset, h * 0.5 + Ss(15),
			GC.WithAlpha(GC.colors.redMid, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end

	local close = header:Add("ixGratuaButton")
	close:Dock(RIGHT)
	GC.DockMargin(close, 8, 18, 0, 18)
	close:SetButtonStyle("outline")
	close:SetAccent(GC.colors.red)
	close:SetActiveText("✕")
	close:SetWide(Ss(44))
	close.DoClick = function()
		self:TryClose()
	end

	local help = header:Add("ixGratuaButton")
	help:Dock(RIGHT)
	GC.DockMargin(help, 8, 18, 0, 18)
	help:SetButtonStyle("ghost")
	help:SetActiveText("?")
	help:SetWide(Ss(38))
	help.DoClick = function()
		self:ShowShortcuts()
	end

	local check = header:Add("ixGratuaButton")
	check:Dock(RIGHT)
	GC.DockMargin(check, 8, 18, 0, 18)
	check:SetButtonStyle("ghost")
	check:SetActiveText(L("dlgbValidate"))
	check:SizeToContents()
	check.DoClick = function()
		self:Validate()
	end

	self.tabs = UI().Tabs(self, {
		L("vendorGeneral"),
		L("vendorGoods"),
		L("vendorAccess"),
		L("dlggActions")
	}, function(_, index)
		self.tabIndex = index
		self:BuildForm()
	end)
	self.tabIndex = 1

	for index, tab in ipairs(self.tabs.tabs or {}) do
		tab.PaintOver = function(_, w, h)
			local severity = self:IssueTabsCached()[index]
			if (!severity) then return end

			local size = Ss(7)
			surface.SetDrawColor(severity == "error" and GC.colors.red or GC.colors.amber)
			surface.DrawRect(w - size - Ss(9), Ss(9), size, size)
		end
	end

	local footer = self:Add("EditablePanel")
	footer:Dock(BOTTOM)
	footer:SetTall(Ss(64))
	GC.DockPadding(footer, 16, 10, 16, 12)
	footer.Paint = function(_, w)
		surface.SetDrawColor(GC.colors.redLine)
		surface.DrawRect(0, 0, w, math.max(1, GC.Scale(2)))
	end

	local save = footer:Add("ixGratuaButton")
	save:Dock(RIGHT)
	save:SetWide(Sw(200))
	save:SetButtonStyle("solid")
	save:SetAccent(GC.colors.red)
	save:SetActiveText(L("codexSave"))
	save.DoClick = function()
		self:Save()
	end

	local lamp = footer:Add("EditablePanel")
	lamp:Dock(FILL)
	lamp.Paint = function(_, w, h)
		local color, text

		if (self.bSaving) then
			color, text = GC.colors.redHot, L("vendorSaving")
		elseif (self.bSaveFailed) then
			color, text = GC.colors.red, L("vendorNotSavedError")
		elseif (self.bDirty) then
			color, text = GC.colors.amber, L("vendorUnsavedChanges")
		else
			color, text = GC.colors.txFaint, L("dlguSaved")
		end

		local d = Ss(8)

		GC.DrawGlowCircle(Ss(6), h * 0.5, d, GC.WithAlpha(color, 90), Ss(8))
		draw.NoTexture()
		surface.SetDrawColor(color)
		surface.DrawTexturedRectRotated(Ss(6), h * 0.5, d, d, 45)
		GC.DrawText(text, GC.GetFont("cond", 14), Ss(16), h * 0.5,
			GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	self.form = self:Add("ixGratuaForm")
	self.form:Dock(FILL)
	GC.DockMargin(self.form, 0, 8, 0, 0)
	self.form.OnChanged = function()
		self:MarkDirty()
	end
end

function PANEL:TryClose()
	if (!self.bDirty and !self.bSaveFailed) then
		self:Remove()
		return
	end

	ED().Confirm(L("vendorThereAreUnsavedChangesClose"), function()
		if (IsValid(self)) then
			self:Remove()
		end
	end)
end

PANEL.shortcuts = {
	{"Ctrl+S", "gcScSaveV"},
	{"Ctrl+E", "gcScFoldV"},
	{"F1", "vendorThisList"},
	{"Esc", "vendorCloseAsksAboutUnsavedChanges"}
}

function PANEL:ShowShortcuts()
	ED().ShortcutMenu(self.shortcuts)
end

PANEL.issueTab = {
	name = 1,
	description = 1,
	model = 1,
	dialogueID = 1,
	items = 2
}

function PANEL:Validate()
	local GC = ix.gratua
	local issues = ix.vendor.VendorIssues(self.data)

	if (#issues == 0) then
		surface.PlaySound("buttons/button14.wav")
		chat.AddText(GC.colors.green, "[Vendor] ", color_white, L("vendorVendorNoErrors"))
		return
	end

	surface.PlaySound("buttons/button10.wav")

	table.sort(issues, function(a, b)
		if (a.severity != b.severity) then return a.severity == "error" end
		return a.text < b.text
	end)

	local items, MAX = {}, 30
	for i = 1, math.min(#issues, MAX) do
		local issue = issues[i]
		local bError = issue.severity == "error"
		local tab = self.issueTab[issue.field]

		items[#items + 1] = {
			text = (bError and "✖ " or "⚠ ")..issue.text,
			accent = bError and GC.colors.red or GC.colors.amber,
			fn = function()
				if (tab and IsValid(self.tabs)) then
					self.tabs:Select(tab)
				end
			end
		}
	end

	if (#issues > MAX) then
		items[#items + 1] = {text = L("questSMore", (#issues - MAX)), fn = function() end}
	end

	ED().Menu(gui.MouseX(), gui.MouseY(), items)
end

function PANEL:IssueTabs()
	local out = {}

	for _, issue in ipairs(ix.vendor.VendorIssues(self.data)) do
		local tab = self.issueTab[issue.field]
		if (tab and out[tab] != "error") then
			out[tab] = issue.severity
		end
	end

	return out
end

function PANEL:IssueTabsCached()
	if (!self._issueAt or CurTime() - self._issueAt > 0.5) then
		self._issueTabs = self:IssueTabs()
		self._issueAt = CurTime()
	end

	return self._issueTabs or {}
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
		self:Save()
		return true
	elseif (ctrl and key == KEY_E) then
		if (IsValid(self.form)) then
			self.form:ToggleAllSections()
		end
		return true
	end
end

function PANEL:OnRemove()
	if (ix.gui.vendorEditor == self) then
		ix.gui.vendorEditor = nil
	end
end

function PANEL:SetPayload(entIndex, payload)
	self.entIndex = entIndex
	self.payload = payload
	self.data = table.Copy(payload)
	self.bDirty = false

	if (self.data.kind == "vendor") then
		self.tabs:SetVisible(true)
		self.tabs:Select(self.tabIndex or 1)
	else
		self.tabs:SetVisible(false)
		self:BuildForm()
	end
end

function PANEL:Action(action)
	netstream.Start("ixVendorEditAction", self.entIndex, action)
end

function PANEL:Save()
	ix.vendor.editorRequestID = (ix.vendor.editorRequestID or 0) + 1
	self.saveRequest = ix.vendor.editorRequestID
	self.submittedRevision = self.editRevision
	self.bSaving = true
	self.bSaveFailed = false

	netstream.Start("ixVendorEditApply", self.entIndex, self.data, self.saveRequest)
end

function PANEL:OnSaveAck(bApplied, requestID)
	if (!self.saveRequest or requestID != self.saveRequest) then return end

	self.saveRequest = nil
	self.bSaving = false

	if (self.submittedRevision != self.editRevision) then return end

	if (bApplied) then
		self.bDirty = false
		self.bSaveFailed = false
	else
		self.bSaveFailed = true
	end
end

function PANEL:MarkDirty()
	self.bDirty = true
	self.editRevision = (self.editRevision or 0) + 1
	self.bSaveFailed = false
end

function PANEL:BuildForm()
	local form = self.form

	form:Clear()

	if (!istable(self.data)) then return end

	if (self.data.kind == "spawnpoint") then
		self:BuildSpawnPointForm()
	elseif (self.tabIndex == 2) then
		self:BuildStockTab()
	elseif (self.tabIndex == 3) then
		self:BuildAccessTab()
	elseif (self.tabIndex == 4) then
		self:BuildActionsTab()
	else
		self:BuildGeneralTab()
	end
end

function PANEL:BuildGeneralTab()
	local form = self.form
	local data = self.data

	form:AddSection(L("vendorIdentity"), "IDENTITY")
	form:AddField(L("actorName"), data.name, {onSet = function(v) data.name = v end})
	form:AddField(L("progDescription"), data.description, {
		multiline = true,
		tall = 60,
		maxChars = ix.vendor.DESC_MAX,
		onSet = function(v) data.description = v end
	})

	if (data.bActor) then
		form:AddButton(L("vendorActorSettings"), "outline", nil, function()
			netstream.Start("ixActorEditRequest", self.entIndex)
		end)
	end

	form:AddSection(L("dlguDialogue"), "DIALOGUE")

	local dialogues = {""}
	for _, defID in ipairs(data.dialogues or {}) do
		dialogues[#dialogues + 1] = defID
	end

	form:AddPicker(L("vendorDialogueOnUse"), data.dialogueID, dialogues, function(v)
		data.dialogueID = v
	end)
	form:AddNote(function()
		return L("vendorWithADialogueEOpens")
	end)

	form:AddToggle(L("vendorRemoveDialogueOnDeath"), data.bDestroyDialogue == true, function(st)
		data.bDestroyDialogue = st
	end)

	form:AddSection(L("trStatType"), "TYPE")

	local types = {""}
	for _, typeID in ipairs(data.types or {}) do
		types[#types + 1] = typeID
	end

	form:AddPicker(L("vendorVendorType"), data.typeID, types, function(v)
		data.typeID = v
	end)

	form:AddButton(L("vendorRerollNameAndStockBy"), "outline", nil, function()
		ED().Confirm(L("vendorReplaceTheCurrentNameAnd", (data.typeID or "")), function()
			self:Action("reroll")
		end)
	end)
end

function PANEL:AddItemRow(uniqueID, entry)
	local form = self.form
	local itemTable = ix.item.list[uniqueID]

	local row = UI().Row(form.scroll, UI().ROW_TALL)
	UI().RowTitle(row, itemTable and itemTable:GetName() or uniqueID, uniqueID)

	UI().RowRemove(row, function()
		self.data.items[uniqueID] = nil
		self:MarkDirty()
		self:BuildForm()
	end)

	local chips = UI().ModeChips(row, entry.mode, function(value)
		entry.mode = value
		self:MarkDirty()
	end)

	local price = UI().MiniEntry(row, L("vendorPrice"), entry.price, {
		numeric = true,
		placeholder = L("dlguAuto"),
		onSet = function(v)
			entry.price = v
			self:MarkDirty()
		end
	})

	local sellPrice = UI().MiniEntry(row, L("vendorBuyback"), entry.sellPrice, {
		numeric = true,
		placeholder = L("dlguAuto"),
		onSet = function(v)
			entry.sellPrice = v
			self:MarkDirty()
		end
	})

	local stock = UI().MiniEntry(row, L("vendorStock"), entry.stock, {
		numeric = true,
		placeholder = "∞",
		onSet = function(v)
			entry.stock = v
			self:MarkDirty()
		end
	})

	local maxStock = UI().MiniEntry(row, L("vendorMax"), entry.maxStock, {
		numeric = true,
		placeholder = "∞",
		onSet = function(v)
			entry.maxStock = v
			self:MarkDirty()
		end
	})

	row.OnRowLayout = function(w, h)
		local pad, gap, cellH = Ss(UI().PAD), Ss(UI().CELL_GAP), Ss(UI().CELL_H)
		chips:SetPos(w - Ss(328), Ss(8))
		chips:SetWide(Ss(280))

		local cellW = math.floor((w - pad * 2 - gap * 3) * 0.25)
		local y = h - Ss(56)

		for i, cell in ipairs({
			price,
			sellPrice,
			stock,
			maxStock
		}) do
			cell:SetPos(pad + (cellW + gap) * (i - 1), y)
			cell:SetSize(cellW, cellH)
		end
	end
end

function PANEL:BuildStockTab()
	local GC = ix.gratua
	local form = self.form
	local data = self.data

	form:AddSection(L("vendorTrade"), "TRADE")
	form:AddNumber(L("vendorFundsEmptyUnlimited"), data.money, {
		min = 0,
		max = 100000000,
		unbounded = true,
		format = "money",
		onSet = function(v) data.money = v end
	})
	form:AddNumber(L("vendorBuybackShareOfPrice"), data.sellScale or 0.5, {
		min = 0,
		max = 2,
		decimals = 2,
		step = 0.05,
		onSet = function(v) data.sellScale = v or 0.5 end
	})
	form:AddNumber(L("vendorStockRestockSec0Off"), data.restockTime or 0, {
		min = 0,
		max = 604800,
		unbounded = true,
		format = "duration",
		onSet = function(v) data.restockTime = v or 0 end
	})

	form:AddSection(L("vendorGoods"), "STOCK")
	form:AddNote(function()
		return L("vendorPriceBuybackEmptyFromThe")
	end)

	data.items = istable(data.items) and data.items or {}

	local sorted = {}
	for uniqueID in pairs(data.items) do
		sorted[#sorted + 1] = uniqueID
	end
	table.sort(sorted)

	for _, uniqueID in ipairs(sorted) do
		self:AddItemRow(uniqueID, data.items[uniqueID])
	end

	form:AddButton(L("vendorAddItem"), "outline", GC.colors.redMid, function()
		local menuItems = {}

		for _, info in ipairs(ItemCatalog()) do
			if (!data.items[info.uniqueID]) then
				menuItems[#menuItems + 1] = {
					text = info.uniqueID.." · "..info.name,
					fn = function()
						data.items[info.uniqueID] = {mode = ix.vendor.MODE_BOTH}
						self:MarkDirty()
						self:BuildForm()
					end
				}
			end
		end

		ED().Menu(gui.MouseX(), gui.MouseY(), menuItems)
	end)
end

function PANEL:BuildAccessTab()
	local form = self.form
	local data = self.data

	form:AddSection(L("vendorFactions"), "FACTIONS")

	data.factions = istable(data.factions) and data.factions or {}
	local factionSet = {}
	for _, factionID in ipairs(data.factions) do
		factionSet[factionID] = true
	end

	UI().ChipCloud(form, L("vendorNothingSelectedAccessForEveryone"), FactionItems(), factionSet, function(id, state)
		factionSet[id] = state or nil

		data.factions = {}
		for factionID in pairs(factionSet) do
			data.factions[#data.factions + 1] = factionID
		end
	end)

	form:AddSection(L("vendorCharacterClasses"), "CLASSES")

	data.classes = istable(data.classes) and data.classes or {}
	local classSet = {}
	for _, classID in ipairs(data.classes) do
		classSet[classID] = true
	end

	UI().ChipCloud(form, L("vendorNothingSelectedNoClassRestriction"), ClassIDs(), classSet, function(id, state)
		classSet[id] = state or nil

		data.classes = {}
		for classID in pairs(classSet) do
			data.classes[#data.classes + 1] = classID
		end
	end)
end

function PANEL:BuildActionsTab()
	local GC = ix.gratua
	local form = self.form

	form:AddSection(L("vendorPosition"), "PLACEMENT")

	form:AddButton(L("vendorMoveToAimPoint"), "outline", nil, function()
		self:Action("moveHere")
	end)

	form:AddButton(L("vendorFaceMe"), "outline", nil, function()
		self:Action("faceMe")
	end)

	form:AddSection(L("eventDangerZone"), "DANGER")

	form:AddButton(L("vendorDeleteVendor"), "outline", GC.colors.red, function()
		ED().Confirm(L("vendorDeleteThisVendorPermanently"), function()
			self:Action("delete")
			self:Remove()
		end)
	end)
end

function PANEL:BuildSpawnPointForm()
	local GC = ix.gratua
	local form = self.form
	local data = self.data

	form:AddSection(L("vendorVendorPoint"), "SPAWN POINT")

	local types = {""}
	for _, typeID in ipairs(data.types or {}) do
		types[#types + 1] = typeID
	end

	form:AddPicker(L("vendorVendorType"), data.typeID, types, function(v)
		data.typeID = v
	end)
	form:AddNote(function()
		return L("vendorThePointCreatesANew")
	end)

	form:AddToggle(L("vendorRespawnAfterDeath"), data.bRespawn != false, function(st)
		data.bRespawn = st
	end)

	form:AddNumber(L("vendorRespawnDelaySec"), data.respawnDelay or 60, {
		min = 0,
		max = 86400,
		unbounded = true,
		format = "duration",
		onSet = function(v) data.respawnDelay = v or 60 end
	})
	form:AddNumber(L("vendorCheckRadius"), data.radius or 512, {
		min = 64,
		max = 4096,
		onSet = function(v) data.radius = v or 512 end
	})

	form:AddSection(L("dlggActions"), "ACTIONS")

	form:AddButton(L("vendorMoveToAimPoint"), "outline", nil, function()
		self:Action("moveHere")
	end)

	form:AddButton(L("vendorDeletePoint"), "outline", GC.colors.red, function()
		ED().Confirm(L("vendorDeleteThisVendorPoint"), function()
			self:Action("delete")
			self:Remove()
		end)
	end)
end

function PANEL:PaintOver(w, h)
	ix.gratua.DrawEditorChrome(self, w, h)
end

vgui.Register("ixVendorEditor", PANEL, "EditablePanel")
