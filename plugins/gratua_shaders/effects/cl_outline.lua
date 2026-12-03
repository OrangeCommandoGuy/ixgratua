local PLUGIN = PLUGIN

local mat_outline = Material("pp/vlazed/outline")

local width, height = ScrW(), ScrH()

function render.DrawVlazedOutline()
	if (ix.shadermask.Suppressed()) then return end

	render.UpdateScreenEffectTexture()
	mat_outline:SetFloat("$c0_z", PLUGIN:GetOption("outline.depthNormalThreshold"))
	mat_outline:SetFloat("$c0_y", PLUGIN:GetOption("outline.scale"))
	mat_outline:SetFloat("$c0_x", PLUGIN:GetOption("outline.depthThreshold"))
	mat_outline:SetFloat("$c0_w", PLUGIN:GetOption("outline.depthNormalThresholdScale"))
	mat_outline:SetFloat("$c1_x", PLUGIN:GetOption("outline.normalThreshold"))

	mat_outline:SetFloat("$c2_x", 1 / width)
	mat_outline:SetFloat("$c2_y", 1 / height)
	mat_outline:SetFloat("$c2_z", PLUGIN:GetOption("outline.luminanceThreshold"))
	mat_outline:SetFloat("$c2_w", PLUGIN:GetOption("outline.debug"))

	mat_outline:SetFloat("$c3_x", PLUGIN:GetOption("outline.r") / 255)
	mat_outline:SetFloat("$c3_y", PLUGIN:GetOption("outline.g") / 255)
	mat_outline:SetFloat("$c3_z", PLUGIN:GetOption("outline.b") / 255)
	mat_outline:SetFloat("$c3_w", PLUGIN:GetOption("outline.a") / 255)

	local bMasked = ix.shadermask.Begin()
		render.SetMaterial(mat_outline)
		render.DrawScreenQuad()
	if (bMasked) then ix.shadermask.Finish() end
end

PLUGIN:BindRenderHook("outline.enabled", "RenderScreenspaceEffects", "ixShaders.outline", render.DrawVlazedOutline)
