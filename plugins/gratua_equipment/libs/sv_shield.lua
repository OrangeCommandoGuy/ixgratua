local function Origin(client, pos)
	if (isvector(pos) and pos != vector_origin) then return pos end

	return client:WorldSpaceCenter()
end

function ix.shield.EmitImpact(client, pos)
	local effect = EffectData()
	effect:SetOrigin(Origin(client, pos))
	effect:SetEntity(client)

	util.Effect("gc_shield_impact", effect)
end

function ix.shield.SetCharging(ent, bCharging)
	if (!IsValid(ent)) then return end

	bCharging = bCharging == true

	if (ix.shield.IsCharging(ent) == bCharging) then return end

	ent:SetNWBool(ix.shield.VAR_CHARGING, bCharging)

	if (!bCharging) then return end

	local effect = EffectData()
	effect:SetOrigin(ent:WorldSpaceCenter())
	effect:SetEntity(ent)

	util.Effect("gc_shield_charge", effect)
end

function ix.shield.EmitCycle(client, bBreak)
	local effect = EffectData()
	effect:SetOrigin(client:WorldSpaceCenter())
	effect:SetEntity(client)
	effect:SetFlags(bBreak and 1 or 0)

	util.Effect("gc_shield_cycle", effect)
end

function ix.shield.SetExternalCharge(ent, bOn)
	if (!IsValid(ent)) then return end

	ent.ixShieldExternal = bOn == true

	ix.shield.SetCharging(ent, bOn == true)
end
