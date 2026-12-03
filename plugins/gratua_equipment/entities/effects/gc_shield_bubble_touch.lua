function EFFECT:Init(data)
	local ent = data:GetEntity()

	if (IsValid(ent) and ix.shader and ix.shader.IsReady() and ix.shader.ShellImpact) then
		ix.shader.ShellImpact(ent, data:GetOrigin(), true)
	end
end

function EFFECT:Think()
	return false
end

function EFFECT:Render()
end
