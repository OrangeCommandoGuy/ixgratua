local PLUGIN = PLUGIN

local mat_Depthblur = Material("effects/shaders/merc_depthblur")

function render.DrawMercDepthBlur(depthStart, depthEnd, strength)
	render.UpdateScreenEffectTexture()
	mat_Depthblur:SetFloat("$c0_x", depthStart)
	mat_Depthblur:SetFloat("$c0_y", depthEnd)
	mat_Depthblur:SetFloat("$c0_z", strength)
	render.SetMaterial(mat_Depthblur)
	render.DrawScreenQuad()
end
