local C = {
	red    = Vector(255, 70, 40),
	blue   = Vector(70, 150, 255),
	green  = Vector(120, 255, 160),
	amber  = Vector(255, 200, 70),
	violet = Vector(200, 120, 255),
	cyan   = Vector(120, 220, 255),
	pink   = Vector(255, 120, 200)
}

ix.projectile.Register("blaster", {
	speed = 2400,
	damage = 15,
	life = 3,
	color = C.red,
	fxStyle = "bolt",
	knockback = 70,
	damageType = DMG_ENERGYBEAM,
	impactParticle = "astw2_swbf_blaster_bolt_impact"
})

ix.projectile.Register("blaster_blue", {base = "blaster", color = C.blue})
ix.projectile.Register("blaster_green", {base = "blaster", color = C.green})
ix.projectile.Register("blaster_violet", {base = "blaster", color = C.violet})

ix.projectile.Register("rocket", {
	speed = 1500,
	damage = 25,
	life = 6,
	fxStyle = "rocket",
	trail = true,
	color = C.amber,
	model = "models/weapons/star_wars_battlefront/com_weap_missile.mdl",
	aoe = {
		radius = 260,
		damage = 80,
		falloff = true,
		knockback = 380,
		knockbackProps = 14000,
		shake = 12,
		explosionFX = "astw2_swbf_explosion_imp_rocket",
		explosionSound = "weapons/star_wars_battlefront/common/exp_ord_rocket_large01.wav",
		ringColor = Color(255, 140, 60)
	}
})

ix.projectile.Register("mortar", {
	speed = 1500,
	gravity = 700,
	damage = 8,
	life = 8,
	fxStyle = "orb",
	color = C.amber,
	trail = true,
	aoe = {
		telegraph = 0.9,
		radius = 220,
		damage = 60,
		knockback = 320,
		knockbackProps = 9000,
		shake = 8,
		explosionFX = "astw2_swbf_explosion_thermal_detonator",
		ringColor = Color(255, 160, 60)
	}
})

ix.projectile.Register("bouncer", {
	speed = 1600,
	damage = 18,
	life = 5,
	bounces = 4,
	bounceVelMul = 0.88,
	color = C.green,
	fxStyle = "orb",
	knockback = 90
})

ix.projectile.Register("ricochet", {
	speed = 2800,
	damage = 14,
	life = 4,
	ricochets = 3,
	color = C.amber,
	fxStyle = "bolt"
})

ix.projectile.Register("piercer", {
	speed = 3200,
	damage = 20,
	life = 3,
	pierces = 3,
	color = C.violet,
	fxStyle = "bolt"
})

ix.projectile.Register("chain_lightning", {
	speed = 2800,
	damage = 16,
	life = 3,
	color = C.cyan,
	fxStyle = "arc",
	chain = {
		jumps = 4,
		radius = 360,
		falloff = 0.75,
		arcColor = Color(140, 210, 255),
		status = {id = "shock", chance = 1}
	}
})

ix.projectile.Register("splitter", {
	speed = 2000,
	damage = 10,
	life = 3,
	color = C.pink,
	fxStyle = "orb",
	split = {
		count = 6,
		spreadDeg = 26,
		type = "blaster",
		onExpire = true
	}
})

ix.projectile.Register("incendiary", {
	speed = 2200,
	damage = 12,
	life = 3,
	color = Vector(255, 120, 40),
	fxStyle = "bolt",
	status = {id = "fire", chance = 1},
	aoe = {
		radius = 130,
		damage = 6,
		status = {id = "fire", chance = 1},
		ringColor = Color(255, 120, 40)
	}
})

ix.projectile.Register("homing", {
	speed = 1800,
	damage = 22,
	life = 6,
	fxStyle = "bolt",
	trail = true,
	color = C.red,
	model = "models/weapons/star_wars_battlefront/com_weap_missile.mdl",
	homing = {turnRate = 6, radius = 2200},
	aoe = {
		radius = 200,
		damage = 50,
		knockback = 300,
		shake = 8,
		explosionFX = "astw2_flashbang_explosion"
	}
})

ix.projectile.Register("flak", {
	speed = 2000,
	damage = 6,
	life = 4,
	color = Vector(255, 200, 90),
	fxStyle = "orb",
	trail = true,
	aoe = {
		radius = 200,
		damage = 28,
		falloff = true,
		knockback = 200,
		shake = 6,
		ringColor = Color(255, 200, 90)
	}
})

ix.projectile.Register("grenade", {
	speed = 1100,
	gravity = 800,
	damage = 5,
	life = 3,
	bounces = 3,
	bounceVelMul = 0.6,
	color = Vector(120, 220, 120),
	fxStyle = "orb",
	aoeOnExpire = true,
	aoe = {
		radius = 220,
		damage = 70,
		knockback = 360,
		knockbackProps = 10000,
		shake = 9,
		explosionFX = "astw2_swbf_explosion_thermal_detonator",
		ringColor = Color(120, 220, 120)
	}
})

ix.projectile.Register("cluster", {
	speed = 1600,
	gravity = 500,
	damage = 8,
	life = 4,
	fxStyle = "orb",
	color = Vector(255, 150, 80),
	trail = true,
	split = {count = 5, spreadDeg = 40, type = "flak"},
	aoe = {
		radius = 160,
		damage = 30,
		knockback = 220,
		ringColor = Color(255, 150, 80)
	}
})

ix.projectile.Register("railgun", {
	speed = 6000,
	damage = 40,
	life = 2,
	pierces = 6,
	scale = 1.4,
	color = Vector(120, 200, 255),
	fxStyle = "bolt"
})

ix.projectile.Register("frost", {
	speed = 2200,
	damage = 10,
	life = 3,
	color = Vector(150, 230, 255),
	fxStyle = "bolt",
	status = {id = "frozen", chance = 1},
	aoe = {
		radius = 140,
		damage = 6,
		status = {id = "frozen", chance = 0.5},
		ringColor = Color(150, 230, 255)
	}
})

ix.projectile.Register("poison", {
	speed = 2000,
	damage = 8,
	life = 3,
	color = Vector(140, 220, 90),
	fxStyle = "bolt",
	status = {id = "poison", chance = 1}
})

ix.projectile.Register("singularity", {
	speed = 1400,
	damage = 10,
	life = 5,
	color = Vector(180, 120, 255),
	fxStyle = "orb",
	trail = true,
	aoe = {
		radius = 360,
		damage = 30,
		knockback = -700,
		falloff = false,
		shake = 6,
		ringColor = Color(180, 120, 255)
	}
})

ix.projectile.Register("seeker", {
	base = "blaster",
	color = Vector(120, 255, 200),
	fxStyle = "bolt",
	homing = {turnRate = 9, radius = 2600}
})

ix.projectile.Register("scatter", {
	speed = 1800,
	damage = 8,
	life = 2,
	color = Vector(255, 180, 120),
	fxStyle = "orb",
	split = {count = 8, spreadDeg = 30, type = "blaster"}
})

ix.projectile.Register("flame", {
	speed = 1500,
	damage = 6,
	life = 1.2,
	gravity = 120,
	color = Vector(255, 120, 40),
	fxStyle = "orb",
	status = {id = "fire", chance = 1},
	aoe = {
		radius = 90,
		damage = 4,
		status = {id = "fire", chance = 1},
		ring = false
	}
})

ix.projectile.Register("mine", {
	speed = 900,
	gravity = 800,
	damage = 0,
	life = 60,
	color = Vector(255, 80, 60),
	fxStyle = "orb",
	proximity = {radius = 170, armTime = 0.8},
	deployLife = 60,
	aoe = {
		radius = 240,
		damage = 80,
		knockback = 420,
		knockbackProps = 12000,
		shake = 10,
		explosionFX = "astw2_swbf_explosion_thermal_detonator",
		ringColor = Color(255, 80, 60)
	}
})

ix.projectile.Register("sticky", {
	speed = 1500,
	gravity = 250,
	damage = 6,
	life = 30,
	color = Vector(120, 255, 120),
	fxStyle = "orb",
	sticky = {fuse = 1.6},
	deployLife = 30,
	aoe = {
		radius = 220,
		damage = 75,
		knockback = 380,
		knockbackProps = 11000,
		shake = 9,
		explosionFX = "astw2_swbf_explosion_thermal_detonator",
		ringColor = Color(120, 255, 120)
	}
})

ix.projectile.Register("boomerang", {
	speed = 1700,
	damage = 16,
	life = 4,
	color = Vector(255, 230, 120),
	fxStyle = "orb",
	trail = true,
	returning = {outTime = 1.2, damageThrower = true}
})

ix.projectile.Register("orbital_strike", {
	speed = 2200,
	damage = 4,
	life = 4,
	color = Vector(255, 160, 60),
	fxStyle = "bolt",
	orbital = {
		telegraph = 1.1,
		radius = 240,
		damage = 95,
		height = 1500,
		model = "models/weapons/star_wars_battlefront/com_weap_missile.mdl"
	}
})
