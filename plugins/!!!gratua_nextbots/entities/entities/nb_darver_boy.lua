ENT.Base = "nb_base_fsm"
ENT.Type = "nextbot"
ENT.PrintName = "Darver's Boy"
ENT.Author = "Naast"
ENT.Purpose = "Yeah."

ENT.maxSquad = 6

local CALM = {
	idle = ACT_HL2MP_IDLE,
	walk = ACT_HL2MP_WALK,
	run = ACT_HL2MP_RUN,
	crouch = ACT_HL2MP_IDLE_CROUCH,
	crouchWalk = ACT_HL2MP_WALK_CROUCH,
	jump = ACT_HL2MP_JUMP_SLAM
}

local PASSIVE = {
	idle = ACT_HL2MP_IDLE_PASSIVE,
	walk = ACT_HL2MP_WALK_PASSIVE,
	run = ACT_HL2MP_RUN_PASSIVE,
	crouch = ACT_HL2MP_IDLE_CROUCH_PASSIVE,
	crouchWalk = ACT_HL2MP_WALK_CROUCH_PASSIVE,
	jump = ACT_HL2MP_JUMP_PASSIVE
}

local function LocoSet(armed, calm)
	calm = calm or PASSIVE

	local set = {}

	for key, act in pairs(armed) do
		set[key] = {calm[key], act, act}
	end

	return set
end

ENT.locoAnimations = {
	normal = LocoSet(CALM, CALM),

	ar2 = LocoSet({
		idle = ACT_HL2MP_IDLE_AR2,
		walk = ACT_HL2MP_WALK_AR2,
		run = ACT_HL2MP_RUN_AR2,
		crouch = ACT_HL2MP_IDLE_CROUCH_AR2,
		crouchWalk = ACT_HL2MP_WALK_CROUCH_AR2,
		jump = ACT_HL2MP_JUMP_AR2
	}),

	smg1 = LocoSet({
		idle = ACT_HL2MP_IDLE_SMG1,
		walk = ACT_HL2MP_WALK_SMG1,
		run = ACT_HL2MP_RUN_SMG1,
		crouch = ACT_HL2MP_IDLE_CROUCH_SMG1,
		crouchWalk = ACT_HL2MP_WALK_CROUCH_SMG1,
		jump = ACT_HL2MP_JUMP_SMG1
	}),

	shotgun = LocoSet({
		idle = ACT_HL2MP_IDLE_SHOTGUN,
		walk = ACT_HL2MP_WALK_SHOTGUN,
		run = ACT_HL2MP_RUN_SHOTGUN,
		crouch = ACT_HL2MP_IDLE_CROUCH_SHOTGUN,
		crouchWalk = ACT_HL2MP_WALK_CROUCH_SHOTGUN,
		jump = ACT_HL2MP_JUMP_SHOTGUN
	}),

	pistol = LocoSet({
		idle = ACT_HL2MP_IDLE_PISTOL,
		walk = ACT_HL2MP_WALK_PISTOL,
		run = ACT_HL2MP_RUN_PISTOL,
		crouch = ACT_HL2MP_IDLE_CROUCH_PISTOL,
		crouchWalk = ACT_HL2MP_WALK_CROUCH_PISTOL,
		jump = ACT_HL2MP_JUMP_PISTOL
	}),

	knife = LocoSet({
		idle = ACT_HL2MP_IDLE_KNIFE,
		walk = ACT_HL2MP_WALK_KNIFE,
		run = ACT_HL2MP_RUN_KNIFE,
		crouch = ACT_HL2MP_IDLE_CROUCH_KNIFE,
		crouchWalk = ACT_HL2MP_WALK_CROUCH_KNIFE,
		jump = ACT_HL2MP_JUMP_KNIFE
	}, CALM),

	duel = LocoSet({
		idle = ACT_HL2MP_IDLE_DUEL,
		walk = ACT_HL2MP_WALK_DUEL,
		run = ACT_HL2MP_RUN_DUEL,
		crouch = ACT_HL2MP_IDLE_CROUCH_DUEL,
		crouchWalk = ACT_HL2MP_WALK_CROUCH_DUEL,
		jump = ACT_HL2MP_JUMP_DUEL
	}, CALM)
}

ENT.footstepSounds = {
	"nbots/snpcs/footsteps/trooperstep1.wav",
	"nbots/snpcs/footsteps/trooperstep2.wav",
	"nbots/snpcs/footsteps/trooperstep3.wav",
	"nbots/snpcs/footsteps/trooperstep4.wav",
	"nbots/snpcs/footsteps/trooperstep5.wav",
	"nbots/snpcs/footsteps/trooperstep6.wav",
	"nbots/snpcs/footsteps/trooperstep7.wav",
	"nbots/snpcs/footsteps/trooperstep8.wav"
}

ENT.solidMask = MASK_NPCSOLID

ENT.nextbotModels = {"models/konnie/asapgaming/destiny2/luxe.mdl"}

ENT.turnGestures = {
	minAngleDiff = 45,
	angles = {
		[1] = {
			higher = 45,
			gesturePostFix = "45"
		}
	}
}

if (SERVER) then
	NEXTBOT_STORED_WEAPONS["nb_wep_dualblasters"] = {
		category = "primary",
		model = "models/weapons/star_wars_battlefront/rep_pistol_old.mdl",
		holdType = "duel",
		adjustToBone = function(this, nbot, adjustable, bone, localOffsetVec, localOffsetAng)
			local boneID = nbot:LookupBone(bone)

			if (!boneID or boneID < 0) then
				ErrorNoHalt("[nbots] "..tostring(nbot).." has no bone '"..bone.."' for nb_wep_dualblasters\n")
				return false
			end

			adjustable:FollowBone(nbot, boneID)
			adjustable:SetLocalPos(Vector(localOffsetVec.x, -localOffsetVec.y, localOffsetVec.z))
			adjustable:SetLocalAngles(localOffsetAng)

			return true
		end,
		onEquip = function(this, nbot)
			nbot.equippedWeapon.bMerge = false
			nbot.equippedWeapon:RemoveEffects(EF_BONEMERGE)

			if (!this:adjustToBone(nbot, nbot.equippedWeapon, "ValveBiped.Bip01_R_Hand",
				Vector(7, 1, -2),
				Angle(0, 90, 180)
			)) then
				nbot.equippedWeapon.bMerge = true
				nbot.equippedWeapon:AddEffects(EF_BONEMERGE)
				return
			end

			local offhand = ents.Create("gc_nb_weapon")
			if (!IsValid(offhand)) then return end

			offhand:SetModel(this.model)
			offhand:Spawn()
			offhand:Activate()
			offhand.bMerge = false
			offhand:SetWepOwner(nbot)
			nbot.equippedWeapon2 = offhand

			if (!this:adjustToBone(nbot, offhand, "ValveBiped.Bip01_L_Hand",
				Vector(7, 2, 2),
				Angle(0, -90, 0)
			)) then
				offhand:Remove()
				nbot.equippedWeapon2 = nil
			end
		end,
		onUnequip = function(this, nbot)
			if (nbot.equippedWeapon2 and IsValid(nbot.equippedWeapon2)) then
				nbot.equippedWeapon2:Remove()
				nbot.equippedWeapon2 = nil
			end
		end,
		maxAmmo = 48,
		ammoKind = "standard",
		reloadStartSound = {"everfall/weapons/handling/023d-00000d8b.mp3"},
		reloadEndSound = {"everfall/weapons/handling/023d-00000d8a.mp3"},
		Reload = function(this, nbot, wep)
			return nbot:PlayReload(wep, "reload_dual", this)
		end,
		canShoot = function(this, nbot, wep)
			local bCanShoot = wep.ammo > 0 or wep.ammo == -1
			if (!bCanShoot and !nbot.bReloading) then
				this:Reload(nbot, wep)
			end

			return bCanShoot
		end,
		burstCount = 5,
		burstReset = 1.5,
		shotTime = 0.13,
		spread = 1.6,
		projSpeed = 2200,
		charge = {
			time = 0.8,
			damageMul = 4,
			scaleMul = 1.8,
			speedMul = 1.2,
			spreadMul = 0.5,
			flashScale = 2.4,
			sound = "weapons/physcannon/energy_sing_loop4.wav"
		},
		shootDelayCalc = function(this, nbot, wep)
			return nbot:BurstDelay(wep)
		end,
		wepCallback = function(this, attacker, trace, dmgInfo)
			dmgInfo:SetDamageForce(Vector(0, 0, 0))

			local entity = trace.Entity

			if (IsValid(entity) and attacker:IsAlliesWith(entity)) then
				dmgInfo:SetDamage(0)
				return false
			end
		end,
		damage = 6,
		shootFunc = function(this, nbot, wep, target)
			nbot.lastShot = (nbot.lastShot or 1) % 2 + 1

			local gun = (nbot.lastShot == 2) and nbot.equippedWeapon2 or nbot.equippedWeapon
			if (!IsValid(gun)) then
				gun = nbot.equippedWeapon
			end
			if (!IsValid(gun)) then return end

			local srcPos = nbot:GetMuzzleOf(gun)
			local dir = nbot:ApplyAimSpread(target - srcPos, this.spread or 1.6)

			ix.projectile.MuzzleFlash(gun, srcPos + dir * 2, dir, nbot:AmmoColor(this))

			nbot:EmitSound("w/x8.wav", 100, math.random(90, 110), 0.75, CHAN_WEAPON)

			local def = {
				damage = this.damage,
				speed = this.projSpeed or 2200,
				color = this.boltColor,
				onImpact = function(proj, tr)
					if (IsValid(nbot)) then
						nbot:DoWepImpactEffect(tr, DMG_ENERGYBEAM)
					end
				end
			}

			if (this.adaptiveAmmo != false) then
				def = nbot:ApplyAmmoKind(nbot:GetAmmoKind(), def, nbot:GetEnemy())
			end

			ix.nbProjectile.Fire(nbot, srcPos, dir, def)
		end,
		chargedShot = function(this, nbot, wep, target)
			local charge = this.charge or {}

			if (nbot.ChargeBeat and !nbot:ChargeBeat(wep, charge)) then return end
			if (!IsValid(wep)) then return end

			for i = 1, 2 do
				local gun = (i == 2) and nbot.equippedWeapon2 or nbot.equippedWeapon
				if (!IsValid(gun)) then
					gun = nbot.equippedWeapon
				end
				if (!IsValid(gun)) then break end

				local srcPos = nbot:GetMuzzleOf(gun)
				local dir = nbot:ApplyAimSpread(target - srcPos, (this.spread or 1.6) * (charge.spreadMul or 1))

				ix.projectile.MuzzleFlash(gun, srcPos + dir * 2, dir, nbot:AmmoColor(this), nil, charge.flashScale)

				local def = {
					type = charge.chargedType,
					damage = this.damage * (charge.damageMul or 2.5),
					speed = (this.projSpeed or 2200) * (charge.speedMul or 1),
					scale = charge.scaleMul or 1.8,
					color = this.boltColor,
					status = this.status,
					onImpact = function(proj, tr)
						if (IsValid(nbot)) then
							nbot:DoWepImpactEffect(tr, DMG_ENERGYBEAM)
						end
					end
				}

				if (this.adaptiveAmmo != false) then
					def = nbot:ApplyAmmoKind(nbot:GetAmmoKind(), def, nbot:GetEnemy())
				end

				ix.nbProjectile.Fire(nbot, srcPos, dir, def)
			end

			wep.ammo = wep.ammo - 1
			nbot:EmitSound("weapons/gc/nr38_shot.wav", 100, math.random(90, 110), 0.75, CHAN_WEAPON)
		end
	}
end

ENT.randomIdleAnimations = {
	"gesture_adjust0",
	"gesture_adjust1",
	"gesture_cold",
	"gesture_hot",
	"gesture_pistolcheck",
	"gesture_waiting",
	"gesture_looking"
}

ENT.startArmor = 200
ENT.startShield = 25
ENT.shieldRegen = true

if (SERVER) then
	local function DarverBolt(this, nbot, wep, target, opts)
		local srcPos = nbot:GetMuzzleOf(wep)
		local dir = nbot:ApplyAimSpread(target - srcPos, this.spread)

		ix.projectile.MuzzleFlash(wep, srcPos + dir * 2, dir, nbot:AmmoColor(this))

		nbot:EmitSound(this.fireSound, this.fireLevel or 100, math.random(94, 106), 0.8, CHAN_WEAPON)

		local def = {
			damage = this.damage,
			speed = this.projSpeed,
			color = this.boltColor,
			status = this.status,
			onImpact = function(proj, tr)
				if (IsValid(nbot)) then
					nbot:DoWepImpactEffect(tr, DMG_ENERGYBEAM)
				end
			end
		}

		for k, v in pairs(opts or {}) do
			def[k] = v
		end

		if (this.adaptiveAmmo != false) then
			def = nbot:ApplyAmmoKind(nbot:GetAmmoKind(), def, nbot:GetEnemy())
		end

		ix.nbProjectile.Fire(nbot, srcPos, dir, def)
	end

	local function DarverHitscan(this, nbot, wep, target)
		local srcPos = nbot:GetMuzzleOf(wep)
		local dir = nbot:ApplyAimSpread(target - srcPos, this.spread)
		local shot = {damage = this.damage, color = this.boltColor}
		local kind

		if (this.adaptiveAmmo != false) then
			kind = nbot:GetAmmoKind()
			shot = nbot:ApplyAmmoKind(kind, shot, nbot:GetEnemy())
		end

		ix.projectile.MuzzleFlash(wep, srcPos + dir * 2, dir, nbot:AmmoColor(this))
		nbot:EmitSound(this.fireSound, this.fireLevel or 100, math.random(94, 106), 0.8, CHAN_WEAPON)
		nbot:HitscanShot(wep, this, srcPos, dir, shot.damage, kind)
	end

	local function DarverScatter(this, nbot, wep, target)
		local srcPos = nbot:GetMuzzleOf(wep)
		local baseDir = (target - srcPos):GetNormalized()
		local shot = {damage = this.damage, color = this.boltColor}
		local kind

		if (this.adaptiveAmmo != false) then
			kind = nbot:GetAmmoKind()
			shot = nbot:ApplyAmmoKind(kind, shot, nbot:GetEnemy())
		end

		ix.projectile.MuzzleFlash(wep, srcPos + baseDir * 2, baseDir, nbot:AmmoColor(this), nil, this.flashScale)
		nbot:EmitSound(this.fireSound, this.fireLevel or 100, math.random(94, 106), 0.9, CHAN_WEAPON)

		local acc = nbot.accuracyMul or 1
		local pitch = (this.spreadPitch or 3.15) * acc
		local yaw = (this.spreadYaw or 7.16) * acc

		for _ = 1, (this.pellets or 8) do
			local ang = baseDir:Angle()
			ang:RotateAroundAxis(ang:Right(), math.Rand(-pitch, pitch))
			ang:RotateAroundAxis(ang:Up(), math.Rand(-yaw, yaw))

			ix.nbProjectile.Fire(nbot, srcPos, ang:Forward(), {
				damage = shot.damage,
				speed = this.projSpeed or 2400,
				color = shot.color,
				ammoKind = kind,
				onImpact = function(proj, tr)
					if (IsValid(nbot)) then
						nbot:DoWepImpactEffect(tr, DMG_ENERGYBEAM)
					end
				end
			})
		end
	end

	local function DarverReload(gesture)
		return function(this, nbot, wep)
			return nbot:PlayReload(wep, gesture, this)
		end
	end

	local function DarverCanShoot(this, nbot, wep)
		local bCanShoot = wep.ammo > 0 or wep.ammo == -1

		if (!bCanShoot and !nbot.bReloading and this.Reload) then
			this:Reload(nbot, wep)
		end

		return bCanShoot
	end

	NEXTBOT_STORED_WEAPONS["nb_wep_darver_marksman"] = {
		preferredRange = 850,
		effectiveRange = 1500,
		category = "primary",
		model = "models/weapons/star_wars_battlefront/reb_rifle.mdl",
		holdType = "ar2",
		fireSound = "everfall/weapons/republic/dc-15a heavy.wav",
		boltColor = Color(255, 96, 64),
		ammoKind = "standard",
		damage = 26,
		spread = 0.35,
		projSpeed = 3200,
		burstCount = 2,
		burstReset = 1.9,
		maxAmmo = 30,
		shotTime = 0.48,
		Reload = DarverReload("reload"),
		canShoot = DarverCanShoot,
		shootDelayCalc = function(this, nbot, wep) return nbot:BurstDelay(wep) end,
		shootFunc = function(this, nbot, wep, target) DarverBolt(this, nbot, wep, target) end
	}

	NEXTBOT_STORED_WEAPONS["nb_wep_darver_sniper"] = {
		preferredRange = 1400,
		effectiveRange = 2400,
		laser = true,
		category = "primary",
		model = "models/weapons/star_wars_battlefront/cis_sniper_rifle.mdl",
		holdType = "ar2",
		fireSound = "weapons/star_wars_battlefront/bh/a1_load_00117.wav",
		fireLevel = 120,
		boltColor = Color(255, 60, 40),
		tracer = "effect_astw2_swbf_laser_red_sniper",
		tracerVariants = {{"effect_astw2_swbf_laser_red_sniper", 0.85}, {"effect_astw2_swbf_laser_crimson_sniper", 0.15}},
		ammoKind = "standard",
		damage = 95,
		spread = 0.12,
		burstCount = 1,
		burstReset = 2.6,
		maxAmmo = 5,
		shotTime = 2.65,
		status = {id = "puncture", chance = 1},
		Reload = DarverReload("reload"),
		canShoot = DarverCanShoot,
		shootDelayCalc = function(this, nbot, wep) return nbot:BurstDelay(wep) end,
		shootFunc = function(this, nbot, wep, target) DarverHitscan(this, nbot, wep, target) end
	}

	NEXTBOT_STORED_WEAPONS["nb_wep_darver_sidearm"] = {
		preferredRange = 350,
		effectiveRange = 500,
		category = "secondary",
		model = "models/weapons/star_wars_battlefront/rep_pistol_old.mdl",
		holdType = "pistol",
		fireSound = "everfall/weapons/republic/dc-17 heavy.wav",
		boltColor = Color(255, 120, 70),
		ammoKind = "standard",
		ammoLoadable = {"standard"},
		damage = 14,
		spread = 1.5,
		projSpeed = 2200,
		burstCount = 3,
		burstReset = 1.1,
		maxAmmo = 24,
		shotTime = 0.2,
		Reload = DarverReload("reload"),
		canShoot = DarverCanShoot,
		shootDelayCalc = function(this, nbot, wep) return nbot:BurstDelay(wep) end,
		shootFunc = function(this, nbot, wep, target) DarverBolt(this, nbot, wep, target) end
	}

	NEXTBOT_STORED_WEAPONS["nb_wep_darver_conc"] = {
		preferredRange = 320,
		effectiveRange = 550,
		category = "primary",
		model = "models/weapons/star_wars_battlefront/mrc_conc_rifle.mdl",
		holdType = "shotgun",
		fireSound = "everfall/weapons/republic/dc-15s heavy.wav",
		boltColor = Color(255, 150, 60),
		ammoKind = "standard",
		damage = 9,
		spread = 1.6,
		projSpeed = 2000,
		burstCount = 14,
		burstMin = 7,
		burstReset = 2.2,
		maxAmmo = 120,
		shotTime = 0.09,
		Reload = DarverReload("reload"),
		canShoot = DarverCanShoot,
		shootDelayCalc = function(this, nbot, wep) return nbot:BurstDelay(wep) end,
		shootFunc = function(this, nbot, wep, target) DarverBolt(this, nbot, wep, target) end
	}

	NEXTBOT_STORED_WEAPONS["nb_wep_gybe3"] = {
		preferredRange = 360,
		effectiveRange = 700,
		category = "primary",
		model = "models/weapons/star_wars_battlefront/mrc_mersonn.mdl",
		holdType = "shotgun",
		fireSound = "weapons/gc/gybe3_shot.wav",
		fireLevel = 90,
		boltColor = Color(255, 70, 40),
		ammoKind = "standard",
		damage = 15,
		pellets = 8,
		spreadPitch = 3.15,
		spreadYaw = 7.16,
		flashScale = 1.6,
		projSpeed = 2400,
		burstCount = 1,
		burstReset = 2.4,
		shotTime = 1.42,
		maxAmmo = 5,
		reloadStartSound = "everfall/weapons/handling/reload_heavy/mag_eject/023d-00000073.mp3",
		reloadEndSound = "everfall/weapons/handling/reload_heavy/mag_load/0215-00001e9a.mp3",
		Reload = DarverReload("reload"),
		canShoot = DarverCanShoot,
		shootDelayCalc = function(this, nbot, wep) return nbot:BurstDelay(wep) end,
		shootFunc = function(this, nbot, wep, target) DarverScatter(this, nbot, wep, target) end
	}

	NEXTBOT_STORED_WEAPONS["nb_wep_darver_vibrosword"] = {
		gratuaSaber = true,
		saberStyle = "SS_MEDIUM",
		saberStamina = 14,
		saberReach = 96,
		trailElement = "b",
		trailAxis = "right",
		trailLength = 33,
		WElements = {
			b = {
				type = "Model",
				bone = "ValveBiped.Bip01_R_Hand",
				pos = Vector(5, 1.5, -9),
				angle = Angle(0, 80, 80),
				size = Vector(0.6, 0.6, 0.6)
			}
		},
		preferredRange = 90,
		effectiveRange = 160,
		category = "primary",
		model = "models/epangelmatikes/vsword/vsword.mdl",
		holdType = "knife",
		melee = true,
		damage = 0,
		maxAmmo = 0,
		burstCount = 1,
		shotTime = 1,
		canShoot = function() return false end,
		onEquip = function(this, nbot)
			local wep = nbot.equippedWeapon
			if (!IsValid(wep)) then return end

			local boneID = nbot:LookupBone("ValveBiped.Bip01_R_Hand")

			if (!boneID or boneID < 0) then
				ErrorNoHalt("[nbots] "..tostring(nbot).." has no right hand bone for nb_wep_darver_vibrosword\n")
				return
			end

			wep.bMerge = false
			wep:RemoveEffects(EF_BONEMERGE)
			wep:FollowBone(nbot, boneID)
			wep:SetLocalPos(Vector(5, -1.5, -9))
			wep:SetLocalAngles(Angle(0, 80, 80))
			wep:SetModelScale(0.6)
		end
	}

	NEXTBOT_STORED_WEAPONS["nb_wep_darver_carbine"] = {
		preferredRange = 450,
		effectiveRange = 900,
		category = "primary",
		model = "models/weapons/star_wars_battlefront/nym_rifle_carbine.mdl",
		holdType = "smg1",
		fireSound = "weapons/star_wars_battlefront/bh/a1_load_00130.wav",
		boltColor = Color(255, 110, 70),
		ammoKind = "standard",
		damage = 15,
		spread = 1.1,
		projSpeed = 2600,
		burstCount = 5,
		burstReset = 1.4,
		maxAmmo = 45,
		shotTime = 0.12,
		Reload = DarverReload("reload"),
		canShoot = DarverCanShoot,
		shootDelayCalc = function(this, nbot, wep) return nbot:BurstDelay(wep) end,
		shootFunc = function(this, nbot, wep, target) DarverBolt(this, nbot, wep, target) end
	}
end

ENT.unitClasses = {
	["duel"] = {
		rankOrder = 1,
		startHealth = 250,
		startArmor = 200,
		equipInventory = {primary = "nb_wep_dualblasters"},
		noEquipOnSpawn = true,
		moveSpeed = 75,
		moveSpeedMultiplier = 2,
		chatNamePrefix = "Duelist",
		advanceChance = 0.8,
		chargedShotChance = 0.7,
		rocketChance = 0.9,
		flameChance = 0.7,
		shockChance = 0.6,
		tacticWeights = {push = 1.5, flank = 1.3, fakeRetreat = 1.3, retreat = 0.5, ambush = 0.4}
	},
	["grunt"] = {
		spacePreferences = {unknown = 0, open = 0, room = 0, corridor = 0, roofedOpen = 0},
		rankOrder = 1,
		startHealth = 230,
		startArmor = 180,
		equipInventory = {primary = "nb_wep_darver_carbine"},
		moveSpeed = 80,
		moveSpeedMultiplier = 2,
		chatNamePrefix = "Trooper",
		advanceChance = 0.6,
		shockChance = 1,
		proficiency = NEXTBOT_PROFICIENCY_AVERAGE,
		tacticWeights = {}
	},
	["blade"] = {
		spacePreferences = {open = -2},
		rankOrder = 2,
		startHealth = 300,
		startArmor = 220,
		equipInventory = {primary = "nb_wep_darver_vibrosword"},
		moveSpeed = 95,
		moveSpeedMultiplier = 2.4,
		chatNamePrefix = "Blade",
		advanceChance = 1,
		proficiency = NEXTBOT_PROFICIENCY_HIGH,
		meleeOnly = true,
		saberStyle = "SS_MEDIUM",
		meleeChance = 1,
		meleeEngageRange = 600,
		meleeReach = 110,
		meleeTacticCooldown = 0.5,
		meleeOnReach = "sword_t2b",
		meleeComboLights = {"sword_tl2br", "sword_r2l", "sword_bl2tr", "sword_br2tl"},
		meleeComboHeavy = {"sword_l2r", "sword_tr2bl", "sword_t2b"},
		leapChance = 0,
		mobility = false,
		guard = true,
		guardHoldTime = 0.35
	},
	["marksman"] = {
		rankOrder = 2,
		startHealth = 200,
		startArmor = 150,
		equipInventory = {primary = "nb_wep_darver_marksman"},
		moveSpeed = 75,
		moveSpeedMultiplier = 1.9,
		chatNamePrefix = "Marksman",
		advanceChance = 0.3,
		meleeChance = 0.6,
		proficiency = NEXTBOT_PROFICIENCY_HIGH,
		aimErrorMul = 0.4,
		tacticWeights = {suppress = 0.35, ambush = 1.7, takeCover = 1.3, flank = 0.6, push = 0.15}
	},
	["sniper"] = {
		spacePreferences = {open = 2, roofedOpen = 2, corridor = -1},
		rankOrder = 3,
		startHealth = 170,
		startArmor = 120,
		equipInventory = {primary = "nb_wep_darver_sniper", secondary = "nb_wep_darver_sidearm"},
		moveSpeed = 70,
		moveSpeedMultiplier = 1.8,
		chatNamePrefix = "Sniper",
		advanceChance = 0.05,
		meleeChance = 0.5,
		proficiency = NEXTBOT_PROFICIENCY_HIGH,
		aimErrorMul = 0.3,
		isSniper = true,
		sniperStandoff = 1400,
		sniperPistolRange = 600,
		tacticWeights = {
			sniperPost = 1.8,
			ambush = 0.8,
			takeCover = 1.4,
			retreat = 1.5,
			suppress = 0.4,
			flank = 0.1,
			push = 0.05
		}
	},
	["heavy"] = {
		rankOrder = 3,
		startHealth = 420,
		startArmor = 380,
		startShield = 60,
		equipInventory = {primary = "nb_wep_darver_conc"},
		moveSpeed = 62,
		moveSpeedMultiplier = 1.6,
		chatNamePrefix = "Heavy",
		advanceChance = 0.5,
		droneClass = "nb_drone",
		droneChance = 0.5,
		mortarChance = 1,
		flameChance = 0.8,
		canSwitchAmmo = false,
		proficiency = NEXTBOT_PROFICIENCY_LOW,
		accuracyMul = 0.45,
		aimErrorMul = 0.5,
		runAllowed = false,
		grenadeCount = 4,
		grenadeCooldown = 8,
		tacticWeights = {
			suppress = 2.0,
			grenade = 1.6,
			push = 1.2,
			takeCover = 0.7,
			retreat = 0.3,
			ambush = 0.2,
			flank = 0.3
		}
	},
	["medic"] = {
		spacePreferences = {open = -4, room = 2},
		rankOrder = 2,
		startHealth = 210,
		startArmor = 160,
		equipInventory = {primary = "nb_wep_gybe3"},
		moveSpeed = 85,
		moveSpeedMultiplier = 2.1,
		chatNamePrefix = "Medic",
		advanceChance = 0.15,
		healGesture = "gesture_item_give",
		droneClass = "nb_drone_medic",
		droneChance = 1,
		meleeChance = 0.4,
		coverAllyChance = 0.9,
		isMedic = true,
		healCharges = 5,
		grenadeCount = 1,
		tacticWeights = {
			healAlly = 2.0,
			coverAlly = 2.4,
			takeCover = 1.4,
			suppress = 0.5,
			flank = 0.2,
			push = 0.1,
			ambush = 0.3
		}
	}
}

ENT.meleeAttacks = {
	default = {hit = "trace", statuses = {"stun", "impact"}},
	kick = {
		gesture = "wos_bs_shared_kick",
		lunge = 110,
		sound = "val/eldenring/malenia/step_heavy.mp3",
		victimSound = "roach/ds1/main/kill-kick.wav.mp3",
		windupFrac = 0.25,
		force = 500,
		knockbackVel = 350,
		hit = "cone",
		statuses = {"stun", "impact"}
	}
}

ENT.meleeOnReach = "kick"

ENT.meleeSwingSounds = {
	"roach/er/asn/c106006000_1.mp3",
	"roach/er/asn/c106006000_2.mp3",
	"roach/er/asn/c106006000_3.mp3"
}

ENT.meleeHitSounds = {
	"roach/ds1/main/damage1.wav.mp3",
	"roach/ds1/main/damage2.wav.mp3",
	"roach/ds1/main/damage3.wav.mp3"
}

local BLADE_CYAN = Color(150, 225, 255)

for name, moveID in pairs({
	sword_tl2br = "LS_A_TL2BR",
	sword_l2r = "LS_A_L2R",
	sword_bl2tr = "LS_A_BL2TR",
	sword_br2tl = "LS_A_BR2TL",
	sword_r2l = "LS_A_R2L",
	sword_tr2bl = "LS_A_TR2BL",
	sword_t2b = "LS_A_T2B"
}) do
	ENT.meleeAttacks[name] = {
		saberMove = moveID,
		damage = 24,
		damageType = DMG_SLASH,
		range = 96,
		cooldown = 0.05,
		trailColor = BLADE_CYAN
	}
end

ENT.meleeAttacks.contact_push = {
	gesture = "melee_1h_right",
	speed = 1,
	cycle = 0.25,
	windup = 0.15,
	cooldown = 1.25,
	range = 60,
	hit = "target",
	damage = 5,
	knockback = false,
	viewpunch = Angle(15, 0, 0),
	victimSound = "val/eldenring/malenia/step12.mp3",
	onHit = function(this, target)
		local pushDir = (target:GetPos() - this:GetPos()):GetNormalized()
		pushDir.z = 0
		target:SetVelocity(pushDir * 1200 + Vector(0, 0, -300))
	end
}

ENT.flinchGestures = {
	"flinch_01",
	"flinch_02",
	"flinch_back_01",
	"flinch_head_01",
	"flinch_head_02",
	"flinch_shoulder_l",
	"flinch_shoulder_r",
	"flinch_stomach_01",
	"flinch_stomach_02",
	"flinch_phys_01",
	"flinch_phys_02"
}

ENT.shootGestures = {
	normal = ACT_HL2MP_GESTURE_RANGE_ATTACK,
	ar2 = ACT_HL2MP_GESTURE_RANGE_ATTACK_AR2,
	shotgun = ACT_HL2MP_GESTURE_RANGE_ATTACK_SHOTGUN,
	smg1 = ACT_HL2MP_GESTURE_RANGE_ATTACK_SMG1,
	duel = ACT_HL2MP_GESTURE_RANGE_ATTACK_DUEL
}

ENT.unitClassBase = true
ENT.bDebug = false

ENT.barks = {
	contact  = {"darverboys/enemyspotted1.wav", "darverboys/enemyspotted2.wav", "darverboys/enemyspotted3.wav"},
	reload   = {"darverboys/reload1.wav", "darverboys/reload2.wav", "darverboys/reload3.wav"},
	flank    = {"darverboys/flank1.wav", "darverboys/flank2.wav", "darverboys/flank3.wav"},
	suppress = {"darverboys/suppress1.wav", "darverboys/suppress2.wav", "darverboys/suppress3.wav"},
	cover    = {"darverboys/cover1.wav", "darverboys/cover2.wav", "darverboys/cover3.wav"},
	search   = {"darverboys/search1.wav", "darverboys/search2.wav"},
	grenade  = {"darverboys/grenade1.wav", "darverboys/grenade2.wav"},
	danger   = {"darverboys/danger.wav"}
}

ENT.ppChangeFactor = 15 * (66.666668156783 / (1 / engine.TickInterval()))
ENT.ppChangeLimit = 45

function ENT:PreInit()
	self.states = self:SetupStates()
end

function ENT:PostInit()
	local class = self.forceUnitClass
	local classTbl = class and self.unitClasses[class]

	if (!classTbl) then
		classTbl, class = table.Random(self.unitClasses)
	end

	self:SelectClass(class)

	self.states = classTbl.states or self:SetupStates()

	self:Transition(self.states.idle and "idle" or next(self.states))

	self.loco:SetMaxYawRate(180)

	self:SetLocoActivity("idle")

	self:SetCollisionBounds(Vector(-16, -16, 0), Vector(16, 16, 72))

end

ENT.nextPush = 0
function ENT:OnCustomContact(ent)
	if (self.meleeOnly) then return end

	if (ent:IsPlayer() and !self:IsAlliesWith(ent) and !self:GetEnemy() and CurTime() > self.nextPush) then
		if (self:CanMelee(ent, "contact_push") and self:MeleeAttack("contact_push", ent)) then
			self.nextPush = CurTime() + 1.25
		end
	end
end

function ENT:OnEnterIdle(unequipped)
	if (self.meleeOnly) then return end

	if (unequipped) then
		self:AddToBehaviourUpdate(function()
			self:DoGesture("draw_dual", true)
		end)
	end
end

function ENT:OnEnterCombat(target)
	if (self.meleeOnly) then return end

	self:AddToBehaviourUpdate(function()
		self:DoGesture("draw_dual", true)
	end)
end

list.Set("NPC", "nb_darver_boy", {
	Name = "Darver Boy",
	Class = "nb_darver_boy",
	Category = "[GC] Darver Boys"
})
