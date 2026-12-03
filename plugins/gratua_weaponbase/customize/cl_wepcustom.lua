ix.wepCustom = ix.wepCustom or {}

local OPEN_KEY = KEY_F2
local GESTURE_SEQ = "flourish_balanced"
local GESTURE_CYCLE = 0.482

local YAW_LIMIT = 90
local PITCH_LIMIT = 55

local PANEL_SCALE = 0.018
local PANEL_LEFT = 4
local PANEL_UP = -8

local ANGLE_ZERO = Angle(0, 0, 0)
local HUB_R = 46

local COL_VOID = Color(7, 5, 5, 236)
local COL_VOID_HOT = Color(20, 9, 8, 242)
local COL_EDGE = Color(214, 58, 40)
local COL_EDGE_HOT = Color(255, 96, 62)
local COL_SHADOW = Color(0, 0, 0, 190)

local STATS = {
	{
		id = "wcAmmo",
		accent = "amber",
		cut = "NO_TL",
		index = "01",
		angle = -128,
		radius = 300,
		w = 250,
		h = 122,
		bob = 1.7,
		phase = 0.0,
		drift = 9
	},
	{
		id = "wcRPM",
		accent = "cyan",
		cut = "NO_BR",
		index = "02",
		angle = -64,
		radius = 366,
		w = 196,
		h = 104,
		bob = 2.3,
		phase = 1.9,
		drift = 13
	},
	{
		id = "wcDamage",
		accent = "amber",
		cut = "NO_TR",
		index = "03",
		angle = -14,
		radius = 296,
		w = 204,
		h = 108,
		bob = 1.3,
		phase = 3.4,
		drift = 7
	}
}

local SLOTS = {
	{
		id = "wcOptic",
		slot = "optic",
		accent = "cyan",
		cut = "NO_BL",
		index = "04",
		angle = 38,
		radius = 322,
		w = 296,
		h = 92,
		bob = 1.9,
		phase = 0.7,
		drift = 11
	},
	{
		id = "wcBarrel",
		slot = "barrel",
		accent = "amber",
		cut = "NO_TR",
		index = "05",
		angle = 87,
		radius = 392,
		w = 268,
		h = 86,
		bob = 1.5,
		phase = 2.4,
		drift = 8
	},
	{
		id = "wcMagwell",
		slot = "magazine",
		accent = "cyan",
		cut = "NO_BR",
		index = "06",
		angle = 137,
		radius = 318,
		w = 300,
		h = 92,
		bob = 2.15,
		phase = 4.1,
		drift = 14
	},
	{
		id = "wcFinish",
		slot = "finish",
		accent = "amber",
		cut = "NO_TL",
		index = "07",
		angle = 189,
		radius = 352,
		w = 262,
		h = 88,
		bob = 1.6,
		phase = 5.6,
		drift = 10
	}
}

local MAG_CARD = {
	id = "wcCell",
	accent = "vermilion",
	cut = "NO_BL",
	index = "08",
	angle = 262,
	radius = 496,
	w = 278,
	h = 92,
	bob = 1.75,
	phase = 2.9,
	drift = 12
}

local NODE_W, NODE_H = 160, 58
local NODE_DIST = 235
local NODE_STAGGER = 78
local NODE_SPREADS = {
	[1] = {0},
	[2] = {-22, 22},
	[3] = {-38, 0, 38},
	[4] = {-51, -17, 17, 51}
}
local NODE_CUTS = {"NO_TL", "NO_BR", "NO_TR", "NO_BL"}
local MAX_NODES = 4

local INTRO_STEP = 0.045
local INTRO_TIME = 0.3
local HOVER_RATE = 13
local PULSE_DECAY = 2.4

local HUB_SPIN, HUB_SPIN_HOT = 9, 42
local HUB_SWEEP, HUB_SWEEP_HOT = 34, 60

local EXPAND_MARGIN = 40
local CARD_SHADOW_REACH = 26
local EXPAND_GRACE = 0.4

local CLICK_SOUNDS = {
	"gratua/bank/warframe/huntercraftingequipa.wav",
	"gratua/bank/warframe/huntercraftingequipb.wav",
	"gratua/bank/warframe/huntercraftingequipc.wav"
}

local HOVER_SOUND = "gratua/bank/cyberpunk/ui_menu_hover.wav"

local ALL = {}

for _, d in ipairs(STATS) do
	ALL[#ALL + 1] = d
end
for _, d in ipairs(SLOTS) do
	ALL[#ALL + 1] = d
end
ALL[#ALL + 1] = MAG_CARD

local function U(text)
	return tostring(text or ""):utf8upper()
end

local function ElementPos(def, t)
	local rad = math.rad(def.angle)
	local wobble = math.sin(t * def.bob + def.phase) * def.drift
	local swing = math.cos(t * def.bob * 0.6 + def.phase) * def.drift * 0.5
	local r = def.radius + wobble

	return math.cos(rad) * r + swing, math.sin(rad) * r + wobble * 0.4
end

local function NodePos(def, i, count, t)
	local spread = NODE_SPREADS[math.Clamp(count, 1, MAX_NODES)]
	local rad = math.rad(def.angle + (spread[i] or 0))
	local dist = NODE_DIST + ((i % 2 == 0) and NODE_STAGGER or 0)
	local cx, cy = ElementPos(def, t)
	local sway = math.sin(t * 1.8 + i * 1.7) * 5

	return cx + math.cos(rad) * dist + sway, cy + math.sin(rad) * dist
end

local function EaseOutBack(x)
	local c1, c3 = 1.70158, 2.70158
	local i = x - 1

	return 1 + c3 * i * i * i + c1 * i * i
end

ix.wepCustom.anim = ix.wepCustom.anim or {}

local function Anim(id)
	local a = ix.wepCustom.anim[id]

	if (!a) then
		a = {hover = 0, pulse = 0}
		ix.wepCustom.anim[id] = a
	end

	return a
end

local function IntroFrac(index, openAt)
	if (!openAt) then return 1 end

	local age = CurTime() - openAt - (index - 1) * INTRO_STEP

	return EaseOutBack(math.Clamp(age / INTRO_TIME, 0, 1))
end

local function CurrentWeapon()
	local client = LocalPlayer()
	if (!IsValid(client)) then return nil end

	local wep = client:GetActiveWeapon()

	return (IsValid(wep) and wep.gratuaBase) and wep or nil
end

ix.wepCustom.focus = ix.wepCustom.focus or (ix.focus and ix.focus.New({
	key = OPEN_KEY,
	sequence = GESTURE_SEQ,
	cycle = GESTURE_CYCLE,
	lockBody = true,
	yawLimit = YAW_LIMIT,
	pitchLimit = PITCH_LIMIT,
	hideHead = true,
	CanOpen = function()
		return CurrentWeapon() != nil
	end,
	OnCommit = function()
		ix.wepCustom.openAt = CurTime()

		for _, a in pairs(ix.wepCustom.anim) do
			a.hover, a.pulse = 0, 0
		end
	end,
	OnClosed = function()
		ix.wepCustom.state = nil
		ix.wepCustom.rawHover = nil
		ix.wepCustom.lastHover = nil
		ix.wepCustom.hoveredNode = nil
		ix.wepCustom.lastNode = nil
		ix.wepCustom.expandHold = nil
		ix.wepCustom.openAt = nil
	end
}))

function ix.wepCustom:IsActive()
	return self.focus != nil and self.focus:IsActive()
end

function ix.wepCustom:IsOpen()
	return self.focus != nil and self.focus:IsOpen()
end

function ix.wepCustom:OnButtonDown(button)
	if (self.focus) then
		self.focus:OnButtonDown(button)
	end
end

function ix.wepCustom:GetView(client)
	if (self.focus) then
		return self.focus:GetView(client)
	end
end

function ix.wepCustom:FreezeCommand(cmd)
	if (!self.focus) then return end

	self.focus:FreezeCommand(cmd)

	if (self:IsActive() and cmd:GetMouseWheel() != 0) then
		cmd:SetMouseWheel(0)
	end
end

function ix.wepCustom:GetAnchor()
	local wep = CurrentWeapon()
	if (!wep) then return end

	local element = wep.WElements and wep.WElements["b"]

	if (element and ix.wepModel) then
		local owner = wep:GetOwner()
		local boneEnt = IsValid(owner) and owner or wep
		local override = (!element.bone) and "ValveBiped.Bip01_R_Hand" or nil
		local pos, ang = ix.wepModel.GetBoneOrientation(wep, wep.WElements, element, boneEnt, override)

		if (pos and ang) then
			pos = pos + ang:Forward() * element.pos.x + ang:Right() * element.pos.y + ang:Up() * element.pos.z
			ang:RotateAroundAxis(ang:Up(), element.angle.y)
			ang:RotateAroundAxis(ang:Right(), element.angle.p)
			ang:RotateAroundAxis(ang:Forward(), element.angle.r)

			return pos, ang, wep
		end
	end

	local owner = wep:GetOwner()

	if (IsValid(owner)) then
		local idx = owner:LookupAttachment("anim_attachment_RH")

		if (idx and idx > 0) then
			local att = owner:GetAttachment(idx)
			if (att and att.Pos) then return att.Pos, att.Ang, wep end
		end

		local bone = owner:LookupBone("ValveBiped.Bip01_R_Hand")

		if (bone) then
			local m = owner:GetBoneMatrix(bone)
			if (m) then return m:GetTranslation(), m:GetAngles(), wep end
		end
	end

	return wep:GetPos(), wep:GetAngles(), wep
end

function ix.wepCustom:BuildState()
	local wep = CurrentWeapon()
	if (!wep) then return nil end

	local client = LocalPlayer()
	local character = client.GetCharacter and client:GetCharacter()
	local inventory = character and character:GetInventory()

	local state = {
		weapon = wep,
		clip = wep:Clip1(),
		cap = wep.GetMagCap and wep:GetMagCap() or 0,
		spare = wep.GetSpareRounds and wep:GetSpareRounds() or 0,
		mags = {},
		candidates = {
			optic = {},
			barrel = {},
			magazine = {},
			finish = {}
		},
		attachments = {}
	}

	if (inventory) then
		local caliber = wep.magCaliber or "blaster"

		for _, item in pairs(inventory:GetItems()) do
			if (item.base == "base_gcmag" and (item.caliber or "blaster") == caliber) then
				local comp = item:GetComp()

				state.mags[#state.mags + 1] = {
					item = item,
					comp = comp,
					count = ix.magcomp.Count(comp)
				}
			elseif (item.base == "base_gcattachment" and state.candidates[item.slot]) then
				local list = state.candidates[item.slot]
				list[#list + 1] = item
			end
		end
	end

	table.sort(state.mags, function(a, b) return a.count > b.count end)

	state.comp, state.item = ix.wepItems.LiveComposition(client, wep)

	if (state.item) then
		state.attachments = state.item:GetData("attachments") or {}
	end

	state.mods = ix.wepItems.Fold(state.attachments, ix.wepItems.LookupDef)

	return state
end

local function CardNodes(state, def)
	local nodes = {}

	if (def == MAG_CARD) then
		for i = 1, math.min(#state.mags, MAX_NODES - (state.cap > 0 and 1 or 0)) do
			local entry = state.mags[i]

			nodes[#nodes + 1] = {
				label = entry.count.."/"..entry.comp.cap,
				sub = entry.count > 0 and L(ix.gcammo.Get(ix.magcomp.Peek(entry.comp) or "standard").phrase) or nil,
				accent = entry.count > 0 and ix.gcammo.KindColor(ix.magcomp.Peek(entry.comp)) or COL_EDGE,
				action = "mag",
				payload = entry.item:GetID()
			}
		end

		if (state.cap > 0) then
			nodes[#nodes + 1] = {
				label = L("wcEject"),
				accent = COL_EDGE_HOT,
				action = "eject"
			}
		end
	elseif (def.slot) then
		local installed = state.attachments[def.slot]

		if (installed) then
			nodes[#nodes + 1] = {
				label = L("wcRemove"),
				accent = COL_EDGE_HOT,
				action = "uninstall",
				payload = def.slot
			}
		else
			for i = 1, math.min(#state.candidates[def.slot], MAX_NODES) do
				local item = state.candidates[def.slot][i]

				nodes[#nodes + 1] = {
					label = item.name,
					accent = COL_EDGE,
					action = "install",
					payload = item:GetID()
				}
			end
		end
	end

	return nodes
end

function ix.wepCustom:RunNode(node)
	if (node.action == "mag") then
		netstream.Start("ixWepCustomMag", node.payload)
	elseif (node.action == "eject") then
		netstream.Start("ixWepCustomEject")
	elseif (node.action == "install") then
		netstream.Start("ixWepCustomInstall", node.payload)
	elseif (node.action == "uninstall") then
		netstream.Start("ixWepCustomUninstall", node.payload)
	else
		return
	end

	surface.PlaySound(table.Random(CLICK_SOUNDS))
	self.hubPulse = 1

	if (self.rawHover) then
		Anim(self.rawHover).pulse = 1
	end
end

function ix.wepCustom:Think()
	if (!self.focus) then return end

	self.focus:Update()

	if (!self:IsActive()) then
		self.mouseDown = false
		return
	end

	self.state = self:BuildState()

	local dt = FrameTime()
	local rate = math.Clamp(dt * HOVER_RATE, 0, 1)
	local raw = self.rawHover
	local heat = 0

	for i = 1, #ALL do
		local a = Anim(ALL[i].id)

		a.hover = Lerp(rate, a.hover, (raw == ALL[i].id) and 1 or 0)
		a.pulse = math.max(0, a.pulse - dt * PULSE_DECAY)
		heat = math.max(heat, a.hover)
	end

	self.hubHeat = heat
	self.hubSpin = ((self.hubSpin or 0) + (HUB_SPIN + HUB_SPIN_HOT * heat) * dt) % 360
	self.hubSweep = ((self.hubSweep or 0) - (HUB_SWEEP + HUB_SWEEP_HOT * heat) * dt) % 360
	self.hubPulse = math.max(0, (self.hubPulse or 0) - dt * PULSE_DECAY)

	if (raw != self.lastHover) then
		if (raw) then
			surface.PlaySound(HOVER_SOUND)
		end

		self.lastHover = raw
	end

	local nodeKey = self.hoveredNode and (self.hoveredNode.action..tostring(self.hoveredNode.payload))

	if (nodeKey != self.lastNode) then
		if (nodeKey) then
			surface.PlaySound(HOVER_SOUND)
		end

		self.lastNode = nodeKey
	end

	local down = input.IsMouseDown(MOUSE_LEFT)

	if (down and !self.mouseDown and self.hoveredNode) then
		self:RunNode(self.hoveredNode)
	end

	self.mouseDown = down
end

local function Spoke(x, y, rndx, glow)
	local len = math.sqrt(x * x + y * y)
	if (len < 1) then return end

	local nx, ny = x / len, y / len
	local ex, ey = x - nx * 30, y - ny * 30

	surface.SetDrawColor(COL_EDGE.r, COL_EDGE.g, COL_EDGE.b, 55 + 150 * glow)
	surface.DrawLine(nx * (HUB_R + 12), ny * (HUB_R + 12), ex, ey)

	if (rndx) then
		rndx.DrawCircle(ex, ey, 9 + 7 * glow, glow > 0.02 and COL_EDGE_HOT or COL_EDGE)
	end
end

local function Brackets(x, y, w, h, size, col, a)
	surface.SetDrawColor(col.r, col.g, col.b, 235 * a)
	surface.DrawRect(x, y, size, 2)
	surface.DrawRect(x, y, 2, size)
	surface.DrawRect(x + w - size, y, size, 2)
	surface.DrawRect(x + w - 2, y, 2, size)
	surface.DrawRect(x, y + h - 2, size, 2)
	surface.DrawRect(x, y + h - size, 2, size)
	surface.DrawRect(x + w - size, y + h - 2, size, 2)
	surface.DrawRect(x + w - 2, y + h - size, 2, size)
end

function ix.wepCustom:Draw3D2D(bDepth, bSkybox)
	if (bDepth or bSkybox or !self:IsActive()) then return end

	local GC = ix.gratua
	local state = self.state

	if (!GC or !state) then return end

	local anchorPos, _, wep = self:GetAnchor()
	if (!anchorPos or wep != state.weapon) then return end

	local client = LocalPlayer()
	local look = anchorPos - client:EyePos()
	if (look:LengthSqr() < 1) then return end

	local ang = look:Angle()
	ang:RotateAroundAxis(ang:Up(), -90)
	ang:RotateAroundAxis(ang:Forward(), 90)

	local pos = anchorPos - ang:Forward() * PANEL_LEFT + ang:Right() * PANEL_UP

	local view = render.GetViewSetup()
	local aimX, aimY
	local hit = util.IntersectRayWithPlane(view.origin, view.angles:Forward(), pos, ang:Up())

	if (hit) then
		local lp = WorldToLocal(hit, ANGLE_ZERO, pos, ang)
		aimX, aimY = lp.x / PANEL_SCALE, -lp.y / PANEL_SCALE
	end

	self.rawHover = nil
	self.hoveredNode = nil

	local rndx = RNDX
	local t = CurTime()
	local openAt = self.openAt

	local exMinX, exMinY, exMaxX, exMaxY

	local function Extend(x, y, w, h)
		exMinX = math.min(exMinX or x, x)
		exMinY = math.min(exMinY or y, y)
		exMaxX = math.max(exMaxX or (x + w), x + w)
		exMaxY = math.max(exMaxY or (y + h), y + h)
	end

	local ACCENT = {
		amber = GC.colors.amber,
		cyan = GC.colors.cyan,
		vermilion = COL_EDGE_HOT
	}

	local function Flags(def)
		if (!rndx) then return nil end

		local f = rndx.SHAPE_IOS

		if (def and def.cut and rndx[def.cut]) then
			f = bit.bor(f, rndx[def.cut])
		end

		return f
	end

	local function Card(def, x, y, w, h, fill, edge, thick)
		local r = math.min(h * 0.42, 30)
		local flags = Flags(def)

		if (rndx) then
			rndx.DrawShadows(r, x, y, w, h, COL_SHADOW, 26, 22, flags)

			rndx.Draw(r, x, y, w, h, fill, flags)

			rndx.DrawOutlined(r, x, y, w, h, edge, thick, flags)
		else
			surface.SetDrawColor(fill.r, fill.g, fill.b, fill.a or 255)
			surface.DrawRect(x, y, w, h)

			surface.SetDrawColor(edge.r, edge.g, edge.b, edge.a or 255)
			surface.DrawOutlinedRect(x, y, w, h, thick)
		end
	end

	local function Pulse(cx, cy, a, size, col)
		if (a.pulse <= 0.01 or !rndx) then return end

		local r = size * (0.9 + (1 - a.pulse) * 0.9)

		Extend(cx - r, cy - r, r * 2, r * 2)

		rndx.DrawCircleOutlined(cx, cy, r, GC.WithAlpha(col, 220 * a.pulse),
			math.max(1, 4 * a.pulse))
	end

	local function Frame(def, index)
		local intro = IntroFrac(index, openAt)
		local a = Anim(def.id)
		local cx, cy = ElementPos(def, t)

		cx, cy = cx * intro, cy * intro

		local lift = 1 + a.hover * 0.07 + a.pulse * 0.06
		local w, h = def.w * lift, def.h * lift

		local shadow = CARD_SHADOW_REACH
		Extend(cx - w * 0.5 - shadow, cy - h * 0.5 - shadow, w + shadow * 2, h + shadow * 2)

		return cx - w * 0.5, cy - h * 0.5, w, h, cx, cy, a, intro
	end

	local function Inside(x, y, w, h)
		return aimX != nil and aimX >= x and aimX <= x + w and aimY >= y and aimY <= y + h
	end

	local hubHeat = self.hubHeat or 0
	local hubPulse = self.hubPulse or 0
	local hubPunch = 1 + hubPulse * 0.09
	local hubR = HUB_R * 3.4 * hubPunch

	Extend(-hubR, -hubR, hubR * 2, hubR * 2)

	cam.Start3D2D(pos, ang, PANEL_SCALE)
	for i = 1, #ALL do
		local def = ALL[i]
		local intro = IntroFrac(i, openAt)
		local cx, cy = ElementPos(def, t)

		Spoke(cx * intro, cy * intro, rndx, Anim(def.id).hover)
	end

	if (rndx) then
		local bloom = 40 + 34 * hubHeat + 60 * hubPulse

		rndx.DrawCircle(0, 0, HUB_R * 3.4 * hubPunch, Color(150, 34, 22, bloom), rndx.BLUR)

		rndx.DrawCircle(0, 0, HUB_R * 1.8 * hubPunch, COL_VOID, 0)

		rndx.DrawCircleOutlined(0, 0, HUB_R * 2 * hubPunch, GC.WithAlpha(COL_EDGE, 210), 3)

		rndx.DrawCircleOutlined(0, 0, HUB_R * (2.7 + hubHeat * 0.25) * hubPunch,
			GC.WithAlpha(COL_EDGE, 70 + 80 * hubHeat), 2)

		local spin = self.hubSpin or 0
		local rr = HUB_R * 2.35 * hubPunch

		for i = 1, 18 do
			local a = math.rad(i / 18 * 360 + spin)
			local big = (i % 3 == 0)

			rndx.DrawCircle(math.cos(a) * rr, math.sin(a) * rr,
				(big and 10 or 5) * hubPunch, GC.WithAlpha(COL_EDGE, big and 220 or 110))
		end

		local sa = math.rad(self.hubSweep or 0)
		rndx.DrawCircle(math.cos(sa) * rr, math.sin(sa) * rr,
			(13 + 5 * hubHeat) * hubPunch, COL_EDGE_HOT)
	end

	local drift = math.sin(t * 0.9) * 4
	local name = wep.GetPrintName and wep:GetPrintName() or wep:GetClass()

	GC.DrawText(U(name), GC.GetFontExact("disp", 42), 0, HUB_R * 2.9 + drift,
		GC.colors.tx, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

	GC.DrawText(U(L("wcSpare", state.spare)), GC.GetFontExact("cond", 19), 0, HUB_R * 2.9 + 52 + drift,
		GC.WithAlpha(COL_EDGE, 170), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

	for i = 1, #STATS do
		local def = STATS[i]
		local accent = ACCENT[def.accent] or COL_EDGE
		local x, y, w, h, cx, cy = Frame(def, i)

		Card(def, x, y, w, h, COL_VOID, GC.WithAlpha(COL_EDGE, 190), 2)

		GC.DrawText(def.index, GC.GetFontExact("cond", 15), x + 14, y + 12,
			GC.WithAlpha(COL_EDGE, 150), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

		GC.DrawText(U(L(def.id)), GC.GetFontExact("aur", 18), x + w - 14, y + 12,
			GC.WithAlpha(accent, 210), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

		local value, frac, delta

		if (def.id == "wcAmmo") then
			value = state.cap > 0 and (state.clip.."/"..state.cap) or "—"
			frac = state.cap > 0 and math.Clamp(state.clip / state.cap, 0, 1) or 0
		elseif (def.id == "wcRPM") then
			local rpm = state.weapon.Primary.RPM * state.mods.rpmMul

			value = tostring(math.Round(rpm))
			frac = math.Clamp(rpm / 900, 0, 1)
			delta = state.mods.rpmMul
		else
			local damage = state.weapon.Primary.Damage * state.mods.damageMul

			value = tostring(math.Round(damage))
			frac = math.Clamp(damage / 100, 0, 1)
			delta = state.mods.damageMul
		end

		GC.DrawText(U(value), GC.GetFontExact("disp", 44), cx, y + h - 26,
			GC.colors.tx, TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)

		if (delta and math.abs(delta - 1) > 0.001) then
			local pct = math.Round((delta - 1) * 100)

			GC.DrawText((pct > 0 and "+" or "")..pct.."%", GC.GetFontExact("cond", 15),
				x + 14, y + h - 14, accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)
		end

		if (def.id == "wcAmmo" and state.comp) then
			local barW, bx = w - 34, x + 17
			local total = math.max(1, state.cap)
			local px = bx

			surface.SetDrawColor(COL_EDGE.r, COL_EDGE.g, COL_EDGE.b, 55)
			surface.DrawRect(bx, y + h - 16, barW, 4)

			for _, seg in ipairs(ix.magcomp.Segments(state.comp)) do
				local segW = barW * (seg.count / total)
				local col = ix.gcammo.KindColor(seg.kind)

				surface.SetDrawColor(col.r, col.g, col.b, 235)
				surface.DrawRect(px, y + h - 16, segW, 4)
				px = px + segW
			end
		else
			local barW = w - 34

			surface.SetDrawColor(COL_EDGE.r, COL_EDGE.g, COL_EDGE.b, 55)
			surface.DrawRect(x + 17, y + h - 16, barW, 3)

			surface.SetDrawColor(accent.r, accent.g, accent.b, 225)
			surface.DrawRect(x + 17, y + h - 16, barW * frac, 3)
		end
	end

	for i = 1, #SLOTS + 1 do
		local def = (i <= #SLOTS) and SLOTS[i] or MAG_CARD
		local x, y, w, h, cx, cy, a = Frame(def, #STATS + i)
		local open = a.hover
		local nodes = (open > 0.02) and CardNodes(state, def) or {}

		local nx, ny = {}, {}

		for n = 1, #nodes do
			local px, py = NodePos(def, n, #nodes, t)

			nx[n], ny[n] = cx + (px - cx) * open, cy + (py - cy) * open
		end

		local minX, minY, maxX, maxY = x, y, x + w, y + h

		for n = 1, #nodes do
			minX = math.min(minX, nx[n] - NODE_W * 0.5 - EXPAND_MARGIN)
			maxX = math.max(maxX, nx[n] + NODE_W * 0.5 + EXPAND_MARGIN)
			minY = math.min(minY, ny[n] - NODE_H * 0.5 - EXPAND_MARGIN)
			maxY = math.max(maxY, ny[n] + NODE_H * 0.5 + EXPAND_MARGIN)
		end

		Extend(minX, minY, maxX - minX, maxY - minY)

		local inRegion = aimX != nil and aimX >= minX and aimX <= maxX
			and aimY >= minY and aimY <= maxY

		if (Inside(x, y, w, h) or (open > 0.15 and inRegion)) then
			if (!self.rawHover) then
				self.rawHover = def.id
			end
		end

		if (open > 0.02) then
			for n = 1, #nodes do
				surface.SetDrawColor(COL_EDGE.r, COL_EDGE.g, COL_EDGE.b, 90 * open)
				surface.DrawLine(cx, cy, nx[n], ny[n])

				if (rndx) then
					rndx.DrawCircle(nx[n], ny[n] + NODE_H * 0.5, 7, GC.WithAlpha(COL_EDGE, 200 * open))
				end
			end
		end

		Pulse(cx, cy, a, w * 0.5, COL_EDGE_HOT)

		local accent = ACCENT[def.accent] or COL_EDGE
		local title, body, hint

		if (def == MAG_CARD) then
			title = L(def.id)
			body = state.cap > 0 and (state.clip.."/"..state.cap) or L("wepItemNoMag")
			hint = #state.mags > 0 and L("wcAvailable", #state.mags) or L("wcNoMags")
		else
			local installedUID = state.attachments[def.slot]
			local installedDef = installedUID and ix.wepItems.LookupDef(installedUID)

			title = L(def.id)
			body = installedDef and installedDef.name or L("wcSlotEmpty")
			hint = installedDef and L("wcRemove") or L("wcAvailable", #state.candidates[def.slot])
		end

		Card(def, x, y, w, h,
			open > 0.02 and COL_VOID_HOT or COL_VOID,
			GC.WithAlpha(accent, 130 + 110 * open), 2 + open)

		if (open > 0.02) then
			Brackets(x, y, w, h, 18, COL_EDGE_HOT, open)
		end

		GC.DrawText(def.index, GC.GetFontExact("cond", 14), x + w - 14, y + 10,
			GC.WithAlpha(COL_EDGE, 130), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

		GC.DrawText(U(title), GC.GetFontExact("aur", 16), x + 18, y + 12,
			GC.WithAlpha(accent, 210), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

		GC.DrawText(U(body), GC.GetFontExact("disp", 25), x + 18, y + h - 14,
			GC.colors.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)

		GC.DrawText(U(hint), GC.GetFontExact("cond", 14), x + w - 16, y + h - 16,
			GC.WithAlpha(COL_EDGE, 170), TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)

		if (def == MAG_CARD and state.comp) then
			local barW, bx = w - 36, x + 18
			local total = math.max(1, state.cap)
			local px = bx

			for _, seg in ipairs(ix.magcomp.Segments(state.comp)) do
				local segW = barW * (seg.count / total)
				local col = ix.gcammo.KindColor(seg.kind)

				surface.SetDrawColor(col.r, col.g, col.b, 225)
				surface.DrawRect(px, y + 34, segW, 4)
				px = px + segW
			end
		end

		if (open > 0.02) then
			for n = 1, #nodes do
				local node = nodes[n]
				local hot = Inside(nx[n] - NODE_W * 0.5, ny[n] - NODE_H * 0.5, NODE_W, NODE_H)

				if (hot and open > 0.15) then
					self.hoveredNode = node
					self.rawHover = def.id
				end

				local lift = hot and 1.08 or 1
				local nw, nh = NODE_W * lift, NODE_H * lift
				local nxx, nyy = nx[n] - nw * 0.5, ny[n] - nh * 0.5

				if (rndx) then
					local flags = bit.bor(rndx.SHAPE_IOS, rndx[ NODE_CUTS[n] ] or 0)

					rndx.DrawShadows(24, nxx, nyy, nw, nh, Color(0, 0, 0, 170 * open), 22, 18, flags)

					rndx.Draw(24, nxx, nyy, nw, nh,
						Color(COL_VOID.r, COL_VOID.g, COL_VOID.b, 236 * open), flags)

					rndx.DrawOutlined(24, nxx, nyy, nw, nh,
						GC.WithAlpha(hot and COL_EDGE_HOT or node.accent, (hot and 245 or 150) * open),
						hot and 3 or 2, flags)
				end

				if (hot) then
					Brackets(nxx, nyy, nw, nh, 14, COL_EDGE_HOT, open)
				end

				GC.DrawText(U(node.label), GC.GetFontExact("disp", node.sub and 19 or 21),
					nx[n], node.sub and ny[n] - 8 or ny[n],
					GC.WithAlpha(GC.colors.tx, 255 * open), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

				if (node.sub) then
					GC.DrawText(U(node.sub), GC.GetFontExact("cond", 13), nx[n], ny[n] + 14,
						GC.WithAlpha(node.accent, 235 * open), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
				end
			end
		end
	end
	cam.End3D2D()

	if (exMinX) then
		ix.shadermask.Record(pos, ang, PANEL_SCALE,
			exMinX, exMinY, exMaxX - exMinX, exMaxY - exMinY, true)
	end

	if (self.rawHover) then
		self.expandHold = CurTime() + EXPAND_GRACE
	elseif (self.expandHold and CurTime() < self.expandHold and self.lastHover) then
		self.rawHover = self.lastHover
	end
end

function ix.wepCustom:Draw()
	if (self.focus) then
		self.focus:PaintCover()
	end
end
