local PLUGIN = PLUGIN

local mat_Posterize = Material("effects/shaders/merc_posterize")

PLUGIN:BindRenderHook("posterize.enabled", "RenderScreenspaceEffects", "ixShaders.posterize", function()
	if (ix.shadermask.Suppressed()) then return end

	render.UpdateScreenEffectTexture()
	mat_Posterize:SetInt("$c0_x", PLUGIN:GetOption("posterize.steps"))
	mat_Posterize:SetFloat("$c0_y", PLUGIN:GetOption("posterize.gamma"))

	local bMasked = ix.shadermask.Begin()
		render.SetMaterial(mat_Posterize)
		render.DrawScreenQuad()
	if (bMasked) then ix.shadermask.Finish() end
end)
