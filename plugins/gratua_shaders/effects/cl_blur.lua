local PLUGIN = PLUGIN

local mat_blur = Material("effects/shaders/merc_blur")

function render.DrawMercBlur(strength)
	render.UpdateScreenEffectTexture()
	mat_blur:SetFloat("$c0_x", strength)
	render.SetMaterial(mat_blur)
	render.DrawScreenQuad()
end
