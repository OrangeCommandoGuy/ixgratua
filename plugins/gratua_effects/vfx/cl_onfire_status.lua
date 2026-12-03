VFX.veil = "fire"
VFX.order = 40
VFX.bMasked = true
VFX.maskMode = "inside"
VFX.blend = "additive"
VFX.atlas = "effects/singleflame"
VFX.statusEffect = "fire"
VFX.ease = "OutSine"

local drawColor = Color(255, 102, 0, 255)

function VFX:OnStart(ent, state)
	state.data.particle = CreateParticleSystem(
		ent,
		"ins_weapon_at4_frontblast",
		PATTACH_POINT_FOLLOW,
		ent:LookupAttachment("chest")
	)
end

function VFX:DrawWorld(ent, state)
	if (!ix.shader or !ix.shader.IsReady() or !ix.shader.haze) then
		return
	end

	local alpha = self:GetStatusAlpha(ent)
	if (alpha <= 0.01) then
		return
	end

	local size = self:GetBillboardSize(ent)

	ix.shader.haze.Add(ent:GetPos() + ent:GetUp() * size * 0.5, size * 0.5, alpha)
end

function VFX:DrawMasked(ent, state)
	local alpha = self:GetStatusAlpha(ent)
	if (alpha <= 0) then
		return
	end

	local size = self:GetBillboardSize(ent)
	local time = CurTime()

	drawColor.a = 100 * alpha
	ix.vfx.atlas.AddQuad(
		self.atlas,
		ent:GetPos() + ent:GetUp() * size * 0.5,
		self:GetBillboardNormal(ent),
		size,
		size * 1.5,
		drawColor,
		math.sin(time * 1.7) * 12
	)
end

function VFX:OnEnd(ent, state)
	if (IsValid(state.data.particle)) then
		state.data.particle:StopEmission(false, true, false)
	end

	state.data.particle = nil
end
