local BREAK_COLOR = Color(255, 105, 70)
local RESTORE_COLOR = Color(0, 170, 255)
local GLOW = Material("sprites/light_glow02_add")

local BREAK_SOUND = "npcs/droideka/cwfx_ds_droid_shield_off.wav"
local RESTORE_SOUND = "everfall/republiccommando/int_gen_shieldchrgup_01.wav"

function EFFECT:Init(data)
	self.Ent = data:GetEntity()
	self.Pos = data:GetOrigin()
	self.bBreak = data:GetFlags() == 1

	self.LifeTime = self.bBreak and 0.75 or 0.55
	self.DieTime = CurTime() + self.LifeTime
	self.Color = self.bBreak and BREAK_COLOR or RESTORE_COLOR

	if (self.SetRenderBounds) then
		local r = 320
		self:SetRenderBounds(Vector(-r, -r, -r), Vector(r, r, r))
	end

	local anchor = IsValid(self.Ent) and self.Ent:WorldSpaceCenter() or self.Pos

	if (ix.shield) then
		local system = self.bBreak and ix.shield.PARTICLE_DISPERSE or ix.shield.PARTICLE_RECHARGED

		if (IsValid(self.Ent)) then
			ParticleEffectAttach(system, PATTACH_ABSORIGIN_FOLLOW, self.Ent, 0)
		else
			ParticleEffect(system, anchor, angle_zero)
		end
	end

	if (self.bBreak) then
		sound.Play(BREAK_SOUND, anchor, 80, math.random(95, 105), 1)
		local client = LocalPlayer()
		if (IsValid(client) and self.Ent == client) then
			util.ScreenShake(anchor, 3, 20, 0.4, 400)
		end
	else
		sound.Play(RESTORE_SOUND, anchor, 75, math.random(125, 135), 0.55)
	end

	self:Burst(anchor)
end

function EFFECT:Burst(pos)
	local emitter = ParticleEmitter(pos, false)
	if (!emitter) then return end

	local col = self.Color
	local count = self.bBreak and 42 or 26

	for _ = 1, count do
		local particle = emitter:Add("sprites/rico1", pos + VectorRand() * 20)
		if (!particle) then continue end

		local dir = VectorRand():GetNormalized()
		local speed = self.bBreak and math.Rand(220, 520) or math.Rand(-300, -140)

		particle:SetVelocity(dir * speed)
		particle:SetAngles(dir:Angle() + Angle(0, 90, 0))
		particle:SetDieTime(math.Rand(0.25, self.LifeTime))
		particle:SetStartAlpha(255)
		particle:SetEndAlpha(0)
		particle:SetStartSize(math.Rand(self.bBreak and 8 or 5, self.bBreak and 17 or 11))
		particle:SetEndSize(0)
		particle:SetRoll(math.Rand(-180, 180))
		particle:SetRollDelta(math.Rand(-160, 160))
		particle:SetColor(col.r, col.g, col.b)
		particle:SetGravity(self.bBreak and Vector(0, 0, -220) or vector_origin)
		particle:SetAirResistance(self.bBreak and 55 or 90)
	end

	emitter:Finish()
end

function EFFECT:Think()
	if (self.DieTime < CurTime()) then return false end

	return true
end

function EFFECT:Render()
	local frac = math.Clamp((self.DieTime - CurTime()) / self.LifeTime, 0, 1)
	if (frac <= 0) then return end

	local pos = IsValid(self.Ent) and self.Ent:WorldSpaceCenter() or self.Pos

	local scale = self.bBreak and frac or (1 - frac)
	local alpha = self.bBreak and frac or math.min(1, frac * 2)
	local col = Color(self.Color.r, self.Color.g, self.Color.b, alpha * 255)

	render.SetMaterial(GLOW)
	render.DrawSprite(pos, 260 * scale, 260 * scale, col)
end
