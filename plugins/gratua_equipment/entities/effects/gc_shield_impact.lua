local SHIELD_BLUE = Color(0, 127, 255)
local GLOW = Material("sprites/light_glow02_add")

local lastImpact = 0

function EFFECT:Init(data)
	self.Ent = data:GetEntity()
	self.Pos = data:GetOrigin()

	local time = CurTime()

	self.bWard = ix.shader != nil and ix.shader.IsReady() and IsValid(self.Ent)
	self.LifeTime = self.bWard and 1.15 or 0.2
	self.DieTime = time + self.LifeTime

	if (self.SetRenderBounds) then
		local r = 160
		self:SetRenderBounds(Vector(-r, -r, -r), Vector(r, r, r))
	end

	local volume = math.Clamp(time - lastImpact, 0.4, 1) ^ 2
	lastImpact = time

	sound.Play("lvs/shield_deflect.ogg", self.Pos, 75, math.random(95, 105), volume)

	if (!self.bWard and ix.shield and ix.shield.PARTICLE_IMPACT) then
		local normal = self.Pos - (IsValid(self.Ent) and self.Ent:WorldSpaceCenter() or self.Pos)

		if (normal:LengthSqr() < 1) then
			normal = Vector(0, 0, 1)
		else
			normal:Normalize()
		end

		ParticleEffect(ix.shield.PARTICLE_IMPACT, self.Pos, normal:Angle())
	end

	if (IsValid(self.Ent) and ix.shader and ix.shader.IsReady()) then
		ix.shader.ShellImpact(self.Ent, self.Pos)
	end

	if (!self.bWard) then
		self:Spark(self.Pos)
	end

	if (!self.bWard and IsValid(self.Ent)) then
		self.Model = ClientsideModel(self.Ent:GetModel(), RENDERMODE_TRANSCOLOR)

		if (IsValid(self.Model)) then
			self.Model:SetMaterial("models/alyx/emptool_glow")
			self.Model:SetColor(Color(200, 220, 255, 255))
			self.Model:SetParent(self.Ent, 0)
			self.Model:SetMoveType(MOVETYPE_NONE)
			self.Model:SetLocalPos(vector_origin)
			self.Model:SetLocalAngles(angle_zero)
			self.Model:AddEffects(EF_BONEMERGE)
		end
	end
end

function EFFECT:Spark(pos)
	local emitter = ParticleEmitter(pos, false)
	if (!emitter) then return end

	for _ = 1, 16 do
		local particle = emitter:Add("sprites/rico1", pos)
		if (!particle) then continue end

		local vel = VectorRand() * 260

		particle:SetVelocity(vel)
		particle:SetAngles(vel:Angle() + Angle(0, 90, 0))
		particle:SetDieTime(math.Rand(0.15, 0.35))
		particle:SetStartAlpha(math.Rand(200, 255))
		particle:SetEndAlpha(0)
		particle:SetStartSize(math.Rand(5, 11))
		particle:SetEndSize(0)
		particle:SetRoll(math.Rand(-100, 100))
		particle:SetRollDelta(math.Rand(-100, 100))
		particle:SetColor(SHIELD_BLUE.r, SHIELD_BLUE.g, SHIELD_BLUE.b)
		particle:SetAirResistance(0)
	end

	emitter:Finish()
end

function EFFECT:Think()
	if (!IsValid(self.Ent) or self.DieTime < CurTime()) then
		if (IsValid(self.Model)) then
			self.Model:Remove()
		end

		return false
	end

	return true
end

local wardScratch = {}

function EFFECT:Render()
	local remaining = (self.DieTime - CurTime()) / self.LifeTime
	if (remaining <= 0) then return end

	local dialogues = ix.dialogues
	if (dialogues and dialogues.IsCameraEntityHidden and dialogues:IsCameraEntityHidden(self.Ent)) then return end

	if (self.bWard and IsValid(self.Ent)) then
		wardScratch.intensity = math.min(1, remaining * 3.5)
		wardScratch.charge = 1

		if (ix.shader.DrawWard(self.Ent, "shield", wardScratch)) then return end
	end

	render.SetMaterial(GLOW)
	render.DrawSprite(self.Pos, 110 * remaining, 110 * remaining, SHIELD_BLUE)
	render.DrawSprite(self.Pos, 34 * remaining, 34 * remaining, color_white)
end
