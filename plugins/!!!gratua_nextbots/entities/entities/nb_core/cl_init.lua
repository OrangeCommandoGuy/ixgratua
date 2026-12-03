include("shared.lua")
include("timers.lua")
include("faction.lua")
include("footsteps.lua")
include("cl_hud.lua")
include("control.lua")

ENT.IK = true

ENT.bDrawShadow = false

function ENT:Initialize()
	self:SetIK(self.IK)
	self:TimersInit()
end

function ENT:Think() end

local matLaser = Material("cable/redlaser")
local matGlow = Material("sprites/light_glow02_add")
local cLaser = Color(255, 40, 40, 190)
local cDot = Color(255, 60, 50, 230)

ENT.muzzleAttachmentName = "muzzle_flash"

function ENT:GetNetWeapon()
	local index = self:GetNetVar("nbWeapon")

	return index and Entity(index) or NULL
end

function ENT:GetLaserOrigin()
	local wep = self:GetNetWeapon()

	if (IsValid(wep)) then
		local id = wep:LookupAttachment(self.muzzleAttachmentName)
		local attachment = wep:GetAttachment((id and id > 0) and id or 1)

		if (attachment) then return attachment.Pos end
	end

	return self:GetHeadPos()
end

function ENT:DrawSniperLaser()
	local target = self:GetNetVar("nbLaser")
	if (!IsValid(target)) then return end

	local from = self:GetLaserOrigin()
	local to = self:GetLaserAimPoint(target) or target:WorldSpaceCenter()

	local tr = util.TraceLine({
		start = from,
		endpos = to,
		mask = MASK_SHOT,
		filter = {self, self:GetNetWeapon()}
	})

	local hit = tr.HitPos or to

	render.SetMaterial(matLaser)
	render.DrawBeam(from, hit, 1.6, 0, 1, cLaser)

	render.SetMaterial(matGlow)
	render.DrawSprite(hit, 7, 7, cDot)
end

function ENT:Draw()
	if (self:Health() <= 0) then
		self:DrawShadow(false)
		return
	end

	self:DrawShadow(self.bDrawShadow)
	self:DrawModel()

	self:DrawSniperLaser()
end

local chargeWhines = {}

function ENT:GetChargeState()
	local data = self:GetNetVar("nbCharge")
	if (!istable(data)) then return end

	return data, math.Clamp((CurTime() - (data.start or 0)) / math.max(0.05, data.time or 0.8), 0, 1)
end

function ENT:UpdateChargeWhine(data, frac)
	if (!data.sound) then return end

	local snd = chargeWhines[self]

	if (!snd) then
		local wep = self:GetNetWeapon()
		snd = CreateSound(IsValid(wep) and wep or self, data.sound)
		if (!snd) then return end

		snd:PlayEx(0.55, 80)
		chargeWhines[self] = snd
	end

	snd:ChangePitch(80 + 80 * frac, 0.05)
	snd:ChangeVolume(0.5 + 0.45 * frac, 0.05)
end

function ENT:StopChargeWhine()
	local snd = chargeWhines[self]

	if (snd) then
		snd:Stop()
		chargeWhines[self] = nil
	end
end

function ENT:DrawChargeFX()
	local data, frac = self:GetChargeState()

	if (!data or !ix.fx) then
		self:StopChargeWhine()

		return
	end

	self:UpdateChargeWhine(data, frac)

	local muzzle = self:GetLaserOrigin()
	local c = Vector(data.r or 255, data.g or 70, data.b or 40)
	local col = ix.fx.ToColor(c)
	local grow = ix.fx.Smooth(frac)
	local pulse = 0.82 + 0.18 * math.sin(CurTime() * 18)

	ix.fx.PushAdd()
	ix.fx.Glow(muzzle, (10 + 36 * grow) * pulse, ColorAlpha(col, 70 + 185 * frac))
	ix.fx.Glow(muzzle, (4 + 15 * grow) * pulse, ColorAlpha(ix.fx.Hot(col, 0.7), 110 + 145 * frac))
	ix.fx.Glow(muzzle, (1.5 + 5 * grow) * pulse, ColorAlpha(color_white, 120 + 135 * frac))
	ix.fx.PopAdd()

	if ((self.nextChargeMote or 0) < CurTime()) then
		self.nextChargeMote = CurTime() + 0.03
		ix.fx.ChargeMotes(muzzle, Lerp(frac, 48, 16), col, 1 + math.floor(frac * 3))
	end

	ix.fx.Light(
		ix.fx.EntityLightKey(self:EntIndex(), ix.fx.LIGHT_CHARGE),
		muzzle,
		c,
		60 + 130 * frac,
		1 + 2 * frac,
		0.08
	)
end

function ENT:OnRemove()
	self:StopChargeWhine()
	self:TimersCleanup()
end
