DEFINE_BASECLASS("ix3D2DObject")

local GC = ix.gratua

local U = 4.9

local FONT_SCALE = 4.5

local OY = 0
local function Ux(px)
	return px * U
end

local function Uy(py)
	return py * U + OY
end

local CEN, TOPA, BOTA = TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, TEXT_ALIGN_BOTTOM
local LFT, RGT = TEXT_ALIGN_LEFT, TEXT_ALIGN_RIGHT

local CA_RING = 64
local caRing, caIndex = {}, 0

for i = 1, CA_RING do
	caRing[i] = Color(255, 255, 255, 255)
end

local function Ca(c, m)
	caIndex = caIndex % CA_RING + 1

	local out = caRing[caIndex]
	out.r, out.g, out.b = c.r, c.g, c.b
	out.a = math.Clamp((c.a or 255) * m, 0, 255)

	return out
end

local paintDT = 0

local function Approach(cur, tgt, spd)
	return cur and Lerp(math.Clamp(paintDT * spd, 0, 1), cur, tgt) or tgt
end

local fontCache = {}

local function FontExact(style, px)
	px = math.max(1, math.Round(px * FONT_SCALE))
	local key = style.."_"..px
	if (fontCache[key]) then return fontCache[key] end

	local def = GC.fontStyles[style] or GC.fontStyles.cond
	local name = "ixOrbHud_"..key
	surface.CreateFont(name, {
		font = def.font,
		extended = true,
		size = px,
		weight = def.weight,
		antialias = true,
		italic = def.italic or false
	})

	fontCache[key] = name

	return name
end

local function FontGlow(style, px, blur)
	px = math.max(1, math.Round(px * FONT_SCALE))
	blur = math.Clamp(math.Round(blur or 2), 1, 8)
	local key = style.."_"..px.."_b"..blur
	if (fontCache[key]) then return fontCache[key] end

	local def = GC.fontStyles[style] or GC.fontStyles.cond
	local name = "ixOrbHudG_"..key
	surface.CreateFont(name, {
		font = def.font,
		extended = true,
		size = px,
		weight = def.weight,
		antialias = true,
		italic = def.italic or false,
		blursize = blur
	})

	fontCache[key] = name

	return name
end

local diamondBuf = {
	{x = 0, y = 0, u = 0, v = 0},
	{x = 0, y = 0, u = 0, v = 0},
	{x = 0, y = 0, u = 0, v = 0},
	{x = 0, y = 0, u = 0, v = 0}
}

local hexBuf = {
	{x = 0, y = 0, u = 0, v = 0},
	{x = 0, y = 0, u = 0, v = 0},
	{x = 0, y = 0, u = 0, v = 0},
	{x = 0, y = 0, u = 0, v = 0},
	{x = 0, y = 0, u = 0, v = 0},
	{x = 0, y = 0, u = 0, v = 0}
}

local WARM_EXACT = {
	{"sub", 24},
	{"cond", 13},
	{"cond", 24},
	{"disp", 14},
	{"disp", 17},
	{"disp", 30},
	{"disp", 54},
	{"disp", 62},
	{"disp", 72}
}

local WARM_GLOW = {
	{"disp", 30, 3},
	{"disp", 54, 3},
	{"disp", 62, 2},
	{"disp", 72, 4}
}

hook.Add("LoadFonts", "ixOrbitalHUDWarmFonts", function()
	if (!GC or !GC.fontStyles) then return end

	for i = 1, #WARM_EXACT do
		FontExact(WARM_EXACT[i][1], WARM_EXACT[i][2])
	end

	for i = 1, #WARM_GLOW do
		FontGlow(WARM_GLOW[i][1], WARM_GLOW[i][2], WARM_GLOW[i][3])
	end
end)

local function Diamond(cx, cy, size, col)
	local h = size * 0.5
	local v = diamondBuf

	v[1].x, v[1].y = cx, cy - h
	v[2].x, v[2].y = cx + h, cy
	v[3].x, v[3].y = cx, cy + h
	v[4].x, v[4].y = cx - h, cy

	GC.DrawPoly(v, col)
end

local ARC_MAX = 359.99

local function Arc(cx, cy, rD, tD, col, a0, a1, glow)
	if (a0 > 0 and a1 >= 360) then
		a1 = ARC_MAX
	end

	if (!RNDX or a1 <= a0) then return end

	local dia = rD * 2 * U
	local t = math.max(1, tD * U)

	if (glow) then
		RNDX().Circle(cx, cy, dia):Outline(t):Rotation(-90):StartAngle(a0):EndAngle(a1)
			:Color(col):Shadow(4 * U, 3 * U):Draw()
	end

	RNDX().Circle(cx, cy, dia):Outline(t):Rotation(-90):StartAngle(a0):EndAngle(a1):Color(col):Draw()
end

local function RectAt(xD, yD, wD, hD, col)
	surface.SetDrawColor(col.r, col.g, col.b, col.a or 255)
	surface.DrawRect(Ux(xD), Uy(yD), math.max(1, wD * U), math.max(1, hD * U))
end

local function HexPoly(cx, cy, w, h)
	local hw, hh = w * 0.5, h * 0.5
	local top = cy - hh
	local v = hexBuf

	v[1].x, v[1].y = cx,      top
	v[2].x, v[2].y = cx + hw, top + h * 0.26
	v[3].x, v[3].y = cx + hw, top + h * 0.74
	v[4].x, v[4].y = cx,      cy + hh
	v[5].x, v[5].y = cx - hw, top + h * 0.74
	v[6].x, v[6].y = cx - hw, top + h * 0.26

	return v
end

local function DrawHexIcon(cx, cy, w, mat, alpha)
	local poly = HexPoly(cx, cy, w, w)
	local x0, y0 = cx - w * 0.5, cy - w * 0.5

	for _, p in ipairs(poly) do
		p.u, p.v = (p.x - x0) / w, (p.y - y0) / w
	end

	surface.SetDrawColor(255, 255, 255, alpha or 255)
	surface.SetMaterial(mat)
	surface.DrawPoly(poly)
end

local function DecoCorner(cxD, cyD, sx, sy)
	local col = GC.colors.red
	local dim = Ca(GC.colors.red, 0.55)
	local arm, t, inner = 26, 1.5, 15

	local hx = sx > 0 and cxD or (cxD - arm)
	local hy = sy > 0 and cyD or (cyD - t)
	RectAt(hx, hy, arm, t, col)

	local vx = sx > 0 and cxD or (cxD - t)
	local vy = sy > 0 and cyD or (cyD - arm)
	RectAt(vx, vy, t, arm, col)

	RectAt(hx, sy > 0 and (cyD + 5) or (cyD - 6), inner, 1, dim)
	RectAt(sx > 0 and (cxD + 5) or (cxD - 6), vy, 1, inner, dim)

	Diamond(Ux(cxD), Uy(cyD), 7 * U, col)
end

local function DividerH(yD, cxD, halfD)
	RectAt(cxD - halfD, yD, halfD * 2, 1, Ca(GC.colors.redLine, 1))
	Diamond(Ux(cxD), Uy(yD) + 0.5 * U, 7 * U, GC.colors.red)
end

local function MaskBegin()
	render.ClearStencil()
	render.SetStencilEnable(true)
	render.SetStencilWriteMask(0xFF)
	render.SetStencilTestMask(0xFF)
	render.SetStencilReferenceValue(1)
	render.SetStencilCompareFunction(STENCIL_ALWAYS)
	render.SetStencilPassOperation(STENCIL_REPLACE)
	render.SetStencilFailOperation(STENCIL_KEEP)
	render.SetStencilZFailOperation(STENCIL_KEEP)
end

local function MaskScanlines(panelW, panelH)
	render.SetStencilCompareFunction(STENCIL_EQUAL)
	render.SetStencilPassOperation(STENCIL_KEEP)

	local gap = math.max(2, 4 * U)
	local th = math.max(1, 1 * U)
	local scroll = (CurTime() * 14 * U) % (gap * 2)

	surface.SetDrawColor(0, 0, 0, 55)
	local yy = -gap * 2 + scroll

	while (yy < panelH + 24 * U) do
		surface.DrawRect(-12 * U, yy, panelW + 24 * U, th)
		yy = yy + gap
	end

	local sy = ((CurTime() % 3.6) / 3.6) * (panelH + 24 * U) - 12 * U
	surface.SetDrawColor(GC.colors.red.r, GC.colors.red.g, GC.colors.red.b, 45)
	surface.DrawRect(-12 * U, sy, panelW + 24 * U, math.max(1, 2 * U))

	render.SetStencilEnable(false)
end

local STATUS_ACCENT = {
	fire = "amber",
	bleeding = "red",
	puncture = "red",
	impact = "red",
	cold = "cyan",
	electricity = "cyan",
	gas = "green",
	toxin = "green",
	stun = "purple",
	antiforce = "purple"
}

local function StatusColor(id)
	return GC.colors[STATUS_ACCENT[id] or "red"] or GC.colors.red
end

local SLOT_KEYS = {first = "G", second = "H", ultimate = "N"}
local SLOT_ORDER = {"first", "second", "ultimate"}

local PW, PH  = 350, 466
local GAUGE_X = 175
local CY      = 176
local ABIL_CX      = {75, 175, 275}
local ABIL_Y       = 382
local ABIL_SPINE_Y = 324
local DIV1_Y = 306

local FUEL_RADIUS = 128
local FUEL_THICK = 4
local FUEL_HALF_SPAN = 30
local FUEL_COLOR = Color(90, 160, 255)

local ARMOR_RADIUS = 105
local ARMOR_THICK = 4
local ARMOR_SPAN = 180

local SHIELD_COLOR = Color(0, 150, 255)

local RT_W, RT_H = math.ceil(PW * U), math.ceil(PH * U)
local RT_NAME = "ixOrbitalHUD_"..RT_W.."x"..RT_H
local RT_HZ = 30

local RT_FLAGS = 780

local rt, rtMat, rtFailed

local function EnsureRT()
	if (rt) then return rt end
	if (rtFailed) then return end

	local ok, err = pcall(function()
		rt = GetRenderTargetEx(
			RT_NAME,
			RT_W,
			RT_H,
			RT_SIZE_LITERAL,
			MATERIAL_RT_DEPTH_SEPARATE,
			RT_FLAGS,
			0,
			IMAGE_FORMAT_BGRA8888
		)

		rtMat = CreateMaterial(RT_NAME.."_mat", "UnlitGeneric", {
			["$basetexture"] = rt:GetName(),
			["$translucent"] = "1",
			["$vertexcolor"] = "1",
			["$vertexalpha"] = "1"
		})
	end)

	if (!ok or !rt or !rtMat) then
		rt, rtMat, rtFailed = nil, nil, true
		ErrorNoHalt("[orbital hud] render target unavailable, painting directly: "..tostring(err).."\n")

		return
	end

	return rt
end

local PANEL = {}

function PANEL:Init()
	self:Initialize()
end

function PANEL:Initialize()
	self:Baseclass_Init()

	if (IsValid(ix.gui.charHUD)) then
		ix.gui.charHUD:Remove()
	end

	ix.gui.charHUD = self

	self:SetSize(math.ceil(PW * U), math.ceil(PH * U))

	self:Stop()
	self:SetAlpha(255)

	self.bGhostTrack = true
	self.boneAttach = "ValveBiped.Bip01_Spine2"

	self.vis = 0
	self.visTarget = 0
	self.abilCd = {}
end

function PANEL:GetGhostFocus()
	return GAUGE_X * U, CY * U
end

function PANEL:Think()
	local client = LocalPlayer()
	if (!IsValid(client)) then return end

	local show

	if (hook.Run("ShouldHideStatHUD") == true) then
		show = false
	elseif (ix.option.Get("disable3D2DHud", false)) then
		show = false
	elseif (IsValid(ix.gui.comlink)) then
		show = false
	else
		local moving = client:GetVelocity():Length() > ix.config.Get("walkSpeed") * 1.15
		local raised = client:IsWepRaised()
		local bHeld = input.IsButtonDown(KEY_B)
			and (!IsValid(ix.gui.chat) or ix.gui.chat:GetAlpha() == 0)
			and !GC.IsInputBlocked()
		show = moving or raised or bHeld
	end

	self.visTarget = show and 1 or 0
	self.vis = Lerp(math.Clamp(FrameTime() * 6, 0, 1), self.vis or 0, self.visTarget)
end

function PANEL:PaintGauge(client, character, hp)
	local gx, gy = Ux(GAUGE_X), Uy(CY)

	Arc(gx, gy, 92, 4, Ca(GC.colors.green, 0.13), 0, 360)
	Arc(gx, gy, 92, 4, GC.colors.green, 0, 360 * (self.aStm or 0))

	if ((self.aArmorShow or 0) > 0.01) then
		local armorA = self.aArmorShow

		Arc(gx, gy, ARMOR_RADIUS, ARMOR_THICK, Ca(GC.colors.violet, 0.13 * armorA), 0, ARMOR_SPAN)
		Arc(
			gx,
			gy,
			ARMOR_RADIUS,
			ARMOR_THICK,
			Ca(GC.colors.violet, armorA),
			0,
			ARMOR_SPAN * (self.aArmor or 0),
			true
		)
	end

	if ((self.aShieldShow or 0) > 0.01) then
		local shieldA = self.aShieldShow
		local fill = ARMOR_SPAN * (self.aShield or 0)

		Arc(gx, gy, ARMOR_RADIUS, ARMOR_THICK, Ca(SHIELD_COLOR, 0.13 * shieldA), ARMOR_SPAN, 360)
		Arc(gx, gy, ARMOR_RADIUS, ARMOR_THICK, Ca(SHIELD_COLOR, shieldA), 360 - fill, 360, true)
	end

	Arc(gx, gy, 118, 5, Ca(GC.colors.red, 0.13), 0, 360)
	Arc(gx, gy, 118, 5, GC.colors.red, 0, 360 * (self.aHp or 0), true)

	Arc(gx, gy, 128, 4, Ca(GC.colors.amber, 0.20), 198, 258)
	Arc(gx, gy, 128, 4, GC.colors.amber, 198, 198 + 60 * (self.aSat or 0))

	Arc(gx, gy, 128, 4, Ca(GC.colors.cyan, 0.20), 102, 162)
	Arc(gx, gy, 128, 4, GC.colors.cyan, 102, 102 + 60 * (self.aHyd or 0))

	if ((self.aPack or 0) > 0.01) then
		local packA = self.aPack
		local fill = FUEL_HALF_SPAN * (self.aFuel or 0)

		Arc(gx, gy, FUEL_RADIUS, FUEL_THICK, Ca(FUEL_COLOR, 0.20 * packA), 0, FUEL_HALF_SPAN)
		Arc(gx, gy, FUEL_RADIUS, FUEL_THICK, Ca(FUEL_COLOR, 0.20 * packA), 360 - FUEL_HALF_SPAN, 360)

		Arc(gx, gy, FUEL_RADIUS, FUEL_THICK, Ca(FUEL_COLOR, packA), 0, fill)
		Arc(gx, gy, FUEL_RADIUS, FUEL_THICK, Ca(FUEL_COLOR, packA), 360 - fill, 360)
	end

	local pips = {}

	for id, eff in pairs(client.ixAppliedStatusEffects or {}) do
		if (istable(eff) and eff.taskObj and (eff.taskObj.finishTime or 0) > CurTime()) then
			pips[#pips + 1] = StatusColor(id)

			if (#pips >= 3) then break end
		end
	end

	local pulse = 1 + 0.18 * math.sin(CurTime() * 6)

	for i = 0, 2 do
		local px = gx + (i - 1) * (26 * U)
		local col = pips[i + 1]
		if (col) then
			Diamond(px, Uy(CY - 146), 13 * U * pulse, col)
		else
			Diamond(px, Uy(CY - 146), 10 * U, Ca(GC.colors.txFaint, 0.4))
		end
	end

	GC.DrawText(L("gcHealth"), FontExact("sub", 24), gx, Uy(CY - 68), GC.colors.txDim, CEN, TOPA)
	GC.DrawGlowText(
		tostring(hp),
		FontExact("disp", 72),
		FontGlow("disp", 72, 4),
		gx,
		Uy(CY - 16),
		GC.colors.tx,
		Ca(GC.colors.redGlow, 0.9),
		CEN,
		CEN
	)

	GC.DrawText(
		L("hudSStamina", math.Round((self.aStm or 0) * 100)),
		FontExact("cond", 24),
		gx,
		Uy(CY + 30),
		GC.colors.green,
		CEN,
		TOPA
	)

	surface.SetDrawColor(GC.colors.amber)
	surface.DrawRect(Ux(GAUGE_X - 138), Uy(CY + 86) - 6 * U, 12 * U, 12 * U)
	GC.DrawText(
		math.Round((self.aSat or 0) * 100).."%",
		FontExact("disp", 17),
		Ux(GAUGE_X - 118),
		Uy(CY + 86),
		GC.colors.amber,
		LFT,
		CEN
	)

	if (RNDX) then
		RNDX().Circle(Ux(GAUGE_X + 138), Uy(CY + 86), 13 * U):Color(GC.colors.cyan):Draw()
	end
	GC.DrawText(
		math.Round((self.aHyd or 0) * 100).."%",
		FontExact("disp", 17),
		Ux(GAUGE_X + 118),
		Uy(CY + 86),
		GC.colors.cyan,
		RGT,
		CEN
	)
end

function PANEL:PaintAbilities(client, character, bMask)
	local slots = character:GetAbilitySlots() or {}
	local abilTbl = ix.charclass.GetAbilityTable(character:GetCharClass()) or {}

	RectAt(ABIL_CX[1] - 24, ABIL_SPINE_Y, ABIL_CX[#ABIL_CX] - ABIL_CX[1] + 48, 1, Ca(GC.colors.redLine, 1))

	local pulse = 0.5 + 0.5 * math.abs(math.sin(CurTime() * 4))

	for i, slotName in ipairs(SLOT_ORDER) do
		local cxD = ABIL_CX[i]
		local cx, cy = Ux(cxD), Uy(ABIL_Y)
		local hexD = (slotName == "ultimate") and 86 or 78
		local hexW = hexD * U

		local id = slots[slotName]
		local ability = id and abilTbl[id]
		local icon = (ability and ability.icon and ability.icon != "" and ability.icon) or "swtor/perks/questionmark.png"

		local active   = (ability and ability:IsBeingPerformedBy(client)) or false
		local cooling  = (ability and ability:IsOnCooldownFor(client)) or false
		local remaining = (ability and cooling) and ability:GetCooldownRemaining(client) or 0
		local cdDur    = (ability and isnumber(ability.cooldown) and ability.cooldown) or 0
		local frac     = cooling and (cdDur > 0 and math.Clamp(remaining / cdDur, 0, 1) or 1) or 0

		if (!bMask) then
			self.abilCd[slotName] = Approach(self.abilCd[slotName], frac, 10)
		end

		local rim = (active or (id and !cooling)) and GC.colors.green or GC.colors.red

		RectAt(cxD, ABIL_SPINE_Y, 1, (ABIL_Y - hexD * 0.5) - ABIL_SPINE_Y, Ca(GC.colors.redLine, 1))

		GC.DrawPoly(HexPoly(cx, cy, hexW, hexW), Ca(GC.colors.ink, 0.96))
		DrawHexIcon(cx, cy, hexW, ix.util.GetMaterial(icon), cooling and 55 or 255)

		if (active) then
			GC.DrawPoly(HexPoly(cx, cy, hexW, hexW), Ca(GC.colors.green, 0.20 + 0.18 * pulse))
		end

		if (cooling) then
			Arc(cx, cy, hexD * 0.5 + 7, 3, Ca(GC.colors.cyan, 0.22), 0, 360)
			Arc(cx, cy, hexD * 0.5 + 7, 3, GC.colors.cyan, 0, 360 * self.abilCd[slotName], true)

			GC.DrawGlowText(
				tostring(math.ceil(remaining)),
				FontExact("disp", 30),
				FontGlow("disp", 30, 3),
				cx,
				cy,
				GC.colors.cyan,
				Ca(GC.colors.cyan, 0.85),
				CEN,
				CEN
			)
		end

		GC.StrokeClosed(
			HexPoly(cx, cy, hexW, hexW),
			active and Ca(rim, 0.55 + 0.45 * pulse) or rim,
			math.max(1, (active and 2.6 or 1.5) * U)
		)

		Diamond(cx, Uy(ABIL_SPINE_Y), 7 * U, rim)

		local kc = 26 * U
		local kx, ky = cx + hexW * 0.5 - 8 * U, cy - hexW * 0.5 - 3 * U

		GC.DrawNotchedRect(kx, ky, kc, kc, rim, GC.Notch(6 * U, "tlbr"))
		GC.DrawText(
			SLOT_KEYS[slotName] or "?",
			FontExact("disp", 14),
			kx + kc * 0.5,
			ky + kc * 0.5,
			GC.colors.ink,
			CEN,
			CEN
		)
	end
end

function PANEL:GetArmorCondition(client)
	local id = client:GetNetVar("ixArmor")
	local item = id and ix.item.instances[id]
	local durability = item and item.GetData and item:GetData("durability")

	if (!istable(durability) or !istable(item.basicDurabilityValues)) then return 0, false end

	local current, maximum = 0, 0

	for i = 1, #item.basicDurabilityValues do
		local piece = durability[i]
		local pieceMax = item:GetMaxPieceDurability(i)

		if (istable(piece) and isnumber(pieceMax) and pieceMax > 0) then
			current = current + math.Clamp(piece.durability or 0, 0, pieceMax)
			maximum = maximum + pieceMax
		end
	end

	if (maximum <= 0) then return 0, false end

	return current / maximum, true
end

function PANEL:PaintContent()
	if (!ix.gratua or !GC) then return end

	local client = LocalPlayer()
	if (!IsValid(client)) then return end
	local character = client:GetCharacter()
	if (!character) then return end

	local hp = math.max(0, client:Health())
	local hpFrac = math.Clamp(hp / math.max(1, client:GetMaxHealth()), 0, 1)
	local stm = math.Clamp(client:GetLocalVar("stm", 100), 0, 100)
	local hunger = math.Clamp((character.GetHunger and character:GetHunger()) or 0, 0, 100)
	local thirst = math.Clamp((character.GetThirst and character:GetThirst()) or 0, 0, 100)

	self.aHp  = Approach(self.aHp, hpFrac, 6)
	self.aStm = Approach(self.aStm, stm / 100, 6)
	self.aSat = Approach(self.aSat, (100 - hunger) / 100, 5)
	self.aHyd = Approach(self.aHyd, (100 - thirst) / 100, 5)

	local get = ix.movement and ix.movement.Get
	local jumppack = get and get("jumppack")
	local hasPack = jumppack != nil and jumppack:IsPackEquipped(client)
	local fuel = 0

	if (hasPack) then
		if (ix.movement.State(client, "jumppack", "ThrustWindowFor", 0) > 0) then
			fuel = jumppack:GetThrustRemaining(client) / math.max(0.01, jumppack.thrustTime or 3)
		else
			fuel = 1
		end
	end

	self.aPack = Approach(self.aPack, hasPack and 1 or 0, 6)
	self.aFuel = Approach(self.aFuel, math.Clamp(fuel, 0, 1), 8)

	local armorFrac, hasArmor = self:GetArmorCondition(client)

	self.aArmorShow = Approach(self.aArmorShow, hasArmor and 1 or 0, 6)
	self.aArmor = Approach(self.aArmor, armorFrac, 6)

	local hasShield = ix.shield != nil and client:HasShield()

	self.aShieldShow = Approach(self.aShieldShow, hasShield and 1 or 0, 6)
	self.aShield = Approach(self.aShield, hasShield and client:GetShieldFraction() or 0, 8)

	self.shaderMaskHP = hp
	self:PaintVisuals(client, character, hp)
end

function PANEL:PaintVisuals(client, character, hp, bMask)
	if (RNDX) then
		RNDX().Circle(Ux(GAUGE_X), Uy(CY), 170 * U):Color(Ca(GC.colors.ink, 0.5)):Shadow(105 * U, 55 * U):Draw()
		RNDX().Circle(Ux(GAUGE_X), Uy(CY), 170 * U):Color(Ca(GC.colors.red, 0.08)):Shadow(72 * U, 30 * U):Draw()
	end

	MaskBegin()

	RectAt(14, PH - 24, PW - 28, 1, Ca(GC.colors.redLine, 1))
	Diamond(Ux(14), Uy(PH - 24) + 0.5 * U, 7 * U, GC.colors.red)
	Diamond(Ux(PW - 14), Uy(PH - 24) + 0.5 * U, 7 * U, GC.colors.red)

	DecoCorner(16, 16, 1, 1)

	self:PaintGauge(client, character, hp)
	self:PaintAbilities(client, character, bMask)

	MaskScanlines(Ux(PW), PH * U)
end

function PANEL:UpdateRT()
	if (!EnsureRT()) then return end

	local now = RealTime()
	paintDT = math.Clamp(now - (self.lastRT or now), 0, 0.25)
	self.lastRT = now

	render.PushRenderTarget(rt)
		render.Clear(0, 0, 0, 0, true, true)

		cam.Start2D()
			self:PaintContent()
		cam.End2D()
	render.PopRenderTarget()

	paintDT = 0
end

function PANEL:Paint(w, h)
	local alpha = (self.vis or 0) * (self.ghostAlpha or 1)
	self.shaderMaskAlpha = alpha
	self.shaderMaskOffset = rtMat and math.sin(CurTime() * 0.8976) * (9 * U) or 0

	if (alpha <= 0.004) then return end

	if (!rtMat) then
		paintDT = FrameTime()

		surface.SetAlphaMultiplier(alpha)
			self:PaintContent()
		surface.SetAlphaMultiplier(1)

		paintDT = 0

		return
	end

	surface.SetMaterial(rtMat)
	surface.SetDrawColor(255, 255, 255, math.Clamp(alpha * 255, 0, 255))
	surface.DrawTexturedRect(0, self.shaderMaskOffset, w, h)
end

function PANEL:ShouldDrawShaderMask()
	return (self.vis or 0) * (self.ghostAlpha or 1) * self:GetAlpha() > ix.shadermask.MIN_ALPHA
end

function PANEL:GetShaderMaskBounds()
	return 0, self.shaderMaskOffset or 0, self:GetWide(), self:GetTall()
end

function PANEL:PaintShaderMask(w, h)
	local multiplier = surface.GetAlphaMultiplier()
	local alpha = (self.shaderMaskAlpha or 0) * multiplier

	if (rtMat) then
		surface.SetAlphaMultiplier(1)
		surface.SetMaterial(rtMat)
		surface.SetDrawColor(255, 255, 255, math.Clamp(alpha * 255, 0, 255))
		surface.DrawTexturedRect(0, self.shaderMaskOffset or 0, w, h)
		surface.SetAlphaMultiplier(multiplier)

		return
	end

	local client = LocalPlayer()
	if (!IsValid(client)) then return end

	local character = client:GetCharacter()
	if (!character or !self.shaderMaskHP) then return end

	surface.SetAlphaMultiplier(alpha)
	self:PaintVisuals(client, character, self.shaderMaskHP, true)
	surface.SetAlphaMultiplier(multiplier)
end

hook.Add("PreRender", "ixOrbitalHUDComposite", function()
	local panel = ix.gui and ix.gui.charHUD
	if (!IsValid(panel)) then return end

	local alpha = (panel.vis or 0) * (panel.ghostAlpha or 1)
	if (alpha <= 0.004) then return end

	local now = RealTime()
	if (now < (panel.nextRT or 0)) then return end

	panel.nextRT = now + 1 / RT_HZ
	panel:UpdateRT()
end)

vgui.Register("ixCharHUD", PANEL, "ix3D2DObject")
