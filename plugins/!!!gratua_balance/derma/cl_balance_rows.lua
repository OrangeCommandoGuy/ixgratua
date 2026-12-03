local PLUGIN = PLUGIN
local BAL = ix.balance
local UI = ix.balance.ui

local function Scale(px)
	return ix.gratua.Scale(px)
end

local CARD = {}

function CARD:Init()
	self.spark = self:Add("ixBalanceSpark")
	self.chips = {}
	self.compact = true
	self.selected = false
	self.hoverFrac = 0
	self:SetMouseInputEnabled(true)
	self:SetCursor("hand")
end

function CARD:SetIndicator(def, result, series, opts)
	opts = opts or {}

	self.def = def
	self.result = result
	self.compact = opts.compact != false
	self.selected = opts.selected == true
	self.accent = PLUGIN:BandAccent(result)

	self.spark:SetSeries(series or {})
	self.spark:SetAccent(self.accent or "cyan")

	if (def.band and def.kind == "value") then
		self.spark:SetBand(def.band[1], def.band[2])
	else
		self.spark:SetBand(nil, nil)
	end

	self.spark:SetVisible(def.spark == true or (series and #series > 1))

	for _, chip in ipairs(self.chips) do
		if (IsValid(chip)) then
			chip:Remove()
		end
	end

	self.chips = {}

	if (opts.chips) then
		for _, tunerID in ipairs(def.moves or {}) do
			if (PLUGIN:TunerDef(tunerID)) then
				local chip = self:Add("ixBalanceButton")
				chip:SetVariant("ghost")
				chip:SetLabel(PLUGIN:TunerLabel(tunerID), 12)
				chip:SizeToLabel(16)
				chip:SetTall(Scale(UI.CHIP_H))
				chip.DoClick = function()
					if (self.OnChip) then
						self:OnChip(tunerID)
					end
				end

				self.chips[#self.chips + 1] = chip
			end
		end
	end

	self:SetTall(Scale(self.compact and UI.CARD_H or UI.CARD_DETAIL_H))
	self:InvalidateLayout()

	return self
end

function CARD:PerformLayout(w, h)
	local pad = Scale(UI.CARD_PAD)
	local sparkH = Scale(self.compact and UI.SPARK_H or UI.SPARK_DETAIL_H)
	local chipH = (#self.chips > 0) and Scale(UI.CHIP_H) or 0
	local y = h - pad - sparkH

	self.spark:SetPos(pad, y)
	self.spark:SetSize(w - pad * 2, sparkH)

	if (chipH > 0) then
		local x = pad
		local chipY = y - chipH - Scale(6)

		for _, chip in ipairs(self.chips) do
			if (IsValid(chip)) then
				chip:SetPos(x, chipY)
				x = x + chip:GetWide() + Scale(6)
			end
		end
	end
end

function CARD:VerdictLines(font, maxW)
	local text = PLUGIN:Verdict(self.def, self.result)

	if (self.verdictText != text or self.verdictW != maxW) then
		self.verdictText = text
		self.verdictW = maxW
		self.verdictLines = ix.gratua.WrapText(text, font, maxW)
	end

	return self.verdictLines
end

function CARD:Paint(w, h)
	local GC = ix.gratua
	local pad = Scale(UI.CARD_PAD)

	self.hoverFrac = GC.Approach(self.hoverFrac, self:IsHovered() and 1 or 0)

	GC.DrawSurfacePanel(
		0,
		0,
		w,
		h,
		{alpha = 235, sel = self.selected and 1 or 0, hot = self.hoverFrac, shadow = false}
	)

	local def, result = self.def, self.result
	if (!def) then
		return
	end

	PLUGIN:PaintDot(pad + Scale(6), pad + Scale(8), self.accent)
	GC.DrawTracked(
		PLUGIN:IndicatorLabel(def.id):utf8upper(),
		GC.GetFont("sub", 11),
		pad + Scale(20),
		pad + Scale(2),
		GC.colors.txDim,
		0.12
	)

	local bandText = PLUGIN:BandText(def)
	if (bandText != "") then
		GC.DrawText(bandText, GC.GetFont("cond", 11), w - pad, pad + Scale(2), GC.colors.txFaint, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
	end

	local valueFont = GC.GetFont("disp", self.compact and 26 or 34)
	local valueText = "—"

	if (def.kind != "value") then
		valueText = tostring(result and result.count or 0)
	elseif (result and result.v != nil) then
		valueText = PLUGIN:FormatValue(result.v, def)
	end

	local valueColor = (result and result.band != "nodata") and GC.colors.tx or GC.colors.txFaint
	local valueY = pad + Scale(20)

	GC.DrawText(valueText, valueFont, pad, valueY, valueColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	surface.SetFont(valueFont)
	local valueW, valueH = surface.GetTextSize(valueText)

	local unit = (def.kind == "value") and PLUGIN:UnitLabel(def.unit) or L("balKindEntries")
	local unitX = pad + valueW + Scale(8)

	if (unit != "") then
		GC.DrawText(
			unit,
			GC.GetFont("cond", 13),
			unitX,
			valueY + valueH - Scale(4),
			GC.colors.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_BOTTOM
		)
	end

	local trend = PLUGIN:TrendText(result)
	if (trend) then
		GC.DrawText(trend, GC.GetFont("sub", 11), w - pad, valueY + Scale(4), GC.colors.txFaint, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
	end

	local spread = PLUGIN:SpreadText(def, result)
	if (spread and !self.compact) then
		GC.DrawText(
			spread,
			GC.GetFont("sub", 11),
			w - pad,
			valueY + Scale(20),
			GC.colors.txFaint,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_TOP
		)
	end

	local verdictFont = GC.GetFont("cond", 13)
	local lines = self:VerdictLines(verdictFont, w - pad * 2)
	local lineY = valueY + valueH + Scale(2)
	local lineH = Scale(16)

	for index = 1, math.min(#lines, UI.VERDICT_LINES) do
		GC.DrawText(lines[index], verdictFont, pad, lineY, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		lineY = lineY + lineH
	end
end

PLUGIN:Pressable(CARD)
vgui.Register("ixBalanceCard", CARD, "EditablePanel")

local TUNER = {}

function TUNER:Init()
	self:SetTall(Scale(UI.TUNER_ROW_H))
	self:SetMouseInputEnabled(true)

	self.apply = self:Add("ixBalanceButton")
	self.apply:SetVariant("solid")
	self.apply:SetLabel(L("balApply"), 13)
	self.apply.DoClick = function()
		self:Apply()
	end

	self.reset = self:Add("ixBalanceButton")
	self.reset:SetLabel(L("balReset"), 13)
	self.reset.DoClick = function()
		if (self.def) then
			PLUGIN:RequestReset(self.def.id)
			self.pendingAt = CurTime()
		end
	end
end

function TUNER:SetTuner(def, entry, bCanManage)
	if (self.def and self.def.id != def.id) then
		self.pendingAt = nil
	end

	self.def = def
	self.entry = entry or {}
	self.canManage = bCanManage == true
	self.draft = nil

	if (IsValid(self.control)) then
		self.control:Remove()
	end

	if (def.kind == "bool") then
		local toggle = self:Add("ixGratuaToggle")
		toggle:SetState(self.entry.value == true)
		toggle.OnChanged = function(_, state)
			self.draft = state
		end

		self.control = toggle
	else
		local slider = self:Add("ixGratuaNumberSlider")
		slider:SetRange(def.min or 0, def.max or 100, def.decimals or 0)
		slider:SetStep(def.step)

		if (def.format == "money" or def.format == "duration") then
			slider:SetFormat(def.format)
		end

		slider:SetAllowEmpty(false)
		slider:SetValue(tonumber(self.entry.value) or def.default or 0, true)
		slider.OnValueChanged = function(_, value)
			self.draft = value
		end
		slider.OnValueFinal = function(_, value)
			self.draft = value
		end

		self.control = slider
	end

	self.apply:SetDisabled(!self.canManage)
	self.reset:SetDisabled(!self.canManage)
	self:InvalidateLayout()

	return self
end

function TUNER:Draft()
	if (self.draft != nil) then
		return self.draft
	end

	return self.entry.value
end

function TUNER:Apply()
	if (!self.def or !self.canManage) then
		return
	end

	local value = self:Draft()

	if (value == nil) then
		return
	end

	PLUGIN:RequestApply(self.def.id, value)
	self.pendingAt = CurTime()
end

function TUNER:IsArmed()
	if (!self.def) then
		return false
	end

	if (PLUGIN:IsPending(self.def.id)) then
		return true
	end

	if (IsValid(self.control) and self.control.dragging) then
		return true
	end

	return self.draft != nil and self.draft != self.entry.value
end

function TUNER:PerformLayout(w, h)
	local labelW = math.floor(w * UI.LABEL_FRAC)
	local buttonW = Scale(UI.BUTTON_W)
	local buttonH = Scale(UI.BUTTON_H)
	local gap = Scale(8)
	local controlX = labelW + gap
	local controlW = w - controlX - buttonW * 2 - gap * 3
	local bBool = self.def and self.def.kind == "bool"
	local controlH = bBool and Scale(34) or Scale(38)
	local controlY = math.floor((h - Scale(8) - controlH) * 0.5)

	if (IsValid(self.control)) then
		self.control:SetPos(controlX, controlY)
		self.control:SetSize(bBool and Scale(90) or controlW, controlH)
	end

	local buttonY = math.floor((h - Scale(8) - buttonH) * 0.5)

	self.apply:SetPos(w - buttonW * 2 - gap, buttonY)
	self.apply:SetSize(buttonW, buttonH)

	self.reset:SetPos(w - buttonW, buttonY)
	self.reset:SetSize(buttonW, buttonH)
end

function TUNER:Think()
	if (self.draft != nil and !PLUGIN:IsPending(self.def and self.def.id) and self.draft == self.entry.value) then
		self.draft = nil
	end
end

function TUNER:Paint(w, h)
	local GC = ix.gratua
	local def = self.def
	if (!def) then
		return
	end

	local labelW = math.floor(w * UI.LABEL_FRAC) - Scale(8)
	local labelFont = GC.GetFont("label", 15)
	local descFont = GC.GetFont("cond", 12)
	local subFont = GC.GetFont("sub", 11)

	GC.DrawText(
		GC.editor.Ellipsize(PLUGIN:TunerLabel(def.id), labelFont, labelW),
		labelFont,
		0,
		Scale(12),
		GC.colors.tx,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local desc = PLUGIN:TunerDesc(def.id)
	if (desc) then
		GC.DrawText(
			GC.editor.Ellipsize(desc, descFont, labelW),
			descFont,
			0,
			Scale(32),
			GC.colors.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
	end

	local footer = L("balDefault", PLUGIN:FormatTuner(def.default, def))

	if (def.adopted) then
		footer = footer.."  ·  "..def.config
	end

	GC.DrawText(
		GC.editor.Ellipsize(footer, subFont, labelW),
		subFont,
		0,
		Scale(50),
		GC.colors.txFaint,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local pillX = math.floor(w * UI.LABEL_FRAC) + Scale(8)
	local pillY = h - Scale(20)

	if (PLUGIN:IsPending(def.id)) then
		GC.DrawText(L("balPending"), subFont, pillX, pillY, GC.Accent("amber").main, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	elseif (self.pendingAt and (CurTime() - self.pendingAt) < UI.APPLIED_FLASH) then
		GC.DrawText(L("balApplied"), subFont, pillX, pillY, GC.Accent("green").main, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	elseif (self.entry.suggested != nil and self.entry.suggested != self.entry.value) then
		local why = self.entry.why and PLUGIN:IndicatorLabel(self.entry.why) or ""
		GC.DrawText(
			L("balSuggested", PLUGIN:FormatTuner(self.entry.suggested, def), why),
			subFont,
			pillX,
			pillY,
			GC.Accent("amber").main,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
	end

	surface.SetDrawColor(GC.WithAlpha(GC.colors.lineRest, 45))
	surface.DrawRect(0, h - 1, w, 1)
end

vgui.Register("ixBalanceTunerRow", TUNER, "EditablePanel")

local ADVICE = {}

function ADVICE:Init()
	self:SetTall(Scale(UI.ADVICE_ROW_H))
	self:SetMouseInputEnabled(true)

	self.apply = self:Add("ixBalanceButton")
	self.apply:SetVariant("solid")
	self.apply:SetLabel(L("balApply"), 13)
	self.apply.DoClick = function()
		if (self.item and self.canManage) then
			PLUGIN:RequestApply(self.item.tuner, self.item.suggested)
			self.pendingAt = CurTime()
		end
	end
end

function ADVICE:SetAdvice(item, bCanManage)
	self.item = item
	self.canManage = bCanManage == true
	self.apply:SetVariant(item and item.alternative and "outline" or "solid")
	self.apply:SetDisabled(!self.canManage)

	return self
end

function ADVICE:PerformLayout(w, h)
	local buttonW = Scale(UI.BUTTON_W)
	local buttonH = Scale(UI.BUTTON_H)

	self.apply:SetPos(w - buttonW, math.floor((h - Scale(8) - buttonH) * 0.5))
	self.apply:SetSize(buttonW, buttonH)
end

function ADVICE:Paint(w, h)
	local GC = ix.gratua
	local item = self.item
	if (!item) then
		return
	end

	local tuner = PLUGIN:TunerDef(item.tuner)
	local indicator = PLUGIN:IndicatorDef(item.indicator)
	if (!tuner or !indicator) then
		return
	end

	local textW = w - Scale(UI.BUTTON_W) - Scale(40)
	local line = L(
		"balAdvisorLine",
		PLUGIN:TunerLabel(item.tuner),
		PLUGIN:FormatTuner(item.suggested, tuner),
		PLUGIN:FormatTuner(item.current, tuner)
	)
	local why = L(
		"balAdvisorWhy",
		PLUGIN:IndicatorLabel(item.indicator),
		PLUGIN:FormatValue(item.observed, indicator),
		PLUGIN:FormatValue(indicator.band and indicator.band[1] or 0, indicator),
		PLUGIN:FormatValue(indicator.band and indicator.band[2] or 0, indicator)
	)

	if (item.alternative) then
		line = L("balAdvisorAlternative", line)
	end

	PLUGIN:PaintDot(Scale(10), Scale(18), (item.score or 0) >= UI.SCORE_FAIR and "amber" or "red")
	GC.DrawText(
		GC.editor.Ellipsize(line, GC.GetFont("label", 14), textW),
		GC.GetFont("label", 14),
		Scale(24),
		Scale(10),
		GC.colors.tx,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		GC.editor.Ellipsize(why, GC.GetFont("cond", 12), textW),
		GC.GetFont("cond", 12),
		Scale(24),
		Scale(30),
		GC.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local pill = L("balConfidence", tostring(math.Round((item.confidence or 0) * 100)))

	if (PLUGIN:IsPending(item.tuner)) then
		pill = L("balPending")
	elseif (self.pendingAt and (CurTime() - self.pendingAt) < UI.APPLIED_FLASH) then
		pill = L("balApplied")
	end

	GC.DrawText(pill, GC.GetFont("sub", 11), Scale(24), Scale(48), GC.colors.txFaint, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	surface.SetDrawColor(GC.WithAlpha(GC.colors.lineRest, 45))
	surface.DrawRect(0, h - 1, w, 1)
end

vgui.Register("ixBalanceAdviceRow", ADVICE, "EditablePanel")
