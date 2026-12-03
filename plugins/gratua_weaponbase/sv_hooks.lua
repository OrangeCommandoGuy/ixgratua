local PLUGIN = PLUGIN

local IFRAME_DURATION = 0.45

local function ApplyFleshMul(target, dmginfo)
	if (!ix.gcammo or !ix.gcammo.LayerMul) then return end

	local damage = dmginfo:GetDamage()
	if (damage <= 0) then return end

	local mul = ix.gcammo.LayerMul(ix.gcammo.KindFromDamage(dmginfo, target), "flesh")
	if (mul == 1) then return end

	dmginfo:SetDamage(damage * mul)
end

function PLUGIN:CalculatePlayerDamage(client, dmginfo)
	ApplyFleshMul(client, dmginfo)
end

function PLUGIN:EntityTakeDamage(target, damageInfo)
	if (!target:IsPlayer()) then
		if (target:IsNPC() or target:IsNextBot()) then
			ApplyFleshMul(target, damageInfo)
		end

		return
	end

	if (isvector(target.ixDodge) and target.ixDodgeStart
		and (CurTime() - target.ixDodgeStart) <= IFRAME_DURATION
		and !damageInfo:IsFallDamage()) then
		return true
	end

	if (damageInfo:IsFallDamage() and target.ixMeleeSlamGrace
		and CurTime() < target.ixMeleeSlamGrace) then
		return true
	end

	local weapon = target:GetActiveWeapon()

	if (IsValid(weapon) and weapon.gratuaSaber) then
		if (weapon:ResolveSaberGuard(damageInfo)) then
			return true
		end

		return
	end

	if (ix.melee and ix.melee.ResolveGuard and ix.melee.ResolveGuard(target, damageInfo)) then
		return true
	end
end

function PLUGIN:CanApplyStatusEffect(target)
	if (ix.melee and ix.melee.IsGuardImmune and ix.melee.IsGuardImmune(target)) then
		return false
	end
end

function PLUGIN:PlayerButtonDown(client, button)
	if (ix.melee and ix.melee.GuardKey) then
		ix.melee.GuardKey(client, button, true)
	end
end

function PLUGIN:PlayerButtonUp(client, button)
	if (ix.melee and ix.melee.GuardKey) then
		ix.melee.GuardKey(client, button, false)
	end
end

function PLUGIN:Think()
	if (ix.melee and ix.melee.PostureThink) then
		ix.melee.PostureThink()
	end

	if (ix.wepStatus and ix.wepStatus.ChargeThink) then
		ix.wepStatus.ChargeThink()
	end

	if (ix.suppress and ix.suppress.Think) then
		ix.suppress.Think()
	end

	ix.wepItems.HomingLockThink()
end

local LOCK_INTERVAL = 0.05

function ix.wepItems.HomingLockThink()
	if (!ix.homing or (ix.wepItems.nextLockTick or 0) > CurTime()) then return end

	ix.wepItems.nextLockTick = CurTime() + LOCK_INTERVAL

	for _, client in ipairs(player.GetAll()) do
		local wep = client:GetActiveWeapon()
		local homing = IsValid(wep) and wep.projectile and !wep.beam
			and ix.projectile.Resolve(wep.projectile, wep.projectileOverrides).homing

		if (homing and client:Alive()) then
			ix.homing.Tick(client, homing)
		elseif (client.ixHomingLock) then
			client.ixHomingLock = nil
		end
	end
end

function PLUGIN:PlayerDeath(client)
	for _, swep in ipairs(client:GetWeapons()) do
		if (swep.ixItem and swep.ixItem.isGCWeapon) then
			ix.wepItems.PersistSWEP(swep)
		end
	end
end

local function ChargeStatus(target, damage, amount)
	if (amount <= 0) then return end

	local inflictor = damage:GetInflictor()
	local weapon = ix.wepStatus.ResolveWeapon(damage:GetWeapon(), inflictor)

	if (!weapon) then return end

	ix.wepStatus.Apply(target, damage:GetAttacker(), weapon, amount,
		(IsValid(inflictor) and inflictor.ammoKind) or weapon.ixPoppedKind)
end

function PLUGIN:GratuaNextbotArmorHit(target, absorbed, damage)
	if (!ix.wepStatus) then return end

	ChargeStatus(target, damage, ix.wepStatus.Soak(target, absorbed, damage:GetDamage()))
end

function PLUGIN:PostEntityTakeDamage(target, damage, took)
	if (!ix.wepStatus) then return end

	local soaked = ix.wepStatus.TakeSoaked(target)

	if (!took and soaked <= 0) then return end

	ChargeStatus(target, damage, damage:GetDamage() + soaked)
end

PLUGIN.drawGestures = {
	pistol = "draw_pistol",
	revolver = "draw_pistol",
	ar2 = "draw_rifle",
	smg = "draw_rifle",
	rifle = "draw_rifle",
	shotgun = "draw_rifle",
	crossbow = "draw_rifle",
	slam = "draw_rifle",
	rpg = "draw_rpg",
	physgun = "draw_physgun",
	melee = "draw_melee",
	knife = "draw_melee",
	fist = "draw_melee",
	grenade = "draw_melee",
	melee2 = "draw_melee2",
	duel = "draw_dual",
	normal = "draw_rifle"
}

PLUGIN.drawGestureCooldown = 0.7
PLUGIN.drawGestureSpawnGrace = 2
PLUGIN.drawGestureSlot = GESTURE_SLOT_GRENADE

function PLUGIN:DrawGestureFor(client, weapon)
	if (weapon.gratuaSaber) then return end

	local holdType = weapon.HoldType or (weapon.GetHoldType and weapon:GetHoldType())
	local name = self.drawGestures[holdType or ""] or self.drawGestures.normal

	if (!name or client:LookupSequence(name) <= 0) then return end

	return name
end

function PLUGIN:PlayerWeaponChanged(client, weapon)
	if (!IsValid(client) or !client:IsPlayer() or !client:Alive()) then return end
	if (!IsValid(weapon) or client:InVehicle()) then return end
	if ((client.ixNextDrawGesture or 0) > CurTime()) then return end

	local gesture = self:DrawGestureFor(client, weapon)
	if (!gesture) then return end

	client.ixNextDrawGesture = CurTime() + self.drawGestureCooldown

	if (client.PlayGestureAnimationEx) then
		client:PlayGestureAnimationEx(gesture, true, self.drawGestureSlot, 1)
	end
end

function PLUGIN:PlayerSpawn(client)
	client.ixNextDrawGesture = CurTime() + self.drawGestureSpawnGrace
end
