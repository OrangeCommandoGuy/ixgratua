ix.minigame = ix.minigame or {}

local function ClampToVisibleTop(node, pos)
	if (!isfunction(node.GetCutClipHeight)) then
		return pos
	end

	local top = node:GetCutClipHeight()
	local localPos = node:WorldToLocal(pos)

	if (localPos.z <= top) then
		return pos
	end

	localPos.z = top

	return node:LocalToWorld(localPos)
end

local function CutPoint(muzzle, node, u, v)
	local center = node:WorldSpaceCenter()
	local n = muzzle - center
	if (n:LengthSqr() < 1) then
		n = Vector(0, 0, 1)
	end
	n:Normalize()

	local ref = (math.abs(n.z) > 0.9) and Vector(1, 0, 0) or Vector(0, 0, 1)
	local right = n:Cross(ref)
	right:Normalize()
	local up = right:Cross(n)
	up:Normalize()

	local ext = node:OBBMaxs() - node:OBBMins()
	local half = ext:Length() * 0.3

	local aim = center + right * ((u - 0.5) * 2 * half) + up * ((0.5 - v) * 2 * half)

	local tr = util.TraceLine({
		start = aim + n * half * 2,
		endpos = aim - n * half,
		filter = function(e) return e == node end,
		mask = MASK_SOLID
	})

	if (tr.Hit) then return ClampToVisibleTop(node, tr.HitPos), tr.HitNormal end
	return ClampToVisibleTop(node, aim), n
end

function ix.minigame.DrawCutBeam(wep, ply)
	if (!ix.fx) then return end

	local level = wep:GetNWInt("gcCutLevel", 0)
	if (level <= 0) then return end

	local node = wep:GetNWEntity("gcCutTarget")
	if (!IsValid(node)) then return end

	local muzzle = wep:MuzzleTransform()
	if (!muzzle) then return end

	local hot = level >= 2
	local col = hot and wep.BeamColorHot or wep.BeamColorCold
	local impact, normal = CutPoint(muzzle, node, wep:GetNWFloat("gcCutU", 0.5), wep:GetNWFloat("gcCutV", 0.5))

	local now = CurTime()
	if (!wep.beamEnd or (now - (wep.lastBeamDraw or 0)) > 0.15) then
		wep.beamEnd = impact
	else
		wep.beamEnd = LerpVector(math.min(FrameTime() * 14, 1), wep.beamEnd, impact)
	end
	wep.lastBeamDraw = now
	impact = wep.beamEnd

	local dist = muzzle:Distance(impact)
	if (dist > wep.RANGE * 3) then return end

	local w = wep.BeamWidth or 2
	ix.fx.PushAdd()
		ix.fx.Energy(muzzle, impact, w, col)
		ix.fx.Glow(muzzle, (hot and 11 or 8) * (0.85 + math.sin(CurTime() * 42) * 0.15), col)
	ix.fx.PopAdd()

	if (now >= (wep.nextCutSpark or 0)) then
		wep.nextCutSpark = now + 0.07

		ix.fx.Sparks(impact, normal, col, {
			count = hot and 8 or 4,
			speedMax = hot and 260 or 170,
			stretch = true
		})
		ix.fx.Light(wep:EntIndex(), impact, col, hot and 150 or 90, hot and 3 or 2, 0.12)
	end
end

hook.Add("PostDrawTranslucentRenderables", "ixGCMG_CutVFX", function(bDepth, bSkybox, b3DSkybox)
	if (bDepth or bSkybox or b3DSkybox) then return end

	for _, ply in ipairs(player.GetAll()) do
		if (!ply:Alive() or ply:GetNoDraw()) then continue end

		local wep = ply:GetActiveWeapon()
		if (IsValid(wep) and wep.BeamFx and wep.MuzzleTransform and wep:GetNWInt("gcCutLevel", 0) > 0) then
			ix.minigame.DrawCutBeam(wep, ply)
		end
	end

	local me = LocalPlayer()
	local wep = IsValid(me) and me:GetActiveWeapon()
	if (IsValid(wep) and wep.DrawScreen) then
		wep:DrawScreen()
	end
end)
