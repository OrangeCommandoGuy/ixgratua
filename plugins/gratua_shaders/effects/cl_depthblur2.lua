local PLUGIN = PLUGIN

local mat_Depthblur = Material("effects/shaders/merc_depthblur2")

function render.DrawMercDepthBlur2(depthstart, depthend, strength)
	render.UpdateScreenEffectTexture()
	mat_Depthblur:SetFloat("$c0_y", depthstart)
	mat_Depthblur:SetFloat("$c0_z", depthend)
	mat_Depthblur:SetFloat("$c0_x", strength)
	render.SetMaterial(mat_Depthblur)
	render.DrawScreenQuad()
end
