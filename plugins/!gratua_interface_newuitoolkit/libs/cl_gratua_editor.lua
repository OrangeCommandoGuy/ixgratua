ix.gratua = ix.gratua or {}

ix.gratua.editor = ix.gratua.editor or {}

local GC = ix.gratua
local ED = ix.gratua.editor
local GLYPH = "()[%z\1-\127\194-\244][\128-\191]*()"

function ix.gratua.editor.ThickLine(x1, y1, x2, y2, width, color)
	local dx, dy = x2 - x1, y2 - y1
	local len = math.sqrt(dx * dx + dy * dy)
	if (len < 0.5) then return end

	surface.SetDrawColor(color.r, color.g, color.b, color.a or 255)

	local nx, ny = -dy / len, dx / len
	local n = math.max(1, math.Round(width))
	for i = 0, n - 1 do
		local o = i - (n - 1) * 0.5
		surface.DrawLine(x1 + nx * o, y1 + ny * o, x2 + nx * o, y2 + ny * o)
	end
end

function ix.gratua.editor.Bezier(a, b, color, width, bArrow)
	local dxc = math.Clamp(math.abs(b.x - a.x) * 0.5, 40, 260)
	local c1x = a.x + dxc
	local c2x = b.x - dxc
	local px, py = a.x, a.y
	local lx, ly = px, py

	for i = 1, 22 do
		local t = i / 22
		local mt = 1 - t
		local x = mt * mt * mt * a.x + 3 * mt * mt * t * c1x + 3 * mt * t * t * c2x + t * t * t * b.x
		local y = mt * mt * mt * a.y + 3 * mt * mt * t * a.y + 3 * mt * t * t * b.y + t * t * t * b.y
		ED.ThickLine(px, py, x, y, width, color)
		lx, ly = px, py
		px, py = x, y
	end

	if (bArrow) then
		local dx, dy = b.x - lx, b.y - ly
		local len = math.sqrt(dx * dx + dy * dy)
		if (len > 0.5) then
			dx, dy = dx / len, dy / len
			local nx, ny = -dy, dx
			local s = math.max(5, width * 2.6)

			ED.ThickLine(b.x, b.y, b.x - dx * s - nx * s * 0.55, b.y - dy * s - ny * s * 0.55, width, color)
			ED.ThickLine(b.x, b.y, b.x - dx * s + nx * s * 0.55, b.y - dy * s + ny * s * 0.55, width, color)
		end
	end
end

function ix.gratua.editor.TextWidth(font, text)
	surface.SetFont(font)
	return (surface.GetTextSize(tostring(text or "")))
end

function ix.gratua.editor.Ellipsize(text, font, maxw)
	text = tostring(text or "")
	if (maxw <= 0) then return "" end

	surface.SetFont(font)
	if (surface.GetTextSize(text) <= maxw) then return text end
	if (surface.GetTextSize("…") > maxw) then return "" end

	local n = utf8.len(text) or #text
	for i = n, 1, -1 do
		local cut = (utf8.offset(text, i + 1) or (#text + 1)) - 1
		local sub = string.sub(text, 1, cut).."…"
		if (surface.GetTextSize(sub) <= maxw) then return sub end
	end

	return "…"
end

local function WrapWord(word, maxw, lines, maxLines)
	local cur = ""

	for start, stop in word:gmatch(GLYPH) do
		local glyph = word:sub(start, stop - 1)
		if (surface.GetTextSize(cur..glyph) > maxw and cur != "") then
			lines[#lines + 1] = cur
			if (#lines >= maxLines) then return "" end
			cur = ""
		end

		if (surface.GetTextSize(glyph) <= maxw) then
			cur = cur..glyph
		end
	end

	return cur
end

local function WrapWords(text, maxw, lines, maxLines, bKeepEmpty)
	local cur = ""

	for _, word in ipairs(string.Explode(" ", text)) do
		local try = (cur == "") and word or (cur.." "..word)
		if (surface.GetTextSize(try) <= maxw) then
			cur = try
		else
			if (cur != "") then
				lines[#lines + 1] = cur
				if (#lines >= maxLines) then return end
			end

			cur = word
			if (surface.GetTextSize(word) > maxw) then
				cur = WrapWord(word, maxw, lines, maxLines)
				if (#lines >= maxLines) then return end
			end
		end
	end

	if (cur != "" or bKeepEmpty) then
		lines[#lines + 1] = cur
	end
end

function ix.gratua.editor.TruncLines(text, font, maxw, maxLines)
	if (maxw <= 0 or maxLines <= 0) then return {} end

	surface.SetFont(font)
	local lines = {}
	WrapWords(tostring(text or ""), maxw, lines, maxLines)

	return lines
end

function ix.gratua.editor.WrapLines(text, font, maxw)
	if (maxw <= 0) then return {""} end

	surface.SetFont(font)
	local out = {}

	for _, para in ipairs(string.Explode("\n", tostring(text or ""))) do
		WrapWords(para, maxw, out, math.huge, true)
	end

	if (#out == 0) then
		out[1] = ""
	end

	return out
end

function ix.gratua.editor.WrapLineCount(text, font, maxw)
	return #ix.gratua.editor.WrapLines(text, font, maxw)
end

function ix.gratua.editor.SortedKeys(t)
	local keys = {}

	for k in pairs(t or {}) do
		keys[#keys + 1] = k
	end

	table.sort(keys)

	return keys
end

function ix.gratua.editor.PickerItems(list, onPick)
	local items = {}

	for _, entry in ipairs(list) do
		local value = istable(entry) and entry.value or entry
		local label = istable(entry) and (entry.label or entry.value) or entry
		items[#items + 1] = {
			text = tostring(label),
			fn = function() onPick(value) end
		}
	end

	return items
end

local function MenuRow(parent, it, rowH, bTwoLine)
	local b = parent:Add("ixGratuaButton")
	b:Dock(TOP)
	ix.gratua.DockMargin(b, 0, 0, 0, 3)
	b:SetTall(rowH)
	b:SetButtonStyle("ghost")
	b:SetActiveText(it.text)
	if (it.accent) then
		b:SetAccent(it.accent)
	end

	if (it.sub or it.tag) then
		local base = b.Paint
		local subFont = ix.gratua.GetFont("cond", 13)
		local tagFont = ix.gratua.GetFont("val", 13)

		b.Paint = function(pnl, w, h)
			local tagW = 0
			if (it.tag) then
				tagW = ED.TextWidth(tagFont, it.tag) + GC.Scale(10)
				GC.DrawText(
					it.tag,
					tagFont,
					w - GC.Scale(2),
					bTwoLine and h * 0.34 or h * 0.5,
					it.tagColor or GC.colors.txFaint,
					TEXT_ALIGN_RIGHT,
					TEXT_ALIGN_CENTER
				)
			end

			local keep = pnl:GetWide()
			pnl:SetWide(math.max(GC.Scale(40), keep - tagW))
			base(pnl, pnl:GetWide(), bTwoLine and h * 0.72 or h)
			pnl:SetWide(keep)

			if (it.sub) then
				GC.DrawText(
					ED.Ellipsize(it.sub, subFont, w - tagW - GC.Scale(4)),
					subFont,
					0,
					h * 0.76,
					GC.colors.txFaint,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_CENTER
				)
			end
		end
	end

	return b
end

local function MenuBlocker()
	local blocker = vgui.Create("EditablePanel")
	blocker:SetSize(ScrW(), ScrH())
	blocker:SetPos(0, 0)
	blocker:MakePopup()
	blocker.Paint = function() end
	blocker.OnMousePressed = function() blocker:Remove() end
	blocker.OnKeyCodePressed = function(s, key)
		if (key == KEY_ESCAPE) then
			s:Remove()

			return true
		end
	end
	return blocker
end

local function MenuWidth(items, minRef, padRef)
	local font = ix.gratua.GetFont("cond", 19)
	local subFont = ix.gratua.GetFont("cond", 13)
	local tagFont = ix.gratua.GetFont("val", 13)
	local want = ix.gratua.Scale(minRef)

	for _, it in ipairs(items) do
		local tagW = it.tag and (ix.gratua.editor.TextWidth(tagFont, it.tag) + ix.gratua.Scale(12)) or 0
		want = math.max(want, ix.gratua.editor.TextWidth(font, it.text) + tagW + ix.gratua.Scale(padRef))
		if (it.sub) then
			want = math.max(want, ix.gratua.editor.TextWidth(subFont, it.sub) + tagW + ix.gratua.Scale(padRef))
		end
	end

	return math.floor(math.min(want, ScrW() * 0.45))
end

local function MenuTwoLine(items)
	for _, it in ipairs(items) do
		if (it.sub) then return true end
	end
	return false
end

local function MenuSimple(x, y, items)
	local blocker = MenuBlocker()

	local bTwoLine = MenuTwoLine(items)
	local rowH = ix.gratua.Scale(bTwoLine and 46 or 40)
	local maxw = MenuWidth(items, 150, 40)

	local mh = #items * rowH + ix.gratua.Scale(8)
	local menu = blocker:Add("EditablePanel")
	menu:SetSize(maxw, mh)
	local edge = ix.gratua.Scale(4)
	menu:SetPos(math.Clamp(x, edge, ScrW() - maxw - edge), math.Clamp(y, edge, ScrH() - mh - edge))
	ix.gratua.DockPadding(menu, 8, 4)
	menu.Paint = function(_, w, h)
		ix.gratua.DrawSurfacePanel(0, 0, w, h, {
			notch = ix.gratua.Notch(ix.gratua.Scale(8), "trbl"),
			alpha = 252,
			border = ix.gratua.colors.red,
			shadow = "raised"
		})
	end

	for _, it in ipairs(items) do
		local b = MenuRow(menu, it, rowH - ix.gratua.Scale(4), bTwoLine)
		b.DoClick = function()
			blocker:Remove()

			if (it.fn) then
				it.fn()
			end
		end
	end

	return blocker
end

local function MenuSearchable(x, y, items)
	local blocker = MenuBlocker()

	local bTwoLine = MenuTwoLine(items)
	local rowH = ix.gratua.Scale(bTwoLine and 46 or 38)
	local maxw = MenuWidth(items, 260, 52)

	local searchH = ix.gratua.Scale(46)
	local listH = math.min(#items * rowH + ix.gratua.Scale(8), ScrH() * 0.6)
	local mh = searchH + listH

	local menu = blocker:Add("EditablePanel")
	menu:SetSize(maxw, mh)
	local edge = ix.gratua.Scale(4)
	menu:SetPos(math.Clamp(x, edge, ScrW() - maxw - edge), math.Clamp(y, edge, ScrH() - mh - edge))
	menu.Paint = function(_, w, h)
		ix.gratua.DrawSurfacePanel(0, 0, w, h, {
			notch = ix.gratua.Notch(ix.gratua.Scale(8), "trbl"),
			alpha = 252,
			border = ix.gratua.colors.red,
			shadow = "raised"
		})
	end

	local scroll = menu:Add("ixGratuaScroll")
	scroll:SetPos(ix.gratua.Scale(4), searchH)
	scroll:SetSize(maxw - ix.gratua.Scale(8), listH - ix.gratua.Scale(6))

	local function Matches(it, filter)
		if (filter == "") then return true end
		if (string.find(string.lower(it.text), filter, 1, true)) then return true end
		return it.sub != nil and string.find(string.lower(it.sub), filter, 1, true) != nil
	end

	local function Build(filter)
		scroll:Clear()
		filter = string.lower(string.Trim(filter or ""))

		for _, it in ipairs(items) do
			if (Matches(it, filter)) then
				local b = MenuRow(scroll, it, rowH - ix.gratua.Scale(4), bTwoLine)
				b:DockMargin(0, 0, ix.gratua.Scale(4), ix.gratua.Scale(2))
				b.DoClick = function()
					blocker:Remove()

					if (it.fn) then
						it.fn()
					end
				end
			end
		end
	end

	Build("")

	local search = menu:Add("ixGratuaEntry")
	search:SetEntryFont("cond", 17)
	search:SetPos(ix.gratua.Scale(6), ix.gratua.Scale(6))
	search:SetSize(maxw - ix.gratua.Scale(12), searchH - ix.gratua.Scale(12))
	search:SetPlaceholderText(L("gcSearch"))
	search:RequestFocus()
	search.OnChange = function(s) Build(s:GetValue()) end

	local baseTyped = search.OnKeyCodeTyped
	search.OnKeyCodeTyped = function(s, key)
		if (key == KEY_ESCAPE) then
			blocker:Remove()

			return true
		end

		if (baseTyped) then return baseTyped(s, key) end
	end

	return blocker
end

function ix.gratua.editor.Menu(x, y, items)
	if (istable(items) and #items > 12) then
		return MenuSearchable(x, y, items)
	end

	return MenuSimple(x, y, items)
end

local function ModalFrame(wRef, hRef)
	local frame = vgui.Create("EditablePanel")
	frame:SetSize(ix.gratua.ScaleW(wRef), ix.gratua.ScaleH(hRef))
	frame:Center()
	frame:MakePopup()
	frame.OnKeyCodePressed = function(s, key)
		if (key == KEY_ESCAPE) then
			s:Remove()

			return true
		end
	end
	return frame
end

function ix.gratua.editor.Prompt(title, default, onConfirm)
	local frame = ModalFrame(560, 232)

	frame.Paint = function(_, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {
			notch = GC.Notch(GC.Scale(16), "trbl"),
			alpha = 252,
			border = GC.colors.red,
			shadow = "overlay"
		})
		local oldClip = DisableClipping(true)
		GC.DrawBrackets(0, 0, w, h, GC.Scale(28), GC.Scale(3), GC.colors.red, "tlbr", GC.Scale(-2))
		DisableClipping(oldClip)
		local tf = GC.GetFont("disp", 24)
		GC.DrawText(
			ED.Ellipsize(title, tf, w - GC.Scale(48)),
			tf,
			GC.Scale(24),
			GC.Scale(30),
			GC.colors.red,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	local entry = frame:Add("ixGratuaEntry")
	entry:SetPos(ix.gratua.Scale(24), ix.gratua.Scale(72))
	entry:SetSize(frame:GetWide() - ix.gratua.Scale(48), ix.gratua.Scale(56))
	entry:SetText(default or "")
	entry:RequestFocus()

	local function Confirm()
		local value = entry:GetValue()
		frame:Remove()

		if (onConfirm) then
			onConfirm(value)
		end
	end
	entry.OnEnter = Confirm

	local buttons = frame:Add("EditablePanel")
	buttons:Dock(BOTTOM)
	ix.gratua.DockMargin(buttons, 24, 0, 24, 22)

	local ok = buttons:Add("ixGratuaButton")
	ok:Dock(RIGHT)
	ok:SetButtonStyle("solid")
	ok:SetAccent(ix.gratua.colors.green)
	ok:SetActiveText("OK")
	ok:SizeToContents()
	ok.DoClick = Confirm

	local cancel = buttons:Add("ixGratuaButton")
	cancel:Dock(RIGHT)
	ix.gratua.DockMargin(cancel, 0, 0, 10, 0)
	cancel:SetAccent(ix.gratua.colors.red)
	cancel:SetActiveText(L("gcCancel"))
	cancel:SizeToContents()
	cancel.DoClick = function() frame:Remove() end

	buttons:SetTall(ok:GetTall())
	frame:InvalidateLayout(true)

	return frame
end

function ix.gratua.editor.Confirm(message, onYes)
	local frame = ModalFrame(560, 200)

	frame.Paint = function(_, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {
			notch = GC.Notch(GC.Scale(16), "trbl"),
			alpha = 252,
			border = GC.colors.red,
			shadow = "overlay"
		})
		local oldClip = DisableClipping(true)
		GC.DrawBrackets(0, 0, w, h, GC.Scale(28), GC.Scale(3), GC.colors.red, "tlbr", GC.Scale(-2))
		DisableClipping(oldClip)
		local f = GC.GetFont("cond", 22)
		for i, line in ipairs(ED.TruncLines(message, f, w - GC.Scale(48), 3)) do
			GC.DrawText(
				line,
				f,
				GC.Scale(24),
				GC.Scale(34) + (i - 1) * GC.Scale(30),
				GC.colors.tx,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)
		end
	end

	local buttons = frame:Add("EditablePanel")
	buttons:Dock(BOTTOM)
	ix.gratua.DockMargin(buttons, 24, 0, 24, 22)

	local yes = buttons:Add("ixGratuaButton")
	yes:Dock(RIGHT)
	yes:SetButtonStyle("solid")
	yes:SetAccent(ix.gratua.colors.red)
	yes:SetActiveText(L("gcYes"))
	yes:SizeToContents()
	yes.DoClick = function()
		frame:Remove()

		if (onYes) then
			onYes()
		end
	end

	local no = buttons:Add("ixGratuaButton")
	no:Dock(RIGHT)
	ix.gratua.DockMargin(no, 0, 0, 10, 0)
	no:SetActiveText(L("gcCancel"))
	no:SizeToContents()
	no.DoClick = function() frame:Remove() end

	buttons:SetTall(yes:GetTall())
	frame:InvalidateLayout(true)

	return frame
end

function ix.gratua.editor.Color(title, color, onApply)
	local frame = vgui.Create("ixGratuaFrame")
	frame:SetSize(ix.gratua.ScaleW(430), ix.gratua.ScaleH(512))
	frame:Center()
	frame:MakePopup()
	frame:SetTitle(
		ix.gratua.editor.Ellipsize(
			tostring(title or L("gcColorPick")),
			ix.gratua.GetFont("disp", 42),
			ix.gratua.ScaleW(360)
		),
		"COLOR"
	)

	color = IsColor(color) and color or color_white
	local current = Color(color.r, color.g, color.b, color.a or 255)
	local original = Color(color.r, color.g, color.b, color.a or 255)

	local buttons = frame:Add("EditablePanel")
	buttons:Dock(BOTTOM)
	buttons:SetTall(ix.gratua.Scale(46))
	ix.gratua.DockMargin(buttons, 0, 14, 0, 0)

	local apply = buttons:Add("ixGratuaButton")
	apply:Dock(RIGHT)
	apply:SetButtonStyle("solid")
	apply:SetAccent(ix.gratua.colors.green)
	apply:SetActiveText(L("gcApply"))
	apply:SizeToContents()
	apply.DoClick = function()
		frame:Remove()

		if (onApply) then
			onApply(Color(current.r, current.g, current.b, current.a))
		end
	end

	local cancel = buttons:Add("ixGratuaButton")
	cancel:Dock(RIGHT)
	ix.gratua.DockMargin(cancel, 0, 0, 10, 0)
	cancel:SetActiveText(L("gcCancel"))
	cancel:SizeToContents()
	cancel.DoClick = function() frame:Remove() end

	local preview = frame:Add("EditablePanel")
	preview:Dock(BOTTOM)
	preview:SetTall(ix.gratua.Scale(36))
	ix.gratua.DockMargin(preview, 0, 12, 0, 0)
	preview.Paint = function(_, w, h)
		surface.SetDrawColor(original)
		surface.DrawRect(0, 0, w * 0.5, h)

		surface.SetDrawColor(current)
		surface.DrawRect(w * 0.5, 0, w - w * 0.5, h)

		GC.DrawNotchedBorder(0, 0, w, h, GC.colors.lineRest, math.max(1, GC.Scale(1)))

		surface.SetDrawColor(GC.colors.lineRest)
		surface.DrawRect(w * 0.5, 0, math.max(1, GC.Scale(1)), h)
	end

	local mixer = frame:Add("DColorMixer")
	mixer:Dock(FILL)
	mixer:SetPalette(false)
	mixer:SetAlphaBar(false)
	mixer:SetWangs(true)
	mixer:SetColor(current)
	mixer.ValueChanged = function(_, col)
		current.r, current.g, current.b = col.r, col.g, col.b
	end

	return frame
end

function ix.gratua.editor.ShortcutMenu(shortcuts)
	local items = {}

	for _, s in ipairs(shortcuts or {}) do
		items[#items + 1] = {
			text = L(s[1]).."   —   "..L(s[2]),
			accent = ix.gratua.colors.redMid,
			fn = function() end
		}
	end

	if (#items == 0) then return end

	ix.gratua.editor.Menu(gui.MouseX(), gui.MouseY(), items)
end

function ix.gratua.editor.GlyphCount(text)
	local count = 0
	for _ in tostring(text or ""):gmatch(GLYPH) do
		count = count + 1
	end

	return count
end

function ix.gratua.editor.SplitAtGlyph(text, caret)
	text = tostring(text or "")
	if (caret <= 0) then return "", text end

	local count = 0
	for _, stop in text:gmatch(GLYPH) do
		count = count + 1
		if (count >= caret) then return text:sub(1, stop - 1), text:sub(stop) end
	end

	return text, ""
end

function ix.gratua.editor.InsertAtCaret(text, caret, token, closing)
	text, token = tostring(text or ""), tostring(token or "")

	local length = ix.gratua.editor.GlyphCount(text)
	caret = math.Clamp(math.floor(tonumber(caret) or length), 0, length)

	local head, tail = ix.gratua.editor.SplitAtGlyph(text, caret)
	local insert = closing and (token..closing) or token
	local inner = ix.gratua.editor.GlyphCount(closing and token or insert)

	return head..insert..tail, caret + inner
end

ix.gratua.editor.TOOLBAR_PRIORITY = {
	separator = 0,
	ghost = 1,
	outline = 2,
	solid = 3
}

function ix.gratua.editor.FitToolbar(items, available, overflowW)
	items = items or {}
	available = available or 0
	overflowW = overflowW or 0

	local total = 0
	for _, it in ipairs(items) do
		total = total + (it.w or 0)
	end

	if (total <= available) then return {}, false end

	local order = {}
	for i = 1, #items do
		order[#order + 1] = i
	end

	table.sort(order, function(a, b)
		local pa, pb = items[a].priority or 0, items[b].priority or 0
		if (pa != pb) then return pa < pb end

		return a > b
	end)

	local hidden, budget = {}, available - overflowW
	for _, idx in ipairs(order) do
		if (total <= budget) then break end
		if (!items[idx].fixed) then
			hidden[idx] = true
			total = total - (items[idx].w or 0)
		end
	end

	return hidden, true
end

function ix.gratua.editor.WrapSelection(text, selStart, selEnd, token, closing)
	text = tostring(text or "")
	selStart = math.max(0, tonumber(selStart) or 0)
	selEnd = math.max(0, tonumber(selEnd) or 0)

	if (selEnd < selStart) then
		selStart, selEnd = selEnd, selStart
	end

	if (!closing or selEnd <= selStart) then
		return ix.gratua.editor.InsertAtCaret(text, selEnd, token, closing)
	end

	local head, rest = ix.gratua.editor.SplitAtGlyph(text, selStart)
	local mid, tail = ix.gratua.editor.SplitAtGlyph(rest, selEnd - selStart)

	return head..token..mid..closing..tail,
		selEnd + ix.gratua.editor.GlyphCount(token) + ix.gratua.editor.GlyphCount(closing)
end
