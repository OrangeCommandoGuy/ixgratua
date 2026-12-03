DEFINE_BASECLASS("ix3D2DObject")

local GC = ix.gratua

local SCALE = 2.25
local U = 2.0 * SCALE

local PW = 700
local PAD = 22
local MIN_H = 540

local NOTCH_PANEL = 28
local NOTCH_PORT = 18
local NOTCH_HEAD = 13
local NOTCH_OPT = 11

local STRIP_Y = 16
local HEAD_Y, HEAD_H = 44, 66
local PORT_X, PORT_Y = PAD, 120
local PORT_W, PORT_H = PW - PAD * 2, 300
local DIV1_Y = 432
local WAVE_Y, WAVE_H = 444, 22
local BODY_Y = 482
local OPT_H, OPT_GAP = 50, 8

local CEN, TOPA = TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP
local LFT, RGT, MID = TEXT_ALIGN_LEFT, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER

local FACE = {
	[1] = {4},
	[2] = {0, 8},
	[3] = {0, 4, 8},
	[4] = {0, 2, 6, 8},
	[5] = {0, 2, 4, 6, 8},
	[6] = {0, 2, 3, 5, 6, 8}
}

local function Ux(px)
	return px * U
end

local function Ca(c, m)
	return Color(c.r, c.g, c.b, math.Clamp((c.a or 255) * m, 0, 255))
end

local function UxNotch(size, corners)
	return GC.Notch(Ux(size), corners)
end

local fontCache = {}

local function F(style, px)
	px = math.max(1, math.Round(px * U))
	local key = style..px
	if (fontCache[key]) then return fontCache[key] end

	local def = GC.fontStyles[style] or GC.fontStyles.cond
	local name = "ixComlinkF_"..key
	surface.CreateFont(name, {
		font = def.font,
		extended = true,
		size = px,
		weight = def.weight,
		antialias = true,
		italic = def.italic or false
	})
	fontCache[key] = name

	if (style == "aur") then
		ix.gratua.aurFonts[name] = true
	end

	return name
end

local function FG(style, px, blur)
	px = math.max(1, math.Round(px * U))
	blur = math.Clamp(math.Round(blur or 2), 1, 8)
	local key = style..px.."g"..blur
	if (fontCache[key]) then return fontCache[key] end

	local def = GC.fontStyles[style] or GC.fontStyles.cond
	local name = "ixComlinkFG_"..key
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

	if (style == "aur") then
		ix.gratua.aurFonts[name] = true
	end

	return name
end

local function Loc(s)
	s = tostring(s or "")
	if (string.sub(s, 1, 1) == "@") then
		return L(string.sub(s, 2))
	end

	return s
end

local function ColorOf(name, fallback)
	if (IsColor(name)) then return name end
	if (isstring(name) and GC.colors[name]) then return GC.colors[name] end

	return fallback or GC.colors.tx
end

local function StripCodes(text)
	text = tostring(text or "")
	text = text:gsub("&h=[%w_]+", "")
	text = text:gsub("&s=[%w_%./]+", "")
	text = text:gsub("&n", "\n")
	text = text:gsub("&&", "\1")
	text = text:gsub("&%w", "")
	text = text:gsub("&e", "")
	text = text:gsub("\1", "&")
	return text
end

local function Utf8sub(s, len)
	if (len <= 0) then return "" end
	local e = utf8.offset(s, len + 1)

	return e and string.sub(s, 1, e - 1) or s
end

local function Diamond(cx, cy, size, col)
	local h = size * 0.5
	GC.DrawPoly({
		{x = cx, y = cy - h}, {x = cx + h, y = cy},
		{x = cx, y = cy + h}, {x = cx - h, y = cy}
	}, col)
end

local function RectAt(x, y, w, h, col)
	surface.SetDrawColor(col.r, col.g, col.b, col.a or 255)
	surface.DrawRect(Ux(x), Ux(y), math.max(1, w * U), math.max(1, h * U))
end

local function BandAt(x, w, top, height, minY, maxY, col, alpha)
	local bot = math.min(top + height, maxY)
	top = math.max(top, minY)
	if (bot <= top) then return end

	surface.SetDrawColor(col.r, col.g, col.b, alpha or col.a or 255)
	surface.DrawRect(x, top, w, bot - top)
end

local function SideBar(x, y, h, bw, n, col)
	local tl = (n and n.tl) or 0
	local bl = (n and n.bl) or 0
	local verts = {}

	local function Add(px, py)
		verts[#verts + 1] = {x = px, y = py, u = 0, v = 0}
	end

	if (tl <= 0) then
		Add(x, y)
		Add(x + bw, y)
	elseif (bw <= tl) then
		Add(x, y + tl)
		Add(x + bw, y + tl - bw)
	else
		Add(x, y + tl)
		Add(x + tl, y)
		Add(x + bw, y)
	end

	if (bl <= 0) then
		Add(x + bw, y + h)
		Add(x, y + h)
	elseif (bw <= bl) then
		Add(x + bw, y + h - bl + bw)
		Add(x, y + h - bl)
	else
		Add(x + bw, y + h)
		Add(x + bl, y + h)
		Add(x, y + h - bl)
	end

	GC.DrawPoly(verts, col)
end

local function DividerH(y)
	RectAt(PAD, y, PW - PAD * 2, 1, Ca(GC.colors.redLine, 1))
	Diamond(Ux(PAD), Ux(y) + 0.5 * U, 8 * U, GC.colors.red)
	Diamond(Ux(PW - PAD), Ux(y) + 0.5 * U, 8 * U, GC.colors.red)
end

local function SigBars(xD, yD, lit)
	local bw, bh, gap = 5, 16, 4
	for i = 0, 4 do
		local hh = bh * (0.45 + i * 0.14)
		RectAt(xD + i * (bw + gap), yD + (bh - hh), bw, hh, i < lit and GC.colors.green or Ca(GC.colors.txFaint, 0.5))
	end
end

local function DrawDie(x, y, s, face, col)
	surface.SetDrawColor(14, 11, 12, 245)
	surface.DrawRect(x, y, s, s)

	surface.SetDrawColor(col.r, col.g, col.b, 255)
	surface.DrawOutlinedRect(x, y, s, s, math.max(1, 2 * U))

	local lit = {}

	for _, c in ipairs(FACE[face] or {}) do
		lit[c] = true
	end
	local margin = s * 0.18
	local inner = s - margin * 2
	local cell = inner / 3
	local r = math.max(1, inner * 0.1)
	for c = 0, 8 do
		if (lit[c]) then
			local gx, gy = c % 3, math.floor(c / 3)
			GC.DrawFilledCircle(x + margin + (gx + 0.5) * cell, y + margin + (gy + 0.5) * cell, r, col, 14)
		end
	end
end

local SWEEP_H = 26
local SWEEP_SLICES = 7
local SCAN_LINE = Color(0, 0, 0, 45)
local SCAN_GLOW = Color(255, 132, 108)

local RT_W = math.ceil(PORT_W * U)
local RT_H = math.ceil(PORT_H * U)
local holoRT = GetRenderTarget("ixComlinkHoloRT", RT_W, RT_H)
local holoMat = CreateMaterial("ixComlinkHoloRTMat", "UnlitGeneric", {
	["$basetexture"] = holoRT:GetName(),
	["$translucent"] = "1",
	["$vertexalpha"] = "1",
	["$vertexcolor"] = "1"
})
local holoAdd = CreateMaterial("ixComlinkHoloRTAdd", "UnlitGeneric", {
	["$basetexture"] = holoRT:GetName(),
	["$additive"] = "1",
	["$vertexalpha"] = "1",
	["$vertexcolor"] = "1"
})

local function HoloFlicker()
	local t = CurTime()
	local f = 0.92 + 0.05 * math.sin(t * 33) + 0.03 * math.sin(t * 12.4)
	if (math.sin(t * 2.17) > 0.986) then
		f = f * 0.55
	end

	return math.Clamp(f, 0.5, 1)
end

local HOLO_MOD_R, HOLO_MOD_G, HOLO_MOD_B = 1.0, 0.26, 0.21
local HOLO_NOISE = "effects/tvscreen_noise003a"
local HOLO_NOISE_SIZE = 0.9
local holoTint = Color(255, 96, 74)

local function HoloDraw(ent, noisePos, noiseSize)
	if (!IsValid(ent)) then return end

	local f = HoloFlicker()

	render.ClearStencil()
	render.SetStencilEnable(true)
	render.SetStencilWriteMask(0xFF)
	render.SetStencilTestMask(0xFF)
	render.SetStencilReferenceValue(1)
	render.SetStencilCompareFunction(STENCIL_ALWAYS)
	render.SetStencilPassOperation(STENCIL_REPLACE)
	render.SetStencilFailOperation(STENCIL_KEEP)
	render.SetStencilZFailOperation(STENCIL_KEEP)

	render.SuppressEngineLighting(true)
	render.SetColorModulation(HOLO_MOD_R * f, HOLO_MOD_G * f, HOLO_MOD_B * f)
	ent:DrawModel()
	render.SetColorModulation(1, 1, 1)
	render.SuppressEngineLighting(false)

	if (noisePos) then
		render.SetStencilCompareFunction(STENCIL_EQUAL)
		render.SetStencilPassOperation(STENCIL_KEEP)

		holoTint.a = math.Clamp(110 * f, 0, 255)
		render.SetMaterial(ix.util.GetMaterial(HOLO_NOISE))
		render.DrawSprite(noisePos, noiseSize, noiseSize, holoTint)
	end

	render.SetStencilEnable(false)
end

local HOLO_YAW = -68
local HOLO_PITCH = 4
local HOLO_DIST = 1.0
local HEAD_BONES = {"ValveBiped.Bip01_Head1", "ValveBiped.Bip01_Neck1", "head", "Head", "bip01_head"}

local function HoloFocus(ent, desc, mins, maxs)
	if (!isnumber(desc.camHeight)) then
		local eyes = ent:LookupAttachment("eyes")
		if (eyes and eyes > 0) then
			local at = ent:GetAttachment(eyes)
			if (at and at.Pos) then return at.Pos end
		end

		local origin = ent:GetPos()
		for _, name in ipairs(HEAD_BONES) do
			local bone = ent:LookupBone(name)
			if (bone) then
				local pos = ent:GetBonePosition(bone)
				if (pos and pos != origin) then return pos end
			end
		end
	end

	return ent:GetPos() + Vector(
		(mins.x + maxs.x) * 0.5,
		(mins.y + maxs.y) * 0.5,
		Lerp(desc.camHeight or 0.94, mins.z, maxs.z)
	)
end

local PANEL = {}

AccessorFunc(PANEL, "callID", "CallID")

function PANEL:Init()
	self:Initialize()
end

function PANEL:Initialize()
	self:Baseclass_Init()

	self.observer = ix.comlink.spawningObserver == true

	if (!self.observer) then
		if (IsValid(ix.gui.comlink) and ix.gui.comlink != self) then
			ix.gui.comlink:Remove()
		end
		ix.gui.comlink = self

		local client = LocalPlayer()
		if (IsValid(client)) then
			local e = client:EyeAngles()
			client.camAng = Angle(e.p, e.y, e.r)
		end
	end

	self:SetPaintedManually(true)
	self:SetMouseInputEnabled(true)

	self.mode = "monologue"
	self.contact = {name = "", role = "", aur = "", freq = "", channel = "", signal = 4}
	self.statusText = L("comlinkDecrypt")

	self.lineFull = ""
	self.lineSpeaker = nil
	self.lineSpeakerColor = GC.colors.red
	self.lineColor = GC.colors.tx
	self.revealStart = CurTime()

	self.transcript = {}
	self.hintText = nil
	self.peerState = "active"

	self.faceA, self.faceB = 6, 1

	self.wave = {}
	for i = 1, 44 do
		self.wave[i] = math.Rand(0.2, 0.6)
	end

	self.startTime = CurTime()
	self.introStart = CurTime()
	self.cursorOn = false
	self.closing = false

	self.dispH = MIN_H
	self.targetH = MIN_H

	self.modelPanel = vgui.Create("DModelPanel")
	self.modelPanel:SetSize(RT_W, RT_H)
	self.modelPanel:SetMouseInputEnabled(false)
	self.modelPanel:SetKeyboardInputEnabled(false)
	self.modelPanel:SetPaintedManually(true)
	self.modelPanel:SetAnimated(false)
	self.modelPanel.Think = function() end
	self.modelPanel.LayoutEntity = function() end
	self.modelPanel.DrawModel = function(mdl)
		HoloDraw(mdl:GetEntity(), self.holoNoisePos, self.holoNoiseSize)
	end

	self:Relayout()
	self:SetSize(math.ceil(PW * U), math.ceil(self.dispH * U))

	if (!self.observer) then
		surface.PlaySound(ix.comlink.sounds.open)
	end
end

function PANEL:GetGhostFocus()
	return (PORT_X + PORT_W * 0.5) * U, (PORT_Y + PORT_H * 0.5) * U
end

function PANEL:SetMode(mode)
	self.mode = mode
	self:Relayout()
end

function PANEL:SetContact(desc, bAuthoredFrequency)
	desc = istable(desc) and desc or {}
	local freq = tostring(desc.freq or "")

	self.contact = {
		name = Loc(desc.name):utf8upper(),
		role = Loc(desc.role):utf8upper(),
		aur = tostring(desc.aur or ""),
		freq = freq,
		freqAuthored = bAuthoredFrequency == true and freq != "",
		channel = Loc(desc.channel):utf8upper(),
		signal = isnumber(desc.signal) and desc.signal or 4
	}

	self.contactTypeSound = (isstring(desc.typeSound) and desc.typeSound != "") and desc.typeSound or nil

	self:SetupModel(desc)
end

function PANEL:SetupModel(desc)
	if (!IsValid(self.modelPanel)) then return end

	local model = desc.model
	if (!isstring(model) or model == "") then
		self.hasModel = false
		return
	end

	if (self.modelPath != model) then
		self.modelPath = model
		self.modelPanel:SetModel(model)
	end

	local ent = self.modelPanel:GetEntity()
	if (!IsValid(ent)) then
		self.hasModel = false
		return
	end

	local seq = desc.sequence and ent:LookupSequence(desc.sequence) or -1
	if (!seq or seq < 1) then
		for _, name in ipairs({"idle_all_01", "idle_subtle", "idle01", "idle", "menu_walk", "ragdoll"}) do
			local s = ent:LookupSequence(name)
			if (s and s > 0) then
				seq = s
				break
			end
		end
	end
	ent:SetSequence((seq and seq > 0) and seq or 0)
	ent:SetupBones()

	local mins, maxs = ent:GetModelRenderBounds()
	local focus = HoloFocus(ent, desc, mins, maxs)
	local dist = math.max((maxs.z - mins.z) * (desc.camDist or HOLO_DIST), 48)

	local yaw = math.rad(desc.camYaw or HOLO_YAW)
	local pitch = math.rad(desc.camPitch or HOLO_PITCH)
	local flat = math.cos(pitch)

	local dir = Vector(math.cos(yaw) * flat, math.sin(yaw) * flat, math.sin(pitch))

	self.modelPanel:SetLookAt(focus)
	self.modelPanel:SetCamPos(focus + dir * dist)
	self.modelPanel:SetFOV(desc.fov or 34)

	local push = math.min(dist * 0.35, 18)
	self.holoNoisePos = focus + dir * push
	self.holoNoiseSize = math.max(dist, 24) * HOLO_NOISE_SIZE * (1 - push / dist)

	self.hasModel = true
end

function PANEL:SetStatus(text)
	self.statusText = tostring(text or "")
end

function PANEL:SetLine(text, speaker, speakerColor, textColor, typeSound)
	local stripped = StripCodes(Loc(text))
	if (stripped == self.lineFull) then return end

	self.lineFull = stripped
	self.lineSpeaker = speaker and Loc(speaker):utf8upper() or nil
	self.lineSpeakerColor = ColorOf(speakerColor, GC.colors.red)
	self.lineColor = ColorOf(textColor, GC.colors.tx)
	self.revealStart = CurTime()
	self.typeSound = (isstring(typeSound) and typeSound != "") and typeSound
		or self.contactTypeSound or ix.comlink.sounds.type
	self.typedCount = 0
	self:Relayout()
end

function PANEL:LineBlockHeight()
	if (self.lineFull == "") then return 24 end

	local font = F("cond", 22)
	surface.SetFont(font)
	local n = #GC.WrapText(self.lineFull, font, PORT_W * U)
	return (self.lineSpeaker and 22 or 0) + math.max(1, n) * 30 + 8
end

function PANEL:ClearOptions()
	self.options = nil
	self.onChoose = nil
	self.hoverOpt = nil
	self:Relayout()
end

function PANEL:SetOptions(options, onChoose)
	self.options = {}
	self.onChoose = onChoose
	self.hoverOpt = nil

	if (istable(options)) then
		for i, opt in ipairs(options) do
			local acc = GC.colors.red

			if (opt.align == "aggressive") then
				acc = GC.colors.redHot or GC.colors.red
			elseif (opt.align == "cautious") then
				acc = GC.colors.cyan
			elseif (opt.align == "light") then
				acc = GC.colors.green
			end

			if (istable(opt.check)) then
				acc = GC.colors.amber
			end

			self.options[i] = {
				id = opt.id or opt.index or i,
				text = StripCodes(Loc(ix.dialogues:LocValue(opt.text))),
				accent = acc,
				textColor = opt.textColor and ColorOf(opt.textColor, GC.colors.tx) or GC.colors.tx
			}
		end
	end

	if (#self.options == 0) then
		self.options = nil
	end

	self:Relayout()
end

function PANEL:PushTranscript(entry)
	if (!istable(entry)) then return end

	self.transcript[#self.transcript + 1] = {
		who = tostring(entry.who or ""):utf8upper(),
		text = StripCodes(entry.text),
		mine = entry.mine == true
	}

	while (#self.transcript > 24) do
		table.remove(self.transcript, 1)
	end

	surface.PlaySound(ix.comlink.sounds.message)
end

function PANEL:SetHint(text)
	self.hintText = text and tostring(text) or nil
	self:Relayout()
end

function PANEL:SetPeerState(state)
	self.peerState = state
	self:Relayout()
end

function PANEL:WantsCursor()
	if (self.observer or self.closing) then return false end
	if (self.options and #self.options > 0) then return true end
	if (self.rollActive and !self.rolled) then return true end

	return false
end

function PANEL:Relayout()
	local bodyH

	if (self.rollActive) then
		bodyH = 150
	elseif (self.mode == "p2p" and self.peerState == "active") then
		bodyH = 150
	else
		bodyH = self:LineBlockHeight()
		if (self.options and #self.options > 0) then
			bodyH = bodyH + 12 + #self.options * (OPT_H + OPT_GAP)
		end
	end

	self.targetH = math.max(MIN_H, BODY_Y + bodyH + (self.hintText and 34 or 22))
end

function PANEL:UpdateCursor()
	local want = self:WantsCursor()

	if (want and !self.cursorOn) then
		gui.EnableScreenClicker(true)
		self.cursorOn = true
	elseif (!want and self.cursorOn) then
		gui.EnableScreenClicker(false)
		self.cursorOn = false
	end
end

function PANEL:Close()
	if (self.closing) then return end
	self.closing = true

	self:ClearOptions()
	self.rollActive = false
	self:UpdateCursor()

	surface.PlaySound(ix.comlink.sounds.close)
	self.closeAt = CurTime() + 0.45
end

function PANEL:PlayRoll(data)
	if (!istable(data)) then return end

	self.pending = data
	self.spinStart = CurTime()
	self.spinUntil = CurTime() + 0.85
	self.lastFaceSwap = 0
	self.rollSpinning = true

	surface.PlaySound(data.ok and ix.comlink.sounds.accept or ix.comlink.sounds.deny)
end

function PANEL:P2PKeys()
	if (self.mode != "p2p" or self.peerState == "ended") then return end
	if (IsValid(ix.gui.comlinkReply) or IsValid(ix.gui.comlinkContacts)) then return end

	self.keyDown = self.keyDown or {}
	local callID = self:GetCallID()

	local y = input.IsKeyDown(ix.comlink.AcceptKey())
	if (y and !self.keyDown.y and self.peerState == "active" and callID) then
		ix.comlink:OpenReply(callID)
	end
	self.keyDown.y = y

	local n = input.IsKeyDown(ix.comlink.DeclineKey())
	if (n and !self.keyDown.n and callID) then
		netstream.Start("ixComlinkHangup", callID)
	end
	self.keyDown.n = n
end

function PANEL:Think()
	local dt = FrameTime()

	self.dispH = Lerp(math.Clamp(dt * 12, 0, 1), self.dispH or MIN_H, self.targetH or MIN_H)
	self:SetSize(math.ceil(PW * U), math.ceil(self.dispH * U))

	local speaking = (CurTime() - self.revealStart) < (utf8.len(self.lineFull or "") or 0) / 42
	for i = 1, #self.wave do
		local target = speaking and math.Rand(0.25, 1) or math.Rand(0.12, 0.4)
		self.wave[i] = Lerp(math.Clamp(dt * 10, 0, 1), self.wave[i], target)
	end

	if (self.rollSpinning) then
		local now = CurTime()
		if (self.spinUntil and now < self.spinUntil) then
			if (now - (self.lastFaceSwap or 0) >= 0.06) then
				self.faceA = math.random(1, 6)
				self.faceB = math.random(1, 6)
				self.lastFaceSwap = now
			end
		elseif (self.pending) then
			self.faceA = self.pending.d1 or 1
			self.faceB = self.pending.d2 or 1
			self.rollResult = self.pending
			self.settleTime = now
			self.pending = nil
			self.rollSpinning = false
		end
	end

	if (self.hasModel and IsValid(self.modelPanel)) then
		local ent = self.modelPanel:GetEntity()
		if (IsValid(ent)) then
			ent:FrameAdvance(dt)
		end
	end

	if (self.observer) then return end

	if (self.typeSound and self.typeSound != "" and self.lineFull != "") then
		local full = utf8.len(self.lineFull) or 0
		local shown = math.min(math.floor((CurTime() - self.revealStart) * 42), full)
		if (shown > (self.typedCount or 0)) then
			self.typedCount = shown
			if (CurTime() - (self.lastTypeSnd or 0) > 0.05) then
				self.lastTypeSnd = CurTime()
				surface.PlaySound(self.typeSound)
			end
		end
	end

	self:UpdateCursor()
	self:P2PKeys()

	if (self.closeAt and CurTime() >= self.closeAt) then
		self.closeAt = nil
		ix.hudManager:RemoveObject("comlink")
		return
	end

	if (self.bFinished and !self.closing) then
		self.finishedAt = self.finishedAt or CurTime()
		if (CurTime() - self.finishedAt > 2.4) then
			self:Close()
		end
	end
end

function PANEL:PaintChrome(H)
	local n = UxNotch(NOTCH_PANEL, "trbl")
	GC.RawNotchedRect(0, 0, Ux(PW), Ux(H), Color(6, 6, 7, 242), n)

	GC.DrawChamferOutline(0, 0, Ux(PW), Ux(H), Ca(GC.colors.red, 0.9), math.max(1, 2 * U), n)

	GC.DrawBrackets(0, 0, Ux(PW), Ux(H), Ux(26), math.max(1, 2 * U), Ca(GC.colors.red, 0.8), "tl br", Ux(10))

	local recPulse = 0.5 + 0.5 * math.abs(math.sin(CurTime() * 3))
	RectAt(PAD, STRIP_Y + 3, 11, 11, Ca(GC.colors.red, recPulse))

	GC.DrawText(L("comlinkRec"), F("cond", 14), Ux(PAD + 20), Ux(STRIP_Y - 1), GC.colors.red, LFT, TOPA)

	local prefix = GC.AurText("FREQ-LOCK · ")
	local freq = GC.AurText(self.contact.freq != "" and self.contact.freq or "0x7F4A", self.contact.freqAuthored)
	GC.DrawText(prefix..freq, F("aur", 11), Ux(PW - PAD), Ux(STRIP_Y + 1), GC.colors.txDim, RGT, TOPA, true)

	local bandW = PW - PAD * 2
	local leftW = bandW * 0.58
	GC.RawNotchedRect(Ux(PAD), Ux(HEAD_Y), leftW * U, HEAD_H * U, GC.colors.red, UxNotch(NOTCH_HEAD, "trbl"))

	GC.DrawText(self.statusText, F("disp", 21), Ux(PAD + 14), Ux(HEAD_Y + 10), GC.colors.ink, LFT, TOPA)

	GC.DrawText(
		L("comlinkIncoming"),
		F("cond", 12),
		Ux(PAD + 14),
		Ux(HEAD_Y + 40),
		Ca(GC.colors.ink, 0.8),
		LFT,
		TOPA
	)

	GC.DrawText(L("comlinkCipher"), F("cond", 11), Ux(PW - PAD), Ux(HEAD_Y + 6), GC.colors.green, RGT, TOPA)

	SigBars(PAD + leftW + 12, HEAD_Y + 36, self.contact.signal)

	local mm = math.floor((CurTime() - self.startTime) / 60)
	local ss = math.floor((CurTime() - self.startTime) % 60)
	GC.DrawText(
		string.format("%02d:%02d", mm, ss),
		F("disp", 22),
		Ux(PW - PAD),
		Ux(HEAD_Y + 30),
		GC.colors.red,
		RGT,
		TOPA
	)
end

function PANEL:PaintPortraitScan(x, y, w, h, n)
	local masked = GC.MaskCutBegin(x, y, w, h, n)
	local bot = y + h

	local gap = math.max(2, 3 * U)
	local thick = math.max(1, U)
	local ly = y - gap + (CurTime() * 12 * U) % gap
	while (ly < bot) do
		BandAt(x, w, ly, thick, y, bot, SCAN_LINE)
		ly = ly + gap
	end

	local sweepH = SWEEP_H * U
	local sliceH = sweepH / SWEEP_SLICES
	local lineY = y + ((CurTime() * 0.34) % 1) * h

	for i = 1, SWEEP_SLICES do
		BandAt(
			x,
			w,
			lineY - sweepH + (i - 1) * sliceH,
			sliceH,
			y,
			bot,
			SCAN_GLOW,
			math.floor(3 + 19 * (i / SWEEP_SLICES))
		)
	end

	BandAt(x, w, lineY, math.max(1, 2 * U), y, bot, GC.colors.red, 70)

	if (masked) then
		GC.MaskCutEnd()
	end
end

function PANEL:PaintPortrait()
	local x, y, w, h = Ux(PORT_X), Ux(PORT_Y), Ux(PORT_W), Ux(PORT_H)
	local pn = UxNotch(NOTCH_PORT, "tlbr")

	GC.RawNotchedRect(x, y, w, h, Color(11, 9, 10, 255), pn)

	if (self.hasModel and IsValid(self.modelPanel)) then
		render.PushRenderTarget(holoRT)
		render.Clear(0, 0, 0, 0, true, true)
		cam.Start2D()
		self.modelPanel:PaintManual()
		cam.End2D()
		render.PopRenderTarget()

		local f = HoloFlicker()
		local split = 3 * U + math.sin(CurTime() * 7) * 1.5 * U

		surface.SetMaterial(holoAdd)
		surface.SetDrawColor(255, 40, 32, 48 * f)
		surface.DrawTexturedRect(x - split, y, w, h)

		surface.SetDrawColor(40, 190, 210, 48 * f)
		surface.DrawTexturedRect(x + split, y, w, h)

		surface.SetMaterial(holoMat)
		surface.SetDrawColor(255, 255, 255, 255 * f)
		surface.DrawTexturedRect(x, y, w, h)
	else
		GC.DrawText(L("comlinkNoImage"), F("cond", 16), x + w * 0.5, y + h * 0.5, Ca(GC.colors.txFaint, 1), CEN, CEN)
	end

	self:PaintPortraitScan(x, y, w, h, pn)

	local scrimH = 92 * U
	GC.RawNotchedRect(x, y + h - scrimH, w, scrimH, Color(11, 9, 10, 245), UxNotch(NOTCH_PORT, "br"))

	GC.DrawChamferOutline(x, y, w, h, Ca(GC.colors.red, 0.9), math.max(1, 2 * U), pn)

	local ry = y + 14 * U
	local function Rail(k, v)
		GC.DrawText(k, F("aur", 10), x + 14 * U, ry, Ca(GC.colors.cyan, 0.85), LFT, TOPA)
		GC.DrawText(v, F("disp", 18), x + 14 * U, ry + 12 * U, GC.colors.tx, LFT, TOPA)
		ry = ry + 42 * U
	end
	Rail("FREQ", self.contact.freq != "" and self.contact.freq or "141.80")
	if (self.contact.channel != "") then
		Rail("CHANNEL", self.contact.channel)
	end

	local ny = y + h - 64 * U
	GC.DrawGlowText(
		self.contact.name != "" and self.contact.name or "—",
		F("disp", 36),
		FG("disp", 36, 3),
		x + 14 * U,
		ny,
		GC.colors.tx,
		Ca(GC.colors.redGlow, 0.8),
		LFT,
		TOPA
	)
	if (self.contact.role != "") then
		GC.DrawText(self.contact.role, F("cond", 13), x + 14 * U, ny + 38 * U, GC.colors.red, LFT, TOPA)
	end

	if (self.contact.aur != "") then
		GC.DrawText(self.contact.aur, F("aur", 11), x + w - 14 * U, ny + 40 * U, GC.colors.txDim, RGT, TOPA, true)
	end
end

function PANEL:PaintWave()
	local x, y, w, h = Ux(PORT_X), Ux(WAVE_Y), Ux(PORT_W), Ux(WAVE_H)
	local n = #self.wave
	local bw = w / n

	for i = 1, n do
		local bh = h * self.wave[i]
		surface.SetDrawColor(GC.colors.red.r, GC.colors.red.g, GC.colors.red.b, 150)
		surface.DrawRect(x + (i - 1) * bw + bw * 0.2, y + (h - bh) * 0.5, bw * 0.6, bh)
	end
end

function PANEL:PaintLine(yD)
	local x = Ux(PORT_X)
	local y = yD

	if (self.lineSpeaker) then
		GC.DrawText(self.lineSpeaker, F("cond", 13), x, Ux(y), Ca(self.lineSpeakerColor, 1), LFT, TOPA)
		y = y + 22
	end

	if (self.lineFull != "") then
		local shown = math.floor((CurTime() - self.revealStart) * 42)
		local full = utf8.len(self.lineFull) or 0
		local text = Utf8sub(self.lineFull, shown)
		local caret = (shown < full) and ((math.floor(CurTime() * 2) % 2 == 0) and "▌" or "") or ""

		local font = F("cond", 22)
		for i, line in ipairs(GC.WrapText(text..caret, font, PORT_W * U)) do
			GC.DrawText(line, font, x, Ux(y) + (i - 1) * 30 * U, self.lineColor, LFT, TOPA)
		end
	end
end

function PANEL:PaintOptions(yD)
	local mx, my = gui.MouseX(), gui.MouseY()
	local x = Ux(PORT_X)
	local w = PORT_W * U
	local rowH = OPT_H * U
	local gap = OPT_GAP * U
	local y = Ux(yD)

	self.hoverOpt = nil
	local n = UxNotch(NOTCH_OPT, "trbl")
	for i, opt in ipairs(self.options) do
		local hovered = self.cursorOn and mx >= x and mx <= x + w and my >= y and my <= y + rowH
		if (hovered) then
			self.hoverOpt = i
		end

		local acc = opt.accent
		GC.RawNotchedRect(x, y, w, rowH, Color(10, 9, 10, 225), n)

		if (hovered) then
			GC.RawNotchedRect(x, y, w, rowH, Ca(acc, 0.51), n)
		else
			SideBar(x, y, rowH, 6 * U, n, Ca(acc, 0.165))
		end

		GC.DrawChamferOutline(x, y, w, rowH, Ca(acc, hovered and 1 or 0.47), math.max(1, 2 * U), n)

		GC.DrawText(opt.text, F("cond", 19), x + 18 * U, y + rowH * 0.5, hovered and GC.colors.ink or opt.textColor, LFT, MID)

		y = y + rowH + gap
	end
end

function PANEL:PaintRoll(yD)
	local x = Ux(PORT_X)
	local check = self.check or {}
	local accent = self.rollAccent or GC.colors.amber
	local now = CurTime()

	GC.DrawText("["..(check.sk or "").."]", F("disp", 22), x, Ux(yD), accent, LFT, TOPA)
	GC.DrawText(
		L("comlinkTarget").." "..(check.target or 0),
		F("cond", 14),
		Ux(PW - PAD),
		Ux(yD + 4),
		GC.colors.txDim,
		RGT,
		TOPA
	)

	local ds = 62 * U
	local dieY = Ux(yD + 30)
	local spinning = self.rollSpinning and self.spinUntil and now < self.spinUntil
	local shake = spinning and (7 * U) or 0
	local o1x = spinning and math.sin(now * 47) * shake or 0
	local o2x = spinning and math.sin(now * 41 + 11) * shake or 0
	local dieCol = (self.rollResult and self.rollResult.crit) and GC.colors.amber or accent

	DrawDie(x + o1x, dieY, ds, self.faceA, dieCol)
	DrawDie(x + ds + 12 * U + o2x, dieY, ds, self.faceB, dieCol)

	local mx = x + ds * 2 + 12 * U + 24 * U
	local mod = check.base or 0
	local eq = self.rollResult
		and (self.rollResult.sum.." + "..mod.." = "..self.rollResult.total.." / "..(check.target or 0))
		or ("2D6 + "..mod.." / "..(check.target or 0))
	GC.DrawText(eq, F("disp", 20), mx, dieY, GC.colors.tx, LFT, TOPA)

	local odds = (ix.dialogues and ix.dialogues.Odds) and ix.dialogues.Odds(check.target, mod) or nil
	if (odds) then
		GC.DrawGlowText(
			odds.."%",
			F("disp", 32),
			FG("disp", 32, 3),
			mx,
			dieY + 30 * U,
			accent,
			Ca(accent, 0.7),
			LFT,
			TOPA
		)
	end

	local by = Ux(yD + 108)
	if (self.rollResult) then
		local col = self.rollResult.ok and GC.colors.green or GC.colors.red
		GC.DrawGlowText(
			self.rollResult.ok and L("comlinkCheckOK") or L("comlinkCheckFail"),
			F("disp", 26),
			FG("disp", 26, 3),
			x,
			by,
			col,
			Ca(col, 0.7),
			LFT,
			TOPA
		)
	elseif (!self.rolled) then
		local w = PORT_W * U
		local bh = 38 * U
		local hovered = self.cursorOn and gui.MouseX() >= x and gui.MouseX() <= x + w
			and gui.MouseY() >= by and gui.MouseY() <= by + bh
		self.rollHover = hovered

		local n = UxNotch(NOTCH_OPT, "trbl")
		if (hovered) then
			GC.RawNotchedRect(x, by, w, bh, Ca(accent, 0.51), n)
		else
			SideBar(x, by, bh, 6 * U, n, Ca(accent, 0.157))
		end
		GC.DrawChamferOutline(x, by, w, bh, Ca(accent, hovered and 1 or 0.55), math.max(1, 2 * U), n)

		GC.DrawText(
			L("comlinkRoll"),
			F("disp", 20),
			x + w * 0.5,
			by + bh * 0.5,
			hovered and GC.colors.ink or accent,
			CEN,
			MID
		)
	else
		self.rollHover = false
		GC.DrawText(L("comlinkChecking"), F("cond", 15), x, by + 8 * U, GC.colors.txDim, LFT, TOPA)
	end
end

function PANEL:PaintTranscript(yD)
	local x = Ux(PORT_X)
	local wpx = PORT_W * U
	local font = F("cond", 18)
	local ly = Ux(yD + 150)

	for i = #self.transcript, 1, -1 do
		local e = self.transcript[i]
		local col = e.mine and GC.colors.cyan or GC.colors.red
		local lines = GC.WrapText(e.text, font, wpx - 20 * U)
		ly = ly - (#lines * 24 * U + 26 * U)
		if (ly < Ux(yD)) then break end

		GC.DrawText(e.who, F("cond", 12), x, ly, col, LFT, TOPA)

		for li, line in ipairs(lines) do
			GC.DrawText(line, font, x, ly + 16 * U + (li - 1) * 24 * U, GC.colors.tx, LFT, TOPA)
		end
	end
end

function PANEL:PaintHint(H)
	if (self.hintText) then
		GC.DrawText(self.hintText, F("cond", 14), Ux(PW * 0.5), Ux(H - 26), GC.colors.txDim, CEN, TOPA)
	end
end

function PANEL:Paint(w, h)
	if (!ix.gratua or !GC) then return end

	local intro = math.Clamp((CurTime() - self.introStart) / 0.4, 0, 1)
	local a = intro
	if (self.closing and self.closeAt) then
		a = math.Clamp((self.closeAt - CurTime()) / 0.45, 0, 1)
	end

	if (a <= 0.01) then return end

	local H = self.dispH or MIN_H
	surface.SetAlphaMultiplier(a)

	self:PaintChrome(H)

	self:PaintPortrait()

	DividerH(DIV1_Y)

	self:PaintWave()

	if (self.rollActive) then
		self:PaintRoll(BODY_Y)
	elseif (self.mode == "p2p" and #self.transcript > 0) then
		self:PaintTranscript(BODY_Y)
	else
		self:PaintLine(BODY_Y)

		if (self.options and #self.options > 0) then
			local oy = BODY_Y + self:LineBlockHeight()
			DividerH(oy - 6)
			self:PaintOptions(oy + 6)
		end
	end

	self:PaintHint(H)
	surface.SetAlphaMultiplier(1)
end

function PANEL:OnMousePressed(code)
	if (code != MOUSE_LEFT) then return end

	if (self.rollActive and !self.rolled and self.rollHover) then
		self.rolled = true
		surface.PlaySound("hfg/player/talk.mp3")
		netstream.Start("ixDialogueRoll", self.currentDialogue, {})
		return
	end

	if (self.onChoose and self.hoverOpt and self.options) then
		local opt = self.options[self.hoverOpt]
		if (opt) then
			local fn = self.onChoose
			surface.PlaySound("hfg/player/talk.mp3")
			self:ClearOptions()
			fn(opt.id)
		end
	end
end

function PANEL:OnRemove()
	if (IsValid(self.modelPanel)) then
		self.modelPanel:Remove()
	end

	if (self.cursorOn) then
		gui.EnableScreenClicker(false)
		self.cursorOn = false
	end

	if (self.observer) then return end

	if (ix.gui.comlink == self) then
		ix.gui.comlink = nil
	end

	if (ix.gui.dialogueWindow == self) then
		ix.gui.dialogueWindow = nil
	end

	ix.hudManager:RemoveObject("comlink", self)
end

function PANEL:GetDialogue()
	return self.currentDialogue and ix.dialogues and ix.dialogues:GetClient(self.currentDialogue) or nil
end

function PANEL:SetDialogue(uid)
	self.currentDialogue = uid
	self:SetMode("scripted")
	ix.gui.dialogueWindow = self

	self.rolled = nil

	local dlg = self:GetDialogue()
	local def = dlg and ix.dialogues:Get(dlg.id)

	if (def and istable(def.contact)) then
		self:SetContact(def.contact, true)
	elseif (def and istable(def.nodes)) then
		local startNode = def.nodes[def.start]
		if (istable(startNode)) then
			self:SetContact({name = startNode.speaker, model = startNode.speakerModel})
		end
	end

	self:RefreshFromDialogue()
end

function PANEL:RefreshFromDialogue()
	local dlg = self:GetDialogue()
	if (!dlg) then return end

	local node = dlg.currentNode
	if (!istable(node)) then return end

	self:SetLine(node.text, node.speaker, node.speakerColor, node.textColor, node.typeSound)

	local phase = dlg.phase

	if (phase == "decision" and istable(dlg.currentOptions) and #dlg.currentOptions > 0) then
		local uid = self.currentDialogue
		self.rollActive = false
		self.check = nil
		self.rollResult = nil
		self:SetStatus(L("comlinkDecrypt"))
		self:SetOptions(dlg.currentOptions, function(index)
			netstream.Start("ixDialogueChoose", uid, index)
		end)
	elseif (phase == "check" and istable(dlg.check)) then
		local key = tostring(dlg.nodeID)..":"..tostring(dlg.check.optionIndex)
		if (self.rollKey != key) then
			self.rollKey = key
			self.rolled = nil
			self.rollResult = nil
			self.rollSpinning = false
		end
		self:ShowRoll(dlg.check)
	elseif (phase == "resolve" and self.rollActive) then
	else
		self:ClearOptions()
		self.rollActive = false
		self.rollKey = nil
		self.check = nil
		self.rolled = nil
		self.rollResult = nil
	end

	self:Relayout()
end

function PANEL:ShowRoll(check)
	local isRoller = !istable(check.roller) or check.roller.steamID == LocalPlayer():SteamID64()

	self.check = check
	self.rollAccent = ColorOf(check.color, GC.colors.amber)
	self.rollActive = true
	self:ClearOptions()

	if (!isRoller) then
		self.rolled = true
	end

	self:SetStatus(L("comlinkChecking"))
	self:Relayout()
end

function PANEL:OnResolve(data)
	surface.PlaySound(ix.comlink.sounds.message)
end

function PANEL:OnRollResult(data)
	if (!istable(data)) then return end

	self:SetStatus(data.ok and L("comlinkCheckOK") or L("comlinkCheckFail"))
	self:PlayRoll(data)
end

vgui.Register("ixComlink", PANEL, "ix3D2DObject")
