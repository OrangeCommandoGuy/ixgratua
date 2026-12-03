ix.nbProjectile = ix.nbProjectile or {}

function ix.nbProjectile.Fire(attacker, origin, dir, opts)
	opts = opts or {}
	if (!ix.projectile) then return end

	local color = opts.color
	if (color and !isvector(color)) then
		color = Vector(color.r, color.g, color.b)
	end

	local def = {
		fxStyle = opts.fxStyle or "bolt",
		damage = opts.damage,
		speed = opts.speed,
		life = opts.life,
		gravity = opts.gravity,
		spawnForward = opts.spawnForward,
		damageType = opts.damageType,
		knockback = opts.knockback,
		color = color,
		impactParticle = opts.impactEffect or opts.impactParticle,
		impactSound = opts.impactSound,
		onImpact = function(projectile, tr)
			if (IsValid(attacker) and attacker.IsShotTarget and attacker:IsShotTarget(tr.Entity)) then
				attacker:ReportShotLanded(tr.Entity)
			end

			if (opts.onImpact) then
				opts.onImpact(projectile, tr)
			end
		end,
		bounces = opts.bounces,
		ricochets = opts.ricochets,
		pierces = opts.pierces,
		chain = opts.chain,
		aoe = opts.aoe,
		status = opts.status,
		split = opts.split,
		homing = opts.homing,
		scale = opts.scale,
		ammoKind = opts.ammoKind
	}

	if (opts.type) then
		return ix.projectile.Fire(attacker, origin, dir, opts.type, def)
	end

	return ix.projectile.Fire(attacker, origin, dir, def)
end
