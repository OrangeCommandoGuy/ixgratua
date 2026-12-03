VFX.veil = "electricity"
VFX.order = 50
VFX.bMasked = true
VFX.maskMode = "inside"
VFX.blend = "additive"
VFX.atlas = "particle/dlc03plasmaeffect01"
VFX.statusEffect = "electricity"
VFX.ease = "OutExpo"

local QUAD_COUNT = 8

local drawColor = Color(0, 119, 255, 255)

function VFX:OnStart(ent, state)
	local attachment = ent:LookupAttachment("chest")

	state.data.particles = {
		CreateParticleSystem(ent, "spit_impact_blue", PATTACH_POINT_FOLLOW, attachment),
		CreateParticleSystem(ent, "hcea_hunter_plasma_rifle_fire", PATTACH_POINT_FOLLOW, attachment)
	}
end

function VFX:DrawWorld(ent, state)
	local light = DynamicLight(ent:EntIndex())
	if (light) then
		light.pos = ent:EyePos()
		light.r = 0
		light.g = 119
		light.b = 255
		light.brightness = 2
		light.decay = 1000
		light.size = 512
		light.style = 4
		light.dietime = CurTime() + 1
	end
end

function VFX:DrawMaskedPre(ent, state)
	render.ClearBuffersObeyStencil(8, 8, 8, 255, false)

	render.OverrideDepthEnable(true, false)
	ent:DrawModel()
	render.OverrideDepthEnable(false, false)
end

function VFX:DrawMasked(ent, state)
	local alpha = self:GetStatusAlpha(ent)
	if (alpha <= 0) then
		return
	end

	local size = self:GetBillboardSize(ent)
	local normal = self:GetBillboardNormal(ent)
	local base = ent:GetPos() + ent:GetUp() * size * 0.5
	local time = CurTime()
	local scale = self:GetScale(ent)

	drawColor.a = 200 * alpha

	for i = 1, QUAD_COUNT do
		local phase = i * 2.3
		local jitter = 0.5 * i * scale
		local offset = Vector(
			math.sin(time * 5.1 + phase) * jitter,
			math.cos(time * 4.7 + phase) * jitter,
			math.sin(time * 6.3 + phase) * jitter
		)

		ix.vfx.atlas.AddQuad(self.atlas, base + offset, normal, size, size * 1.5, drawColor,
			(time * 40 + i * 45) % 360)
	end
end

function VFX:OnEnd(ent, state)
	for _, particle in ipairs(state.data.particles or {}) do
		if (IsValid(particle)) then
			particle:StopEmission(false, true, false)
		end
	end

	state.data.particles = nil
end
