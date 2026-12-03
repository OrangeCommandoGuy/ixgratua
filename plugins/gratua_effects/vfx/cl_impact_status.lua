VFX.veil = "impact"
VFX.order = 32
VFX.statusEffect = "impact"
VFX.ease = "InQuint"

local overrides = {}

function VFX:GetVeilOverrides(ent, state)
	overrides.flashStrength = 1.6 * self:GetStatusAlpha(ent)

	return overrides
end
