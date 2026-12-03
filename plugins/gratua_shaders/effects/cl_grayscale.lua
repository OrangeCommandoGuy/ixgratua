local PLUGIN = PLUGIN

local mat_Grayscale = Material("effects/shaders/merc_grayscale")

function render.DrawMercGrayscale()
	render.UpdateScreenEffectTexture()
	mat_Grayscale:SetFloat("$c0_x", PLUGIN:GetOption("grayscale.depthStart"))
	mat_Grayscale:SetFloat("$c0_y", PLUGIN:GetOption("grayscale.depthEnd"))
	render.SetMaterial(mat_Grayscale)
	render.DrawScreenQuad()
end
