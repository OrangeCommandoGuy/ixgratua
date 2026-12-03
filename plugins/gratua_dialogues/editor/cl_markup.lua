local GC = ix.gratua
local OPS = ix.dlgops

local ss = OPS.ss
local C, A = OPS.C, OPS.A
local Over = OPS.Over
local PALETTE, PANE = OPS.palette, OPS.PANE

function ix.dialogues.MarkupMenuItems(entry, onChanged)
	local M = ix.dialogues.MARKUP
	local items = {}

	local function Apply(token, bWrap)
		local value, caret = entry:GetValue(), entry:GetCaretPos()
		local head, tail = ix.dialogues.SplitAtGlyph(value, caret)

		if (head:sub(-1) == "&") then
			value = head:sub(1, -2)..tail
			caret = caret - 1
		end

		local sel = entry.ixMarkupSel
		entry.ixMarkupSel = nil

		local text, newCaret
		if (sel and bWrap) then
			text, newCaret = ix.dialogues.WrapMarkupSelection(value, sel[1], sel[2], token)
		else
			text, newCaret = ix.dialogues.InsertMarkup(value, caret, token, bWrap)
		end

		entry.ixMarkupBusy = true
		entry:SetText(text)
		entry:SetCaretPos(newCaret)
		entry.ixMarkupPrev = text
		entry.ixMarkupBusy = nil

		entry:RequestFocus()
		if (onChanged) then
			onChanged(text)
		end
	end

	for _, c in ipairs(M.colors) do
		items[#items + 1] = {
			value = "&"..c.code,
			label = "&"..c.code,
			sub = c.ru,
			group = L("dlgvMarkupColour"),
			color = ix.dialogues.ParleyColor(c.id),
			fn = function() Apply("&"..c.code, true) end
		}
	end

	for _, f in ipairs(M.fx) do
		items[#items + 1] = {
			value = "&"..f.code,
			label = "&"..f.code,
			sub = f.ru,
			group = L("dlgvMarkupEffect"),
			color = C.amber,
			fn = function() Apply("&"..f.code, true) end
		}
	end

	for _, h in ipairs(M.hits) do
		items[#items + 1] = {
			value = "&h="..h.name,
			label = "&h="..h.name,
			sub = h.ru,
			group = L("dlgvMarkupHit"),
			color = C.cyan,
			fn = function() Apply("&h="..h.name, false) end
		}
	end

	for _, r in ipairs(M.repls) do
		items[#items + 1] = {
			value = "&s="..r.name,
			label = "&s="..r.name,
			sub = r.ru,
			group = L("dlgvMarkupType"),
			color = C.cyan,
			fn = function() Apply("&s="..r.name, true) end
		}
	end

	items[#items + 1] = {
		value = "&e",
		label = "&e",
		sub = L("dlgvMarkupEnd"),
		group = L("dlgvMarkupControl"),
		fn = function() Apply("&"..M.SPAN_END, false) end
	}
	items[#items + 1] = {
		value = "&n",
		label = "&n",
		sub = L("dlgvMarkupBreak"),
		group = L("dlgvMarkupControl"),
		fn = function() Apply("&"..M.LINE_BREAK, false) end
	}
	items[#items + 1] = {
		value = "&&",
		label = "&&",
		sub = L("dlgvMarkupAmp"),
		group = L("dlgvMarkupControl"),
		fn = function() Apply("&&", false) end
	}

	return items
end

function ix.dialogues.OpenMarkupMenu(entry, onChanged)
	if (!IsValid(entry)) then return end

	local items = ix.dialogues.MarkupMenuItems(entry, onChanged)
	local byValue = {}

	for _, item in ipairs(items) do
		byValue[item.value] = item
	end

	OPS.Browse({
		title = L("dlguBrowseMarkup"),
		subtitle = L("dlguBrowseMarkupSub"),
		items = items,
		clearable = false,
		modal = true,
		onPick = function(value)
			local item = value and byValue[value]
			if (item and item.fn) then
				item.fn()
			end
		end
	})
end

function ix.dialogues.AttachMarkupMenu(entry, onChanged)
	if (!IsValid(entry) or entry.ixMarkupHooked) then return entry end

	entry.ixMarkupHooked = true
	entry.ixMarkupPrev = entry:GetValue()

	local base = entry.OnChange
	entry.OnChange = function(s)
		if (base) then
			base(s)
		end

		local value = s:GetValue()
		local previous = s.ixMarkupPrev
		s.ixMarkupPrev = value

		if (s.ixMarkupBusy or !previous or #value != #previous + 1) then return end

		local head = ix.dialogues.SplitAtGlyph(value, s:GetCaretPos())
		if (head:sub(-1) != "&") then return end

		s.ixMarkupBusy = true
		ix.dialogues.OpenMarkupMenu(s, onChanged)
		s.ixMarkupBusy = nil
	end

	local baseTyped = entry.OnKeyCodeTyped
	entry.OnKeyCodeTyped = function(s, key)
		if (key == KEY_M and input.IsControlDown()) then
			local selStart, selEnd = s:GetSelectedTextRange()
			s.ixMarkupSel = selStart and selEnd and selEnd != selStart and {selStart, selEnd} or nil

			ix.dialogues.OpenMarkupMenu(s, onChanged)

			return true
		end

		if (baseTyped) then return baseTyped(s, key) end
	end

	return entry
end

local PANEL = {}

PANEL.lineGapRef = 3
PANEL.maxRows = 12

function PANEL:Init()
	self.startedAt = 0
	self.bTyping = false
	self:SetMouseInputEnabled(true)
	self:SetCursor("hand")
	self:SetTall(ss(60))
end

function PANEL:SetSource(fn)
	self.source = fn

	return self
end

function PANEL:GetSourceText() return self.source and tostring(self.source() or "") or "" end

function PANEL:OnMousePressed()
	self.startedAt = CurTime()
	self.bTyping = true
	GC.PlayPress(self)
end

function PANEL:Font() return GC.GetFont("cond", 16) end

function PANEL:Rows()
	local text = self:GetSourceText()
	local wide = self:GetWide() - ss(18)

	if (wide < ss(40)) then return {}, 0 end

	if (self.cacheText != text or self.cacheWide != wide) then
		self.cacheText, self.cacheWide = text, wide

		local rows = ix.dialogues.WrapMarkup(text, self:Font(), wide)
		self.cacheHidden = math.max(0, #rows - self.maxRows)

		for i = #rows, self.maxRows + 1, -1 do
			rows[i] = nil
		end

		self.cacheRows = rows
	end

	return self.cacheRows or {}, self.cacheHidden or 0
end

function PANEL:PerformLayout()
	surface.SetFont(self:Font())
	local _, lineH = surface.GetTextSize("Wg")

	local drawn, hidden = self:Rows()
	local rows = math.max(1, #drawn) + (hidden > 0 and 1 or 0)
	local want = rows * (lineH + ss(self.lineGapRef)) + ss(28)

	if (math.abs(self:GetTall() - want) > 1) then
		self:SetTall(want)

		local parent = self:GetParent()
		if (IsValid(parent)) then
			parent:InvalidateLayout()
		end
	end
end

function PANEL:Paint(w, h)
	local font = self:Font()

	surface.SetDrawColor(Over(PALETTE.ink, 1))
	surface.DrawRect(0, 0, w, h)
	surface.SetDrawColor(A("red", 55))
	surface.DrawRect(0, 0, math.max(1, ss(2)), h)

	OPS.DrawCaption(L("dlguPreviewPlay"), ss(8), ss(9), w * 0.5)

	local issue = OPS.MarkupIssue(self:GetSourceText())
	if (issue) then
		GC.DrawText(
			OPS.Fit(issue, GC.GetFont("cond", 11), w * 0.5),
			GC.GetFont("cond", 11),
			w - ss(8),
			ss(9),
			C.amber,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	end

	surface.SetFont(font)
	local _, lineH = surface.GetTextSize("Wg")
	local y = ss(20)
	local rows, hidden = self:Rows()

	local budget = math.huge
	if (self.bTyping) then
		budget = CurTime() - self.startedAt
		if (budget >= ix.dialogues.RevealDuration(rows)) then
			self.bTyping = false
			budget = math.huge
		end
	end

	for _, line in ipairs(rows) do
		budget = ix.dialogues.DrawMarkupLine(line, font, ss(9), y, C.tx, budget)
		y = y + lineH + ss(self.lineGapRef)
	end

	if (hidden > 0) then
		GC.DrawText(
			L("dlguMoreLines", hidden),
			GC.GetFont("cond", 11),
			ss(9),
			y,
			C.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
	end
end

vgui.Register("ixDlgMarkupPreview", PANEL, "EditablePanel")
