local surface, math, Color, Lerp, FrameTime, FrameNumber, CurTime, IsValid, LocalPlayer, table, pairs, Vector, render =
	surface, math, Color, Lerp, FrameTime, FrameNumber, CurTime, IsValid, LocalPlayer, table, pairs, Vector, render

local CONTENT_W = 130
local VALUE_W = 26
local VALUE_GAP = 4
local VALUE_H = 13
local ROW_GAP = 3
local CAP_W = 3
local CAP_GAP = 3
local PIP_W = 3
local PIP_GAP = 3
local PIP_GROUP_GAP = 6
local PIP_OVERHANG = 3
local METER_H = 9
local SEGMENTS = 8
local SEG_GAP = 2
local CHIP_SIZE = 13
local CHIP_GAP = 2
local CHIP_TICK_H = 2
local DROP = 2

local HEAD_CLEARANCE = 14
local MAX_DIST = 4000
local NEAR_DIST = 320
local FAR_SCALE = 0.62
local FADE_START = 0.7
local LOW_HEALTH = 0.25
local LOW_PULSE_HZ = 2.6
local FLASH_MIX = 0.3
local HIT_TIME = 5
local FADE_SPEED = 8

local cEmpty = Color(40, 36, 34, 236)
local cTrackEdge = Color(12, 10, 10, 200)
local cDrop = Color(0, 0, 0, 190)
local cTextDrop = Color(0, 0, 0, 225)
local cWhite = Color(255, 255, 255)

local SCRATCH = {}

for i = 1, 8 do
	SCRATCH[i] = Color(255, 255, 255)
end

local scratchIndex = 0

local function Tint(color, alpha)
	scratchIndex = scratchIndex % #SCRATCH + 1
	local out = SCRATCH[scratchIndex]

	out.r, out.g, out.b, out.a = color.r, color.g, color.b, (color.a or 255) * alpha

	return out
end

local function MixInto(out, color, toward, amount, alpha)
	out.r = color.r + (toward.r - color.r) * amount
	out.g = color.g + (toward.g - color.g) * amount
	out.b = color.b + (toward.b - color.b) * amount
	out.a = (color.a or 255) * alpha

	return out
end

local cLive = Color(255, 255, 255)
local cChip = Color(255, 255, 255)
local cCap = Color(255, 255, 255)

local function BandColors(colors)
	return colors.amber, colors.hot
end

function ENT:HudArmor()
	local armor = self:GetNetVar("nbArmor", 0) or 0

	self.hudArmorMax = math.max(self.hudArmorMax or self.startArmor or 0, armor)

	return armor, self.hudArmorMax
end

function ENT:UpdateHudState()
	if (self.hudLastFrame == FrameNumber()) then return end
	self.hudLastFrame = FrameNumber()

	local health = self:Health()
	local frac = math.Clamp(health / math.max(1, self:GetMaxHealth()), 0, 1)

	if (self.hudFill == nil) then
		self.hudFill, self.hudChip, self.hudFlash, self.hudPrevHP = frac, frac, 0, health
	end

	local ft = FrameTime()

	if (health < self.hudPrevHP) then
		self.hudFlash = 1
	end

	self.hudPrevHP = health

	self.hudFill = Lerp(ft * 14, self.hudFill, frac)
	self.hudChip = math.max(self.hudFill, Lerp(ft * 1.1, self.hudChip, frac))
	self.hudFlash = math.max(0, self.hudFlash - ft * 4.5)

	local shield, maxShield = 0, 0

	if (self.GetShield) then
		shield, maxShield = self:GetShield() or 0, self:GetMaxShield() or 0
	end

	local armor, maxArmor = self:HudArmor()

	self.hudShieldFrac = Lerp(ft * 10, self.hudShieldFrac or 0, maxShield > 0 and shield / maxShield or 0)
	self.hudArmorFrac = Lerp(ft * 10, self.hudArmorFrac or 0, maxArmor > 0 and armor / maxArmor or 0)
	self.hudHasShield = maxShield > 0
	self.hudHasArmor = maxArmor > 0
end

function ENT:HudEffectList()
	local effects = self.ixAppliedStatusEffects
	if (!effects) then return end

	local list

	for _, eff in pairs(effects) do
		if (eff and (eff.currentStack or 0) > 0) then
			list = list or {}
			list[#list + 1] = eff
		end
	end

	if (list) then
		table.sort(list, function(a, b) return a:GetUniqueID() < b:GetUniqueID() end)
	end

	return list
end

function ENT:DrawHudText(gc, text, font, x, y, color, alpha, alignX, alignY, drop)
	gc.DrawText(text, font, x + drop, y + drop, Tint(cTextDrop, alpha), alignX, alignY)
	gc.DrawText(text, font, x, y, color, alignX, alignY)
end

function ENT:DrawHudPip(x, y, w, h, frac, color, alpha, drop)
	surface.SetDrawColor(Tint(cDrop, alpha))
	surface.DrawRect(x + drop, y + drop, w, h)

	surface.SetDrawColor(Tint(cEmpty, alpha))
	surface.DrawRect(x, y, w, h)

	if (frac > 0) then
		local fill = math.max(1, h * frac)

		surface.SetDrawColor(Tint(color, alpha))
		surface.DrawRect(x, y + h - fill, w, fill)
	end
end

function ENT:DrawHudMeter(x, y, w, h, accent, alpha, drop, segGap)
	local segW = (w - segGap * (SEGMENTS - 1)) / SEGMENTS
	local live = MixInto(cLive, accent, cWhite, self.hudFlash * FLASH_MIX, alpha)
	local chip = MixInto(cChip, accent, cEmpty, 0.35, alpha * 0.9)
	local chipH = math.max(1, h * 0.22)

	for i = 1, SEGMENTS do
		local sx = x + (i - 1) * (segW + segGap)
		local edge = i / SEGMENTS

		surface.SetDrawColor(Tint(cDrop, alpha))
		surface.DrawRect(sx + drop, y + drop, segW, h)

		surface.SetDrawColor(Tint(cEmpty, alpha))
		surface.DrawRect(sx, y, segW, h)

		local function Band(frac, color, top, height)
			if (frac <= edge - 1 / SEGMENTS) then return end

			local part = math.Clamp((frac - (edge - 1 / SEGMENTS)) * SEGMENTS, 0, 1)

			surface.SetDrawColor(color)
			surface.DrawRect(sx, top, segW * part, height)
		end

		Band(self.hudChip, chip, y + h - chipH, chipH)
		Band(self.hudFill, live, y, h)
	end
end

function ENT:DrawHudChips(gc, list, x, y, size, alpha, drop)
	local colors = gc.colors
	local stackFont = gc.GetFontExact("val", math.Round(size * 0.55))

	for i = 1, #list do
		local eff = list[i]
		local cx = x + (i - 1) * (size + gc.Scale(CHIP_GAP))

		surface.SetDrawColor(Tint(cDrop, alpha))
		surface.DrawRect(cx + drop, y + drop, size, size)

		surface.SetDrawColor(Tint(cEmpty, alpha))
		surface.DrawRect(cx, y, size, size)

		local remaining = eff.taskObj and eff.defaultDuration and eff.defaultDuration > 0
			and math.Clamp((eff.taskObj.finishTime - CurTime()) / eff.defaultDuration, 0, 1) or 0

		if (eff.icon and eff.icon != "") then
			local inset = size * 0.12

			surface.SetDrawColor(Tint(colors.tx, alpha * 0.92))
			surface.SetMaterial(ix.util.GetMaterial(eff.icon))
			surface.DrawTexturedRect(cx + inset, y + inset, size - inset * 2, size - inset * 2)
		else
			local dot = size * 0.34

			surface.SetDrawColor(Tint(colors.txDim, alpha))
			surface.DrawRect(cx + (size - dot) * 0.5, y + (size - dot) * 0.5, dot, dot)
		end

		local tickY = y + size + math.max(1, gc.Scale(1))
		local tickH = math.max(1, gc.Scale(CHIP_TICK_H))

		surface.SetDrawColor(Tint(cTrackEdge, alpha))
		surface.DrawRect(cx, tickY, size, tickH)

		if (remaining > 0) then
			surface.SetDrawColor(Tint(colors.amber, alpha))
			surface.DrawRect(cx, tickY, size * remaining, tickH)
		end

		if ((eff.currentStack or 1) > 1) then
			self:DrawHudText(
				gc,
				tostring(eff.currentStack),
				stackFont,
				cx + size - gc.Scale(1),
				y + size,
				Tint(colors.amber, alpha),
				alpha,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_BOTTOM,
				drop
			)
		end
	end
end

function ENT:DrawTargetPanel(gc, cx, baseY, scale, alpha)
	local colors = gc.colors
	local S = function(px) return gc.Scale(px) * scale end

	local effects = self:HudEffectList()
	local w = S(CONTENT_W)
	local drop = math.max(1, S(DROP))
	local capW = math.max(2, S(CAP_W))
	local barX = 0
	local barW = 0

	local meterH = S(METER_H)
	local pipW = math.max(2, S(PIP_W))
	local pipGap = math.max(1, S(PIP_GAP))
	local pipCount = (self.hudHasShield and 1 or 0) + (self.hudHasArmor and 1 or 0)
	local pipsW = pipCount > 0 and (pipCount * pipW + (pipCount - 1) * pipGap + S(PIP_GROUP_GAP)) or 0
	local overhang = S(PIP_OVERHANG)
	local pipH = meterH + overhang * 2

	local stackH = meterH
	local h = stackH + (pipCount > 0 and overhang * 2 or 0)

	if (effects) then
		h = h + S(ROW_GAP) + S(CHIP_SIZE) + S(CHIP_TICK_H) + math.max(1, S(1))
	end

	local x = math.Round(cx - w * 0.5)
	local y = math.Round(baseY - h) + (pipCount > 0 and overhang or 0)

	local low = self.hudFill <= LOW_HEALTH
	local accent = low and colors.redHot or colors.red
	local capMix = self.hudFlash

	if (low) then
		capMix = math.max(capMix, 0.35 + 0.35 * math.abs(math.sin(CurTime() * LOW_PULSE_HZ * math.pi)))
	end

	local shieldColor, armorColor = BandColors(colors)
	local pipX = x

	if (self.hudHasShield) then
		self:DrawHudPip(pipX, y - overhang, pipW, pipH, self.hudShieldFrac, shieldColor, alpha, drop)
		pipX = pipX + pipW + pipGap
	end

	if (self.hudHasArmor) then
		self:DrawHudPip(pipX, y - overhang, pipW, pipH, self.hudArmorFrac, armorColor, alpha, drop)
		pipX = pipX + pipW + pipGap
	end

	if (pipCount > 0) then
		pipX = pipX - pipGap + S(PIP_GROUP_GAP)
	end

	surface.SetDrawColor(Tint(cDrop, alpha))
	surface.DrawRect(pipX + drop, y + drop, capW, stackH)

	surface.SetDrawColor(MixInto(cCap, accent, cWhite, capMix, alpha))
	surface.DrawRect(pipX, y, capW, stackH)

	local barX = pipsW + capW + S(CAP_GAP)
	local barW = w - barX - S(VALUE_GAP) - S(VALUE_W)
	local rowY = y

	self:DrawHudMeter(x + barX, rowY, barW, meterH, accent, alpha, drop, math.max(1, S(SEG_GAP)))
	rowY = rowY + meterH

	local valueFont = gc.GetFont("val", VALUE_H * scale)
	self:DrawHudText(
		gc,
		tostring(math.max(0, self:Health())),
		valueFont,
		x + w,
		y + stackH * 0.5,
		Tint(accent, alpha),
		alpha,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER,
		drop
	)

	if (effects) then
		self:DrawHudChips(gc, effects, x + pipsW + capW + S(CAP_GAP), rowY + S(ROW_GAP), S(CHIP_SIZE), alpha, drop)
	end
end

local recentlyHit = {}
local hudBots = {}
local drawList = {}

netstream.Hook("ix.gratuaNB.HUDHit", function(bot)
	if (!IsValid(bot)) then return end

	bot.hudFlash = 1
	recentlyHit[bot] = CurTime() + HIT_TIME
end)

local function MarkActive(bot)
	if (!IsValid(bot) or !bot.isGratuaNextbot or !bot.bHasHUD or bot:Health() <= 0) then return end

	bot.hudTargetAlpha = 1
	hudBots[bot] = true
end

ix.gratuaNBHud = ix.gratuaNBHud or {}

function ix.gratuaNBHud.DrawOverlay()
	local gc = ix.gratua
	if (!gc or !gc.GetFont) then return end

	local client = LocalPlayer()
	if (!IsValid(client)) then return end

	MarkActive(client:GetEyeTrace().Entity)

	for bot, expire in pairs(recentlyHit) do
		if (!IsValid(bot) or CurTime() > expire) then
			recentlyHit[bot] = nil
			continue
		end

		MarkActive(bot)
	end

	local count = 0
	local maxDistSqr = MAX_DIST * MAX_DIST
	local viewOrigin = render.GetViewSetup().origin

	for bot in pairs(hudBots) do
		if (!IsValid(bot) or bot:Health() <= 0) then
			hudBots[bot] = nil
			continue
		end

		local target = bot.hudTargetAlpha or 0
		bot.hudAlpha = Lerp(FrameTime() * FADE_SPEED, bot.hudAlpha or 0, target)
		bot.hudTargetAlpha = 0

		if (bot.hudAlpha <= 0.01 and target <= 0) then
			hudBots[bot] = nil
			continue
		end

		local origin = bot:GetPos()
		local distSqr = viewOrigin:DistToSqr(origin)
		if (distSqr > maxDistSqr) then continue end

		local screen = (origin + Vector(0, 0, bot:OBBMaxs().z + HEAD_CLEARANCE)):ToScreen()
		if (!screen.visible) then continue end

		count = count + 1
		local entry = drawList[count]

		if (!entry) then
			entry = {}
			drawList[count] = entry
		end

		entry.bot, entry.x, entry.y, entry.distSqr = bot, screen.x, screen.y, distSqr
	end

	for i = #drawList, count + 1, -1 do
		drawList[i] = nil
	end

	table.sort(drawList, function(a, b) return a.distSqr > b.distSqr end)

	for i = 1, count do
		local entry = drawList[i]
		local bot = entry.bot

		local reach = math.Clamp((math.sqrt(entry.distSqr) - NEAR_DIST) / (MAX_DIST - NEAR_DIST), 0, 1)
		local scale = math.Round(Lerp(reach, 1, FAR_SCALE) * 20) / 20
		local alpha = bot.hudAlpha * Lerp(math.max(0, reach - FADE_START) / (1 - FADE_START), 1, 0.35)

		bot:UpdateHudState()
		bot:DrawTargetPanel(gc, entry.x, entry.y, scale, alpha)
	end
end
