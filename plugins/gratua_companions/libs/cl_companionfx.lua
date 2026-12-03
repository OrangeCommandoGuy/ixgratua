ix.companion = ix.companion or {}

ix.companion.beams = ix.companion.beams or {}
ix.companion.auras = ix.companion.auras or {}
ix.companion.warps = ix.companion.warps or {}
ix.companion.tows = ix.companion.tows or {}

local BEAM_LIFE = 0.35
local AURA_RISE = 46
local AURA_RADIUS = 34

local WARP_LIFE = 0.55
local WARP_HEIGHT = 22
local WARP_RADIUS = 15
local WARP_SHARDS = 7

local TOW_SEGMENTS = 9
local TOW_RING = 15

netstream.Hook("ixCompanionBeam", function(from, to, color, kind)
	color = Color(color.r, color.g, color.b)

	if (!IsValid(from) or !IsValid(to)) then return end

	ix.companion.beams[#ix.companion.beams + 1] = {
		from = from,
		to = to,
		color = color,
		kind = kind,
		expires = CurTime() + BEAM_LIFE
	}
end)

netstream.Hook("ixCompanionAura", function(target, color, duration)
	color = Color(color.r, color.g, color.b)

	if (!IsValid(target)) then return end

	ix.companion.auras[target] = {
		color = color,
		started = CurTime(),
		expires = CurTime() + duration
	}
end)

netstream.Hook("ixCompanionWarp", function(from, to, color)
	color = Color(color.r, color.g, color.b)

	ix.companion.warps[#ix.companion.warps + 1] = {
		from = from,
		to = to,
		color = color,
		started = CurTime(),
		expires = CurTime() + WARP_LIFE,
		seed = math.Rand(0, 6.28)
	}
end)

netstream.Hook("ixCompanionTow", function(droid, body)
	if (!IsValid(droid)) then return end

	ix.companion.tows[droid] = IsValid(body) and body or nil
end)

local function DrawWarpEnd(origin, color, progress, bBuilding, seed)
	local plane = bBuilding and progress or (1 - progress)
	local fade = bBuilding and progress or (1 - progress)
	local shell = ix.fx.ToColor(color, 255 * fade)

	ix.fx.WorldRing(origin + Vector(0, 0, WARP_HEIGHT * plane), WARP_RADIUS * (0.5 + fade * 0.7), 2,
		shell, 20)

	ix.fx.WorldRing(origin + Vector(0, 0, WARP_HEIGHT * plane), WARP_RADIUS * 1.25, 3,
		ix.fx.ToColor(ix.fx.Hot(color, 1), 210 * fade), 20)

	for i = 1, WARP_SHARDS do
		local angle = seed + i * (6.28 / WARP_SHARDS)
		local spread = bBuilding and (1 - progress) or progress
		local reach = WARP_RADIUS + spread * 26
		local height = WARP_HEIGHT * (i / WARP_SHARDS)

		local tip = origin + Vector(math.cos(angle) * reach, math.sin(angle) * reach, height)
		local base = origin + Vector(math.cos(angle) * WARP_RADIUS * 0.4,
			math.sin(angle) * WARP_RADIUS * 0.4, height)

		ix.fx.Energy(base, tip, 1.5 * fade + 0.4, ix.fx.ToColor(color, 200 * fade))
	end

	ix.fx.Glow(origin + Vector(0, 0, WARP_HEIGHT * 0.5), 30 * fade, ix.fx.ToColor(color, 60 * fade))
end

local function DrawWarps(now)
	for i = #ix.companion.warps, 1, -1 do
		local warp = ix.companion.warps[i]

		if (now > warp.expires) then
			table.remove(ix.companion.warps, i)
		else
			local progress = math.Clamp((now - warp.started) / WARP_LIFE, 0, 1)

			ix.fx.PushAdd()
			DrawWarpEnd(warp.from, warp.color, progress, false, warp.seed)

			DrawWarpEnd(warp.to, warp.color, progress, true, warp.seed)
			ix.fx.PopAdd()
		end
	end
end

local function DrawTows(now)
	for droid, body in pairs(ix.companion.tows) do
		if (!IsValid(droid) or !IsValid(body)) then
			ix.companion.tows[droid] = nil
		else
			local from = droid:WorldSpaceCenter()
			local to = body:WorldSpaceCenter()
			local color = droid.glowColor or ix.gratua.colors.cyan
			local pulse = 0.75 + math.sin(now * 6) * 0.25

			ix.fx.PushAdd()
			ix.fx.Energy(from, to, 2.2 * pulse, ix.fx.ToColor(color, 215))

			ix.fx.Arc(from, to, ix.fx.ToColor(color, 80), 1.4, TOW_SEGMENTS, 3)

			ix.fx.WorldRing(to, TOW_RING + 4 * pulse, 2, ix.fx.ToColor(color, 160), 18)

			ix.fx.Glow(to, 26, ix.fx.ToColor(color, 40))
			ix.fx.PopAdd()
		end
	end
end

local function DrawBeams(now)
	for i = #ix.companion.beams, 1, -1 do
		local beam = ix.companion.beams[i]

		if (now > beam.expires or !IsValid(beam.from) or !IsValid(beam.to)) then
			table.remove(ix.companion.beams, i)
		else
			local frac = math.Clamp((beam.expires - now) / BEAM_LIFE, 0, 1)

			local from = beam.from:WorldSpaceCenter()
			local to = beam.to:WorldSpaceCenter()
			local col = ix.fx.ToColor(beam.color, 255 * frac)

			ix.fx.PushAdd()
			if (beam.kind == "arc") then
				ix.fx.Arc(from, to, col, 3 * frac, 12, 6)

				if (ix.shader and ix.shader.IsReady() and ix.shader.haze) then
					ix.shader.haze.Add(from, 26, 0.7 * frac)
					ix.shader.haze.Add(to, 34, frac)
				end
			else
				ix.fx.Energy(from, to, (beam.kind == "energy" and 2.4 or 1.7) * frac, col)
			end
			ix.fx.PopAdd()
		end
	end
end

local function DrawAuras(now)
	for target, aura in pairs(ix.companion.auras) do
		if (!IsValid(target) or now > aura.expires) then
			ix.companion.auras[target] = nil
		else
			local total = math.max(0.01, aura.expires - aura.started)
			local age = math.Clamp((now - aura.started) / total, 0, 1)
			local fade = 1 - age
			local mins, maxs = target:OBBMins(), target:OBBMaxs()
			local height = math.max(16, maxs.z - mins.z)
			local base = target:GetPos()

			ix.fx.PushAdd()
			ix.fx.WorldRing(base + Vector(0, 0, 2), AURA_RADIUS, 2,
				ix.fx.ToColor(aura.color, 150 * fade), 24)

			ix.fx.WorldRing(base + Vector(0, 0, 2 + height * age),
				AURA_RADIUS * (1 - age * 0.45), 3,
				ix.fx.ToColor(aura.color, 210 * fade), 24)

			ix.fx.Glow(base + Vector(0, 0, height * 0.4), AURA_RADIUS * 1.6,
				ix.fx.ToColor(aura.color, 26 * fade))
			ix.fx.PopAdd()
		end
	end
end

hook.Add("PostDrawTranslucentRenderables", "ixCompanionFX", function(bDepth, bSkybox)
	if (bDepth or bSkybox or !ix.fx) then return end

	local now = CurTime()

	DrawBeams(now)

	DrawAuras(now)

	DrawWarps(now)

	DrawTows(now)
end)
