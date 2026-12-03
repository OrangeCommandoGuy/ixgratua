ix.nbMeleeFX = ix.nbMeleeFX or {}

ix.nbMeleeFX.trailColor = Color(150, 225, 255)
ix.nbMeleeFX.trailFade = 0.18
ix.nbMeleeFX.trailSamples = 18

if (SERVER) then
	function ix.nbMeleeFX.Swing(bot, def, duration)
		if (!IsValid(bot)) then return end

		local color = def.trailColor or ix.nbMeleeFX.trailColor

		netstream.Start(bot:GetPos(), "ixNbMeleeSwing", bot, duration or 0.4,
			color.r, color.g, color.b, def.trailWidth or 6)
	end

	function ix.nbMeleeFX.Hit(bot, pos, normal, def, bHeavy)
		if (!IsValid(bot)) then return end

		local color = def.trailColor or ix.nbMeleeFX.trailColor

		util.ScreenShake(pos, bHeavy and 6 or 3, 12, bHeavy and 0.4 or 0.2, 240)

		netstream.Start(pos, "ixNbMeleeHit", pos, normal or vector_up,
			color.r, color.g, color.b, bHeavy == true)
	end

	return
end

local trails = {}
local matGlow = Material("sprites/light_glow02_add")

local function BladeLine(bot)
	local weapon = bot.GetNetWeapon and bot:GetNetWeapon()

	if (IsValid(weapon)) then
		local mins, maxs = weapon:OBBMins(), weapon:OBBMaxs()
		local size = maxs - mins
		local axis, length = "z", size.z

		if (size.x > length) then
			axis, length = "x", size.x
		end

		if (size.y > length) then
			axis, length = "y", size.y
		end

		local base, tip = Vector(mins), Vector(mins)

		base.x = (mins.x + maxs.x) * 0.5
		base.y = (mins.y + maxs.y) * 0.5
		base.z = (mins.z + maxs.z) * 0.5

		tip:Set(base)
		base[axis] = mins[axis]
		tip[axis] = maxs[axis]

		return weapon:LocalToWorld(base), weapon:LocalToWorld(tip)
	end

	local bone = bot:LookupBone("ValveBiped.Bip01_R_Hand")
	if (!bone) then return end

	local matrix = bot:GetBoneMatrix(bone)
	if (!matrix) then return end

	local origin = matrix:GetTranslation()

	return origin, origin + matrix:GetAngles():Forward() * 34
end

netstream.Hook("ixNbMeleeSwing", function(bot, duration, r, g, b, width)
	if (!IsValid(bot)) then return end

	trails[bot] = {
		endTime = CurTime() + duration,
		color = Color(r, g, b),
		width = width,
		samples = {}
	}
end)

netstream.Hook("ixNbMeleeHit", function(pos, normal, r, g, b, bHeavy)
	if (!ix.fx) then return end

	local color = Color(r, g, b)
	local hot = Color(255, 170, 90)

	ix.fx.Sparks(pos, normal, hot, {
		count = bHeavy and 22 or 12,
		speedMin = 90,
		speedMax = bHeavy and 420 or 260,
		lifeMin = 0.5,
		lifeMax = bHeavy and 1.6 or 1.0,
		sizeMin = 1.5,
		sizeMax = bHeavy and 4 or 2.8,
		gravity = -600,
		drag = 0,
		collide = true,
		bounce = 0.5,
		stretch = true
	})

	ix.fx.Sparks(pos, normal, color, {
		count = bHeavy and 10 or 6,
		speedMin = 40,
		speedMax = 160,
		lifeMin = 0.15,
		lifeMax = 0.35,
		sizeMin = 2,
		sizeMax = 5,
		gravity = -40,
		drag = 220,
		collide = false
	})

	if (ix.fx.Smoke) then
		ix.fx.Smoke(pos, normal, {
			count = bHeavy and 5 or 3,
			speed = 40,
			rise = 90,
			alpha = 70,
			sizeMin = 3,
			sizeMax = bHeavy and 34 or 20,
			lifeMin = 0.4,
			lifeMax = 0.9
		})
	end

	ix.fx.Light(ix.fx.NextLightKey(), pos, color, bHeavy and 220 or 120,
		bHeavy and 4 or 2, bHeavy and 0.18 or 0.12)

	ix.nbMeleeFX.flashes = ix.nbMeleeFX.flashes or {}
	ix.nbMeleeFX.flashes[#ix.nbMeleeFX.flashes + 1] = {
		pos = pos,
		born = CurTime(),
		life = 0.2,
		color = color,
		size = bHeavy and 150 or 90
	}
end)

function ix.nbMeleeFX.DrawTrails(bDepth, bSky)
	if (bDepth or bSky or !ix.fx) then return end

	local now = CurTime()
	local fade = ix.nbMeleeFX.trailFade

	for bot, trail in pairs(trails) do
		if (!IsValid(bot) or now > trail.endTime + fade) then
			trails[bot] = nil
			continue
		end

		if (now <= trail.endTime) then
			local inner, outer = BladeLine(bot)

			if (inner) then
				trail.samples[#trail.samples + 1] = {inner = inner, outer = outer, t = now}

				if (#trail.samples > ix.nbMeleeFX.trailSamples) then
					table.remove(trail.samples, 1)
				end
			end
		end

		local count = #trail.samples
		if (count < 2) then continue end

		local shaped = {}

		for i = 1, count do
			local age = now - trail.samples[i].t

			shaped[i] = {
				inner = trail.samples[i].inner,
				outer = trail.samples[i].outer,
				fade = math.Clamp(1 - age / fade, 0, 1) * (i / count)
			}
		end

		ix.fx.PushAdd()
		ix.fx.Ribbon(shaped, trail.color, {edge = trail.width or 6})
		ix.fx.PopAdd()
	end

	local flashes = ix.nbMeleeFX.flashes

	if (flashes) then
		render.SetMaterial(matGlow)

		for i = #flashes, 1, -1 do
			local flash = flashes[i]
			local frac = (now - flash.born) / flash.life

			if (frac >= 1) then
				table.remove(flashes, i)
				continue
			end

			local size = flash.size * (0.35 + frac * 0.65)
			render.DrawSprite(flash.pos, size, size, ColorAlpha(flash.color, 255 * (1 - frac)))
		end
	end
end
