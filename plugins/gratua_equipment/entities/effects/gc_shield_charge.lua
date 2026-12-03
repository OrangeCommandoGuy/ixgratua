function EFFECT:Init(data)
	local ent = data:GetEntity()

	if (IsValid(ent) and ix.shield and ix.shield.BeginCharge) then
		ix.shield.BeginCharge(ent)
	end
end

function EFFECT:Think()
	return false
end

function EFFECT:Render()
end
