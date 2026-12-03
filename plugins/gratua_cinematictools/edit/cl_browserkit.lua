local surface_SetDrawColor = surface.SetDrawColor
local surface_DrawRect = surface.DrawRect
local RealTime = RealTime
local ipairs = ipairs
local IsValid = IsValid

ix.cinematic = ix.cinematic or {}
ix.cinematic.browser = ix.cinematic.browser or {}

local function GC() return ix.gratua end

function ix.cinematic.browser.Button(panel, text, accent, fn)
	local b = panel:Add("ixGratuaButton")
	b:SetActiveText(text)
	b:SetTextSizeRef(15)
	b:SetAccent(accent)
	b.DoClick = fn
	b:SizeToContents()

	return b
end

function ix.cinematic.browser.Chrome(w, h, title)
	local gc = GC()
	if (!gc or !gc.colors) then return end

	local c = gc.colors
	gc.DrawSurfacePanel(0, 0, w, h, {
		notch = gc.Notch(gc.Scale(18), "tr"),
		alpha = 252,
		border = c.red
	})

	gc.DrawText(
		title or "SELECT",
		gc.GetFont("label", 18),
		gc.Scale(18),
		gc.Scale(16),
		c.red,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
end

function ix.cinematic.browser.Row(panel, scroll, value, opts)
	opts = opts or {}
	local gc = GC()
	local row = scroll:Add("EditablePanel")
	row:Dock(TOP)
	row:DockMargin(gc.Scale(6), 0, gc.Scale(6), gc.Scale(2))
	row:SetTall(gc.Scale(24))
	row:SetMouseInputEnabled(true)
	row.value = value

	row.Paint = function(p, pw, ph)
		local g = GC()
		local cc = g.colors
		local sel = (panel.selected == value)

		if (sel) then
			surface_SetDrawColor(cc.redGhost)
			surface_DrawRect(0, 0, pw, ph)

			surface_SetDrawColor(cc.red)
			surface_DrawRect(0, 0, g.Scale(2), ph)
		elseif (p:IsHovered()) then
			surface_SetDrawColor(g.WithAlpha(cc.red, 25))
			surface_DrawRect(0, 0, pw, ph)
		end

		if (opts.decorate) then
			opts.decorate(p, pw, ph)
		end

		local col = sel and cc.redHot or (opts.pinned and cc.amber or cc.tx)
		g.DrawText(
			opts.text or value,
			g.GetFont("cond", 13),
			g.Scale(8),
			ph * 0.5,
			col,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	row.OnMousePressed = function(p, code)
		if (code != MOUSE_LEFT) then return end

		if (opts.onSelect) then
			opts.onSelect(value)
		end

		if (panel._brLast == value and RealTime() - (panel._brLastT or 0) < 0.3) then
			panel:Confirm()
		end

		panel._brLast, panel._brLastT = value, RealTime()
	end

	return row
end

function ix.cinematic.browser.LayoutButtons(buttons, w, h)
	local gc = GC()
	if (!gc) then return end

	local pad, botH = gc.Scale(16), gc.Scale(46)
	local bx = w - pad

	for _, b in ipairs(buttons) do
		if (IsValid(b)) then
			b:SizeToContents()
			b:SetTall(gc.Scale(30))
			bx = bx - b:GetWide()
			b:SetPos(bx, h - botH + gc.Scale(8))
			bx = bx - gc.Scale(10)
		end
	end
end
