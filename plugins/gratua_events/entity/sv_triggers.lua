ix.event = ix.event or {}

function ix.event.FindDef(event, id)
	return ix.meta.event.FindDef(event, id)
end

function ix.event.FireEntityTrigger(ent, key)
	if (!IsValid(ent) or !ent.ixEvent) then return end

	local event = ix.event:Get(ent.ixEvent)
	if (!event or !event.active) then return end

	local def = ix.event.FindDef(event, ent.ixEventDefId)
	local sig = def and def.triggers and def.triggers[key]
	if (sig and sig != "") then
		ix.event.EmitSignal(event, sig)
	end
end
