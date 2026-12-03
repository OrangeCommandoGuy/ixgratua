local PLUGIN = PLUGIN

local mat_Fisheye = Material("effects/shaders/merc_fisheye")

function render.DrawMercFisheye(strength)
	render.UpdateScreenEffectTexture()
	mat_Fisheye:SetFloat("$c0_x", strength)
	render.SetMaterial(mat_Fisheye)
	render.DrawScreenQuad()
end
