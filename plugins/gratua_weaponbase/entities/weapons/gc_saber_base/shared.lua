SWEP.Base = "gc_melee_base"
SWEP.PrintName = "GC Saber Melee Base"
SWEP.Spawnable = false
SWEP.AdminOnly = true
SWEP.gratuaSaber = true
SWEP.saberStyle = "SS_MEDIUM"
SWEP.saberLocomotion = true
SWEP.saberBlendIn = 0.12
SWEP.saberBlendOut = 0.14
SWEP.saberMaxPlaybackRate = 1.25
SWEP.saberPoseSmoothTime = 0.12
SWEP.saberRateSmoothTime = 0.12
SWEP.lights = false
SWEP.heavies = false
SWEP.runAttack = false
SWEP.dodgeAttack = false
SWEP.airAttack = false
SWEP.saberDamage = 24
SWEP.saberPosture = 16
SWEP.saberKnockback = 110
SWEP.saberReach = 96
SWEP.saberHitRadius = 3
SWEP.saberHitStart = 0.1
SWEP.saberHitEnd = 0.9
SWEP.saberStamina = 14
SWEP.saberMaxChain = 3
SWEP.saberBufferFraction = 0.55
SWEP.saberTrailColor = Color(150, 225, 255)
SWEP.saberGuardMove = "LS_PARRY_UP"
SWEP.saberParryWindow = 0.2
SWEP.saberParryStamina = 8
SWEP.saberParryRestore = 8
SWEP.saberParryCooldown = 0.45
SWEP.guardStaminaMul = 0.7
SWEP.guardMoveScale = 0.7
SWEP.guardBreakTime = 0.9
SWEP.guardImmunity = 0.12
SWEP.guardKey = false

local SABER_VARIABLES = {
	{"String", 0, "SaberMoveID"},
	{"Float", 2, "SaberStart"},
	{"Float", 3, "SaberEnd"},
	{"Int", 0, "SaberChainCount"}
}

function SWEP:SetupSaberDataTables()
	for _, variable in ipairs(SABER_VARIABLES) do
		local name = variable[3]

		if (!self["Get"..name] or !self["Set"..name]) then
			self:NetworkVar(variable[1], variable[2], name)
		end
	end

	if (SERVER) then
		self:SetSaberMoveID("LS_READY")
		self:SetSaberStart(CurTime())
		self:SetSaberEnd(0)
		self:SetSaberChainCount(0)
	end
end

function SWEP:SetupDataTables()
	weapons.GetStored("gc_melee_base").SetupDataTables(self)
	self:SetupSaberDataTables()
end

function SWEP:OnReloaded()
	self.attack = nil
	self:SetupSaberDataTables()
	self:CancelAttack()
end

function SWEP:PrimaryAttack()
	if (SERVER) then
		self:RequestSaberAttack()
	end
end

function SWEP:SecondaryAttack()
	if (SERVER) then
		self:ThinkSaberGuard()
	end
end

function SWEP:Think()
	if (SERVER) then
		self:ThinkSaberCombat()
	end
end

function SWEP:Deploy()
	self:SetHoldType(self.HoldType)

	if (SERVER) then
		self:ResetSaberCombat()
		self:SetSaberCombatMove("LS_DRAW")
	end

	return true
end

function SWEP:IsAttacking()
	local move = self:GetSaberMove(self:GetSaberMoveID())

	return move != nil and (move.Family == "start" or move.Family == "attack" or move.Family == "transition")
end

function SWEP:HasHyperArmor()
	return false
end

function SWEP:CancelAttack()
	if (SERVER and self.GetSaberMoveID) then
		self:DropGuard()
		self:ResetSaberCombat()
		self.saberGuardInput = nil
	end

	self:ClearSaberAnimation()
end

function SWEP:Holster()
	self:CancelAttack()

	return true
end

function SWEP:OnRemove()
	self:CancelAttack()
end

function SWEP:OnDrop()
	self:CancelAttack()
end

function SWEP:OwnerChanged()
	self:CancelAttack()
end

include("sh_moves.lua")
include("sh_animation.lua")

if (SERVER) then
	include("sv_combat.lua")
	include("sv_guard.lua")
	include("sv_hit.lua")
end
