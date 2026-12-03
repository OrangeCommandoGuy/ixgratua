local GC = ix.gratua
local playHover, playPress = GC.PlayHover, GC.PlayPress

local BIG_SPAN = 2000

local function TrimNum(n)
	return (tostring(n):gsub("%.0$", ""))
end

local function ShortNum(n)
	local a = math.abs(n)

	if (a >= 1000000) then
		return TrimNum(math.Round(n / 100000) / 10).."M"
	end

	if (a >= 10000) then
		return TrimNum(math.Round(n / 100) / 10).."K"
	end

	return TrimNum(n)
end

local function ShortDuration(sec)
	sec = math.Round(sec)
	local a = math.abs(sec)

	if (a >= 86400) then return TrimNum(math.Round(sec / 8640) / 10)..L("gcUnitDay") end
	if (a >= 3600) then return TrimNum(math.Round(sec / 360) / 10)..L("gcUnitHour") end
	if (a >= 60) then return TrimNum(math.Round(sec / 6) / 10)..L("gcUnitMin") end

	return TrimNum(sec)..L("gcUnitSec")
end

local PANEL = {}

AccessorFunc(PANEL, "min", "Min")
AccessorFunc(PANEL, "max", "Max")
AccessorFunc(PANEL, "decimals", "Decimals")
AccessorFunc(PANEL, "suffix", "Suffix")
AccessorFunc(PANEL, "format", "Format")
AccessorFunc(PANEL, "unbounded", "Unbounded", FORCE_BOOL)
AccessorFunc(PANEL, "allowEmpty", "AllowEmpty", FORCE_BOOL)

function PANEL:SetAccent(col) self.accent = col end
function PANEL:GetAccent() return self.accent or GC.colors.red end

function PANEL:Init()
	self:SetMin(0)
	self:SetMax(100)
	self:SetDecimals(0)
	self:SetSuffix("")
	self:SetUnbounded(false)
	self:SetAllowEmpty(false)
	self:SetCursor("sizewe")
	self:SetMouseInputEnabled(true)

	self.value = nil
	self.curFrac = 0
	self.dragging = false
	self.hoverFrac = 0
	self.hot = 0
end

function PANEL:SetRange(min, max, decimals)
	self:SetMin(min or 0)
	self:SetMax(max or 100)
	self:SetDecimals(decimals or 0)

	return self
end

function PANEL:GetStep()
	local d = self:GetDecimals() or 0

	return self.step or (d <= 0 and 1 or 10 ^ -d)
end

function PANEL:SetStep(step)
	self.step = step

	return self
end

function PANEL:Snap(n)
	local step = self:GetStep()
	if (step and step > 0) then
		n = math.Round(n / step) * step
	end

	local d = self:GetDecimals() or 0
	local m = 10 ^ math.max(0, d)

	return math.Round(n * m) / m
end

function PANEL:Clamp(n)
	n = math.max(n, self:GetMin())
	if (!self:GetUnbounded()) then
		n = math.min(n, self:GetMax())
	end

	return n
end

function PANEL:GetValue() return self.value end

function PANEL:SetValue(n, bSilent)
	if (n == nil or n == "") then
		if (self:GetAllowEmpty()) then
			self.value = nil
		else
			self.value = self:Clamp(self:GetMin())
		end
	else
		n = tonumber(n)
		if (!n) then return self end

		self.value = self:Snap(self:Clamp(n))
	end

	if (!bSilent and self.OnValueChanged) then
		self:OnValueChanged(self.value)
	end

	return self
end

function PANEL:BigRange()
	if (self:GetUnbounded()) then return true end

	return (self:GetMax() - self:GetMin()) > BIG_SPAN
end

function PANEL:GetFraction()
	local lo, hi = self:GetMin(), self:GetMax()
	if (hi <= lo) then return 0 end

	local v = math.Clamp(self.value or lo, lo, hi)

	if (self:BigRange()) then
		return math.log(1 + v - lo) / math.log(1 + hi - lo)
	end

	return math.Clamp((v - lo) / (hi - lo), 0, 1)
end

function PANEL:PlainValue()
	if (self.value == nil) then return "" end

	local d = self:GetDecimals() or 0

	return (d <= 0) and tostring(math.Round(self.value)) or string.format("%."..d.."f", self.value)
end

function PANEL:FormatValue(n)
	local fmt = self:GetFormat()

	if (fmt == "money") then return string.Comma(math.Round(n)) end
	if (fmt == "duration") then return ShortDuration(n) end

	local d = self:GetDecimals() or 0

	return (d <= 0) and tostring(math.Round(n)) or string.format("%."..d.."f", n)
end

function PANEL:GetDisplayText()
	if (self.value == nil) then return "—" end

	return self:FormatValue(self.value)..(self:GetSuffix() != "" and (" "..self:GetSuffix()) or "")
end

function PANEL:ReadoutW()
	surface.SetFont(GC.GetFont("val", 19))
	return math.max(GC.Scale(54), surface.GetTextSize(self:GetDisplayText()) + GC.Scale(22))
end

function PANEL:TrackW()
	if (self:GetTall() <= GC.Scale(16)) then return 0 end

	return math.max(0, self:GetWide() - self:ReadoutW() - GC.Scale(10))
end

function PANEL:BeginEdit()
	if (IsValid(self.entry)) then return end

	playPress(self)

	local entry = self:Add("ixGratuaEntry")
	entry:SetText(self:PlainValue())
	entry:RequestFocus()
	entry:SelectAll()

	entry.OnEnter = function(s) self:CommitEdit(s:GetValue()) end

	local baseKeyTyped = entry.OnKeyCodeTyped
	entry.OnKeyCodeTyped = function(s, key)
		if (key == KEY_ESCAPE) then
			self:EndEdit()

			return true
		end

		if (baseKeyTyped) then return baseKeyTyped(s, key) end
	end

	self.entryFocused = false
	self.entry = entry
	self:InvalidateLayout()
end

function PANEL:CommitEdit(text)
	if (!IsValid(self.entry)) then return end

	text = string.Trim(tostring(text or ""))

	if (text == "" and self:GetAllowEmpty()) then
		self:SetValue(nil)
	else
		local n = tonumber((text:gsub("[%s,]", "")))
		if (n) then
			self:SetValue(n)
		end
	end

	self:EndEdit()

	if (self.OnValueFinal) then
		self:OnValueFinal(self.value)
	end
end

function PANEL:EndEdit()
	if (IsValid(self.entry)) then
		self.entry:Remove()
		self.entry = nil
	end
end

function PANEL:PerformLayout(w, h)
	if (IsValid(self.entry)) then
		self.entry:SetPos(0, 0)
		self.entry:SetSize(w, h)
	end
end

function PANEL:DragTo(x)
	local trackW = self:TrackW()
	if (trackW <= 0) then return end
	local frac = math.Clamp(x / trackW, 0, 1)
	self:SetValue(self:GetMin() + frac * (self:GetMax() - self:GetMin()))
end

function PANEL:DragScale()
	if (input.IsKeyDown(KEY_LSHIFT)) then return 0.2 end
	if (input.IsKeyDown(KEY_LCONTROL)) then return 5 end

	return 1
end

function PANEL:DragMove(x)
	local dx = x - (self.dragX or x)
	self.dragX = x
	if (dx == 0) then return end

	local trackW = self:TrackW()
	if (trackW <= 0) then return end

	local accum = self.dragAccum or self.value or self:GetMin()

	if (self:BigRange()) then
		local mag = math.max(math.abs(accum), (self:GetMax() - self:GetMin()) * 0.002, self:GetStep())
		accum = accum + dx * mag * 0.01 * self:DragScale()
	else
		local range = self:GetMax() - self:GetMin()
		if (range <= 0) then return end

		accum = accum + dx * (range / trackW) * self:DragScale()
	end

	self.dragAccum = self:Clamp(accum)
	self:SetValue(self.dragAccum)
end

function PANEL:OnMousePressed(code)
	if (code == MOUSE_RIGHT) then
		if (self:GetAllowEmpty()) then
			self:SetValue(nil)
			if (self.OnValueFinal) then
				self:OnValueFinal(self.value)
			end
		end

		return
	end

	if (code != MOUSE_LEFT) then return end

	if (self:CursorPos() >= self:TrackW()) then
		self:BeginEdit()

		return
	end

	playPress(self)
	self.dragging = true
	self.dragX = self:CursorPos()
	self:MouseCapture(true)

	if (self:DragScale() == 1 and !self:BigRange()) then
		self:DragTo(self:CursorPos())
	end

	self.dragAccum = self.value
end

function PANEL:OnMouseReleased()
	if (!self.dragging) then return end

	self.dragging = false
	self.dragAccum = nil
	self:MouseCapture(false)

	if (self.OnValueFinal) then
		self:OnValueFinal(self.value)
	end
end

function PANEL:OnMouseWheeled(delta)
	local shift = input.IsKeyDown(KEY_LSHIFT)
	local ctrl = input.IsKeyDown(KEY_LCONTROL)
	if (!shift and !ctrl) then return false end

	self:SetValue((self.value or self:GetMin()) + delta * self:GetStep() * (ctrl and 10 or 1))

	if (self.OnValueFinal) then
		self:OnValueFinal(self.value)
	end

	return true
end

function PANEL:OnCursorMoved()
	self:SetCursor((self:CursorPos() >= self:TrackW()) and "ibeam" or "sizewe")
end

function PANEL:OnCursorEntered() playHover(self) end

function PANEL:Think()
	if (IsValid(self.entry)) then
		if (self.entry:HasFocus()) then
			self.entryFocused = true
		elseif (self.entryFocused) then
			self:CommitEdit(self.entry:GetValue())
		end

		return
	end

	if (!self.dragging) then return end

	if (!input.IsMouseDown(MOUSE_LEFT)) then
		self:OnMouseReleased()

		return
	end

	self:DragMove(self:CursorPos())
end

function PANEL:Paint(w, h)
	local c = GC.colors

	if (IsValid(self.entry)) then return end

	local hovered = self:IsHovered()
	self.hoverFrac = GC.Approach(self.hoverFrac, hovered and 1 or 0)
	self.curFrac = GC.Approach(self.curFrac, self:GetFraction(), 12)

	local trackW = self:TrackW()
	self.hot = GC.Approach(
		self.hot,
		(self.dragging and 1) or (hovered and self:CursorPos() < trackW and 0.5) or 0
	)

	local tickFont = GC.GetFont("sub", 11)
	if (trackW > 0) then
		GC.DrawText(
			self:FormatBound(self:GetMin()),
			tickFont,
			GC.Scale(2),
			GC.Scale(2),
			c.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)

		if (!self:GetUnbounded()) then
			GC.DrawText(
				self:FormatBound(self:GetMax()),
				tickFont,
				trackW - GC.Scale(2),
				GC.Scale(2),
				c.txFaint,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_TOP
			)
		end

		local th = math.max(0, math.min(h - GC.Scale(16), GC.Scale(12)))
		if (th > 0) then
			local thumbSize = math.min(trackW, th + GC.Scale(5) + GC.Scale(8) * self.hot)
			local trackY = math.Clamp(h * 0.64, thumbSize * 0.5, h - thumbSize * 0.5)
			GC.DrawSliderTrack(
				0,
				trackY - th * 0.5,
				trackW,
				th,
				self.value != nil and self.curFrac or 0,
				self:GetAccent(),
				self.hot
			)
		end
	end

	if (self.dragging) then
		local hint = input.IsKeyDown(KEY_LSHIFT) and L("gcDragFine") or (input.IsKeyDown(KEY_LCONTROL) and L("gcDragFast") or nil)
		if (hint) then
			GC.DrawText(hint, tickFont, trackW * 0.5, GC.Scale(2), c.amber, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
		end
	end

	local overValue = hovered and self:CursorPos() >= trackW
	local valCol = (self.value == nil) and c.txFaint or (overValue and c.redHot or c.tx)
	local valFont = GC.GetFont("val", 19)
	GC.DrawText(self:GetDisplayText(), valFont, w, h * 0.5, valCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

	if (overValue) then
		surface.SetFont(valFont)
		local vw = surface.GetTextSize(self:GetDisplayText())
		surface.SetDrawColor(c.redHot)
		surface.DrawRect(w - vw, h - GC.Scale(3), vw, math.max(1, GC.Scale(1)))
	end
end

function PANEL:FormatBound(n)
	local fmt = self:GetFormat()

	if (fmt == "duration") then return ShortDuration(n) end

	if (self:BigRange() or fmt == "money") then
		return ShortNum(math.Round(n))
	end

	local d = self:GetDecimals() or 0
	return (d <= 0) and tostring(math.Round(n)) or string.format("%."..d.."f", n)
end

vgui.Register("ixGratuaNumberSlider", PANEL, "EditablePanel")
