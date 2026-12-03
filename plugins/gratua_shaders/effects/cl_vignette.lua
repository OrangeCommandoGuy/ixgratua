local PLUGIN = PLUGIN

local mat_Vignette = Material("effects/shaders/merc_vignette")

function render.DrawMercVignette(orring, inring)
	render.UpdateScreenEffectTexture()
	mat_Vignette:SetFloat("$c0_x", orring)
	mat_Vignette:SetFloat("$c0_y", inring)
	render.SetMaterial(mat_Vignette)
	render.DrawScreenQuad()
end

PLUGIN:BindRenderHook("vignette.enabled", "RenderScreenspaceEffects", "ixShaders.vignette", function()
	render.DrawMercVignette(PLUGIN:GetOption("vignette.outerRing"), PLUGIN:GetOption("vignette.innerRing"))
end)
