VFX.veil = "bleeding"
VFX.order = 30
VFX.bLocalOnly = true
VFX.statusEffect = "bleeding"

VFX.colorModify = {
	["$pp_colour_addr"] = 0.1,
	["$pp_colour_addg"] = 0,
	["$pp_colour_addb"] = 0,
	["$pp_colour_brightness"] = 0.1,
	["$pp_colour_contrast"] = 0.75,
	["$pp_colour_colour"] = 1,
	["$pp_colour_mulr"] = 0,
	["$pp_colour_mulg"] = 0,
	["$pp_colour_mulb"] = 0
}

function VFX:OnStart(ent, state)
	state.data.particle = CreateParticleSystem(
		ent,
		"ins_blood_dismember_limb",
		PATTACH_POINT_FOLLOW,
		ent:LookupAttachment("chest")
	)
	if (IsValid(state.data.particle)) then
		state.data.particle:StartEmission(true)
	end
end

function VFX:OnEnd(ent, state)
	if (IsValid(state.data.particle)) then
		state.data.particle:StopEmission(false, true, false)
	end

	state.data.particle = nil
end
