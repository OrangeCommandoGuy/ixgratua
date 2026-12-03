SWEP.PrintName = "GC Base"
SWEP.Author = "Naast"
SWEP.Instructions = "Does the thing"
SWEP.gratuaBase = true

SWEP.Spawnable = true
SWEP.AdminOnly = true

SWEP.Primary.Ammo = "smg1"
SWEP.Primary.ClipSize = 30
SWEP.Primary.DefaultClip = 0
SWEP.Primary.Automatic = true
SWEP.Primary.RPM = 100

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.Weight = 5
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false

SWEP.Slot = 1
SWEP.SlotPos = 2
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.ViewModel = "models/weapons/v_pistol.mdl"
SWEP.WorldModel = "models/weapons/star_wars_battlefront/msm_blaster_dd6.mdl"

SWEP.scope = false
SWEP.scopeFOV = 30
SWEP.scopeHideViewModel = true
SWEP.scopeType = "mildot"
SWEP.scopeSway = 0.6
SWEP.scopeSwaySteady = 0.12
SWEP.scopeHoldDrain = 30
SWEP.scopeBreathRecover = 1.5
SWEP.animShoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_PISTOL
SWEP.HoldType = "pistol"
SWEP.magnification = 5
SWEP.deployTime = 1.3

SWEP.worldModelKick = Vector(-2.5, 0, 0.5)
SWEP.worldModelKickAng = Angle(-6, 0, 1)
SWEP.worldModelKickDecay = 14

function SWEP:Deploy()
	local owner = self:GetOwner()
	if (!IsValid(owner)) then return true end

	local nextDepTime = CurTime() + self.deployTime

	if (SERVER) then
		if (self.soundDraw and (owner.ixNextDrawSound or 0) <= CurTime()) then
			owner.ixNextDrawSound = CurTime() + self.drawSoundDebounce
			owner:EmitSound(self.soundDraw, 75, 100, 1, CHAN_ITEM)
		end

		owner:SetNetVar("ixNextWepSwitch", nextDepTime)

		if (ix.wepItems) then
			ix.wepItems.RecountSpare(self)
		end
	end

	self:SetNextPrimaryFire(nextDepTime)

	return true
end

function SWEP:SetupDataTables()
	self:NetworkVar("Bool", 1, "MagFed")
	self:NetworkVar("Bool", 0, "Charging")
	self:NetworkVar("Float", 0, "ChargeStart")
	self:NetworkVar("Float", 1, "ReloadEnd")
	self:NetworkVar("Float", 2, "RPMMul")
	self:NetworkVar("Float", 3, "SpreadMul")
	self:NetworkVar("Float", 4, "ReloadMul")
	self:NetworkVar("Int", 0, "SpareRounds")
	self:NetworkVar("Int", 1, "MagCap")
end

local DEFAULT_MODS = {
	damageMul = 1,
	rpmMul = 1,
	spreadMul = 1,
	recoilMul = 1,
	reloadTimeMul = 1
}

function SWEP:GetMods()
	if (SERVER) then return self.ixMods or DEFAULT_MODS end

	local rpm, spread, reload = self:GetRPMMul(), self:GetSpreadMul(), self:GetReloadMul()
	local cache = self.ixClientMods

	if (!cache or cache.rpm != rpm or cache.spread != spread or cache.reload != reload) then
		cache = {
			rpm = rpm,
			spread = spread,
			reload = reload,
			mods = {
				damageMul = 1,
				recoilMul = 1,
				rpmMul = rpm > 0 and rpm or 1,
				spreadMul = spread > 0 and spread or 1,
				reloadTimeMul = reload > 0 and reload or 1
			}
		}

		self.ixClientMods = cache
	end

	return cache.mods
end

function SWEP:Initialize()
	self:SetHoldType(self.HoldType)
	self.EID = tostring(self:EntIndex())

	self.tweens = {}

	if (CLIENT) then
		self.WElements = table.FullCopy(self.WElements)
		self.ViewModelBoneMods = table.FullCopy(self.ViewModelBoneMods)
		self:CreateModels(self.WElements)

		return
	end

	timer.Simple(0, function()
		if (!IsValid(self) or self.ixItem) then return end

		local size = self.Primary.ClipSize

		if (!size or size < 1) then return end

		self:SetClip1(size)
		self:SetMagCap(size)

		local owner = self:GetOwner()

		if (IsValid(owner) and owner.GiveAmmo and self.spawnClips > 0) then
			owner:GiveAmmo(size * self.spawnClips, self:GetPrimaryAmmoType(), true)
		end

		ix.wepItems.RecountSpare(self)
	end)
end

SWEP.tweens = {}

function SWEP:AddTween(id, time, sub, target, easing)
	if (rawget(self, "tweens") == nil) then
		self.tweens = {}
	end

	self.tweens[id] = ix.tween.new(time, sub, target, easing)
end

function SWEP:Think()
	for tweenID, tween in pairs(self.tweens) do
		local bComplete = tween:update(FrameTime())

		if (bComplete) then
			self.tweens[tweenID] = nil
		end
	end

	if (self.bloom and self.bloom > 0 and IsFirstTimePredicted()) then
		self.bloom = math.max(0, self.bloom - self.bloomDecay * FrameTime())
	end

	if ((self.sprayIndex or 0) > 0 and CurTime() - (self.lastRecoil or 0) > self.recoilReset) then
		self.sprayIndex = 0
	end

	local owner = self:GetOwner()

	if (SERVER and self.scope and (self.scopeSway or 0) > 0 and IsValid(owner)
		and owner.GetLocalVar and owner.SetLocalVar) then
		local now = CurTime()
		local cur = owner:GetLocalVar("stm", 0)
		local holding = self:IsAiming() and owner:KeyDown(IN_SPEED) and (self.breathStm or cur) > 0
		local recovering = (!holding) and self.breathHoldUntil and now < self.breathHoldUntil and self.breathStm

		if (holding or recovering) then
			local level = math.min(self.breathStm or cur, cur)

			if (holding) then
				local dt = math.Clamp(now - (self.breathLast or now), 0, 0.5)
				level = math.max(0, level - (self.scopeHoldDrain or 30) * dt)
				self.breathHoldUntil = now + (self.scopeBreathRecover or 1.5)
			end

			self.breathStm, self.breathLast = level, now
			owner:SetLocalVar("stm", level)
		elseif (self.breathStm) then
			self.breathStm, self.breathLast, self.breathHoldUntil = nil, nil, nil
		end
	end

	if (self.sprintFireDelay > 0 and IsValid(owner) and ix.movement
		and ix.movement.State(owner, "sprint", "Tactical", false)) then
		self.raiseUntil = CurTime() + self.sprintFireDelay
	end

	if (SERVER and IsValid(owner)) then
		local aiming = self:IsAiming()
		if (aiming != self.bAimHoldState) then
			self.bAimHoldState = aiming
			self:SetHoldType((aiming and self.holdTypeAim) or self.HoldType)
		end
	end

	if (self.charge and self.Primary.Automatic and IsValid(owner)
		and !self:GetCharging() and IsFirstTimePredicted()) then
		local down = owner:KeyDown(IN_ATTACK)

		if (down and !self.bChargeAtkDown) then
			local doubleTap = self.lastAtkPress
				and CurTime() - self.lastAtkPress <= (self.charge.doubleTap or 0.2)

			if (doubleTap and self:Clip1() != 0) then
				self.lastAtkPress = nil
				self:SetNextPrimaryFire(CurTime() + 999)
				if (SERVER) then
					self:BeginCharge()
				end
			else
				self.lastAtkPress = CurTime()
			end
		end

		self.bChargeAtkDown = down
	end

	if (SERVER and self.chargePending) then
		if (!IsValid(owner) or !owner:KeyDown(IN_ATTACK)) then
			self.chargePending = nil
			self:FireNormal()
		elseif (CurTime() - self.chargePending >= (self.charge.holdDelay or 0.3)) then
			self.chargePending = nil
			self:BeginCharge()
		end
	end

	if (SERVER and self.charging and (!IsValid(owner) or !owner:KeyDown(IN_ATTACK))) then
		self:ReleaseCharge()
	end
end

function SWEP:OnRemove()
	if (SERVER and ix.wepItems) then
		ix.wepItems.PersistSWEP(self)
	end
end

function SWEP:Holster()
	self.chargePending = nil

	if (SERVER and ix.wepItems) then
		ix.wepItems.PersistSWEP(self)
	end

	if (SERVER and self.charging) then
		self.charging = false
		self:SetCharging(false)
	end

	if (self.SetReloadEnd) then
		self:SetReloadEnd(0)
	end

	if (SERVER and self.soundHolster) then
		self:EmitSound(self.soundHolster, 75, 100, 1, CHAN_ITEM)
	end

	return true
end

include("sound.lua")
include("dual.lua")
include("gestures.lua")
include("aim.lua")
include("recoil.lua")
include("ballistics.lua")
include("fire.lua")
include("charge.lua")
include("reload.lua")
