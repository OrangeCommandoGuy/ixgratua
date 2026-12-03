local GC = ix.gratua
local setNativeText = FindMetaTable("Panel").SetText

local TT = 0.76
local function TS(px) return GC.Scale(px * TT) end
local BACKDROP = Color(26, 21, 19, 246)

local SHADOW_GROW = 12
local SHADOW_RADIUS = 28
local SHADOW_SPREAD = 34
local SHADOW_ALPHA = 220

local TOOLTIP_LIFT = 6
local BACKDROP_MINIMAL = Color(26, 21, 19, 229)
local TOOLTIP_FIT_H = 0.86
local TOOLTIP_FIT_W = 0.42

local CONTENT_MIN = 250
local CONTENT_MAX = 540
local ROW_PAD_Y = 10

local function AnchorToEntity(entity, w, h)
	local top = entity:LocalToWorld(entity:OBBCenter())
	top.z = entity:GetPos().z + entity:OBBMaxs().z + TOOLTIP_LIFT

	local screen = top:ToScreen()

	if (!screen.visible) then return nil end

	local gap = TS(20)
	local edge = TS(6)

	if (screen.y - h - gap >= edge) then
		return math.Clamp(screen.x - w * 0.5, edge, ScrW() - w - edge), screen.y - h - gap
	end

	local mid = entity:LocalToWorld(entity:OBBCenter()):ToScreen()
	local y = math.Clamp(mid.y - h * 0.5, edge, ScrH() - h - edge)
	local right = mid.x + gap

	if (right + w <= ScrW() - edge) then
		return right, y
	end

	return math.Clamp(mid.x - gap - w, edge, ScrW() - w - edge), y
end

local function TF(style, px, blur, scan)
	return GC.GetFont(style, px * TT, blur and blur * TT or nil, scan)
end

local function DottedLeader(x, y, w, color)
	if (w <= 0) then return end
	local dot = math.max(1, TS(2))
	local step = dot + TS(5)
	surface.SetDrawColor(color.r, color.g, color.b, color.a or 255)

	local px = x
	while (px < x + w) do
		surface.DrawRect(px, y, dot, dot)
		px = px + step
	end
end

local function DrawTag(x, y, text, font, bg, fg)
	surface.SetFont(font)
	local tw, th = surface.GetTextSize(text)
	local padX, padY = TS(11), TS(4)
	local w, h = tw + padX * 2, th + padY * 2
	local cut = TS(8)

	GC.DrawPoly({
		{x = x, y = y},
		{x = x + w, y = y},
		{x = x + w, y = y + h},
		{x = x + cut, y = y + h},
		{x = x, y = y + h - cut}
	}, bg)

	draw.SimpleText(text, font, x + padX, y + h * 0.5, fg, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	return w, h
end

local function GroupDivider(x, y, w, accent)
	accent = accent or GC.colors.red

	surface.SetDrawColor(GC.WithAlpha(accent, 40))
	surface.DrawRect(x, y, w, math.max(1, TS(1)))
end

local function TextBlock(row, text, font, avail, padY)
	local lines, widest, lineH = GC.WrapText(text, font, avail)

	row.lines, row.lineFont, row.lineH = lines, font, lineH
	row:SetTall(#lines * lineH + padY)

	return widest
end

local function LayoutRows(panel, padL, padT, padR, padB, minW, maxW)
	local children = panel:GetChildren()
	local innerW = 0

	for _, v in ipairs(children) do
		if (IsValid(v)) then
			innerW = math.max(innerW, v.desiredW or v:GetWide())
		end
	end

	innerW = math.Clamp(innerW, minW, maxW)

	local totalH = 0

	for _, v in ipairs(children) do
		if (IsValid(v)) then
			v:SetWide(innerW)

			if (v.Reflow) then
				v:Reflow(innerW)
			end

			local _, marginT, _, marginB = v:GetDockMargin()
			totalH = totalH + v:GetTall() + (marginT or 0) + (marginB or 0)
		end
	end

	panel:SetSize(innerW + padL + padR, totalH + padT + padB)

	return panel:GetWide(), panel:GetTall()
end

do
	local PANEL = {}

	AccessorFunc(PANEL, "backgroundColor", "BackgroundColor")
	AccessorFunc(PANEL, "maxWidth", "MaxWidth", FORCE_NUMBER)
	AccessorFunc(PANEL, "bNoMinimal", "MinimalHidden", FORCE_BOOL)

	function PANEL:Init()
		self.maxWidth = TS(CONTENT_MAX)
		self.bNoMinimal = false
		self.bMinimal = false
		self.bImportant = false
		self:SetText("")
		self.tipAlign = 4
		self.lines, self.lineH = {}, 0

		self:SetFont(TF("cond", 17))
		self:SetTextColor(GC.colors.tx)
		self:SetTextInset(TS(16), 0)
		self:SetContentAlignment(4)
		self:Dock(TOP)
		self:DockMargin(0, 0, 0, TS(2))
	end

	function PANEL:IsMinimal() return self.bMinimal end

	function PANEL:SetText(text)
		self.tipText = tostring(text or "")
		setNativeText(self, "")
	end

	function PANEL:GetText() return self.tipText or "" end

	function PANEL:SetContentAlignment(align)
		self.tipAlign = tonumber(align) or 4
	end

	function PANEL:SetImportant()
		self.bImportant = true
		self:SetFont(TF("disp", 26))
		self:SetTextColor(GC.colors.red)
	end

	function PANEL:SetBackgroundColor(color)
		local parent = self:GetParent()
		local fallback = IsValid(parent) and parent.accentColor or GC.colors.red

		self.backgroundColor = table.Copy(color or fallback)
	end

	function PANEL:Reflow(contentW)
		local inset = self:GetTextInset()
		local avail = math.max(TS(40), contentW - inset * 2)

		return TextBlock(self, self:GetText(), self:GetFont(), avail, TS(ROW_PAD_Y)) + inset * 2
	end

	function PANEL:SizeToContents()
		self.desiredW = self:Reflow(self.maxWidth)
		self:SetWide(self.desiredW)
	end

	function PANEL:PaintBackground() end

	function PANEL:PaintText(w, h)
		local lines = self.lines
		if (!lines or #lines == 0) then return end

		local font = self:GetFont()
		local inset = self:GetTextInset()
		local column = ((self.tipAlign or 4) - 1) % 3
		local x, align = inset, TEXT_ALIGN_LEFT

		if (column == 1) then
			x, align = w * 0.5, TEXT_ALIGN_CENTER
		elseif (column == 2) then
			x, align = w - inset, TEXT_ALIGN_RIGHT
		end

		local fade = self.tipAlpha or 1
		local base = self:GetTextColor() or GC.colors.tx
		local color = GC.WithAlpha(base, (base.a or 255) * fade)
		local shadow = self.tipShadow and math.max(1, TS(2))
		local shadowColor = shadow and GC.WithAlpha(GC.colors.ink, 235 * fade)
		local y = (h - #lines * self.lineH) * 0.5

		for i = 1, #lines do
			if (shadow) then
				GC.DrawText(lines[i], font, x + shadow, y + shadow, shadowColor, align)
			end
			GC.DrawText(lines[i], font, x, y, color, align)
			y = y + self.lineH
		end
	end

	function PANEL:Paint(w, h)
		if (self.backgroundColor) then
			surface.SetDrawColor(self.backgroundColor.r, self.backgroundColor.g, self.backgroundColor.b, 22)
			surface.DrawRect(0, 0, w, h)

			surface.SetDrawColor(self.backgroundColor)
			surface.DrawRect(0, 0, math.max(1, TS(2)), h)
		end

		self:PaintText(w, h)
	end

	vgui.Register("ixTooltipRow", PANEL, "DLabel")
end

do
	local animationTime = 0.6
	local PANEL_BASE = baseclass.Get("Panel")
	local PANEL = {}

	AccessorFunc(PANEL, "entity", "Entity")
	AccessorFunc(PANEL, "mousePadding", "MousePadding", FORCE_NUMBER)
	AccessorFunc(PANEL, "bDrawArrow", "DrawArrow", FORCE_BOOL)
	AccessorFunc(PANEL, "arrowColor", "ArrowColor")
	AccessorFunc(PANEL, "bHideArrowWhenRaised", "HideArrowWhenRaised", FORCE_BOOL)
	AccessorFunc(PANEL, "bArrowFollowEntity", "ArrowFollowEntity", FORCE_BOOL)

	function PANEL:Init()
		self.fraction = 0
		self.mousePadding = TS(18)
		self.accentColor = GC.colors.red
		self.bHideArrowWhenRaised = true
		self.bArrowFollowEntity = true
		self.bMinimal = false

		self.lastX, self.lastY = self:GetCursorPosition()

		self:SetAlpha(0)
		self:SetSize(0, 0)
		self:SetDrawOnTop(true)
		self:ApplyDockPadding()

		self:CreateAnimation(animationTime, {
			index = 1,
			target = {fraction = 1},
			easing = "outQuint",
			Think = function(animation, panel)
				panel:SetAlpha(panel.fraction * 255)
			end
		})
	end

	function PANEL:ApplyDockPadding()
		self:DockPadding(TS(26), TS(15), TS(22), TS(14))
	end

	function PANEL:IsMinimal() return self.bMinimal end

	function PANEL:Add(...)
		local panel = PANEL_BASE.Add(self, ...)
		panel:SetPaintedManually(true)
		return panel
	end

	function PANEL:AddRow(id)
		local panel = self:Add("ixTooltipRow")
		panel.id = id
		panel:SetZPos(#self:GetChildren() * 10)
		return panel
	end

	function PANEL:AddRowAfter(after, id)
		local panel = self:AddRow(id)
		after = self:GetRow(after)
		if (IsValid(after)) then
			panel:SetZPos(after:GetZPos() + 1)
		end

		return panel
	end

	function PANEL:GetRow(id)
		for _, v in ipairs(self:GetChildren()) do
			if (IsValid(v) and v.id == id) then
				return v
			end
		end
	end

	function PANEL:AddCardRow(id, tall, paint)
		local row = self:Add("Panel")
		row.id = id
		row:Dock(TOP)
		row:SetTall(tall)
		row:SetZPos(#self:GetChildren() * 10)
		row.Paint = paint
		row.desiredW = 0
		return row
	end

	function PANEL:AddHeader(item)
		local title = (item.GetName and item:GetName()) or (item.name and L(item.name)) or "—"
		title = tostring(title):utf8upper()

		local code = (item.uniqueID and tostring(item.uniqueID):upper():gsub("_", " · "))
			or GC.Codeify(title, 12)

		local equipped = item.GetData and item:GetData("equip")
		local tag = equipped and L("gcEquipped") or nil
		local tagBG, tagFG = GC.colors.green, GC.colors.ink

		local iconBox = TS(78)
		local gap = TS(16)

		local row = self:Add("Panel")
		row.id = "name"
		row:Dock(TOP)
		row:SetTall(iconBox + TS(20))
		row:SetZPos(#self:GetChildren() * 10)

		local icon
		if (item.GetModel and item:GetModel()) then
			icon = vgui.Create("ModelImage", row)
			icon:SetModel(item:GetModel())
			icon:SetMouseInputEnabled(false)
			icon:SetPaintedManually(true)
			icon:SetSize(iconBox, iconBox)
			icon:SetPos(0, TS(10))
		end
		row.icon = icon

		function row:SetImportant() end
		function row:SetMaxWidth() end
		function row:SizeToContents() end
		function row:SetText(text) row.title = tostring(text or ""):utf8upper() end
		function row:SetBackgroundColor(color)
			if (color) then
				tag = tag or "•"
				tagBG = color
				tagFG = GC.colors.ink
			end
		end
		function row:GetBackgroundColor() return GC.colors.red end
		row.title = title

		function row:PerformLayout()
			if (IsValid(row.icon)) then
				row.icon:SetSize(iconBox, iconBox)
				row.icon:SetPos(0, TS(10))
			end
		end

		local function TitleFont(avail)
			local px = 38
			surface.SetFont(TF("disp", px))
			local tw = surface.GetTextSize(row.title)
			if (tw > avail and tw > 0) then
				px = math.max(22, math.floor(px * avail / tw))
			end

			return TF("disp", px), TF("disp", px, 6)
		end

		row.Paint = function(_, w, h)
			local tx = iconBox + gap

			local tagW = 0
			if (tag) then
				surface.SetFont(TF("label", 13))
				tagW = surface.GetTextSize(tag) + TS(22) + TS(16)
			end
			local avail = w - tx - TS(8) - tagW

			local n = GC.Notch(TS(12), "tr bl")
			GC.DrawNotchedRect(0, TS(10), iconBox, iconBox, GC.colors.bg2, n)
			if (IsValid(row.icon)) then
				row.icon:PaintManual()
			end

			GC.DrawNotchedBorder(
				0,
				TS(10),
				iconBox,
				iconBox,
				GC.WithAlpha(self.accentColor or GC.colors.red, 87),
				math.max(1, TS(1)),
				n
			)

			local f, fb = TitleFont(avail)
			GC.DrawGlowText(
				row.title,
				f,
				fb,
				tx,
				TS(20),
				GC.colors.red,
				GC.colors.redGlow,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)

			surface.SetFont(f)
			local _, titleH = surface.GetTextSize("A")
			GC.DrawAurText(
				code,
				TF("aur", 13),
				tx,
				TS(20) + titleH + TS(6),
				GC.WithAlpha(GC.colors.redMid, 200),
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)

			if (tag) then
				surface.SetFont(TF("label", 13))
				local tw = surface.GetTextSize(tag)
				DrawTag(w - tw - TS(22), TS(12), tag, TF("label", 13), tagBG, tagFG)
			end
		end

		surface.SetFont(TF("disp", 38))
		local titleW = surface.GetTextSize(title)
		local codeW = GC.AurTextSize(code, TF("aur", 13))
		local tagW = TS(40)
		if (tag) then
			surface.SetFont(TF("label", 13))
			tagW = surface.GetTextSize(tag) + TS(40)
		end
		row.desiredW = iconBox + gap + math.max(titleW, codeW) + tagW

		return row
	end

	function PANEL:AddSubtitle(text)
		text = tostring(text or ""):utf8upper()
		local font = TF("val", 18)
		local tickW = TS(8)
		local inset = tickW + TS(12)

		local row = self:AddCardRow("subtitle", TS(40), function(s, w, h)
			surface.SetDrawColor(GC.colors.red)
			surface.DrawRect(0, h * 0.5 - TS(7), tickW, TS(14))

			local y = (h - #s.lines * s.lineH) * 0.5

			for _, line in ipairs(s.lines) do
				GC.DrawText(line, font, inset, y, GC.colors.txDim)
				y = y + s.lineH
			end
		end)

		function row:Reflow(contentW)
			local widest = TextBlock(self, text, font, math.max(TS(40), contentW - inset - TS(2)), TS(16))

			self:SetTall(math.max(TS(40), self:GetTall()))
			self.contentW = inset + widest + TS(2)
		end

		row:Reflow(TS(CONTENT_MAX))
		row.desiredW = row.contentW

		return row
	end

	function PANEL:AddDescription(text)
		text = tostring(text or "")
		if (text == "") then return end

		local font = TF("body", 16)
		local inset = TS(14)

		local row = self:AddCardRow("description", 0, function(s, w, h)
			local y = TS(2)

			for _, line in ipairs(s.lines) do
				GC.DrawText(line, font, inset, y, GC.WithAlpha(GC.colors.txDim, 230))
				y = y + s.lineH
			end
		end)

		function row:Reflow(contentW)
			local widest = TextBlock(self, text, font, math.max(TS(40), contentW - inset * 2), TS(10))

			self.contentW = inset * 2 + widest
		end

		row:Reflow(TS(CONTENT_MAX))
		row.desiredW = row.contentW

		return row
	end

	function PANEL:AddGroupLabel(label, aur, accentKey, bFirst)
		local accent = GC.Accent(accentKey).main
		label = tostring(label or ""):utf8upper()
		aur = aur and tostring(aur):utf8upper()

		local lblFont = TF("label", 16)
		local aurFont = TF("aur", 11)

		local row = self:AddCardRow("group_"..label, TS(bFirst and 30 or 42), function(_, w, h)
			local top = bFirst and TS(2) or TS(14)
			if (!bFirst) then
				GroupDivider(0, TS(4), w, self.accentColor)
			end

			local lx = TS(14)
			GC.DrawText(label, lblFont, lx, top, accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

			if (aur) then
				surface.SetFont(lblFont)
				local lw = surface.GetTextSize(label)
				GC.DrawAurText(
					aur,
					aurFont,
					lx + lw + TS(12),
					top + TS(3),
					GC.WithAlpha(accent, 150),
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_TOP
				)
			end
		end)

		surface.SetFont(lblFont)
		row.desiredW = TS(14) + surface.GetTextSize(label) + TS(120)
		return row
	end

	function PANEL:AddKeyValue(key, value)
		key = tostring(key or ""):utf8upper()
		value = tostring(value or "")
		local kFont = TF("cond", 17)
		local vFont = TF("label", 18)
		local inset = TS(14)
		local gap = TS(60)

		local row = self:AddCardRow("kv_"..key, TS(33), function(s, w, h)
			local right = w - TS(2)

			if (s.bStacked) then
				GC.DrawText(key, kFont, inset, TS(5), GC.colors.txDim)

				local y = TS(5) + s.keyH + TS(1)

				for _, line in ipairs(s.valueLines) do
					GC.DrawText(line, vFont, right, y, GC.colors.amber, TEXT_ALIGN_RIGHT)
					y = y + s.valueH
				end

				return
			end

			local cy = h * 0.5

			GC.DrawText(key, kFont, inset, cy, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			GC.DrawText(
				s.valueLines[1] or "",
				vFont,
				right,
				cy,
				GC.colors.amber,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)

			local dotsX = inset + s.keyW + TS(8)
			DottedLeader(
				dotsX,
				cy + TS(2),
				(right - s.valueW - TS(8)) - dotsX,
				GC.WithAlpha(GC.colors.txFaint, 160)
			)
		end)

		row.valueFont = vFont

		function row:Reflow(contentW)
			surface.SetFont(kFont)
			local keyW, keyH = surface.GetTextSize(key)
			surface.SetFont(vFont)
			local valueW, valueH = surface.GetTextSize(value)

			self.keyW, self.keyH, self.valueH = keyW, keyH, valueH
			self.contentW = inset + keyW + gap + valueW + TS(2)
			self.bStacked = self.contentW > contentW

			if (!self.bStacked) then
				self.valueLines, self.valueW = {value}, valueW
				self:SetTall(TS(33))

				return
			end

			local lines, widest = GC.WrapText(value, vFont, math.max(TS(40), contentW - inset - TS(2)))

			self.valueLines, self.valueW = lines, widest
			self:SetTall(TS(5) + keyH + TS(1) + #lines * valueH + TS(8))
		end

		row:Reflow(TS(CONTENT_MAX))
		row.desiredW = row.contentW

		return row
	end

	function PANEL:AddArmorPiece(name, cur, maxd, absent, broken)
		name = tostring(name or ""):utf8upper()
		local kFont = TF("cond", 17)
		local vFont = TF("label", 16)
		local unitFont = TF("cond", 12)

		local meterW = TS(150)
		local meterH = TS(11)
		local total = 6
		local frac = (maxd and maxd > 0) and math.Clamp(cur / maxd, 0, 1) or 0
		local filled = (absent or broken or frac <= 0) and 0 or math.max(1, math.Round(frac * total))

		local on = GC.colors.red

		local row = self:AddCardRow("arm_"..name, TS(35), function(s, w, h)
			local lx = TS(14)
			local cy = h * 0.5
			local dim = (absent or broken)

			GC.DrawText(
				s.label or name,
				kFont,
				lx,
				cy,
				dim and GC.colors.txFaint or GC.colors.txDim,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)

			local valX = w - TS(2)
			if (absent) then
				GC.DrawText(
					L("gcAbsent"),
					vFont,
					valX,
					cy,
					GC.WithAlpha(GC.colors.txFaint, 220),
					TEXT_ALIGN_RIGHT,
					TEXT_ALIGN_CENTER
				)
			elseif (broken) then
				GC.DrawText(L("gcBroken"), vFont, valX, cy, GC.colors.red, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			else
				GC.DrawText(
					L("gcHP"),
					unitFont,
					valX,
					cy + TS(1),
					GC.WithAlpha(GC.colors.amber, 170),
					TEXT_ALIGN_RIGHT,
					TEXT_ALIGN_CENTER
				)
				surface.SetFont(unitFont)
				local uw = surface.GetTextSize(L("gcHP"))
				GC.DrawText(
					tostring(math.Round(cur)),
					vFont,
					valX - uw - TS(4),
					cy,
					GC.colors.amber,
					TEXT_ALIGN_RIGHT,
					TEXT_ALIGN_CENTER
				)
			end

			GC.DrawMeter(
				valX - TS(64) - meterW,
				cy - meterH * 0.5,
				meterW,
				meterH,
				total,
				filled,
				on,
				GC.WithAlpha(GC.colors.txFaint, 64)
			)
		end)

		function row:Reflow(contentW)
			self.label = GC.editor.Ellipsize(name, kFont, math.max(TS(20), contentW - TS(38) - meterW - TS(80)))
		end

		surface.SetFont(kFont)
		row.desiredW = TS(14) + surface.GetTextSize(name) + TS(24) + meterW + TS(80)
		row:Reflow(TS(CONTENT_MAX))

		return row
	end

	function PANEL:AddFooter(text, code)
		text = tostring(text or ""):utf8upper()
		code = tostring(code or "")
		local font = TF("val", 14)
		local aurFont = TF("aur", 12)

		local dot = TS(8)
		local inset = dot + TS(10)

		local row = self:AddCardRow("footer", TS(38), function(s, w, h)
			GroupDivider(0, TS(6), w, self.accentColor)
			local cy = h * 0.5 + TS(3)

			surface.SetDrawColor(GC.colors.amber)
			surface.DrawRect(0, cy - dot * 0.5, dot, dot)

			GC.DrawText(
				s.label or text,
				font,
				inset,
				cy,
				GC.colors.txFaint,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)
			GC.DrawAurText(
				code,
				aurFont,
				w,
				cy,
				GC.WithAlpha(GC.colors.txFaint, 200),
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)
		end)

		function row:Reflow(contentW)
			local codeW = GC.AurTextSize(code, aurFont)

			self.label = GC.editor.Ellipsize(text, font, math.max(TS(20), contentW - inset - codeW - TS(12)))
		end

		surface.SetFont(font)
		row.desiredW = TS(40) + surface.GetTextSize(text)
		row:Reflow(TS(CONTENT_MAX))

		return row
	end

	function PANEL:SetEntity(entity)
		if (!IsValid(entity)) then
			self.bEntity = false
			return
		end

		if (IsValid(ix.menu.panel)) then
			self:Remove()
			return
		end

		if (entity:IsPlayer()) then
			local character = entity:GetCharacter()

			if (character) then
				hook.Run("PopulateImportantCharacterInfo", entity, character, self)
				hook.Run("PopulateCharacterInfo", entity, character, self)
			end
		else
			if (entity.OnPopulateEntityInfo) then
				entity:OnPopulateEntityInfo(self)
			else
				hook.Run("PopulateEntityInfo", entity, self)
			end
		end

		self.entity = entity
		self.bEntity = true

		self.bEmpty = (#self:GetChildren() == 0)
		if (!self.bEmpty) then
			self:SizeToContents()
		end
	end

	function PANEL:SizeToContents()
		self:ApplyDockPadding()

		local w, h = LayoutRows(self, TS(26), TS(15), TS(22), TS(14), TS(CONTENT_MIN), TS(CONTENT_MAX))

		self:InvalidateLayout(true)

		self.fitScale = math.min(1, (ScrH() * TOOLTIP_FIT_H) / h, (ScrW() * TOOLTIP_FIT_W) / w)
	end

	function PANEL:GetFittedSize()
		local fit = self.fitScale or 1

		return self:GetWide() * fit, self:GetTall() * fit
	end

	function PANEL:PaintUnder(width, height)
	end

	function PANEL:Paint(width, height)
		if (self.bEmpty) then return end

		local fit = self.fitScale or 1
		local sx, sy = self:GetPos()
		local bTransform = fit < 1

		if (bTransform) then
			local matrix = Matrix()
			matrix:Translate(Vector(sx, sy, 0))
			matrix:Scale(Vector(fit, fit, 1))
			matrix:Translate(Vector(-sx, -sy, 0))

			cam.PushModelMatrix(matrix, true)
		end

		self:PaintUnder(width, height)

		if (RNDX) then
			local grow = TS(SHADOW_GROW)
			local oldClip = DisableClipping(true)
			RNDX.DrawShadows(
				TS(SHADOW_RADIUS),
				-grow,
				-grow,
				width + grow * 2,
				height + grow * 2,
				Color(0, 0, 0, SHADOW_ALPHA),
				TS(SHADOW_SPREAD)
			)
			DisableClipping(oldClip)
		end

		local n = GC.Notch(TS(22), "tr bl")
		ix.util.DrawBlur(self)
		GC.DrawNotchedRect(0, 0, width, height, BACKDROP, n)

		GC.DrawNotchedGradient(0, 0, width, height, GC.WithAlpha(GC.colors.ink, 130), n)

		GC.DrawNotchedScanlines(0, 0, width, height, n, 12)

		local accent = self.accentColor or GC.colors.red
		local barW = TS(6)
		local glow = GC.WithAlpha(accent, 120)

		GC.DrawGlow(0, 0, barW, height, glow, TS(16))
		GC.DrawGlow(width - barW, 0, barW, height, glow, TS(16))
		surface.SetDrawColor(accent)
		surface.DrawRect(0, 0, barW, height)
		surface.DrawRect(width - barW, 0, barW, height)

		GC.DrawNotchedBorder(0, 0, width, height, GC.WithAlpha(accent, 87), math.max(1, TS(1)), n)

		local bs, bt, inset = TS(24), math.max(1, TS(2)), TS(-1)
		GC.DrawBrackets(0, 0, width, height, bs, bt, accent, "tl tr", inset)
		GC.DrawBrackets(0, 0, width, height, bs, bt, GC.WithAlpha(GC.colors.tx, 120), "bl br", inset)

		render.SetScissorRect(sx, sy, sx + width * fit, sy + height * fit * self.fraction, true)
		for _, v in ipairs(self:GetChildren()) do
			if (IsValid(v)) then
				v:PaintManual()
			end
		end
		render.SetScissorRect(0, 0, 0, 0, false)

		if (bTransform) then
			cam.PopModelMatrix()
		end
	end

	function PANEL:GetCursorPosition()
		local width, height = self:GetFittedSize()
		local mouseX, mouseY = gui.MousePos()
		return math.Clamp(mouseX + self.mousePadding, 0, ScrW() - width), math.Clamp(mouseY, 0, ScrH() - height)
	end

	function PANEL:Think()
		if (!self.bEntity) then
			if (!vgui.CursorVisible()) then
				self:SetPos(self.lastX, self.lastY)
				if (!self.bClosing) then
					self:Remove()
				end
			else
				local newX, newY = self:GetCursorPosition()
				self:SetPos(newX, newY)
				self.lastX, self.lastY = newX, newY
			end

			self:MoveToFront()
		elseif (IsValid(self.entity) and !self.bClosing) then
			local fw, fh = self:GetFittedSize()
			local wantX, wantY = AnchorToEntity(self.entity, fw, fh)

			if (wantX) then
				local x, y = self:GetPos()

				if (!self.bPlaced) then
					self.bPlaced = true
					x, y = wantX, wantY
				end

				self:SetPos(math.Round(GC.Approach(x, wantX, 18)), math.Round(GC.Approach(y, wantY, 18)))
			end
		end
	end

	function PANEL:Remove()
		if (self.bClosing) then return end

		self.bClosing = true
		self:CreateAnimation(animationTime * 0.5, {
			target = {fraction = 0},
			easing = "outQuint",
			Think = function(animation, panel)
				panel:SetAlpha(panel.fraction * 255)
			end,
			OnComplete = function(animation, panel)
				PANEL_BASE.Remove(panel)
			end
		})
	end

	vgui.Register("ixTooltip", PANEL, "Panel")
end

do
	local PANEL = {}

	function PANEL:Init()
		self.bMinimal = true
		self.bNoMinimal = false
		self.maxWidth = ScrW() * 0.3
		self:SetText("")
		self.tipAlign = 5
		self.tipShadow = true
		self.lines, self.lineH = {}, 0

		self:SetFont(TF("cond", 16))
		self:SetTextColor(GC.colors.txDim)
		self:SetTextInset(0, 0)
		self:SetContentAlignment(5)
		self:Dock(TOP)
		self:DockMargin(0, 0, 0, TS(3))
	end

	function PANEL:IsMinimal() return true end
	function PANEL:SetMinimalHidden(b) self.bNoMinimal = tobool(b) end
	function PANEL:GetMinimalHidden() return self.bNoMinimal end

	function PANEL:SetImportant()
		self:SetFont(TF("disp", 24))
		self:SetTextColor(GC.colors.red)
	end

	function PANEL:SetBackgroundColor(color)
		if (color) then
			self:SetTextColor(color)
		end
	end

	vgui.Register("ixTooltipMinimalRow", PANEL, "ixTooltipRow")
end

do
	local RAW = baseclass.Get("Panel")
	local PANEL = {}

	function PANEL:Init()
		self.bMinimal = true
		self.fraction = 0
		self.mousePadding = TS(16)
		self.accentColor = GC.colors.red

		self:SetAlpha(0)
		self:SetDrawOnTop(true)
		self:DockPadding(TS(18), TS(12), TS(18), TS(12))

		self:CreateAnimation(0.5, {
			index = 1,
			target = {fraction = 1},
			easing = "outQuint",
			Think = function(animation, panel) panel:SetAlpha(panel.fraction * 255) end
		})
	end

	function PANEL:IsMinimal() return true end

	function PANEL:Add(...)
		return RAW.Add(self, ...)
	end

	function PANEL:AddRow(id)
		local panel = self:Add("ixTooltipMinimalRow")
		panel.id = id
		panel:SetZPos(#self:GetChildren() * 10)
		return panel
	end

	function PANEL:Paint(width, height)
		if (self.bEmpty) then return end

		local a = self.fraction or 0
		if (a <= 0.01) then return end

		local c = GC.colors
		local accent = self.accentColor or c.red
		local hot = GC.LerpColor(0.35, accent, color_white)
		local pulse = 0.72 + 0.28 * math.abs(math.sin(CurTime() * 2.6))
		local ruleW = width * 0.5 * a
		local cx = width * 0.5
		local t = math.max(1, TS(2))

		GC.DrawGlow(cx - ruleW, 0, ruleW * 2, t, GC.WithAlpha(accent, 70 * a * pulse), TS(14))
		surface.SetDrawColor(GC.WithAlpha(accent, 235 * a))
		surface.DrawRect(cx - ruleW, 0, ruleW * 2, t)

		local capH = TS(7) * a
		surface.SetDrawColor(GC.WithAlpha(hot, 255 * a * pulse))
		surface.DrawRect(cx - ruleW, 0, t, capH)
		surface.DrawRect(cx + ruleW - t, 0, t, capH)

		local stem = TS(12) * a
		surface.SetDrawColor(GC.WithAlpha(accent, 150 * a))
		surface.DrawRect(cx - t * 0.5, height, t, stem)

		surface.SetDrawColor(GC.WithAlpha(hot, 235 * a * pulse))
		surface.DrawRect(cx - TS(3), height + stem, TS(6), t)
	end

	function PANEL:Reposition()
		local entity = self.entity
		local w, h = self:GetFittedSize()

		if (!IsValid(entity)) then
			self:SetPos(math.Round(ScrW() * 0.5 - w * 0.5), math.max(TS(24), math.Round(ScrH() * 0.46 - h)))
			return
		end

		local wantX, wantY = AnchorToEntity(entity, w, h)
		if (!wantX) then
			self:SetAlpha(0)
			return
		end

		local x, y = self:GetPos()

		if (!self.bPlaced) then
			self.bPlaced = true
			x, y = wantX, wantY
		end

		self:SetPos(math.Round(GC.Approach(x, wantX, 18)), math.Round(GC.Approach(y, wantY, 18)))
	end

	function PANEL:Think()
		if (self.bClosing) then return end

		self:Reposition()

		local a = self.fraction or 0

		for _, v in ipairs(self:GetChildren()) do
			if (IsValid(v)) then
				v.tipAlpha = a
			end
		end
	end

	function PANEL:SizeToContents()
		self:DockPadding(TS(18), TS(12), TS(18), TS(12))

		for _, v in ipairs(self:GetChildren()) do
			if (IsValid(v) and v.bNoMinimal) then
				v:Remove()
			end
		end

		LayoutRows(self, TS(18), TS(12), TS(18), TS(12), TS(120), ScrW() * 0.34)
		self:Reposition()
	end

	function PANEL:Remove()
		if (self.bClosing) then return end

		self.bClosing = true
		self:CreateAnimation(0.25, {
			target = {fraction = 0},
			easing = "outQuint",
			Think = function(animation, panel) panel:SetAlpha(panel.fraction * 255) end,
			OnComplete = function(animation, panel) RAW.Remove(panel) end
		})
	end

	vgui.Register("ixTooltipMinimal", PANEL, "ixTooltip")
end

function ix.hud.PopulateItemTooltip(tooltip, item)
	tooltip:AddHeader(item)

	local subParts = {}
	if (item.category and item.category != "") then
		subParts[#subParts + 1] = item.category
	end

	local isArmor = item.basicDurabilityValues != nil and item.GetData != nil
	local armorType
	if (isArmor and ix.armortypes) then
		local at = item:GetData("armorType")
		if (at and at != "") then
			armorType = ix.armortypes:Get(at)
			if (armorType and armorType.name) then
				subParts[#subParts + 1] = armorType.name
			end
		end
	end

	if (#subParts > 0) then
		tooltip:AddSubtitle(table.concat(subParts, " · "))
	end

	tooltip:AddDescription(item.GetDescription and item:GetDescription() or "")

	local infoRows = {}
	if (isArmor) then
		local upgrades = item:GetData("maxUpgrades")
		if (upgrades) then
			infoRows[#infoRows + 1] = {L("gcStatUpgrades"), tostring(upgrades)}
		end

		if (armorType) then
			infoRows[#infoRows + 1] = {L("gcStatArmorType"), tostring(armorType.name):utf8upper()}
			if (armorType.chanceToBreakThrough) then
				infoRows[#infoRows + 1] = {L("gcStatBreach"), armorType.chanceToBreakThrough.."%"}
			end
		end
	end

	if ((item.width and item.height) and (item.width > 1 or item.height > 1)) then
		infoRows[#infoRows + 1] = {L("gcStatSlots"), item.width.."×"..item.height}
	end

	if (#infoRows > 0) then
		tooltip:AddGroupLabel(L("gcGroupItemData"), "ITEM DATA", "cyan", true)
		for _, kv in ipairs(infoRows) do
			tooltip:AddKeyValue(kv[1], kv[2])
		end
	end

	if (isArmor) then
		local dur = item:GetData("durability")
		if (istable(dur)) then
			tooltip:AddGroupLabel(L("gcGroupArmor"), "PLATE INTEGRITY", "red", #infoRows == 0)

			local client = LocalPlayer()
			for i = 1, #dur do
				local piece = dur[i]
				if (istable(piece)) then
					local maxd = item.GetMaxPieceDurability and item:GetMaxPieceDurability(i) or piece.durability
					local broken = item.IsBroken and item:IsBroken(i)
					local absent = (i == 1 and item.HasHelmet and !item:HasHelmet(client)) or false
					tooltip:AddArmorPiece(piece.name, piece.durability, maxd, absent, broken)
				end
			end
		end
	end

	if (item.GetExtendedInfo) then
		local rows = item:GetExtendedInfo()

		if (istable(rows) and #rows > 0) then
			tooltip:AddGroupLabel(
				L(item.extendedInfoGroup or "gcGroupExtended"),
				item.extendedInfoAur or "SPECIFICATION",
				item.extendedInfoAccent or "amber",
				false
			)

			for _, kv in ipairs(rows) do
				if (istable(kv)) then
					if (kv[2] == nil) then
						tooltip:AddDescription(kv[1])
					else
						tooltip:AddKeyValue(kv[1], kv[2])
					end
				else
					tooltip:AddDescription(kv)
				end
			end
		end
	end

	if (!isArmor and item.invID and (item.GetColorAppendix or item.colorAppendix)) then
		local appendix = item.GetColorAppendix and item:GetColorAppendix() or item.colorAppendix
		if (istable(appendix)) then
			for _, text in pairs(appendix) do
				tooltip:AddDescription(tostring(text))
			end
		end
	end

	local footText = (item.category and tostring(item.category)) or L("gcItemFooter")
	local footCode = string.format("0x%02X", (tonumber(item.id) or 0) % 256)
	tooltip:AddFooter(footText, footCode)

	if (item.PopulateTooltip) then
		item:PopulateTooltip(tooltip)
	end

	hook.Run("PopulateItemTooltip", tooltip, item)
end
