ix.vendor = ix.vendor or {}
ix.vendor.ui = ix.vendor.ui or {}

ix.vendor.ui.PAD = 12
ix.vendor.ui.CAPTION_H = 20
ix.vendor.ui.CELL_H = 48
ix.vendor.ui.CELL_GAP = 8
ix.vendor.ui.ROW_TALL = 120
ix.vendor.ui.ROW_SHORT = 64

ix.vendor.ui.T = {
	CAPTION = 12,
	SMALL = 14,
	BASE = 16,
	LABEL = 18,
	HEADING = 24,
	TITLE = 30
}

function ix.vendor.ui.CommandBar(parent, title, aur)
	local GC = ix.gratua

	local bar = parent:Add("EditablePanel")
	bar:Dock(TOP)
	bar:SetTall(GC.Scale(74))
	GC.DockPadding(bar, 20, 0, 20, 0)

	bar.Paint = function(_, w, h)
		GC.DrawHeaderBand(0, 0, w, h, "red", {
			border = GC.colors.red,
			borderT = math.max(1, GC.Scale(3)),
			outline = true,
			notch = GC.Notch(GC.Scale(18), "tltr")
		})
	end

	local titlePanel = bar:Add("EditablePanel")
	titlePanel:Dock(LEFT)
	titlePanel:SetWide(GC.Scale(320))
	titlePanel.Paint = function(_, w, h)
		GC.DrawGlowText(
			title,
			GC.GetFont("disp", ix.vendor.ui.T.TITLE),
			GC.GetFont("disp", ix.vendor.ui.T.TITLE, 5),
			0,
			h * 0.5 - GC.Scale(11),
			GC.colors.red,
			GC.colors.redGlow,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
		GC.DrawAurText(aur, GC.GetFont("aur", 11), 0, h * 0.5 + GC.Scale(15),
			GC.WithAlpha(GC.colors.redMid, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end

	return bar
end

function ix.vendor.ui.BarButton(bar, text, opts)
	local GC = ix.gratua
	opts = opts or {}

	local button = bar:Add("ixGratuaButton")
	button:Dock(RIGHT)
	GC.DockMargin(button, 8, 16, 0, 16)

	if (opts.style) then
		button:SetButtonStyle(opts.style)
	end

	if (opts.accent) then
		button:SetAccent(opts.accent)
	end

	button:SetActiveText(text)
	button:SizeToContents()
	button.DoClick = opts.onClick

	return button
end

function ix.vendor.ui.DirtyLamp(bar, wideRef, getState)
	local GC = ix.gratua

	local lamp = bar:Add("EditablePanel")
	lamp:Dock(RIGHT)
	lamp:SetWide(GC.Scale(wideRef or 220))
	lamp.Paint = function(_, w, h)
		local bDirty, text = getState()
		local color = bDirty and GC.colors.amber or GC.colors.green
		local d = GC.Scale(8)

		GC.DrawGlowCircle(GC.Scale(6), h * 0.5, d, GC.WithAlpha(color, 90), GC.Scale(8))
		draw.NoTexture()
		surface.SetDrawColor(color)
		surface.DrawTexturedRectRotated(GC.Scale(6), h * 0.5, d, d, 45)

		GC.DrawText(
			text,
			GC.GetFont("cond", ix.vendor.ui.T.SMALL),
			GC.Scale(16),
			h * 0.5,
			GC.colors.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	return lamp
end

function ix.vendor.ui.ColumnHead(column, title, getRightText)
	local GC = ix.gratua

	local head = column:Add("EditablePanel")
	head:Dock(TOP)
	head:SetTall(GC.Scale(54))
	head.Paint = function(_, w, h)
		GC.DrawHeaderBand(0, 0, w, h, "red", {border = GC.colors.red, borderT = math.max(1, GC.Scale(2))})

		GC.DrawText(
			title,
			GC.GetFont("disp", ix.vendor.ui.T.HEADING),
			GC.Scale(22),
			h * 0.5,
			GC.colors.red,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		if (getRightText) then
			GC.DrawText(
				getRightText() or "",
				GC.GetFont("cond", ix.vendor.ui.T.CAPTION),
				w - GC.Scale(22),
				h * 0.5,
				GC.colors.txDim,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)
		end
	end

	return head
end

function ix.vendor.ui.Tabs(parent, labels, onChanged)
	local GC = ix.gratua

	local tabs = parent:Add("ixGratuaSubTabs")
	tabs:Dock(TOP)
	tabs:SetTall(GC.Scale(46))

	for _, label in ipairs(labels) do
		tabs:AddTab(label)
	end

	tabs.OnChanged = onChanged

	return tabs
end

function ix.vendor.ui.Row(scroll, tallRef)
	local GC = ix.gratua

	local row = scroll:Add("EditablePanel")
	row:Dock(TOP)
	GC.DockMargin(row, 14, 4, 14, 4)
	row:SetTall(GC.Scale(tallRef))
	row.hoverFrac = 0

	row.Paint = function(panel, w, h)
		panel.hoverFrac = GC.Approach(panel.hoverFrac, panel:IsHovered() and 1 or 0)
		local hf = panel.hoverFrac
		local notch = GC.Notch(GC.Scale(12), "tr")

		GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(GC.colors.red, Lerp(hf, 9, 18)), notch)
		GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(GC.colors.red, Lerp(hf, 34, 96)), math.max(1, GC.Scale(1)), notch)

		surface.SetDrawColor(GC.WithAlpha(GC.colors.red, Lerp(hf, 80, 200)))
		surface.DrawRect(0, 0, GC.Scale(2), h)
	end

	row.PerformLayout = function(panel, w, h)
		if (panel.OnRemoveLayout) then
			panel.OnRemoveLayout(w)
		end

		if (panel.OnRowLayout) then
			panel.OnRowLayout(w, h)
		end
	end

	return row
end

function ix.vendor.ui.RowTitle(row, title, sub)
	local GC = ix.gratua

	row.PaintOver = function(_, w, h)
		local px = GC.Scale(ix.vendor.ui.PAD)
		local avail = w - GC.Scale(360)
		local font = GC.GetFont("label", ix.vendor.ui.T.LABEL)

		GC.DrawText(
			GC.editor.Ellipsize(title:utf8upper(), font, avail),
			font,
			px,
			GC.Scale(12),
			GC.colors.tx,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)

		if (sub) then
			local subFont = GC.GetFont("cond", ix.vendor.ui.T.CAPTION)
			GC.DrawText(
				GC.editor.Ellipsize(sub, subFont, avail),
				subFont,
				px,
				GC.Scale(32),
				GC.colors.txDim,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)
		end

		if (h > GC.Scale(96)) then
			surface.SetDrawColor(GC.WithAlpha(GC.colors.red, 28))
			surface.DrawRect(px, h - GC.Scale(64), w - px * 2, 1)
		end
	end
end

function ix.vendor.ui.RowRemove(row, onClick)
	local GC = ix.gratua

	local button = row:Add("ixGratuaButton")
	button:SetButtonStyle("ghost")
	button:SetAccent(GC.colors.red)
	button:SetActiveText("✕")
	button:SetTextSizeRef(ix.vendor.ui.T.SMALL)

	row.OnRemoveLayout = function(w)
		local size = GC.Scale(32)
		button:SetSize(size, size)
		button:SetPos(w - size - GC.Scale(8), GC.Scale(12))
	end

	button.DoClick = onClick

	return button
end

function ix.vendor.ui.MiniEntry(parent, caption, value, opts)
	local GC = ix.gratua
	opts = opts or {}

	local wrap = parent:Add("EditablePanel")
	wrap.Paint = function(_, w)
		GC.DrawText(
			caption,
			GC.GetFont("sub", ix.vendor.ui.T.CAPTION),
			0,
			GC.Scale(1),
			GC.colors.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
	end

	local entry = wrap:Add("ixGratuaEntry")
	entry:SetEntryFont("cond", 17)
	entry:SetTextInsetRef(10)
	entry:SetPlaceholderText(opts.placeholder or "—")

	if (opts.numeric) then
		entry:SetNumeric(true)
	end

	entry:SetText(value != nil and tostring(value) or "")
	entry.OnValueChange = function(_, text)
		if (opts.numeric) then
			opts.onSet(tonumber(text))
		else
			opts.onSet(string.Trim(tostring(text or "")))
		end
	end

	wrap.PerformLayout = function(_, w, h)
		entry:SetPos(0, GC.Scale(ix.vendor.ui.CAPTION_H))
		entry:SetSize(w, h - GC.Scale(ix.vendor.ui.CAPTION_H))
	end

	wrap.entry = entry

	return wrap
end

ix.vendor.ui.MODE_CHIPS = {
	{ix.vendor and ix.vendor.MODE_BOTH or 1, "vendorBoth", "vendorModeBoth"},
	{ix.vendor and ix.vendor.MODE_SELL or 2, "vendorSell", "vendorModeSell"},
	{ix.vendor and ix.vendor.MODE_BUY or 3, "vendorBuy", "vendorModeBuy"}
}

local function ChipFont()
	return ix.gratua.GetFont("cond", ix.vendor.ui.T.BASE)
end

function ix.vendor.ui.ModeChips(parent, current, onSet)
	local group = parent:Add("ixGratuaChipGroup")

	for _, info in ipairs(ix.vendor.ui.MODE_CHIPS) do
		local chip = group:AddChip(L(info[2]), info[1])
		chip.GetFontName = ChipFont
		chip:SetTooltip(L(info[3]))
		chip:SizeToContents()

		if (info[1] == (current or ix.vendor.MODE_BOTH)) then
			chip:SetSelected(true)
		end
	end

	group.OnChanged = function(_, _, value)
		onSet(value)
	end

	return group
end

function ix.vendor.ui.ChipCloud(form, caption, items, selectedSet, onToggle)
	local GC = ix.gratua

	if (caption) then
		form:AddNote(function() return caption end)
	end

	local group = form.scroll:Add("ixGratuaChipGroup")
	group:Dock(TOP)
	GC.DockMargin(group, 14, 8, 14, 16)

	for _, item in ipairs(items) do
		local id = istable(item) and item.value or item
		local label = istable(item) and item.label or id
		local chip = group:AddChip(label, id)
		chip.group = nil
		chip.GetFontName = ChipFont
		chip:SetSelected(selectedSet[id] == true)
		chip:SizeToContents()
		chip.DoClick = function(this)
			onToggle(id, this:GetSelected())
			form:MarkChanged()
		end
	end

	return group
end

function ix.vendor.ui.RangeGet(value, key)
	if (istable(value)) then
		return tonumber(value[key])
	end

	return tonumber(value)
end

function ix.vendor.ui.RangeSet(owner, field, key, value)
	local current = owner[field]

	if (!istable(current)) then
		current = tonumber(current) and {min = tonumber(current), max = tonumber(current)} or {}
		owner[field] = current
	end

	current[key] = value

	if (current.min == nil and current.max == nil) then
		owner[field] = nil
	end
end

function ix.vendor.ui.RangeCell(parent, caption, owner, field, opts)
	local GC = ix.gratua
	opts = opts or {}

	local wrap = parent:Add("EditablePanel")
	wrap.Paint = function(_, w)
		GC.DrawText(
			caption,
			GC.GetFont("sub", ix.vendor.ui.T.CAPTION),
			0,
			GC.Scale(1),
			GC.colors.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)

		local captionH = GC.Scale(ix.vendor.ui.CAPTION_H)
		local centerY = captionH + (wrap:GetTall() - captionH) * 0.5
		GC.DrawText("—", GC.GetFont("cond", ix.vendor.ui.T.SMALL), w * 0.5, centerY,
			GC.colors.txFaint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	local function MakeEntry(key)
		local entry = wrap:Add("ixGratuaEntry")
		entry:SetEntryFont("cond", 17)
		entry:SetTextInsetRef(10)
		entry:SetNumeric(true)
		entry:SetPlaceholderText(opts.placeholder or "—")

		local value = ix.vendor.ui.RangeGet(owner[field], key)
		entry:SetText(value != nil and tostring(value) or "")

		entry.OnValueChange = function(_, text)
			ix.vendor.ui.RangeSet(owner, field, key, tonumber(text))
			if (opts.onSet) then
				opts.onSet()
			end
		end

		return entry
	end

	local minEntry = MakeEntry("min")
	local maxEntry = MakeEntry("max")

	wrap.PerformLayout = function(_, w, h)
		local half = math.floor((w - GC.Scale(18)) * 0.5)
		local y = GC.Scale(ix.vendor.ui.CAPTION_H)

		minEntry:SetPos(0, y)
		minEntry:SetSize(half, h - y)

		maxEntry:SetPos(w - half, y)
		maxEntry:SetSize(half, h - y)
	end

	return wrap
end
