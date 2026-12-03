ix.projectile = ix.projectile or {}
ix.projectile.types = ix.projectile.types or {}
ix.projectile.DefaultColor = Vector(255, 70, 40)

if (CLIENT) then
	ix.projectile.rings = ix.projectile.rings or {}

	local RING_UP = Vector(0, 0, 1)

	local function SnapRingGround(pos)
		local tr = util.TraceLine({
			start = pos + Vector(0, 0, 8),
			endpos = pos - Vector(0, 0, 320),
			mask = MASK_SOLID_BRUSHONLY
		})

		local n = (tr.Hit and tr.HitNormal) or RING_UP
		local ax = n:Cross(RING_UP)
		if (ax:LengthSqr() < 0.001) then
			ax = Vector(1, 0, 0)
		end
		ax:Normalize()

		return tr.Hit, (tr.Hit and tr.HitPos or pos) + n * 2, n, ax, n:Cross(ax):GetNormalized()
	end

	netstream.Hook("ixGcRing", function(pos, radius, duration, telegraph, color)
		radius = math.max(8, radius)
		duration = math.max(0.05, duration)
		color = ix.fx and ix.fx.SafeColor(color) or Color(color.r, color.g, color.b)

		local hasGround, ringPos, normal, ax, ay = SnapRingGround(pos)

		if (#ix.projectile.rings >= 24) then
			table.remove(ix.projectile.rings, 1)
		end

		ix.projectile.rings[#ix.projectile.rings + 1] = {
			origin = pos,
			radius = radius,
			duration = duration,
			telegraph = telegraph,
			color = color,
			born = CurTime(),
			hasGround = hasGround,
			ringPos = ringPos,
			normal = normal,
			ax = ax,
			ay = ay
		}

		if (!telegraph and ix.fx) then
			local from = hasGround and ringPos or pos

			ix.fx.Light(ix.fx.NextLightKey(), pos + normal * 6, color, radius * 3, 6, 0.14)

			ix.fx.Sparks(from, normal, ix.fx.Hot(color, 0.6), {
				count = math.Round(radius / 11),
				spread = 0.6,
				speedMin = 180,
				speedMax = 560,
				lifeMin = 0.12,
				lifeMax = 0.5,
				sizeMin = 2,
				sizeMax = 5,
				gravity = -560,
				drag = 45,
				collide = true,
				bounce = 0.25,
				stretch = true
			})
			ix.fx.Sparks(from, normal, color, {
				count = math.Round(radius / 26),
				spread = 1,
				speedMin = 30,
				speedMax = 140,
				lifeMin = 0.4,
				lifeMax = 1,
				sizeMin = 1.5,
				sizeMax = 3,
				gravity = -300,
				drag = 35,
				collide = true,
				bounce = 0.45
			})
		end
	end)

	ix.projectile.beams = ix.projectile.beams or {}

	local matGlow = Material("sprites/light_glow02_add")
	local matBody = Material("trails/laser")
	local white = Color(255, 255, 255)

	local BEAM_LIFE = 0.45
	local FLASH_END = 0.18
	local COLLAPSE_START = 0.55
	local TILE = 128
	local SCROLL = 6

	netstream.Hook("ixGcBeam", function(from, to, cv, width)
		local color = ix.fx and ix.fx.SafeColor(cv) or Color(cv.x, cv.y, cv.z)

		if (#ix.projectile.beams > 24) then
			table.remove(ix.projectile.beams, 1)
		end

		ix.projectile.beams[#ix.projectile.beams + 1] = {
			from = from,
			to = to,
			color = color,
			width = width > 0 and width or 9,
			length = from:Distance(to),
			born = CurTime(),
			seed = math.Rand(0, 100)
		}

		if (ix.fx) then
			local back = from - to
			if (back:LengthSqr() > 1) then
				back:Normalize()
			else
				back = vector_up
			end

			ix.fx.Sparks(to, back, color, {
				count = 10,
				spread = 0.9,
				speedMin = 120,
				speedMax = 360,
				lifeMin = 0.1,
				lifeMax = 0.35,
				sizeMin = 1.5,
				sizeMax = 3.5,
				gravity = -260,
				drag = 70,
				collide = true,
				bounce = 0.3,
				stretch = true
			})
			ix.fx.Light(ix.fx.NextLightKey(), from, color, 220, 4, 0.2)
			ix.fx.Light(ix.fx.NextLightKey(), to, color, 260, 5, BEAM_LIFE)
		end
	end)

	local function WidthEnvelope(t, seed)
		local w

		if (t < FLASH_END) then
			local f = t / FLASH_END
			w = ix.fx.OutCubic(math.min(1, f * 2.5)) * Lerp(f, 1.3, 1)
		elseif (t < COLLAPSE_START) then
			w = 1
		else
			local f = (t - COLLAPSE_START) / (1 - COLLAPSE_START)
			w = (1 - f) * (1 - f)
		end

		return w * (1 + math.sin(CurTime() * 46 + seed) * 0.06)
	end

	local function AlphaEnvelope(t)
		if (t < COLLAPSE_START) then return 1 end

		local f = (t - COLLAPSE_START) / (1 - COLLAPSE_START)
		return 1 - f * f
	end

	function ix.projectile.DrawBeams(bDepth, bSky)
		local beams = ix.projectile.beams
		if (bDepth or bSky or !beams or #beams == 0 or !ix.fx) then return end

		local now = CurTime()

		for i = #beams, 1, -1 do
			local b = beams[i]
			local t = (now - b.born) / BEAM_LIFE

			if (t >= 1) then
				table.remove(beams, i)
				continue
			end

			local wMul = WidthEnvelope(t, b.seed)
			local aMul = AlphaEnvelope(t)
			local width = b.width * wMul
			local col = b.color

			local tiles = math.max(1, b.length / TILE)
			local texStart = b.seed - now * SCROLL
			local texEnd = texStart + tiles

			ix.fx.PushAdd()
			render.SetMaterial(matGlow)
			render.DrawBeam(b.from, b.to, width * 3.2, 1, 0, ColorAlpha(col, 90 * aMul))

			render.SetMaterial(matBody)
			render.DrawBeam(b.from, b.to, width * 1.5, texStart, texEnd, ColorAlpha(col, 255 * aMul))
			render.DrawBeam(b.from, b.to, width * 0.45, 1, 0, ColorAlpha(white, 255 * aMul))

			if (t < COLLAPSE_START) then
				local dir = b.from - b.to
				if (dir:LengthSqr() > 1) then
					dir:Normalize()
				else
					dir = vector_up
				end

				ix.fx.Arc(b.to + dir * math.Rand(70, 200), b.to,
					ColorAlpha(col, 200 * aMul), width * 0.35, 4, 6 + width)
			end

			local muzzleBoost = t < FLASH_END and Lerp(t / FLASH_END, 1.6, 1) or 1
			ix.fx.Glow(b.from, (22 + b.width * 2) * wMul * muzzleBoost, ColorAlpha(col, 255 * aMul))
			ix.fx.Glow(b.from, (11 + b.width) * wMul * muzzleBoost, ColorAlpha(white, 220 * aMul))

			local pulse = 1 + math.sin(now * 30 + b.seed) * 0.12
			ix.fx.Glow(b.to, (30 + b.width * 2.4) * wMul * pulse, ColorAlpha(col, 255 * aMul))
			ix.fx.Glow(b.to, (15 + b.width) * wMul * pulse, ColorAlpha(white, 230 * aMul))
			ix.fx.PopAdd()
		end
	end

	local TAU = math.pi * 2
	local ringWhite = Color(255, 255, 255)

	local function RenderTelegraphRing(r, frac)
		local col, radius, pos = r.color, r.radius, r.ringPos
		local t = CurTime() - r.born
		local pulse = 0.6 + 0.4 * math.sin(t * 9)
		local fr = radius * frac

		if (r.hasGround) then
			if (fr > 4) then
				ix.fx.WorldRing(pos, fr, fr, ColorAlpha(col, 26 + 40 * frac))
			end
			ix.fx.WorldRing(pos, fr + 2, 8, ColorAlpha(col, 110 + 120 * frac))
			ix.fx.WorldRing(pos, radius, 7, ColorAlpha(col, math.min(255, 80 + 110 * pulse + 110 * frac)))
		end

		ix.fx.PushAdd()
		for i = 0, 4 do
			local a = (i / 5) * TAU + t * 1.3
			local p = pos + (r.ax * math.cos(a) + r.ay * math.sin(a)) * radius
			ix.fx.Glow(p, 20, ColorAlpha(col, 200 * pulse))
		end
		ix.fx.PopAdd()
	end

	local function RenderImpactRing(r, frac)
		local col, radius = r.color, r.radius
		local fade = (1 - ix.fx.Smooth(frac)) * math.min(1, frac / 0.05)
		local pop = ix.fx.OutCubic(frac)
		local hot = ix.fx.Hot(col, 0.6)
		local o = r.origin

		if (r.hasGround) then
			local shock = radius * (0.18 + 1.05 * pop)
			local edgeFade = 1 - frac
			local w = 24 * edgeFade + 6
			ix.fx.WorldRing(r.ringPos, shock, w, ColorAlpha(col, 230 * edgeFade))
			ix.fx.WorldRing(r.ringPos, shock, w * 0.5, ColorAlpha(ringWhite, 210 * edgeFade * edgeFade))
			ix.fx.WorldRing(r.ringPos, radius * 0.92, radius * 0.92, ColorAlpha(col, 34 * fade * fade))
		end

		ix.fx.PushAdd()
		local g = 0.45 + 0.55 * pop
		ix.fx.Glow(o, radius * 2.6 * g, ColorAlpha(col, 60 * fade))
		ix.fx.Glow(o, radius * 1.7 * g, ColorAlpha(col, 110 * fade))
		ix.fx.Glow(o, radius * 1.1 * g, ColorAlpha(hot, 150 * fade))
		ix.fx.Glow(o, radius * 0.6 * g, ColorAlpha(ringWhite, 200 * fade * fade))
		ix.fx.Glow(o, radius * 0.3, ColorAlpha(ringWhite, 255 * math.max(0, 1 - frac * 3)))

		if (r.hasGround) then
			for i = 1, 4 do
				local up = r.ringPos + r.normal * (i * radius * 0.3 * (0.4 + pop))
				ix.fx.Glow(up, radius * (0.6 - i * 0.1) * (0.6 + pop), ColorAlpha(col, 90 * fade * (1 - (i - 1) * 0.22)))
			end
		else
			local shock = radius * (0.18 + 1.05 * pop)
			local edgeFade = 1 - frac
			ix.fx.Glow(o, shock * 1.4, ColorAlpha(col, 120 * edgeFade * edgeFade))
			ix.fx.Glow(o, shock, ColorAlpha(ringWhite, 90 * edgeFade * edgeFade))
		end
		ix.fx.PopAdd()
	end

	function ix.projectile.DrawRings(bDepth, bSky)
		local rings = ix.projectile.rings
		if (bDepth or bSky or !rings or #rings == 0 or !ix.fx) then return end

		local now = CurTime()
		for i = #rings, 1, -1 do
			local r = rings[i]
			local frac = (now - r.born) / r.duration

			if (frac >= 1) then
				table.remove(rings, i)
				continue
			end

			frac = math.Clamp(frac, 0, 1)
			if (r.telegraph) then
				RenderTelegraphRing(r, frac)
			else
				RenderImpactRing(r, frac)
			end
		end
	end
end

function ix.projectile.Register(name, def)
	def.name = name
	ix.projectile.types[name] = def

	return def
end

function ix.projectile.Get(name)
	return name and ix.projectile.types[name]
end

function ix.projectile.TypeColor(defOrName, overrides)
	if (isvector(defOrName)) then return defOrName end
	if (IsColor(defOrName)) then return Vector(defOrName.r, defOrName.g, defOrName.b) end

	local color = ix.projectile.Resolve(defOrName, overrides).color

	if (color and !isvector(color)) then
		color = Vector(color.r, color.g, color.b)
	end

	return color or ix.projectile.DefaultColor
end

function ix.projectile.MuzzleFlash(ent, origin, normal, color, attachment, scale)
	if (!IsValid(ent)) then return end

	local ef = EffectData()
	ef:SetEntity(ent)
	ef:SetAttachment(attachment or 1)
	ef:SetOrigin(origin)
	ef:SetNormal(normal)
	ef:SetStart(ix.projectile.TypeColor(color))
	if (scale) then
		ef:SetScale(scale)
	end

	util.Effect("gc_mf_red", ef)
end

function ix.projectile.Resolve(defOrName, overrides)
	local def = {}

	if (isstring(defOrName)) then
		local preset = ix.projectile.types[defOrName]
		if (preset) then
			if (preset.base) then
				table.Merge(def, ix.projectile.Resolve(preset.base))
			end
			table.Merge(def, preset)
		end
	elseif (istable(defOrName)) then
		if (defOrName.base) then
			table.Merge(def, ix.projectile.Resolve(defOrName.base))
		end
		table.Merge(def, defOrName)
	end

	if (overrides) then
		table.Merge(def, overrides)
	end

	return def
end

function ix.projectile.CanDamage(ent)
	if (!IsValid(ent)) then return false end

	return ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot() or ent.isGratuaNextbot
		or ent:Health() > 0 or ent:GetClass() == "prop_physics"
end

function ix.projectile.AreAllies(attacker, ent)
	if (ent and ent.IsWorld and ent:IsWorld()) then return false end
	if (ix.nbLab and ix.nbLab.CanInteract and !ix.nbLab.CanInteract(attacker, ent)) then return true end
	if (!IsValid(attacker) or attacker == ent) then return attacker == ent end
	if (attacker.GetActiveWeapon and attacker:GetActiveWeapon() == ent) then return true end
	if (ent.GetOwner and ent:GetOwner() == attacker) then return true end

	if (attacker.IsAlliesWith) then
		local ok, allied = pcall(attacker.IsAlliesWith, attacker, ent)
		if (ok and allied) then return true end
	end

	return false
end

function ix.projectile.FindTarget(attacker, pos, radius, exclude)
	local best, bestDist

	for _, ent in ipairs(ents.FindInSphere(pos, radius)) do
		if (exclude and exclude[ent]) then continue end
		if (!ix.projectile.CanDamage(ent) or ent:GetClass() == "prop_physics") then continue end
		if (ix.projectile.AreAllies(attacker, ent)) then continue end
		if (!ent:IsNextBot() and !ent:IsNPC() and !ent:IsPlayer()) then continue end

		local d = pos:DistToSqr(ent:WorldSpaceCenter())
		if (!bestDist or d < bestDist) then
			best, bestDist = ent, d
		end
	end

	return best
end

if (!SERVER) then return end

ix.projectile.hitgroupMul = ix.projectile.hitgroupMul or {
	[HITGROUP_HEAD]     = 2,
	[HITGROUP_LEFTARM]  = 0.8,
	[HITGROUP_RIGHTARM] = 0.8,
	[HITGROUP_LEFTLEG]  = 0.75,
	[HITGROUP_RIGHTLEG] = 0.75
}

local function SegmentAABB(s, e, mins, maxs)
	local tmin, tmax = 0, 1

	for _, ax in ipairs({"x", "y", "z"}) do
		local d = e[ax] - s[ax]

		if (math.abs(d) < 1e-6) then
			if (s[ax] < mins[ax] or s[ax] > maxs[ax]) then return false end
		else
			local inv = 1 / d
			local t1, t2 = (mins[ax] - s[ax]) * inv, (maxs[ax] - s[ax]) * inv
			if (t1 > t2) then
				t1, t2 = t2, t1
			end

			if (t1 > tmin) then
				tmin = t1
			end

			if (t2 < tmax) then
				tmax = t2
			end

			if (tmin > tmax) then return false end
		end
	end

	return true, tmin
end

function ix.projectile.ResolveHitGroup(ent, s, e)
	if (!IsValid(ent) or !ent.GetHitboxSetCount or (ent:GetHitboxSetCount() or 0) == 0) then
		return HITGROUP_GENERIC
	end

	if (ent.SetupBones) then
		ent:SetupBones()
	end

	local bestT, bestGroup = math.huge, HITGROUP_GENERIC

	for set = 0, ent:GetHitboxSetCount() - 1 do
		for hb = 0, (ent:GetHitBoxCount(set) or 0) - 1 do
			local bone = ent:GetHitBoxBone(hb, set)
			local mins, maxs = ent:GetHitBoxBounds(hb, set)

			if (bone and mins) then
				local pos, ang
				local m = ent:GetBoneMatrix(bone)
				if (m) then
					pos, ang = m:GetTranslation(), m:GetAngles()
				else
					pos, ang = ent:GetBonePosition(bone)
				end

				if (pos) then
					local hit, t = SegmentAABB(
						WorldToLocal(s, angle_zero, pos, ang),
						WorldToLocal(e, angle_zero, pos, ang),
						mins,
						maxs
					)

					if (hit and t < bestT) then
						bestT, bestGroup = t, ent:GetHitBoxHitGroup(hb, set)
					end
				end
			end
		end
	end

	return bestGroup
end

function ix.projectile.ApplyHitGroup(attacker, ent, s, e, headMul)
	local group = ix.projectile.ResolveHitGroup(ent, s, e)

	ent.ixHmHitGroup = group
	ent.ixHmHitGroupTime = CurTime()
	hook.Run("ProjectileHitGroup", attacker, ent, group)

	if (group == HITGROUP_HEAD) then return headMul or 2, group end

	return ix.projectile.hitgroupMul[group] or 1, group
end

function ix.projectile.Fire(attacker, origin, dir, defOrName, overrides)
	local def = ix.projectile.Resolve(defOrName, overrides)

	local proj = ents.Create("gc_projectile")
	if (!IsValid(proj)) then return end
	if (attacker and attacker.nbLabRunID
		and (!ix.nbLab or !ix.nbLab.TrackAuxiliary or !ix.nbLab.TrackAuxiliary(attacker, proj))) then
		proj:Remove()
		return
	end

	proj:SetPos(origin)
	if (IsValid(attacker)) then
		proj:SetOwner(attacker)
	end
	proj:Spawn()
	proj:Activate()

	def.attacker = attacker
	def.origin = origin
	def.dir = dir
	proj:Launch(def)

	return proj
end

function ix.projectile.SpawnRing(pos, radius, color, duration, telegraph)
	color = color or Color(255, 80, 40)

	netstream.Start(
		pos,
		"ixGcRing",
		pos,
		math.Clamp(math.Round(radius or 200), 1, 1023),
		duration or 0.5,
		telegraph and true or false,
		{r = color.r, g = color.g, b = color.b}
	)
end

function ix.projectile.AOE(attacker, pos, opts)
	opts = opts or {}
	local labOwned = attacker and attacker.nbLabRunID != nil
	local labRun = labOwned and ix.nbLab and ix.nbLab.active
	if (labOwned and (!labRun or !labRun:Owns(attacker))) then return end
	local radius = opts.radius or 200

	if (opts.telegraph and opts.telegraph > 0) then
		ix.projectile.SpawnRing(pos, radius, opts.ringColor, opts.telegraph, true)

		local t = opts.telegraph
		opts = table.Copy(opts)
		opts.telegraph = nil
		timer.Simple(t, function()
			if (labRun and (ix.nbLab.active != labRun or !labRun:Owns(attacker))) then return end
			ix.projectile.AOE(attacker, pos, opts)
		end)

		return
	end

	if (opts.ring != false) then
		ix.projectile.SpawnRing(pos, radius, opts.ringColor, opts.ringDuration or 0.45, false)
	end

	if (opts.explosionFX) then
		ParticleEffect(opts.explosionFX, pos, angle_zero)
	end

	if (opts.explosionSound) then
		sound.Play(opts.explosionSound, pos, 100, math.random(95, 105))
	end

	if (opts.shake) then
		util.ScreenShake(pos, opts.shake, 5, 0.8, radius * 4)
	end

	local hits = {}
	local inflictor = opts.inflictor or (IsValid(attacker) and attacker) or game.GetWorld()

	for _, ent in ipairs(ents.FindInSphere(pos, radius)) do
		if (!ix.projectile.CanDamage(ent)) then continue end
		if (ix.projectile.AreAllies(attacker, ent)) then continue end
		if (opts.filter and !opts.filter(ent)) then continue end

		local center = ent:WorldSpaceCenter()

		if (opts.losCheck) then
			local tr = util.TraceLine({
				start = pos,
				endpos = center,
				filter = {attacker, ent},
				mask = MASK_SHOT
			})
			if (tr.Hit and tr.Entity != ent) then continue end
		end

		local frac = (opts.falloff == false) and 1 or math.Clamp(1 - pos:Distance(center) / radius, 0.15, 1)

		local dmg = DamageInfo()
		dmg:SetAttacker(IsValid(attacker) and attacker or game.GetWorld())
		dmg:SetInflictor(inflictor)
		dmg:SetDamage((opts.damage or 0) * frac)
		dmg:SetDamageType(opts.damageType or DMG_BLAST)
		dmg:SetDamagePosition(pos)
		if (IsValid(opts.weapon)) then
			dmg:SetWeapon(opts.weapon)
		end

		if (ix.gcammo) then
			ix.gcammo.Mark(ent, opts.ammoKind)
		end

		ent:TakeDamageInfo(dmg)

		local dir = center - pos
		dir.z = math.max(dir.z, 16)
		dir:Normalize()

		if (ent:IsPlayer()) then
			if (ent:Alive() and (opts.knockback or 0) != 0) then
				ent:SetVelocity(dir * opts.knockback * frac)
			end
		elseif ((opts.knockbackProps or 0) > 0) then
			local phys = ent:GetPhysicsObject()
			if (IsValid(phys)) then
				phys:ApplyForceCenter(dir * opts.knockbackProps * frac)
			end
		end

		if (opts.status and ent.ApplyStatusEffect and math.random() <= (opts.status.chance or 1)) then
			ent:ApplyStatusEffect(opts.status.id, IsValid(attacker) and attacker or nil)
		end

		hits[#hits + 1] = ent
	end

	return hits
end

function ix.projectile.Beam(attacker, origin, dir, opts)
	opts = opts or {}
	dir = dir:GetNormalized()

	local range = opts.range or 8000
	local pierces = opts.pierces or 0
	local filter = {attacker}
	if (IsValid(opts.weapon)) then
		filter[#filter + 1] = opts.weapon
	end

	local lastPos, endPos, count = origin, origin + dir * range, 0

	while (true) do
		local tr = util.TraceLine({
			start = lastPos,
			endpos = lastPos + dir * range,
			filter = filter,
			mask = MASK_SHOT
		})
		endPos = tr.HitPos

		if (!tr.Hit) then break end

		local ent = tr.Entity
		if (!IsValid(ent) or !ix.projectile.CanDamage(ent) or ix.projectile.AreAllies(attacker, ent)) then
			break
		end

		local mul = 1
		if (!ent.weakpoints and (ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot())) then
			local headMul = (IsValid(opts.weapon) and opts.weapon.HeadshotMul) or opts.headMult
			mul = ix.projectile.ApplyHitGroup(attacker, ent, tr.HitPos - dir * 24, tr.HitPos + dir * 56, headMul)
		end

		local dmg = DamageInfo()
		dmg:SetAttacker(IsValid(attacker) and attacker or game.GetWorld())
		dmg:SetInflictor(IsValid(opts.weapon) and opts.weapon or (IsValid(attacker) and attacker) or game.GetWorld())
		dmg:SetDamage((opts.damage or 20) * mul)
		dmg:SetDamageType(opts.damageType or DMG_ENERGYBEAM)
		dmg:SetDamagePosition(tr.HitPos)
		dmg:SetDamageForce(dir)
		if (IsValid(opts.weapon)) then
			dmg:SetWeapon(opts.weapon)
		end

		if (ix.gcammo) then
			ix.gcammo.Mark(ent, opts.ammoKind)
		end

		ent:TakeDamageInfo(dmg)

		if ((opts.knockback or 0) > 0 and ent:IsPlayer() and ent:Alive()) then
			local kd = Vector(dir.x, dir.y, 0.2)
			kd:Normalize()
			ent:SetVelocity(kd * opts.knockback)
		end

		if (opts.status and ent.ApplyStatusEffect) then
			ent:ApplyStatusEffect(opts.status.id, IsValid(attacker) and attacker or nil)
		end

		if (opts.lifesteal and IsValid(attacker) and attacker.SetHealth and attacker:Health() > 0) then
			attacker:SetHealth(math.min(attacker:GetMaxHealth(), attacker:Health() + (opts.damage or 20) * opts.lifesteal))
		end

		count = count + 1
		filter[#filter + 1] = ent
		lastPos = tr.HitPos

		if (count > pierces) then break end
	end

	local color = opts.color or Vector(255, 70, 40)
	local cv = isvector(color) and color or Vector(color.r, color.g, color.b)

	netstream.Start(origin, "ixGcBeam", origin, endPos, cv, math.Clamp(opts.width or 9, 1, 64))

	if (opts.aoe) then
		local a = table.Copy(opts.aoe)
		a.weapon = opts.weapon
		ix.projectile.AOE(attacker, endPos, a)
	end

	return endPos
end

function ix.projectile.Orbital(attacker, pos, opts)
	opts = opts or {}
	local labOwned = attacker and attacker.nbLabRunID != nil
	local labRun = labOwned and ix.nbLab and ix.nbLab.active
	if (labOwned and (!labRun or !labRun:Owns(attacker))) then return end

	local telegraph = opts.telegraph or 1.2
	local radius = opts.radius or 240
	local ringColor = opts.ringColor or Color(255, 160, 60)

	ix.projectile.SpawnRing(pos, radius, ringColor, telegraph, true)

	timer.Simple(telegraph, function()
		if (labRun and (ix.nbLab.active != labRun or !labRun:Owns(attacker))) then return end
		local from = pos + Vector(0, 0, opts.height or 1400)

		ix.projectile.Fire(attacker, from, Vector(0, 0, -1), {
			fxStyle = "rocket",
			model = opts.model,
			trail = true,
			color = opts.color or Vector(255, 160, 60),
			speed = opts.dropSpeed or 3200,
			life = 2,
			damage = opts.contactDamage or 0,
			weapon = opts.weapon,
			aoe = opts.aoe or {
				radius = radius,
				damage = opts.damage or 90,
				knockback = 420,
				knockbackProps = 12000,
				shake = 12,
				explosionFX = "astw2_swbf_explosion_imp_rocket",
				ringColor = ringColor
			}
		})
	end)
end
