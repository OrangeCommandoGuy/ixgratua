local PLUGIN = PLUGIN

local mat_Filmgrain = Material("effects/shaders/merc_filmgrain")

function render.DrawMercFilmGrain(blendmode, speed, intensity, mean, variance)
	render.UpdateScreenEffectTexture()
	mat_Filmgrain:SetInt("$c0_y", blendmode)
	mat_Filmgrain:SetFloat("$c0_z", speed)
	mat_Filmgrain:SetFloat("$c0_w", intensity)
	mat_Filmgrain:SetFloat("$c1_x", mean)
	mat_Filmgrain:SetFloat("$c1_y", variance)
	render.SetMaterial(mat_Filmgrain)
	render.DrawScreenQuad()
end

PLUGIN:BindRenderHook("filmgrain.enabled", "RenderScreenspaceEffects", "ixShaders.filmgrain", function()
	render.DrawMercFilmGrain(
		PLUGIN:GetOption("filmgrain.blendMode"),
		PLUGIN:GetOption("filmgrain.speed"),
		PLUGIN:GetOption("filmgrain.intensity"),
		PLUGIN:GetOption("filmgrain.mean"),
		PLUGIN:GetOption("filmgrain.variance")
	)
end)
