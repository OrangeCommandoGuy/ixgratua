local PLUGIN = PLUGIN

local mat_vhs1 = Material("effects/shaders/merc_vhs1")

function render.DrawMercVHS1(xoff, yoff)
	mat_vhs1:SetFloat("$c0_y", xoff)
	mat_vhs1:SetFloat("$c0_z", yoff)
	render.SetMaterial(mat_vhs1)
	render.DrawScreenQuad()
end
