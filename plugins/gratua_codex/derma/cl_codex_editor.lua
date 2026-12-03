local GC = ix.gratua

local function IconButton(parent, w, h, paint, onClick)
	local b = parent:Add("EditablePanel")
	b:SetSize(w, h)
	b:SetMouseInputEnabled(true)
	b:SetCursor("hand")
	b.Paint = paint
	b.OnCursorEntered = function() GC.PlayHover() end
	b.OnMousePressed = function(self)
		GC.PlayPress()
		if (onClick) then
			onClick(self)
		end
	end
	return b
end

local ENTRY_INSET = 28

local CXENTRY = {}

function CXENTRY:Init()
	self.BaseClass.Init(self)
	self:SetTextInsetRef(ENTRY_INSET)
	self:SetNotchRef(10)
	self:SetNotchCorners("tr")
end

vgui.Register("ixCodexEntry", CXENTRY, "ixGratuaEntry")

local function InsetEntry(parent)
	return parent:Add("ixCodexEntry")
end

local STRIP = {}

function STRIP:Init()
	self:SetMouseInputEnabled(true)
	self.offset = 0
	self.gapRef = 6
	self.stepRef = 60
end

function STRIP:ContentWide()
	local gap = GC.Scale(self.gapRef)
	local total = 0
	for _, child in ipairs(self:GetChildren()) do
		total = total + child:GetWide() + gap
	end
	return math.max(0, total - gap)
end

function STRIP:MaxOffset()
	return math.max(0, self:ContentWide() - self:GetWide())
end

function STRIP:PerformLayout(w, h)
	self.offset = math.Clamp(self.offset or 0, 0, self:MaxOffset())
	local gap = GC.Scale(self.gapRef)
	local x = -self.offset
	for _, child in ipairs(self:GetChildren()) do
		child:SetPos(x, math.floor((h - child:GetTall()) * 0.5))
		x = x + child:GetWide() + gap
	end
end

function STRIP:OnMouseWheeled(delta)
	if (self:MaxOffset() <= 0) then return false end
	self.offset = math.Clamp(self.offset - delta * GC.Scale(self.stepRef), 0, self:MaxOffset())
	self:InvalidateLayout()
	return true
end

function STRIP:PaintOver(w, h)
	local maxOff = self:MaxOffset()
	if (maxOff <= 0) then return end
	local gripW = math.max(GC.Scale(24), (w / self:ContentWide()) * w)
	local gx = (self.offset / maxOff) * (w - gripW)
	surface.SetDrawColor(GC.WithAlpha(GC.colors.red, 160))
	surface.DrawRect(gx, h - math.max(1, GC.Scale(2)), gripW, math.max(1, GC.Scale(2)))
end

vgui.Register("ixCodexStrip", STRIP, "EditablePanel")

local FORM = {}

function FORM:AddCustomRow(tallRef)
	local row = self.scroll:Add("EditablePanel")
	row:Dock(TOP)
	GC.DockMargin(row, 14, 4, 14, 6)
	if (tallRef) then
		row:SetTall(GC.Scale(tallRef))
	end
	return row
end

function FORM:AddLabelledRow(caption, tallRef)
	local row = self:AddCustomRow(tallRef or 70)
	row.Paint = function(_, w)
		local f = GC.GetFont("cond", 18)
		GC.DrawText(
			GC.editor.Ellipsize(caption, f, w - GC.Scale(4)),
			f,
			0,
			GC.Scale(6),
			GC.colors.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
	end
	return row
end

function FORM:ScrollTo(panel)
	if (IsValid(self.scroll) and IsValid(panel)) then
		self.scroll:ScrollToChild(panel)
	end
end

vgui.Register("ixCodexForm", FORM, "ixGratuaForm")

local editorCount = 0

local PANEL = {}

function PANEL:Init()
	editorCount = editorCount + 1
	self._timerKey = "ixCodexEditorPreview_"..editorCount

	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)

	GC.DockPadding(self, 40, 26, 40, 26)

	self.defs = {}
	self.categories = {}
	self.factions = {}
	self.dirty = {}
	self.pending = {}
	self.revisions = {}
	self.saveSequence = 0
	self.curId = nil
	self._uid = 0
	self.audience = {mode = "all"}

	self.cmdbar = self:Add("EditablePanel")
	self.cmdbar:Dock(TOP)
	self.cmdbar:SetTall(GC.Scale(74))
	GC.DockPadding(self.cmdbar, 20, 0, 20, 0)
	self.cmdbar.Paint = function(_, w, h)
		GC.DrawHeaderBand(0, 0, w, h, "red", {
			border = GC.colors.red,
			borderT = math.max(1, GC.Scale(3)),
			outline = true,
			notch = GC.Notch(GC.Scale(18), "tltr")
		})
	end
	self:BuildCommandBar()

	self:BuildLeft()
	self:BuildRight()
	self:BuildCenter()
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(GC.WithAlpha(GC.colors.ink, 240))
	surface.DrawRect(0, 0, w, h)
end

function PANEL:BuildCommandBar()
	local bar = self.cmdbar

	local title = bar:Add("EditablePanel")
	title:Dock(LEFT)
	title:SetWide(GC.Scale(270))
	title.Paint = function(_, w, h)
		GC.DrawGlowText(
			L("codexTitle"),
			GC.GetFont("disp", 30),
			GC.GetFont("disp", 30, 5),
			0,
			h * 0.5 - GC.Scale(11),
			GC.colors.red,
			GC.colors.redGlow,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
		GC.DrawAurText(
			"CODEX · ENTRY EDITOR",
			GC.GetFont("aur", 11),
			0,
			h * 0.5 + GC.Scale(15),
			GC.WithAlpha(GC.colors.redMid, 200),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
	end
	self.titlePanel = title

	local info = bar:Add("EditablePanel")
	info:Dock(LEFT)
	info:SetWide(GC.Scale(430))
	GC.DockMargin(info, 22, 0, 0, 0)
	info.Paint = function(_, w, h)
		local nm = self.curId and self.defs[self.curId]
		if (!nm) then return end

		surface.SetDrawColor(GC.colors.redLine)
		surface.DrawRect(0, h * 0.26, math.max(1, GC.Scale(2)), h * 0.48)

		local tx = GC.Scale(18)
		local name = GC.editor.Ellipsize(tostring(nm.title or "—"):utf8upper(), GC.GetFont("disp", 24), w - tx - GC.Scale(12))
		GC.DrawText(name, GC.GetFont("disp", 24), tx, h * 0.5 - GC.Scale(10), GC.colors.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		local draft = nm.status == "draft"
		GC.DrawText(
			draft and L("codexDraft") or "LIVE",
			GC.GetFont("label", 13),
			tx,
			h * 0.5 + GC.Scale(13),
			draft and GC.colors.amber or GC.colors.green,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	local close = bar:Add("ixGratuaButton")
	close:Dock(RIGHT)
	GC.DockMargin(close, 8, 16, 0, 16)
	close:SetAccent(GC.colors.red)
	close:SetActiveText(L("codexClose"))
	close:SizeToContents()
	close.DoClick = function() self:TryClose() end

	local publish = bar:Add("ixGratuaButton")
	publish:Dock(RIGHT)
	GC.DockMargin(publish, 8, 16, 0, 16)
	publish:SetButtonStyle("solid")
	publish:SetActiveText(L("codexPublish"))
	publish:SizeToContents()
	publish.DoClick = function() self:Save(true) end

	local save = bar:Add("ixGratuaButton")
	save:Dock(RIGHT)
	GC.DockMargin(save, 8, 16, 0, 16)
	save:SetAccent(GC.colors.green)
	save:SetActiveText(L("codexSave"))
	save:SizeToContents()
	save.DoClick = function() self:Save(false) end

	local ind = bar:Add("EditablePanel")
	ind:Dock(RIGHT)
	ind:SetWide(GC.Scale(220))
	ind.Paint = function(_, w, h)
		local txt = self.saveText or L("codexSavedDraft")
		local col = self.dirty[self.curId] and GC.colors.amber or GC.colors.green
		local d = GC.Scale(8)
		GC.DrawGlowCircle(GC.Scale(6), h * 0.5, d, GC.WithAlpha(col, 90), GC.Scale(8))
		draw.NoTexture()
		surface.SetDrawColor(col)
		surface.DrawTexturedRectRotated(GC.Scale(6), h * 0.5, d, d, 45)
		GC.DrawText(txt, GC.GetFont("cond", 14), GC.Scale(16), h * 0.5, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end
end

function PANEL:BuildLeft()
	local col = self:Add("EditablePanel")
	col:Dock(LEFT)
	col:SetWide(GC.Scale(362))
	col.Paint = function(_, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {})
		surface.SetDrawColor(GC.colors.red)
		surface.DrawRect(w - math.max(1, GC.Scale(3)), 0, math.max(1, GC.Scale(3)), h)
	end

	local head = col:Add("EditablePanel")
	head:Dock(TOP)
	head:SetTall(GC.Scale(54))
	head.Paint = function(_, w, h)
		GC.DrawHeaderBand(0, 0, w, h, "red", {border = GC.colors.red, borderT = math.max(1, GC.Scale(2))})
		GC.DrawText(
			L("codexArchive"),
			GC.GetFont("disp", 25),
			GC.Scale(22),
			h * 0.5,
			GC.colors.red,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
		GC.DrawText(
			self._archCount or "",
			GC.GetFont("cond", 12),
			w - GC.Scale(22),
			h * 0.5,
			GC.colors.txFaint,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	end

	local foot = col:Add("EditablePanel")
	foot:Dock(BOTTOM)
	foot:SetTall(GC.Scale(58))
	GC.DockPadding(foot, 16, 10, 16, 10)
	foot.Paint = function(_, w)
		surface.SetDrawColor(GC.colors.redLine)
		surface.DrawRect(0, 0, w, math.max(1, GC.Scale(2)))
	end

	local newEntry = foot:Add("ixGratuaButton")
	newEntry:Dock(LEFT)
	newEntry:SetWide(GC.Scale(150))
	newEntry:SetActiveText(L("codexNewEntry"))
	newEntry.DoClick = function() self:NewEntry() end

	local newCat = foot:Add("ixGratuaButton")
	newCat:Dock(RIGHT)
	newCat:SetWide(GC.Scale(150))
	newCat:SetAccent(GC.colors.cyan)
	newCat:SetActiveText(L("codexNewCategory"))
	newCat.DoClick = function() self:NewCategory() end

	self.archive = col:Add("ixGratuaScroll")
	self.archive:Dock(FILL)
end

function PANEL:RebuildArchive()
	local list = self.archive
	list:Clear()

	local byCat = {}
	local total = 0
	for id, e in pairs(self.defs) do
		local c = e.category or "misc"
		byCat[c] = byCat[c] or {}
		byCat[c][#byCat[c] + 1] = e
		total = total + 1
	end
	self._archCount = total.." "..L("codexEntriesWord")

	for _, cat in ipairs(self:OrderedCategories()) do
		local entries = byCat[cat.id]
		if (entries) then
			table.sort(entries, function(a, b) return tostring(a.title or "") < tostring(b.title or "") end)

			local catRow = list:Add("EditablePanel")
			catRow:Dock(TOP)
			catRow:SetTall(GC.Scale(34))
			GC.DockMargin(catRow, 0, 8, 0, 0)
			catRow.Paint = function(_, w, h)
				GC.DrawText(
					(cat.name or cat.id):utf8upper(),
					GC.GetFont("label", 15),
					GC.Scale(22),
					h * 0.5,
					GC.colors.txDim,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_CENTER
				)
				GC.DrawText(
					tostring(#entries),
					GC.GetFont("cond", 12),
					w - GC.Scale(22),
					h * 0.5,
					GC.colors.txFaint,
					TEXT_ALIGN_RIGHT,
					TEXT_ALIGN_CENTER
				)
			end

			for _, e in ipairs(entries) do
				self:AddArchiveRow(e)
			end
		end
	end
end

function PANEL:AddArchiveRow(e)
	local row = self.archive:Add("EditablePanel")
	row:Dock(TOP)
	row:SetTall(GC.Scale(44))
	row:SetMouseInputEnabled(true)
	row:SetCursor("hand")
	row._g = 0
	row.Paint = function(self2, w, h)
		local on = e.id == self.curId
		local acc = GC.Accent(e.accent or "red")
		self2._g = GC.Approach(self2._g, (self2:IsHovered() or on) and 1 or 0)

		if (on) then
			surface.SetDrawColor(acc.ghost)
			surface.DrawRect(0, 0, w, h)

			surface.SetDrawColor(acc.main)
			surface.DrawRect(0, 0, math.max(1, GC.Scale(3)), h)
		elseif (self2._g > 0.01) then
			surface.SetDrawColor(GC.WithAlpha(acc.main, math.floor(14 * self2._g)))
			surface.DrawRect(0, 0, w, h)
		end

		local d = GC.Scale(5)
		local dotX = GC.Scale(16)
		GC.DrawPoly({
			{x = dotX, y = h * 0.5 - d, u = 0, v = 0}, {x = dotX + d, y = h * 0.5, u = 0, v = 0},
			{x = dotX, y = h * 0.5 + d, u = 0, v = 0}, {x = dotX - d, y = h * 0.5, u = 0, v = 0}
		}, acc.main)

		local tx = GC.Scale(32)
		local textMax = w - tx - GC.Scale(50)
		GC.DrawText(
			GC.editor.Ellipsize(tostring(e.title or "—"):utf8upper(), GC.GetFont("disp", 19), textMax),
			GC.GetFont("disp", 19),
			tx,
			h * 0.5 - GC.Scale(9),
			on and GC.colors.redHot or GC.colors.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		local meta = tostring(e.tag or "").." · "..tostring(#(e.blocks or {})).." "..L("codexBlocksWord")
		GC.DrawText(
			GC.editor.Ellipsize(meta:utf8upper(), GC.GetFont("cond", 11), textMax),
			GC.GetFont("cond", 11),
			tx,
			h * 0.5 + GC.Scale(9),
			GC.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)

		local draft = e.status == "draft"
		GC.DrawText(
			draft and L("codexDraftShort") or "LIVE",
			GC.GetFont("cond", 10),
			w - GC.Scale(12),
			h * 0.5,
			draft and GC.colors.amber or GC.colors.green,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	end
	row.OnCursorEntered = function() GC.PlayHover() end
	row.OnMousePressed = function()
		GC.PlayPress()
		self:LoadEntry(e.id)
	end
end

function PANEL:BuildCenter()
	local center = self:Add("EditablePanel")
	center:Dock(FILL)
	center.Paint = function(_, w, h)
		surface.SetDrawColor(GC.colors.bg)
		surface.DrawRect(0, 0, w, h)
	end

	local palette = center:Add("EditablePanel")
	palette:Dock(BOTTOM)
	palette:SetTall(GC.Scale(60))
	GC.DockPadding(palette, 30, 11, 30, 11)
	palette.Paint = function(_, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {})
		surface.SetDrawColor(GC.colors.red)
		surface.DrawRect(0, 0, w, math.max(1, GC.Scale(3)))
	end

	local lbl = palette:Add("EditablePanel")
	lbl:Dock(LEFT)
	lbl:SetWide(GC.Scale(96))
	lbl.Paint = function(_, w, h)
		local d = GC.Scale(9)
		draw.NoTexture()
		surface.SetDrawColor(GC.colors.red)
		surface.DrawTexturedRectRotated(GC.Scale(7), h * 0.5, d, d, 45)
		GC.DrawText(
			L("codexAdd"),
			GC.GetFont("label", 12),
			GC.Scale(18),
			h * 0.5,
			GC.colors.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	for _, blockType in ipairs(ix.codex.blockOrder) do
		local def = ix.codex.BlockType(blockType)
		local accent = GC.Accent(def.accent).main
		local add = palette:Add("EditablePanel")
		add:Dock(LEFT)
		GC.DockMargin(add, 0, 4, 8, 4)
		add:SetMouseInputEnabled(true)
		add:SetCursor("hand")
		add._g = 0
		add.Paint = function(self2, w, h)
			self2._g = GC.Approach(self2._g, self2:IsHovered() and 1 or 0)
			GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(accent, 12 + 26 * self2._g), GC.Notch(GC.Scale(8), "tr bl"))
			GC.DrawDashedRect(0, 0, w, h, GC.WithAlpha(accent, 110 + 100 * self2._g), math.max(1, GC.Scale(2)))
			GC.DrawText("+ "..def.ru, GC.GetFont("label", 13), w * 0.5, h * 0.5, accent, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
		add.OnCursorEntered = function() GC.PlayHover() end
		surface.SetFont(GC.GetFont("label", 13))
		add:SetWide(surface.GetTextSize("+ "..def.ru) + GC.Scale(26))
		add.OnMousePressed = function()
			GC.PlayPress()
			self:AddBlock(blockType)
		end
	end

	self.composer = center:Add("ixCodexForm")
	self.composer:Dock(FILL)
	GC.DockMargin(self.composer, 20, 4, 20, 0)
	self.composer.OnChanged = function()
		self:MarkDirty()
		self:QueuePreview()
		self:SyncChrome()
	end
end

function PANEL:RebuildComposer()
	local form = self.composer
	if (!IsValid(form)) then return end

	local e = self.curId and self.defs[self.curId]
	form:Clear()
	self.stack = nil
	if (!e) then return end

	form:AddSection(L("codexDataLabel"), "ENTRY META")
	self:BuildCategoryRow(form, e)
	self:BuildEmblemRow(form, e)

	local accents = {}
	for _, key in ipairs(ix.codex.accentKeys) do
		accents[#accents + 1] = {value = key, color = GC.Accent(key).main, label = key:upper()}
	end
	form:AddSwatch(L("codexAccent"), accents, e.accent or "red", function(v) e.accent = v end)

	form:AddField(L("codexTitleField"), tostring(e.title or ""), {onSet = function(v) e.title = v end})
	form:AddField(L("codexSubtitleField"), tostring(e.summary or ""), {onSet = function(v) e.summary = v end})
	form:AddField(L("codexTagField"), tostring(e.tag or ""), {onSet = function(v) e.tag = v end})
	form:AddField(L("codexAurebeshField"), tostring(e.subtitle or ""), {onSet = function(v) e.subtitle = v end})

	form:AddSection(L("codexLayout"), "ARTWORK")
	form:AddField(L("codexBannerField"), tostring(e.image or ""), {onSet = function(v) e.image = v end})
	self:AddFrameNumbers(form, e, "image")
	form:AddField(L("codexEmblemImage"), tostring(e.emblemImage or ""), {onSet = function(v) e.emblemImage = v end})
	self:AddFrameNumbers(form, e, "emblem")

	form:AddSection(L("codexContent"), "CONTENT LOG")

	self.stack = form:AddCustomRow()
	GC.DockMargin(self.stack, 14, 4, 14, 20)
	self.stack.PerformLayout = function(s)
		s:SizeToChildren(false, true)
	end

	self:RebuildStack()
end

function PANEL:BuildCategoryRow(form, e)
	local row = form:AddLabelledRow(L("codexCategory"), 66)
	local strip = row:Add("ixCodexStrip")
	strip:Dock(BOTTOM)
	strip:SetTall(GC.Scale(34))

	for _, cat in ipairs(self:OrderedCategories()) do
		local chip = strip:Add("EditablePanel")
		chip:SetMouseInputEnabled(true)
		chip:SetCursor("hand")
		chip:SetTall(GC.Scale(30))
		surface.SetFont(GC.GetFont("cond", 13))
		chip:SetWide(surface.GetTextSize((cat.name or cat.id):utf8upper()) + GC.Scale(22))
		chip._g = 0
		chip.Paint = function(self2, w, h)
			local on = e.category == cat.id
			self2._g = GC.Approach(self2._g, (self2:IsHovered() or on) and 1 or 0)
			local n = GC.Notch(GC.Scale(6), "trbl")
			if (on) then
				GC.DrawNotchedRect(0, 0, w, h, GC.colors.redGhost, n)
			end
			GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(GC.colors.red, 87 + 63 * self2._g), math.max(1, GC.Scale(1)), n)
			GC.DrawText(
				(cat.name or cat.id):utf8upper(),
				GC.GetFont("cond", 13),
				w * 0.5,
				h * 0.5,
				on and GC.colors.red or (self2:IsHovered() and GC.colors.tx or GC.colors.txDim),
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)
		end
		chip.OnCursorEntered = function() GC.PlayHover() end
		chip.OnMousePressed = function()
			GC.PlayPress()
			e.category = cat.id
			self:MarkDirty()
			self:QueuePreview()
			self:RebuildArchive()
		end
	end
end

function PANEL:BuildEmblemRow(form, e)
	local row = form:AddLabelledRow(L("codexEmblem"), 68)
	local strip = row:Add("ixCodexStrip")
	strip:Dock(BOTTOM)
	strip:SetTall(GC.Scale(36))

	local esz = GC.Scale(34)
	for _, key in ipairs(ix.codex.emblems) do
		local sq = strip:Add("EditablePanel")
		sq:SetMouseInputEnabled(true)
		sq:SetCursor("hand")
		sq:SetSize(esz, esz)
		sq.Paint = function(_, w, h)
			local on = (e.emblem or "diamond") == key
			local accent = on and GC.Accent(e.accent or "red").main or GC.colors.txFaint
			if (on) then
				GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(accent, 26))
			end
			GC.DrawNotchedBorder(0, 0, w, h, on and accent or GC.colors.redLine, math.max(1, GC.Scale(1)))
			ix.codex.DrawEmblem(key, w * 0.5, h * 0.5, GC.Scale(9), accent)
		end
		sq.OnCursorEntered = function() GC.PlayHover() end
		sq.OnMousePressed = function()
			GC.PlayPress()
			e.emblem = key
			self:MarkDirty()
			self:QueuePreview()
		end
	end
end

function PANEL:AddFrameNumbers(form, e, prefix)
	form:AddNumber(L("codexImageScale"), tonumber(e[prefix.."Scale"]) or 1,
		{
			min = 0.1,
			max = 8,
			decimals = 2,
			step = 0.05,
			allowEmpty = false,
			onSet = function(v) e[prefix.."Scale"] = v end
		})
	form:AddNumber(L("codexImageX"), tonumber(e[prefix.."X"]) or 0,
		{
			min = -1.5,
			max = 1.5,
			decimals = 2,
			step = 0.02,
			allowEmpty = false,
			onSet = function(v) e[prefix.."X"] = v end
		})
	form:AddNumber(L("codexImageY"), tonumber(e[prefix.."Y"]) or 0,
		{
			min = -1.5,
			max = 1.5,
			decimals = 2,
			step = 0.02,
			allowEmpty = false,
			onSet = function(v) e[prefix.."Y"] = v end
		})
end

function PANEL:BannerControl(parent, e, key, label, min, max, decimals, default, step)
	local wrap = parent:Add("EditablePanel")
	wrap:Dock(LEFT)
	wrap:SetWide(GC.Scale(168))
	GC.DockMargin(wrap, 0, 0, 14, 0)

	local lab = wrap:Add("EditablePanel")
	lab:Dock(TOP)
	lab:SetTall(GC.Scale(18))
	lab.Paint = function(_, w, h)
		GC.DrawText(label, GC.GetFont("label", 11), 0, h * 0.5, GC.colors.txFaint, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	local slider = wrap:Add("ixGratuaNumberSlider")
	slider:Dock(FILL)
	GC.DockMargin(slider, 0, 5, 0, 0)
	slider:SetRange(min, max, decimals)
	if (step) then
		slider:SetStep(step)
	end
	slider:SetAllowEmpty(false)
	slider:SetValue(tonumber(e[key]) or default, true)
	slider.OnValueChanged = function(_, v)
		e[key] = v
		self:MarkDirty()
		self:QueuePreview()
	end

	return slider
end

function PANEL:RebuildStack()
	local e = self.curId and self.defs[self.curId]
	if (!IsValid(self.stack) or !e) then return end
	self.stack:Clear()

	for i, b in ipairs(e.blocks or {}) do
		self:BuildBlockRow(e, b, i)
	end

	self.stack:InvalidateLayout(true)
end

function PANEL:BuildBlockRow(e, b, index)
	local def = ix.codex.BlockType(b.type)
	local accent = GC.Accent(def.accent).main

	local bodyTall = GC.Scale(50)
	if (b.type == "note" or b.type == "redact") then
		bodyTall = GC.Scale(76)
	end

	if (b.type == "quote" or b.type == "link") then
		bodyTall = GC.Scale(102)
	end

	if (b.type == "image") then
		bodyTall = GC.Scale(162)
	end

	local row = self.stack:Add("EditablePanel")
	row:Dock(TOP)
	GC.DockMargin(row, 0, 0, 0, 11)
	row:SetTall(GC.Scale(40) + bodyTall)
	row.Paint = function(_, w, h)
		local hidden = !b.reveal and b.type != "redact"
		if (hidden) then
			GC.DrawSurfacePanel(0, 0, w, h, {alpha = 140, border = false})
			GC.DrawDashedRect(0, 0, w, h, GC.colors.redLine, math.max(1, GC.Scale(1)))
		else
			GC.DrawSurfacePanel(0, 0, w, h, {borderT = math.max(1, GC.Scale(1))})
		end

		surface.SetDrawColor(accent)
		surface.DrawRect(0, 0, math.max(1, GC.Scale(4)), h)
	end

	local head = row:Add("EditablePanel")
	head:Dock(TOP)
	head:SetTall(GC.Scale(34))
	GC.DockPadding(head, 22, 9, 14, 0)
	head.Paint = function(_, w, h)
		local px = GC.Scale(16)
		GC.DrawText(def.ru, GC.GetFont("label", 11), px, h * 0.5 - GC.Scale(4), accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		surface.SetFont(GC.GetFont("label", 11))
		local tw = surface.GetTextSize(def.ru)
		GC.DrawText(
			def.en,
			GC.GetFont("aur", 9),
			px + tw + GC.Scale(10),
			h * 0.5 - GC.Scale(4),
			GC.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	local rm = IconButton(head, GC.Scale(26), GC.Scale(22), function(_, w, h)
		GC.DrawNotchedBorder(0, 0, w, h, GC.colors.redLine, math.max(1, GC.Scale(1)))
		GC.DrawText("×", GC.GetFont("disp", 16), w * 0.5, h * 0.5, GC.colors.red, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end, function() self:RemoveBlock(b.id) end)
	rm:Dock(RIGHT)
	GC.DockMargin(rm, 8, 5, 0, 5)

	local reveal = IconButton(head, GC.Scale(96), GC.Scale(22), function(_, w, h)
		local on = b.reveal
		local col = on and GC.colors.green or GC.colors.txFaint
		if (on) then
			GC.DrawNotchedRect(0, 0, w, h, GC.colors.greenGhost)
		end
		GC.DrawNotchedBorder(0, 0, w, h, on and GC.colors.greenDim or GC.colors.redGhost, math.max(1, GC.Scale(1)))

		local d = GC.Scale(7)
		surface.SetDrawColor(col)
		surface.DrawRect(GC.Scale(8), h * 0.5 - d * 0.5, d, d)

		GC.DrawText(
			on and L("codexRevealed") or L("codexHidden"),
			GC.GetFont("cond", 11),
			GC.Scale(22),
			h * 0.5,
			col,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end, function() self:ToggleReveal(b.id) end)
	reveal:Dock(RIGHT)
	GC.DockMargin(reveal, 8, 5, 0, 5)

	local down = IconButton(head, GC.Scale(22), GC.Scale(22), function(_, w, h)
		GC.DrawText("▼", GC.GetFont("cond", 13), w * 0.5, h * 0.5, GC.colors.txDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end, function() self:MoveBlock(b.id, 1) end)
	down:Dock(RIGHT)
	GC.DockMargin(down, 2, 5, 0, 5)

	local up = IconButton(head, GC.Scale(22), GC.Scale(22), function(_, w, h)
		GC.DrawText("▲", GC.GetFont("cond", 13), w * 0.5, h * 0.5, GC.colors.txDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end, function() self:MoveBlock(b.id, -1) end)
	up:Dock(RIGHT)
	GC.DockMargin(up, 2, 5, 0, 5)

	local body = row:Add("EditablePanel")
	body:Dock(FILL)
	GC.DockPadding(body, 22, 7, 18, 13)
	self:BuildBlockBody(body, b)
end

function PANEL:BlockEntry(parent, b, key, placeholder, multiline, dock, wide)
	local entry = InsetEntry(parent)
	if (dock) then
		entry:Dock(dock)
		if (wide) then
			entry:SetWide(wide)
		end
	else
		entry:Dock(FILL)
	end

	if (multiline) then
		entry:SetMultiline(true)
	end
	entry:SetPlaceholderText(placeholder or "")
	entry:SetText(tostring(b[key] or ""))
	entry.OnChange = function(s)
		b[key] = s:GetValue()
		self:MarkDirty()
		self:QueuePreview()
	end
	entry.OnValueChange = entry.OnChange
	return entry
end

function PANEL:BuildBlockBody(body, b)
	if (b.type == "fact") then
		local k = self:BlockEntry(body, b, "key", L("codexKey"), false, LEFT, GC.Scale(220))
		GC.DockMargin(k, 0, 0, 10, 0)
		self:BlockEntry(body, b, "value", L("codexValue"), false, FILL)
	elseif (b.type == "quote") then
		local txt = self:BlockEntry(body, b, "text", L("codexQuoteText"), true, TOP)
		txt:SetTall(GC.Scale(44))
		txt:SetTooltip(L("codexRichHint"))
		local src = self:BlockEntry(body, b, "source", L("codexQuoteSource"), false, TOP)
		src:SetTall(GC.Scale(30))
		GC.DockMargin(src, 0, 6, 0, 0)
	elseif (b.type == "image") then
		local path = self:BlockEntry(body, b, "image", L("codexImagePath"), false, TOP)
		path:SetTall(GC.Scale(34))
		local cap = self:BlockEntry(body, b, "caption", L("codexImageCaption"), false, TOP)
		cap:SetTall(GC.Scale(34))
		GC.DockMargin(cap, 0, 6, 0, 0)
		local tform = body:Add("EditablePanel")
		tform:Dock(TOP)
		tform:SetTall(GC.Scale(54))
		GC.DockMargin(tform, 0, 8, 0, 0)
		self:BannerControl(tform, b, "imageScale", L("codexImageScale"), 0.1, 8, 2, 1, 0.05)
		self:BannerControl(tform, b, "imageX", L("codexImageX"), -1.5, 1.5, 2, 0, 0.02)
		self:BannerControl(tform, b, "imageY", L("codexImageY"), -1.5, 1.5, 2, 0, 0.02)
	elseif (b.type == "link") then
		local pick = body:Add("ixGratuaButton")
		pick:Dock(TOP)
		pick:SetTall(GC.Scale(34))
		pick:SetButtonStyle("outline")
		pick:SetAccent(GC.colors.cyan)
		local tgt = self.defs[b.target]
		pick:SetActiveText(tgt and tostring(tgt.title) or L("codexPickTarget"))
		pick.DoClick = function() self:PickLinkTarget(b, pick) end
		local lab = self:BlockEntry(body, b, "label", L("codexLinkLabel"), false, TOP)
		lab:SetTall(GC.Scale(30))
		GC.DockMargin(lab, 0, 6, 0, 0)
	elseif (b.type == "section") then
		self:BlockEntry(body, b, "text", L("codexSectionHead"), false, FILL)
	else
		local txt = self:BlockEntry(
			body,
			b,
			"text",
			b.type == "redact" and L("codexRedactText") or L("codexNoteText"),
			true,
			FILL
		)
		txt:SetTooltip(L("codexRichHint"))
	end
end

function PANEL:PickLinkTarget(b, btn)
	local items = {}
	for id, e in pairs(self.defs) do
		if (id != self.curId) then
			items[#items + 1] = {
				text = tostring(e.title or id),
				fn = function()
					b.target = id
					btn:SetActiveText(tostring(e.title or id))
					self:MarkDirty()
					self:QueuePreview()
				end
			}
		end
	end
	table.sort(items, function(a, b2) return a.text < b2.text end)
	local x, y = btn:LocalToScreen(0, btn:GetTall())
	GC.editor.Menu(x, y, items)
end

function PANEL:BuildRight()
	local col = self:Add("EditablePanel")
	col:Dock(RIGHT)
	col:SetWide(GC.Scale(648))
	col.Paint = function(_, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {})
		surface.SetDrawColor(GC.colors.red)
		surface.DrawRect(0, 0, math.max(1, GC.Scale(3)), h)
	end

	local head = col:Add("EditablePanel")
	head:Dock(TOP)
	head:SetTall(GC.Scale(50))
	head.Paint = function(_, w, h)
		GC.DrawHeaderBand(0, 0, w, h, "red", {border = GC.colors.red, borderT = math.max(1, GC.Scale(2))})
		GC.DrawText(
			L("codexPreview"),
			GC.GetFont("disp", 23),
			GC.Scale(24),
			h * 0.5,
			GC.colors.red,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
		GC.DrawText(
			L("codexPlayerView"),
			GC.GetFont("cond", 12),
			w - GC.Scale(24),
			h * 0.5,
			GC.colors.cyan,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	end

	local pub = col:Add("EditablePanel")
	pub:Dock(BOTTOM)
	pub:SetTall(GC.Scale(248))
	GC.DockPadding(pub, 24, 14, 24, 18)
	pub.Paint = function(_, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {})
		surface.SetDrawColor(GC.colors.red)
		surface.DrawRect(0, 0, w, math.max(1, GC.Scale(3)))
	end

	self.castBtn = pub:Add("ixGratuaButton")
	self.castBtn:Dock(BOTTOM)
	self.castBtn:SetTall(GC.Scale(48))
	self.castBtn:SetButtonStyle("solid")
	self.castBtn:SetTextSizeRef(24)
	self.castBtn:SetActiveText(L("codexPublish"))
	self.castBtn.DoClick = function() self:Save(true) end

	self:BuildUnlockControls(pub)

	local topRow = pub:Add("EditablePanel")
	topRow:Dock(TOP)
	topRow:SetTall(GC.Scale(58))
	GC.DockMargin(topRow, 0, 0, 0, 10)

	local revealCol = topRow:Add("EditablePanel")
	revealCol:Dock(LEFT)
	revealCol:SetWide(GC.Scale(150))
	revealCol.Paint = function(_, w, h)
		local e = self.curId and self.defs[self.curId]
		if (!e) then return end
		local shown, total = 0, #(e.blocks or {})
		for _, b in ipairs(e.blocks or {}) do
			if (ix.codex.IsBlockShown(b)) then
				shown = shown + 1
			end
		end
		GC.DrawGlowText(
			tostring(shown),
			GC.GetFont("disp", 38),
			GC.GetFont("disp", 38, 6),
			0,
			GC.Scale(2),
			GC.colors.green,
			GC.colors.greenDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		surface.SetFont(GC.GetFont("disp", 38))
		local nw = surface.GetTextSize(tostring(shown))
		GC.DrawText(
			"/"..total,
			GC.GetFont("disp", 22),
			nw + GC.Scale(4),
			GC.Scale(14),
			GC.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		GC.DrawText(
			L("codexRevealedWord"),
			GC.GetFont("label", 11),
			0,
			GC.Scale(46),
			GC.colors.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
	end

	self.audRow = topRow:Add("EditablePanel")
	self.audRow:Dock(FILL)
	self:BuildAudienceChips()

	local screen = col:Add("EditablePanel")
	screen:Dock(FILL)
	GC.DockMargin(screen, 22, 16, 22, 10)
	GC.DockPadding(screen, 20, 16, 14, 16)
	screen.Paint = function(_, w, h)
		surface.SetDrawColor(GC.colors.bg)
		surface.DrawRect(0, 0, w, h)
		GC.DrawGradient(0, 0, w, h * 0.5, GC.WithAlpha(GC.colors.red, 8))
		GC.DrawNotchedBorder(0, 0, w, h, GC.colors.redLine, math.max(1, GC.Scale(2)))
	end
	screen.PaintOver = function(_, w, h)
		GC.DrawNotchedScanlinesOpts(0, 0, w, h, false, {
			color = GC.WithAlpha(GC.colors.ink, 80),
			gap = GC.Scale(4),
			sweepColor = GC.WithAlpha(GC.colors.red, 10)
		})
		GC.DrawInsetGlow(0, 0, w, h, GC.WithAlpha(GC.colors.ink, 140), GC.Scale(26))
		GC.DrawBrackets(0, 0, w, h, GC.Scale(20), math.max(1, GC.Scale(2)), GC.colors.red, "all", GC.Scale(6))
	end
	self.preview = screen:Add("ixGratuaScroll")
	self.preview:Dock(FILL)
end

function PANEL:BuildUnlockControls(parent)
	local controls = parent:Add("EditablePanel")
	controls:Dock(BOTTOM)
	controls:SetTall(GC.Scale(76))
	GC.DockMargin(controls, 0, 0, 0, 10)

	self.unlockPlayerBtn = controls:Add("ixGratuaButton")
	self.unlockPlayerBtn:Dock(TOP)
	self.unlockPlayerBtn:SetTall(GC.Scale(32))
	self.unlockPlayerBtn:SetAccent(GC.colors.cyan)
	self.unlockPlayerBtn:SetActiveText(L("codexUnlockPlayer"))
	self.unlockPlayerBtn.DoClick = function() self:PickUnlockPlayer() end

	local radiusRow = controls:Add("EditablePanel")
	radiusRow:Dock(BOTTOM)
	radiusRow:SetTall(GC.Scale(36))

	self.unlockRadius = radiusRow:Add("ixGratuaNumberSlider")
	self.unlockRadius:Dock(LEFT)
	self.unlockRadius:SetWide(GC.Scale(240))
	self.unlockRadius:SetRange(1, ix.codex.MAX_UNLOCK_RADIUS, 0)
	self.unlockRadius:SetStep(1)
	self.unlockRadius:SetAllowEmpty(false)
	self.unlockRadius:SetValue(ix.codex.DEFAULT_UNLOCK_RADIUS, true)
	self.unlockRadius:SetTooltip(L("codexUnlockRadiusHint"))

	self.unlockRadiusBtn = radiusRow:Add("ixGratuaButton")
	self.unlockRadiusBtn:Dock(FILL)
	GC.DockMargin(self.unlockRadiusBtn, 12, 0, 0, 0)
	self.unlockRadiusBtn:SetAccent(GC.colors.cyan)
	self.unlockRadiusBtn:SetActiveText(L("codexUnlockRadius"))
	self.unlockRadiusBtn.DoClick = function()
		self:Unlock("radius", self.unlockRadius:GetValue())
	end
end

function PANEL:BuildAudienceChips()
	self.audRow:Clear()

	local strip = self.audRow:Add("ixCodexStrip")
	strip:Dock(TOP)
	strip:SetTall(GC.Scale(32))
	GC.DockMargin(strip, 0, 13, 0, 0)

	local choices = {
		{mode = "all", label = L("codexAudAll"), tooltip = L("codexAudAllHint")},
		{mode = "manual", label = L("codexAudManual")}
	}
	for _, f in ipairs(self.factions) do
		choices[#choices + 1] = {mode = "faction", faction = f.index, label = L(f.name)}
	end

	for _, ch in ipairs(choices) do
		local chip = strip:Add("EditablePanel")
		chip:SetMouseInputEnabled(true)
		chip:SetCursor("hand")
		if (ch.tooltip) then
			chip:SetTooltip(ch.tooltip)
		end
		chip:SetTall(GC.Scale(32))
		surface.SetFont(GC.GetFont("cond", 12))
		chip:SetWide(surface.GetTextSize(tostring(ch.label):utf8upper()) + GC.Scale(22))
		chip._g = 0
		chip.Paint = function(self2, w, h)
			local e = self.curId and self.defs[self.curId]
			local aud = (e and e.audience) or {mode = "all"}
			local on = aud.mode == ch.mode and (ch.mode != "faction" or aud.faction == ch.faction)
			self2._g = GC.Approach(self2._g, (self2:IsHovered() or on) and 1 or 0)
			local n = GC.Notch(GC.Scale(6), "trbl")
			if (on) then
				GC.DrawNotchedRect(0, 0, w, h, GC.colors.cyanGhost, n)
			end
			GC.DrawNotchedBorder(
				0,
				0,
				w,
				h,
				on and GC.colors.cyanDim or GC.WithAlpha(GC.colors.redLine, 87 + 60 * self2._g),
				math.max(1, GC.Scale(1)),
				n
			)
			GC.DrawText(
				tostring(ch.label):utf8upper(),
				GC.GetFont("cond", 12),
				w * 0.5,
				h * 0.5,
				on and GC.colors.cyan or (self2:IsHovered() and GC.colors.tx or GC.colors.txDim),
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)
		end
		chip.OnCursorEntered = function() GC.PlayHover() end
		chip.OnMousePressed = function()
			GC.PlayPress()
			local e = self.curId and self.defs[self.curId]
			if (e) then
				e.audience = {mode = ch.mode, faction = ch.faction}
				self:MarkDirty()
				self:SyncChrome()
			end
		end
	end
end

function PANEL:RefreshPreview()
	if (!IsValid(self.preview)) then return end
	self.preview:Clear()
	local e = self.curId and self.defs[self.curId]
	if (!e) then return end

	ix.codex.BuildReader(self.preview, e, {dock = true})
	for _, child in ipairs(self.preview:GetCanvas():GetChildren()) do
		child.DoOpen = function(_, target)
			if (target and target.id and self.defs[target.id]) then
				self:LoadEntry(target.id)
			end
		end
	end
end

function PANEL:QueuePreview()
	timer.Create(self._timerKey, 0.12, 1, function()
		if (IsValid(self)) then
			self:RefreshPreview()
		end
	end)
end

function PANEL:SyncChrome()
	if (IsValid(self.castBtn)) then
		self.castBtn:SetActiveText(L("codexPublish"))
	end
end

function PANEL:Unlock(mode, value)
	local e = self.curId and self.defs[self.curId]
	if (!e) then return end

	if (self.dirty[self.curId] or self.pending[self.curId]) then
		self.saveText = L("codexSaveFirst")

		return
	end

	if (e.status == "draft") then
		self.saveText = L("codexPublishFirst")

		return
	end

	netstream.Start("ixCodexUnlock", self.curId, mode, value)
end

function PANEL:PickUnlockPlayer()
	local items = {}

	for _, client in ipairs(player.GetAll()) do
		local character = client:GetCharacter()
		if (!character) then continue end

		items[#items + 1] = {
			text = character:GetName(),
			sub = client:Name(),
			fn = function()
				if (IsValid(self)) then
					self:Unlock("player", client)
				end
			end
		}
	end

	if (#items == 0) then
		self.saveText = L("codexTargetUnavailable")

		return
	end

	table.sort(items, function(a, b) return a.text < b.text end)
	local x, y = self.unlockPlayerBtn:LocalToScreen(0, self.unlockPlayerBtn:GetTall())
	GC.editor.Menu(x, y, items)
end

function PANEL:MarkDirty()
	if (self.curId) then
		self.dirty[self.curId] = true
		self.revisions[self.curId] = (self.revisions[self.curId] or 0) + 1
	end

	self.saveText = L("codexUnsaved")
end

function PANEL:NextBlockID()
	self._uid = self._uid + 1
	return "ub"..self._uid
end

function PANEL:AddBlock(blockType)
	local e = self.curId and self.defs[self.curId]
	if (!e) then return end
	e.blocks = e.blocks or {}
	local b = ix.codex.NewBlock(blockType)
	b.id = self:NextBlockID()
	e.blocks[#e.blocks + 1] = b
	self:MarkDirty()
	self:RebuildStack()
	self:RefreshPreview()
	if (IsValid(self.composer)) then
		self.composer:GetCanvas():InvalidateLayout(true)
		timer.Simple(0, function()
			if (IsValid(self.composer) and IsValid(self.stack)) then
				self.composer:ScrollTo(self.stack)
			end
		end)
	end
end

function PANEL:RemoveBlock(id)
	local e = self.curId and self.defs[self.curId]
	if (!e) then return end
	for i, b in ipairs(e.blocks or {}) do
		if (b.id == id) then
			table.remove(e.blocks, i)
			break
		end
	end

	self:MarkDirty()
	self:RebuildStack()
	self:RefreshPreview()
end

function PANEL:MoveBlock(id, dir)
	local e = self.curId and self.defs[self.curId]
	if (!e) then return end
	local blocks = e.blocks or {}
	for i, b in ipairs(blocks) do
		if (b.id == id) then
			local j = i + dir
			if (j >= 1 and j <= #blocks) then
				blocks[i], blocks[j] = blocks[j], blocks[i]
				self:MarkDirty()
				self:RebuildStack()
				self:RefreshPreview()
			end
			break
		end
	end
end

function PANEL:ToggleReveal(id)
	local e = self.curId and self.defs[self.curId]
	if (!e) then return end

	for _, b in ipairs(e.blocks or {}) do
		if (b.id == id) then
			b.reveal = !b.reveal
			break
		end
	end

	self:MarkDirty()
	self:RebuildStack()
	self:RefreshPreview()
end

function PANEL:NewEntry()
	self._uid = self._uid + 1
	local id = "codex_new_"..self._uid
	self.defs[id] = {
		id = id,
		category = (self.curId and self.defs[self.curId] and self.defs[self.curId].category) or "lore",
		title = L("codexNewEntryTitle"),
		summary = "",
		subtitle = "NEW ENTRY",
		tag = L("codexNewTag"),
		emblem = "diamond",
		accent = "red",
		status = "draft",
		audience = {mode = "all"},
		blocks = {{id = self:NextBlockID(), type = "note", reveal = true, text = ""}}
	}
	self.dirty[id] = true
	self:LoadEntry(id)
end

function PANEL:NewCategory()
	GC.editor.Prompt(L("codexNewCategory"), "", function(name)
		name = string.Trim(name or "")
		if (name == "") then return end
		local id = "cat_"..ix.gratua.Codeify(name, 12, "cat"):lower()
		self.categories[#self.categories + 1] = {id = id, name = name, order = 50 + #self.categories}
		self:RebuildArchive()
		self:RebuildComposer()
	end)
end

function PANEL:OrderedCategories()
	local seen, out = {}, {}
	for _, c in ipairs(self.categories) do
		if (!seen[c.id]) then
			seen[c.id] = true
			out[#out + 1] = c
		end
	end
	for _, e in pairs(self.defs) do
		local cid = e.category or "misc"
		if (!seen[cid]) then
			seen[cid] = true
			out[#out + 1] = {id = cid, name = cid, order = 999}
		end
	end
	table.sort(out, function(a, b)
		if ((a.order or 999) == (b.order or 999)) then return tostring(a.id) < tostring(b.id) end
		return (a.order or 999) < (b.order or 999)
	end)
	return out
end

function PANEL:SetData(payload)
	payload = istable(payload) and payload or {}
	self.pending = {}
	self.dirty = {}
	self.revisions = {}
	self.defs = istable(payload.entries) and payload.entries or {}
	self.categories = istable(payload.categories) and payload.categories or {}
	self.factions = istable(payload.factions) and payload.factions or {}

	for id, e in pairs(self.defs) do
		e.id = id
		if (!istable(e.blocks)) then
			ix.codex.EnsureBlocks(e)
		end
		for _, b in ipairs(e.blocks) do
			b.id = b.id or self:NextBlockID()
		end
	end

	self:BuildAudienceChips()

	local first
	for _, e in SortedPairs(self.defs) do
		first = e.id
		break
	end

	if (first) then
		self:LoadEntry(first)
	else
		self:RebuildArchive()
	end
end

function PANEL:LoadEntry(id)
	if (!self.defs[id]) then return end
	self.curId = id
	if (self.dirty[id]) then
		self.saveText = L("codexSaving")
	else
		self.saveText = (self.defs[id].status == "live") and L("codexPublished") or L("codexSavedDraft")
	end
	self:RebuildArchive()
	self:RebuildComposer()
	self:RefreshPreview()
	self:SyncChrome()
end

function PANEL:Save(bAnnounce, id)
	id = id or self.curId
	local e = id and self.defs[id]
	if (!e) then return end

	local pending = self.pending[id]
	if (pending) then
		pending.saveAgain = pending.saveAgain == true or bAnnounce == true

		return
	end

	self.saveSequence = self.saveSequence + 1
	local token = self._timerKey.."_"..self.saveSequence
	self.pending[id] = {token = token, revision = self.revisions[id] or 0}
	if (self.curId == id) then
		self.saveText = L("codexSaving")
	end

	netstream.Start("ixCodexEditorSave", id, table.Copy(e), bAnnounce == true, token)
end

function PANEL:ConfirmSave(id, data, token)
	local pending = self.pending[id]
	if (!pending or pending.token != token or !self.defs[id]) then return end

	self.pending[id] = nil

	if (!istable(data)) then
		self.dirty[id] = true
		if (self.curId == id) then
			self.saveText = L("codexSaveFailed")
		end

		return
	end

	self.defs[id].status = data.status

	if (pending.saveAgain != nil) then
		self:Save(pending.saveAgain, id)

		return
	end

	if ((self.revisions[id] or 0) != pending.revision) then
		if (self.curId == id) then
			self.saveText = L("codexUnsaved")
		end

		return
	end

	self.defs[id] = data
	self.dirty[id] = nil

	if (self.curId == id) then
		self:LoadEntry(id)
	else
		self:RebuildArchive()
	end
end

function PANEL:TryClose()
	local anyDirty = next(self.dirty) != nil
	if (!anyDirty) then
		self:Remove()

		return
	end

	GC.editor.Confirm(L("codexUnsavedClose"), function()
		if (IsValid(self)) then
			self:Remove()
		end
	end)
end

function PANEL:OnKeyCodePressed(key)
	if (key == KEY_ESCAPE) then
		self:TryClose()

		return true
	end
end

function PANEL:OnRemove()
	timer.Remove(self._timerKey)
end

PANEL.curMul = 0
PANEL.wishMul = 3
PANEL.nextVarChange = 0

PANEL.vhsX = 0.001
PANEL.vhsY = 0.001
PANEL.videoGlitch = 0.005

function PANEL:PaintOver(w, h)
	local GC = ix.gratua
	local factor = (self:GetAlpha() / 255)

	render.DrawMercChromaticAberration(0.02 * factor, true)
	render.DrawMercVHS1(self.vhsX * factor, self.vhsY * factor)

	if (GC.DrawNotchedScanlinesOpts) then
		GC.DrawNotchedScanlinesOpts(0, 0, w, h, false, {
			color = Color(22, 21, 21, 100),
			gap = GC.Scale(4),
			sweepColor = GC.WithAlpha(GC.Accent("red").main, 2)
		})
	end

	if (self.nextVarChange < CurTime()) then
		self.wishMul = math.random(1, 3)
		self.nextVarChange = CurTime() + 0.2
	end

	self.curMul = GC.Approach(self.curMul, self.wishMul, 3)

	DrawBloom(0.65, self.curMul * factor, self.curMul * factor, self.curMul * factor, self.curMul * factor, 1, 1, 1, 1)

	render.DrawMercFilmGrain(3, 2, 0.075 * factor, 0, 0.7)
end

vgui.Register("ixCodexEditor", PANEL, "EditablePanel")

netstream.Hook("ixCodexEditorSaved", function(id, data, token)
	local editor = ix.gui.codexEditor
	if (IsValid(editor) and isstring(id)) then
		editor:ConfirmSave(id, data, token)
	end
end)

netstream.Hook("ixCodexEditorOpen", function(payload)
	local editor = ix.gui.codexEditor
	if (!IsValid(editor)) then
		editor = vgui.Create("ixCodexEditor")
		ix.gui.codexEditor = editor
	end

	editor:SetData(payload or {})
	editor:MakePopup()
end)
