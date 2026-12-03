local PLUGIN = PLUGIN

local shaderName = "SharpnessShader"

local screentexture = render.GetScreenEffectTexture()
local mat = Material("pp/pp_sharpness")

local function EnableSharpness()
	hook.Add("RenderScreenspaceEffects", shaderName, function()
		render.UpdateScreenEffectTexture()
		render.CopyRenderTargetToTexture(screentexture)
		render.SetMaterial(mat)
		render.DrawScreenQuad()
	end)
end

local function ApplyParams()
	mat:SetFloat("$c0_x", PLUGIN:GetOption("sharpness.factor"))
	local size = PLUGIN:GetOption("sharpness.size")
	mat:SetFloat("$c1_x", size)
	mat:SetFloat("$c1_y", size * 0.5)
	local balance = PLUGIN:GetOption("sharpness.balance")
	mat:SetFloat("$c1_z", balance)
	mat:SetFloat("$c1_w", 1 - balance)
end

PLUGIN:BindToggle("sharpness.enabled", EnableSharpness, function()
	hook.Remove("RenderScreenspaceEffects", shaderName)
end)

PLUGIN:OnOptionChanged("sharpness.factor", shaderName, function(value)
	mat:SetFloat("$c0_x", value)
end)

PLUGIN:OnOptionChanged("sharpness.size", shaderName, function(value)
	mat:SetFloat("$c1_x", value)
	mat:SetFloat("$c1_y", value * 0.5)
end)

PLUGIN:OnOptionChanged("sharpness.balance", shaderName, function(value)
	mat:SetFloat("$c1_z", value)
	mat:SetFloat("$c1_w", 1 - value)
end)

PLUGIN:OnClientReady("sharpness", ApplyParams)
