ix.gcammo = ix.gcammo or {}
ix.gcammo.types = ix.gcammo.types or {}

ix.gcammo.LAYERS = {"shield", "armor", "flesh"}

function ix.gcammo.Register(id, def)
	def.id = id
	def.damageMul = def.damageMul or 1
	def.shieldMul = def.shieldMul or 1
	def.armorMul = def.armorMul or 1
	def.fleshMul = def.fleshMul or 1

	ix.gcammo.types[id] = def
end

local LAYER_KEY = {shield = "shieldMul", armor = "armorMul", flesh = "fleshMul"}

function ix.gcammo.LayerMul(kind, layer)
	local key = LAYER_KEY[layer]
	if (!key or !kind) then return 1 end

	local def = ix.gcammo.types[kind]

	return (def and def[key]) or 1
end

local MARK_WINDOW = 0.15

function ix.gcammo.Mark(target, kind)
	if (!IsValid(target) or !kind) then return end

	target.ixAmmoKind = kind
	target.ixAmmoKindTime = CurTime()
end

function ix.gcammo.KindFromDamage(dmginfo, target)
	if (IsValid(target) and target.ixAmmoKind
		and (CurTime() - (target.ixAmmoKindTime or 0)) < MARK_WINDOW) then
		return target.ixAmmoKind
	end

	local inflictor = dmginfo:GetInflictor()

	if (IsValid(inflictor) and inflictor.ammoKind) then return inflictor.ammoKind end

	local weapon = dmginfo:GetWeapon()

	if (IsValid(weapon) and weapon.ixPoppedKind) then return weapon.ixPoppedKind end

	return nil
end

function ix.gcammo.SoakLayer(pool, baseDamage, mul)
	if (mul <= 0 or pool <= 0 or baseDamage <= 0) then
		return 0, baseDamage, false
	end

	local scaled = baseDamage * mul
	local absorbed = math.min(pool, scaled)

	return absorbed, (scaled - absorbed) / mul, absorbed >= pool
end

function ix.gcammo.Get(id)
	return ix.gcammo.types[id] or ix.gcammo.types["standard"]
end

local FALLBACK = Color(214, 58, 40)

function ix.gcammo.KindColor(id)
	local bolt = ix.gcammo.Get(id).boltColor

	if (bolt) then
		return Color(bolt.x, bolt.y, bolt.z)
	end

	return FALLBACK
end

ix.gcammo.Register("standard", {
	phrase = "wcAmmoStd",
	damageMul = 1,
	shieldMul = 1,
	armorMul = 0.7,
	fleshMul = 1
})

ix.gcammo.Register("ap", {
	phrase = "wcAmmoAP",
	damageMul = 1.2,
	shieldMul = 0.8,
	armorMul = 1.8,
	fleshMul = 0.7,
	status = "puncture",
	boltColor = Vector(255, 160, 60)
})

ix.gcammo.Register("ion", {
	phrase = "wcAmmoIon",
	damageMul = 0.75,
	shieldMul = 3,
	armorMul = 0.6,
	fleshMul = 0.7,
	synthMul = 2.25,
	status = "electricity",
	boltColor = Vector(70, 150, 255)
})
