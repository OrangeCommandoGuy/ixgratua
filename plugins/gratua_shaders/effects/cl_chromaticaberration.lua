local PLUGIN = PLUGIN

local mat_Caber = Material("effects/shaders/merc_chromaticaberration")

function render.DrawMercChromaticAberration(amount, centerfalloff)
	render.UpdateScreenEffectTexture()
	mat_Caber:SetFloat("$c0_x", amount)
	mat_Caber:SetInt("$c0_y", centerfalloff and 1 or 0)
	render.SetMaterial(mat_Caber)
	render.DrawScreenQuad()
end

PLUGIN:BindRenderHook("caber.enabled", "RenderScreenspaceEffects", "ixShaders.caber", function()
	render.DrawMercChromaticAberration(PLUGIN:GetOption("caber.amount"), PLUGIN:GetOption("caber.center"))
end)
