include("shared.lua")

local BLEND_TIME = 0.25
local GROW_SPEED = 100

local LIGHT_BUDGET = 16
local LIGHT_RANGE_SQR = 2200 * 2200
local lightFrame, lightCount = -1, 0

local function TakeLightSlot(pos)
	local lp = LocalPlayer()
	if (!IsValid(lp)) then return false end

	local fn = FrameNumber()
	if (fn != lightFrame) then
		lightFrame = fn
		lightCount = 0
	end

	if (lightCount >= LIGHT_BUDGET) then return false end
	if (pos:DistToSqr(lp:EyePos()) > LIGHT_RANGE_SQR) then return false end

	lightCount = lightCount + 1

	return true
end

function ENT:Initialize()
	self:SetRenderBounds(Vector(-384, -384, -384), Vector(384, 384, 384))

	self.spawnTime = CurTime()
end

function ENT:Age()
	return CurTime() - (self.spawnTime or CurTime())
end

function ENT:GetClientMuzzle()
	local owner = self:GetOwner()
	if (!IsValid(owner) or !owner.GetActiveWeapon) then return end

	local wep = owner:GetActiveWeapon()
	if (!IsValid(wep) or !wep.GetAttachment) then return end

	local att = wep:GetAttachment(wep.muzzleAttachment or 1)
	if (att and isvector(att.Pos) and att.Pos != vector_origin) then
		return att.Pos
	end
end

function ENT:VisualPos()
	local pos = self:GetPos()

	local style = self:GetFXStyle()
	if (style == self.FX_THROWN or style == self.FX_ROCKET) then return pos end

	local f = 1 - math.Clamp(self:Age() / BLEND_TIME, 0, 1)
	if (f <= 0) then return pos end

	local muzzle = self:GetClientMuzzle()
	if (!muzzle) then return pos end

	return LerpVector(f, pos, muzzle)
end

function ENT:TailLength(maxLen)
	return math.min(maxLen, self:Age() * GROW_SPEED + 6)
end

local WHIZ_DIST = 340
local WHIZ_CLOSE = 90
local WHIZ_FALLBACK = {"nomad/whiz.wav"}

local PASSBY = {close = {}, distant = {}}

do
	local files = file.Find("sound/shared/passby/*", "GAME")

	for _, name in ipairs(files or {}) do
		local bucket

		if (string.find(name, "_close_", 1, true)) then
			bucket = PASSBY.close
		elseif (string.find(name, "_distant_", 1, true)) then
			bucket = PASSBY.distant
		end

		if (bucket) then
			bucket[#bucket + 1] = "shared/passby/"..name
		end
	end
end

local function PassbySet(near)
	local set = near and PASSBY.close or PASSBY.distant

	if (#set == 0) then
		set = near and PASSBY.distant or PASSBY.close
	end
	if (#set == 0) then
		set = WHIZ_FALLBACK
	end

	return set
end

function ENT:CheckWhiz()
	if (self.whizzed) then return end

	local lp = LocalPlayer()
	if (!IsValid(lp) or self:GetOwner() == lp) then return end

	local d = self:GetPos():Distance(lp:EyePos())
	local prev = self.whizPrev
	self.whizPrev = d

	if (prev and d > prev and prev < WHIZ_DIST) then
		self.whizzed = true

		local close = 1 - prev / WHIZ_DIST
		local set = PassbySet(prev < WHIZ_CLOSE)

		sound.Play(set[math.random(#set)], self:GetPos(), 60 + close * 15, math.random(96, 112), 0.5 + close * 0.5)
	end
end

function ENT:Draw()
	local style = self:GetFXStyle()

	if (style == self.FX_ROCKET) then
		self:DrawModel()
	elseif (style == self.FX_THROWN) then
		local ang = self:GetAngles()
		ang:RotateAroundAxis(self:GetRight(), (CurTime() * 1100) % 360)
		self:SetAngles(ang)
		self:DrawModel()
	end
end

function ENT:DrawTranslucent()
	local color = ix.fx.ToColor(self:GetBoltColor())
	local scale = self:GetBoltScale()
	if (scale <= 0) then
		scale = 1
	end

	local style = self:GetFXStyle()
	local pos = self:VisualPos()
	local pulse = 0.9 + 0.1 * math.sin(CurTime() * 38)

	ix.fx.PushAdd()

	if (style == self.FX_ARC) then
		self:DrawArc(pos, color, scale)
		ix.fx.PopAdd()

		return
	end

	if (style == self.FX_ROCKET) then
		ix.fx.Glow(pos, 26 * scale * pulse, color)
		ix.fx.Glow(pos, 12 * scale, color_white)
		ix.fx.PopAdd()

		return
	end

	if (style == self.FX_THROWN) then
		ix.fx.Glow(pos, 22 * scale * pulse, color)
		ix.fx.Glow(pos, 11 * scale, ColorAlpha(color, 200))
		ix.fx.Glow(pos, 6 * scale, color_white)
		ix.fx.PopAdd()

		return
	end

	local dir = self:GetForward()
	local len = self:TailLength(105 * scale)
	local nose = pos + dir * (len * 0.5)
	local tail = pos - dir * (len * 0.5)
	local isOrb = (style == self.FX_ORB)

	ix.fx.Bolt(tail, nose, 7 * scale * pulse, color)

	if (isOrb) then
		local orb = 13 * scale * pulse
		ix.fx.Glow(pos, orb, color)
		ix.fx.Glow(pos, orb * 0.78, ColorAlpha(color, 200))
		ix.fx.Glow(pos, orb * 0.42, color_white)
	end

	ix.fx.PopAdd()
end

function ENT:DrawArc(pos, color, scale)
	local back = pos - self:GetForward() * self:TailLength(78)
	ix.fx.Arc(back, pos, color, 5 * scale, 8, 16)

	ix.fx.Glow(pos, 26 * scale, color)
	ix.fx.Glow(pos, 12 * scale, color_white)
end

function ENT:Think()
	self:CheckWhiz()

	local vpos = self:VisualPos()

	if (self:GetFXStyle() == self.FX_ROCKET) then
		if (self:Age() < BLEND_TIME and vpos != self:GetPos()) then
			self:SetRenderOrigin(vpos)
			self.bRenderOriginSet = true
		elseif (self.bRenderOriginSet) then
			self:SetRenderOrigin()
			self.bRenderOriginSet = nil
		end
	end

	if (TakeLightSlot(vpos)) then
		local c = self:GetBoltColor()
		ix.fx.Light(
			ix.fx.EntityLightKey(self:EntIndex(), ix.fx.LIGHT_BOLT),
			vpos,
			c,
			200 * math.max(0.5, self:GetBoltScale()),
			2,
			0.1
		)
	end

	self:SetNextClientThink(CurTime())

	return true
end
