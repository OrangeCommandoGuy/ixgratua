AddCSLuaFile("shared.lua")
include("shared.lua")

local MIN_HEALTH = 40
local MAX_HEALTH = 100
local VOICE_PATH = "nbots/snpcs/kota_militia_trooper1/"
local WEAPON_PATH = "models/weapons/star_wars_battlefront/"
local BOLT_COLOR = Color(255, 110, 65)

local function LocoSet(armed)
	local calm = {
		idle = ACT_HL2MP_IDLE,
		walk = ACT_HL2MP_WALK,
		run = ACT_HL2MP_RUN,
		crouch = ACT_HL2MP_IDLE_CROUCH,
		crouchWalk = ACT_HL2MP_WALK_CROUCH,
		jump = ACT_HL2MP_JUMP_SLAM
	}

	local animations = {}
	for key, activity in pairs(calm) do
		local combat = armed and armed[key] or activity
		animations[key] = {activity, combat, combat}
	end

	return animations
end

ENT.locoAnimations = {
	normal = LocoSet(),
	pistol = LocoSet({
		idle = ACT_HL2MP_IDLE_PISTOL,
		walk = ACT_HL2MP_WALK_PISTOL,
		run = ACT_HL2MP_RUN_PISTOL,
		crouch = ACT_HL2MP_IDLE_CROUCH_PISTOL,
		crouchWalk = ACT_HL2MP_WALK_CROUCH_PISTOL,
		jump = ACT_HL2MP_JUMP_PISTOL
	}),
	ar2 = LocoSet({
		idle = ACT_HL2MP_IDLE_AR2,
		walk = ACT_HL2MP_WALK_AR2,
		run = ACT_HL2MP_RUN_AR2,
		crouch = ACT_HL2MP_IDLE_CROUCH_AR2,
		crouchWalk = ACT_HL2MP_WALK_CROUCH_AR2,
		jump = ACT_HL2MP_JUMP_AR2
	})
}

local function VoiceClips(stem, last)
	local clips = {}
	for i = 1, last do
		clips[i] = VOICE_PATH..stem..i..".wav"
	end

	return clips
end

ENT.barks = {
	contact = VoiceClips("alert", 7),
	cover = VoiceClips("callforhelp", 7),
	suppress = VoiceClips("suppressing", 25),
	danger = VoiceClips("danger", 7),
	allyDown = VoiceClips("mandown", 6),
	pain = VoiceClips("pain", 30)
}

ENT.deathSounds = {
	VOICE_PATH.."death1.wav",
	VOICE_PATH.."death2.wav",
	VOICE_PATH.."death3.wav",
	VOICE_PATH.."death5.wav",
	VOICE_PATH.."death8.wav",
	VOICE_PATH.."death9.wav"
}

local function Reload(weapon, bot)
	return bot:PlayReload(weapon, nil, weapon)
end

local function CanShoot(weapon, bot)
	if (weapon.ammo > 0) then return true end

	weapon:Reload(bot)

	return false
end

local function ShotDelay(weapon, bot)
	return bot:BurstDelay(weapon)
end

local function ShootBolt(weapon, bot, _, target)
	local origin = bot:GetMuzzleOf(weapon)
	local direction = bot:ApplyAimSpread(target - origin, weapon.spread)

	ix.projectile.MuzzleFlash(weapon, origin + direction * 2, direction, weapon.boltColor)
	bot:EmitSound(weapon.fireSound, 90, math.random(94, 106), 0.8, CHAN_WEAPON)
	ix.nbProjectile.Fire(bot, origin, direction, {
		damage = weapon.damage,
		speed = weapon.projSpeed,
		color = weapon.boltColor
	})
end

local function RegisterWeapon(role, definition)
	local id = "nb_wep_scavenger_"..role
	definition.category = "primary"
	definition.model = WEAPON_PATH..definition.model..".mdl"
	definition.boltColor = BOLT_COLOR
	definition.canShoot = CanShoot
	definition.Reload = Reload
	definition.shootDelayCalc = ShotDelay
	definition.shootFunc = ShootBolt
	NEXTBOT_STORED_WEAPONS[id] = definition

	return id
end

local function Role(health, nameKey, weaponID)
	return {
		startHealth = health,
		chatNamePrefix = L(nameKey).." ",
		equipInventory = {primary = weaponID},
		noEquipOnSpawn = true
	}
end

ENT.unitClasses = {
	bryar = Role(MIN_HEALTH, "nbScavengerBryar", RegisterWeapon("bryar", {
		model = "mrc_pistol",
		holdType = "pistol",
		fireSound = "w/dc17mshotgun.wav",
		preferredRange = 320,
		effectiveRange = 550,
		damage = 9,
		spread = 1.8,
		projSpeed = 2200,
		burstCount = 2,
		maxAmmo = 8,
		shotTime = 0.35
	})),
	pistol = Role(60, "nbScavengerPistol", RegisterWeapon("pistol", {
		model = "rep_pistol_old",
		holdType = "pistol",
		fireSound = "everfall/weapons/republic/dc-17 heavy.wav",
		preferredRange = 350,
		effectiveRange = 600,
		damage = 10,
		spread = 1.5,
		projSpeed = 2300,
		burstCount = 3,
		maxAmmo = 12,
		shotTime = 0.28
	})),
	marksman = Role(80, "nbScavengerMarksman", RegisterWeapon("marksman", {
		model = "bth_rifle_carbine",
		holdType = "ar2",
		fireSound = "weapons/star_wars_battlefront/bh/wep_gen_dspdmisfire_02.wav",
		preferredRange = 800,
		effectiveRange = 1250,
		damage = 24,
		spread = 0.75,
		projSpeed = 3100,
		burstCount = 1,
		maxAmmo = 1,
		shotTime = 1.4
	})),
	carbine = Role(MAX_HEALTH, "nbScavengerCarbine", RegisterWeapon("carbine", {
		model = "cis_rifle",
		holdType = "ar2",
		fireSound = "weapons/westar/blasters_f-11d_laser_close_var_04.mp3",
		preferredRange = 500,
		effectiveRange = 900,
		damage = 11,
		spread = 1.25,
		projSpeed = 2550,
		burstCount = 4,
		maxAmmo = 18,
		shotTime = 0.18
	}))
}

ENT.startArmor = 0
ENT.startShield = 0
ENT.canSwitchAmmo = false
ENT.proficiency = NEXTBOT_PROFICIENCY_LOW

function ENT:PreInit()
	self.states = self:SetupStates()
end

function ENT:PostInit()
	local role = self.forceUnitClass

	if (!self.unitClasses[role]) then
		local _
		_, role = table.Random(self.unitClasses)
	end

	self:SelectClass(role)
	self:Transition("idle")
end

function ENT:OnSelectClass()
	local health = math.Clamp(self:GetMaxHealth(), MIN_HEALTH, MAX_HEALTH)
	self:SetMaxHealth(health)
	self:SetHealth(health)

	self.equipInventory = table.Copy(self.equipInventory)

	if (self:GetCurrentWeapon()) then
		self:UnequipWeapon()
		self:EquipWeapon("primary")
	end

	for id = 0, self:GetNumBodyGroups() - 1 do
		local count = self:GetBodygroupCount(id)
		if (count > 1) then
			self:SetBodygroup(id, math.random(0, count - 1))
		end
	end
end

function ENT:OnInjured(damageInfo, observation)
	if (self.nbLabFrozen or (ix.nbLab and ix.nbLab.CanInteract and !ix.nbLab.CanInteract(self, damageInfo:GetAttacker()))) then
		return
	end

	scripted_ents.GetStored("nb_base").t.OnInjured(self, damageInfo, observation)

	if (self:Health() > 0) then
		self:Bark("pain")
	end
end

function ENT:OnAllyDown()
	self:Bark("allyDown")
end

function ENT:PreOnKilled()
	local path = self.deathSounds[math.random(#self.deathSounds)]
	sound.Play(path, self:GetPos(), self.barkSoundLevel, 100, 1)
end
