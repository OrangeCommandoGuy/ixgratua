local PLUGIN = PLUGIN

local mat_Radialblur = Material("effects/shaders/merc_radialblur")

function render.DrawMercRadialBlur(x, y, width)
	render.UpdateScreenEffectTexture()
	mat_Radialblur:SetFloat("$c0_x", x)
	mat_Radialblur:SetFloat("$c0_y", y)
	mat_Radialblur:SetFloat("$c0_z", width)
	render.SetMaterial(mat_Radialblur)
	render.DrawScreenQuad()
end
