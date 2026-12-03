local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Weapons"
PLUGIN.author = "Naast"
PLUGIN.description = "Custom weapon base for star wars RP."
PLUGIN.SABER_ANIMATION_PRIORITY = 1100

ix.util.IncludeDir(PLUGIN.folder.."/ammunition", true)
ix.util.IncludeDir(PLUGIN.folder.."/ballistics", true)
ix.util.IncludeDir(PLUGIN.folder.."/rendering", true)
ix.util.IncludeDir(PLUGIN.folder.."/hud", true)
ix.util.IncludeDir(PLUGIN.folder.."/customize", true)
ix.util.Include("sv_hooks.lua")
ix.util.Include("cl_hooks.lua")

function PLUGIN:GetHookCallPriority(hookName)
	if (hookName == "UpdateAnimation") then return self.SABER_ANIMATION_PRIORITY end
	if (hookName == "CalculatePlayerDamage") then return 600 end
	if (hookName == "EntityTakeDamage") then return 900 end
	if (hookName == "CalcView") then return 3000 end
end

game.AddParticles("particles/swbf/astw2_swbf_explosions.pcf")
game.AddParticles("particles/swbf/astw2_star_wars_battlefront_muzzle_effects.pcf")
game.AddParticles("particles/swbf/astw2_swbf_flamethrower.pcf")
game.AddParticles("particles/swbf/astw2_swbf_rocket_fx.pcf")
game.AddParticles("particles/swbf/astw2_swbf_impact_fx.pcf")
game.AddParticles("particles/swbf/astw2_swbf_pickup_effects.pcf")
game.AddParticles("particles/swbf/swbf_commandpost_fx.pcf")
PrecacheParticleSystem("astw2_swbf_explosion_cis_launcher")
PrecacheParticleSystem("astw2_swbf_explosion_cis_rocket")
PrecacheParticleSystem("astw2_swbf_explosion_cis_wristrocket")
PrecacheParticleSystem("astw2_swbf_explosion_concussion_grenade")
PrecacheParticleSystem("astw2_swbf_explosion_emp")
PrecacheParticleSystem("astw2_swbf_explosion_imp_launcher")
PrecacheParticleSystem("astw2_swbf_explosion_imp_rocket")
PrecacheParticleSystem("astw2_swbf_explosion_reb_rocket")
PrecacheParticleSystem("astw2_swbf_explosion_rep_rocket")
PrecacheParticleSystem("astw2_swbf_explosion_thermal_detonator")
PrecacheParticleSystem("astw2_swbf_explosion_thermal_detonator2")
PrecacheParticleSystem("astw2_swbf_explosion_rep_emp_rocket")
PrecacheParticleSystem("astw2_swbf_explosion_death_droid")
PrecacheParticleSystem("astw2_swbf_muzzle_tor_rifle")
PrecacheParticleSystem("astw2_swbf_muzzle_sth_rifle")
PrecacheParticleSystem("astw2_swbf_muzzle_cis_blaster")
PrecacheParticleSystem("astw2_swbf_muzzle_cis_pistol")
PrecacheParticleSystem("astw2_swbf_muzzle_cis_sniper")
PrecacheParticleSystem("astw2_swbf_muzzle_cis_bulldog")
PrecacheParticleSystem("astw2_swbf_muzzle_imp_blaster")
PrecacheParticleSystem("astw2_swbf_muzzle_imp_pistol")
PrecacheParticleSystem("astw2_swbf_muzzle_imp_shotgun")
PrecacheParticleSystem("astw2_swbf_muzzle_imp_sniper")
PrecacheParticleSystem("astw2_swbf_muzzle_reb_blaster")
PrecacheParticleSystem("astw2_swbf_muzzle_reb_pistol")
PrecacheParticleSystem("astw2_swbf_muzzle_reb_sniper")
PrecacheParticleSystem("astw2_swbf_muzzle_reb_shotgun")
PrecacheParticleSystem("astw2_swbf_muzzle_reb_bowcaster")
PrecacheParticleSystem("astw2_swbf_muzzle_rep_blaster")
PrecacheParticleSystem("astw2_swbf_muzzle_rep_pistol")
PrecacheParticleSystem("astw2_swbf_muzzle_rep_sniper")
PrecacheParticleSystem("astw2_swbf_muzzle_tus_rifle")
PrecacheParticleSystem("astw2_swbf_flamethrower_fx")
PrecacheParticleSystem("astw2_swbf_rocket_fx_generic")
PrecacheParticleSystem("astw2_swbf_rocket_fx_all")
PrecacheParticleSystem("astw2_swbf_rocket_fx_cis")
PrecacheParticleSystem("astw2_swbf_rocket_fx_imp")
PrecacheParticleSystem("astw2_swbf_rocket_fx_rep")
PrecacheParticleSystem("astw2_swbf_blaster_bolt_impact")
PrecacheParticleSystem("astw2_swbf_blaster_bolt_impact_yellow")
PrecacheParticleSystem("astw2_swbf_blaster_bolt_impact_heavy")
PrecacheParticleSystem("astw2_swbf_pickup_ammo")
PrecacheParticleSystem("astw2_swbf_pickup_bacta")
PrecacheParticleSystem("astw2_swbf_pickup_dual")
PrecacheParticleSystem("astw2_swbf_pickup_energy")
PrecacheParticleSystem("astw2_swbf_pickup_rage")
PrecacheParticleSystem("astw2_swbf_pickup_rally")
PrecacheParticleSystem("swbf_command_post_ally")
PrecacheParticleSystem("swbf_command_post_friendly")
PrecacheParticleSystem("swbf_command_post_enemy")
PrecacheParticleSystem("swbf_command_post_neutral")
PrecacheParticleSystem("swbf_command_post_unoccupied")

function PLUGIN:SetupMove(client, mv, cmd)
	if (!ix.melee) then return end

	if (ix.melee.StaggerMove) then
		ix.melee.StaggerMove(client, mv)
	end

	if (ix.melee.CommitMove) then
		ix.melee.CommitMove(client, mv)
	end

	if (ix.melee.LungeMove) then
		ix.melee.LungeMove(client, mv)
	end

	if (ix.melee.SlamMove) then
		ix.melee.SlamMove(client, mv)
	end

	if (ix.melee.GuardMove) then
		ix.melee.GuardMove(client, mv)
	end
end

function PLUGIN:CalcMainActivity(client, velocity)
	local weapon = client:GetActiveWeapon()
	if (!IsValid(weapon) or !weapon.gratuaSaber) then return end

	return weapon:CalcSaberMainActivity(velocity)
end

function PLUGIN:UpdateAnimation(client, velocity, maxSeqGroundSpeed)
	local weapon = client:GetActiveWeapon()
	local previous = client.ixSaberWeapon

	if (previous and previous != weapon and previous.ClearSaberAnimation) then
		previous:ClearSaberAnimation()
	end

	if (IsValid(weapon) and weapon.gratuaSaber) then
		weapon:UpdateSaberAnimation(velocity, maxSeqGroundSpeed)
	end
end

function PLUGIN:PlayerCanUseMomentum(client)
	if (ix.melee and ix.melee.IsCommitting and ix.melee.IsCommitting(client)) then
		return false
	end
end

function PLUGIN:PlayerFootstep(client)
	if (ix.melee and ix.melee.IsCommitting and ix.melee.IsCommitting(client)) then
		return true
	end
end

PLUGIN.PlayerFootstepSuppress = PLUGIN.PlayerFootstep

local gm = GM or GAMEMODE

local function UpdatePlayerHoldType(client, weapon)
	weapon = weapon or client:GetActiveWeapon()
	local holdType = "normal"

	if (IsValid(weapon)) then
		holdType = weapon.HoldType or weapon:GetHoldType()
		holdType = HOLDTYPE_TRANSLATOR[holdType] or holdType
	end

	client.ixAnimHoldType = holdType
end

local function UpdateAnimationTable(client, vehicle)
	local baseTable = ix.anim[client.ixAnimModelClass] or {}

	if (IsValid(client) and IsValid(vehicle)) then
		local vehicleClass = vehicle:IsChair() and "chair" or vehicle:GetClass()

		if (baseTable.vehicle and baseTable.vehicle[vehicleClass]) then
			client.ixAnimTable = baseTable.vehicle[vehicleClass]
		else
			client.ixAnimTable = baseTable.normal[ACT_MP_CROUCH_IDLE]
		end
	else
		client.ixAnimTable = baseTable[client.ixAnimHoldType]
	end

	client.ixAnimGlide = baseTable["glide"]
end

function gm:PlayerWeaponChanged(client, weapon)
	UpdatePlayerHoldType(client, weapon)
	UpdateAnimationTable(client)

	if (CLIENT) then
		return
	end

	if (client:IsWepRaised() and weapon:GetClass() != "ix_hands" and weapon:GetClass() != "ix_keys") then
		client:SetWepRaised(true, weapon)
		return
	end

	if (weapon.IsAlwaysRaised or ALWAYS_RAISED[weapon:GetClass()]) then
		client:SetWepRaised(true, weapon)
		return
	elseif (weapon.IsAlwaysLowered or weapon.NeverRaised) then
		client:SetWepRaised(false, weapon)
		return
	end

	if (client:IsRestricted()) then
		client:SetWepRaised(false, weapon)
		return
	end

	if (ix.config.Get("weaponAlwaysRaised")) then
		client:SetWepRaised(true, weapon)
		return
	end

	client:SetWepRaised(false, weapon)
end

function PLUGIN:PlayerSwitchWeapon(client)
	if (client:GetNetVar("ixNextWepSwitch", 0) > CurTime()) then
		return true
	end
end

