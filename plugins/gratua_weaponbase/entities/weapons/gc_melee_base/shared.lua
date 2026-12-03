SWEP.PrintName = "GC Melee Base"
SWEP.Author = "Naast"
SWEP.Instructions = ""
SWEP.gratuaBase = true
SWEP.gratuaMelee = true

SWEP.Spawnable = true
SWEP.AdminOnly = true

SWEP.Primary.Ammo = "none"
SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Automatic = true

SWEP.Secondary.Ammo = "none"
SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = true

SWEP.Weight = 5
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false
SWEP.Slot = 1
SWEP.SlotPos = 2
SWEP.DrawAmmo = false
SWEP.DrawCrosshair = true

SWEP.ViewModel = "models/weapons/v_pistol.mdl"
SWEP.WorldModel = ""
SWEP.HoldType = "knife"

SWEP.hitStaminaReturn = 8
SWEP.comboWindow = 0.65
SWEP.postureMax = 100
SWEP.postureRegenDelay = 1.5
SWEP.postureRegenRate = 40
SWEP.riposteMul = 2.5
SWEP.lungeSpeedCap = nil
SWEP.backstabDot = -0.4

SWEP.trailElement = nil
SWEP.trailAxis = "forward"
SWEP.trailLength = 40

SWEP.swingSounds = {
	"roach/er/asn/c106006000_1.mp3",
	"roach/er/asn/c106006000_2.mp3",
	"roach/er/asn/c106006000_3.mp3"
}
SWEP.hitSounds = {
	"roach/ds1/main/damage1.wav.mp3",
	"roach/ds1/main/damage2.wav.mp3",
	"roach/ds1/main/damage3.wav.mp3"
}
SWEP.critSound = "roach/ds3/aw/c304005502.mp3"

function SWEP:Initialize()
	self:SetHoldType(self.HoldType)
	self.EID = tostring(self:EntIndex())

	if (CLIENT) then
		self.WElements = table.FullCopy(self.WElements)
		self.ViewModelBoneMods = table.FullCopy(self.ViewModelBoneMods)
		self:CreateModels(self.WElements)
	end
end

function SWEP:GetShootPos()
	local owner = self:GetOwner()
	if (!IsValid(owner)) then return Vector(), Angle() end

	if (SERVER and owner:IsNPC()) then
		return owner:GetShootPos(), owner:GetAimVector():Angle()
	end

	return owner:EyePos(), owner:EyeAngles()
end

function SWEP:Deploy()
	self:SetHoldType(self.HoldType)

	return true
end

function SWEP:Holster()
	self:CancelAttack()
	self:DropGuard()

	return true
end

function SWEP:OnRemove()
	self:CancelAttack()
	self:DropGuard()
end

function SWEP:CanPrimaryAttack()
	return true
end

function SWEP:CanSecondaryAttack()
	return true
end

function SWEP:PrimaryAttack()
	self:DoAttack(false)
end

function SWEP:SecondaryAttack()
	self:DoAttack(true)
end

function SWEP:CanAttackNow()
	if (self:IsGuardBroken()) then return false end

	if (self.attack and (self.attack.phase == "windup" or self.attack.phase == "active"
		or self.attack.phase == "slam")) then
		return false
	end

	return true
end

function SWEP:DoAttack(bHeavy)
	local owner = self:GetOwner()
	if (!IsValid(owner)) then return end
	if (!self:CanAttackNow()) then return end
	if (owner.ixStaggered) then return end

	local move = self:SelectMove(bHeavy)
	if (!move) then return end
	if (!self:CanAfford(move)) then return end

	self:DropGuard()
	self:PayFor(move)
	self:StartAttack(move)

	local cd = move.windup + move.active + move.recovery * 0.5
	self:SetNextPrimaryFire(CurTime() + cd)
	self:SetNextSecondaryFire(CurTime() + cd)
end

function SWEP:Think()
	if (self.attack) then
		self:AdvanceAttack()
	end

	self:ThinkGuard()
end

include("anim.lua")
include("stamina.lua")
include("moveset.lua")
include("statemachine.lua")
include("guard.lua")
include("hit.lua")
include("crits.lua")
include("commit.lua")
include("slam.lua")
include("feedback.lua")
