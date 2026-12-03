local PLUGIN = PLUGIN

local mat_videoglitch = Material("effects/shaders/merc_videoglitch")

function render.DrawMercVideoGlitch(strength)
	render.UpdateScreenEffectTexture()
	mat_videoglitch:SetFloat("$c0_y", strength)
	render.SetMaterial(mat_videoglitch)
	render.DrawScreenQuad()
end
