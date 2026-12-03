VFX.veil = "toxin"
VFX.order = 45
VFX.bMasked = true
VFX.maskMode = "inside"
VFX.blend = "additive"
VFX.atlas = "weapontrail/heroes_effect_blade_trail_paladin1"
VFX.statusEffect = "toxin"

local drawColor = Color(7, 233, 56, 255)

function VFX:OnStart(ent, state)
	state.data.particle = CreateParticleSystem(ent, "acidbug_spit_impact", PATTACH_POINT_FOLLOW, ent:LookupAttachment("chest"))
end

function VFX:DrawMasked(ent, state)
	local alpha = self:GetStatusAlpha(ent)
	if (alpha <= 0) then
		return
	end

	local size = self:GetBillboardSize(ent)

	drawColor.a = 255 * alpha
	ix.vfx.atlas.AddQuad(self.atlas,
		ent:GetPos() + ent:GetUp() * size * 0.5,
		self:GetBillboardNormal(ent),
		size, size * 1.5, drawColor,
		180 + (10 * math.sin(CurTime())))
end

function VFX:OnEnd(ent, state)
	if (IsValid(state.data.particle)) then
		state.data.particle:StopEmission(false, true, false)
	end

	state.data.particle = nil
end
