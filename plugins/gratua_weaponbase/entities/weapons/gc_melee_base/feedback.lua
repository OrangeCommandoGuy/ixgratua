if (SERVER) then
	function SWEP:DoSwingFX(move)
		local owner = self:GetOwner()
		if (!IsValid(owner)) then return end

		local c = move.trailColor or color_white

		netstream.Start(owner:GetPos(), "ixMeleeSwing", owner, move.windup + move.active, c.r, c.g, c.b)
	end

	function SWEP:PlayMoveSound(sound)
		if (istable(sound)) then
			if (#sound == 0) then return end
			sound = sound[math.random(#sound)]
		end

		if (!sound) then return end

		local owner = self:GetOwner()
		local ent = IsValid(owner) and owner or self

		netstream.Start(ent:GetPos(), "ixMeleeSound", ent, sound)
	end

	function SWEP:DoHitFX(pos, normal, victim, bCrit)
		util.ScreenShake(pos, bCrit and 6 or 3, 12, bCrit and 0.4 or 0.2, 240)

		local owner = self:GetOwner()
		if (IsValid(owner) and owner:IsPlayer()) then
			owner:ViewPunch(Angle(math.Rand(-1.4, -0.4), math.Rand(-0.8, 0.8), 0) * (bCrit and 2 or 1))
		end

		if (IsValid(victim)) then
			local wep = victim.GetActiveWeapon and victim:GetActiveWeapon()
			local armored = IsValid(wep) and wep.HasHyperArmor and wep:HasHyperArmor()

			if (victim:IsPlayer() and !armored) then
				victim:ViewPunch(Angle(math.Rand(-1, 1), math.Rand(-1, 1), math.Rand(-1, 1)) * (bCrit and 9 or 4))
			end

			victim:EmitSound(self.hitSounds[math.random(#self.hitSounds)], 75, bCrit and 88 or 100, 1)
		end

		netstream.Start(pos, "ixMeleeHit", pos, normal, bCrit == true)
	end

	return
end

function SWEP:DoSwingFX() end

function SWEP:DoHitFX() end

function SWEP:PlayMoveSound() end

netstream.Hook("ixMeleeSound", function(ent, path)
	if (!IsValid(ent) or path == "") then return end

	ent:EmitSound(path, 75, math.random(95, 105), 1, CHAN_WEAPON)
end)

ix.melee = ix.melee or {}

local trails = {}

local AXIS = {
	forward = function(e) return e:GetForward() end,
	right = function(e) return e:GetRight() end,
	up = function(e) return e:GetUp() end
}

local function BladePoints(owner, wep)
	if (IsValid(wep) and wep.trailElement and wep.WElements) then
		local elem = wep.WElements[wep.trailElement]
		local ent = elem and elem.modelEnt

		if (IsValid(ent)) then
			local base = ent:GetPos()
			local axis = AXIS[wep.trailAxis] or AXIS.forward

			return base, base + axis(ent) * (wep.trailLength or 40)
		end
	end

	local bone = owner:LookupBone("ValveBiped.Bip01_R_Hand")
	if (!bone) then return end

	local m = owner:GetBoneMatrix(bone)
	if (!m) then return end

	local pos = m:GetTranslation()

	return pos, pos + m:GetAngles():Forward() * 40
end

netstream.Hook("ixMeleeSwing", function(owner, dur, r, g, b)
	if (!IsValid(owner)) then return end

	trails[owner] = {
		endTime = CurTime() + dur,
		color = Color(r, g, b),
		samples = {},
		wep = owner:GetActiveWeapon()
	}
end)

netstream.Hook("ixMeleeHit", function(pos, normal, bCrit)
	if (!ix.fx) then return end

	local col = bCrit and Color(255, 150, 90) or Color(205, 222, 255)
	ix.fx.Sparks(pos, normal, col, {count = bCrit and 16 or 9, speedMax = bCrit and 320 or 220, stretch = true})
	ix.fx.Light(ix.fx.NextLightKey(), pos, col, bCrit and 170 or 90, bCrit and 3 or 1.5, 0.12)
end)

local FADE = 0.18

function ix.melee.DrawTrails(bDepth, bSky)
	if (bDepth or bSky or !ix.fx) then return end

	local now = CurTime()

	for owner, t in pairs(trails) do
		if (!IsValid(owner) or now > t.endTime + FADE) then
			trails[owner] = nil
			continue
		end

		if (now <= t.endTime) then
			local inner, outer = BladePoints(owner, t.wep)
			if (inner) then
				t.samples[#t.samples + 1] = {inner = inner, outer = outer, t = now}
				if (#t.samples > 16) then
					table.remove(t.samples, 1)
				end
			end
		end

		local n = #t.samples
		if (n < 2) then continue end

		local s = {}
		for i = 1, n do
			local age = now - t.samples[i].t
			s[i] = {
				inner = t.samples[i].inner,
				outer = t.samples[i].outer,
				fade = math.Clamp(1 - age / FADE, 0, 1) * (i / n)
			}
		end

		ix.fx.PushAdd()
		ix.fx.Ribbon(s, t.color, {edge = 6})
		ix.fx.PopAdd()
	end
end
