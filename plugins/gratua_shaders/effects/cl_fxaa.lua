local PLUGIN = PLUGIN

local shaderName = "FXAA"

local screentexture = render.GetScreenEffectTexture()

local fxaa_mats = {
	Material("pp/pp_fxaa_low"),
	Material("pp/pp_fxaa_medium"),
	Material("pp/pp_fxaa_high"),
}

local fxaa_mat = fxaa_mats[PLUGIN:GetOption("fxaa.quality")] or fxaa_mats[1]
local shader = fxaa_mat:GetShader()
local keyvalues = fxaa_mat:GetKeyValues()
keyvalues["$flags2"] = nil
keyvalues["$flags_defined"] = nil
keyvalues["$flags"] = nil
keyvalues["$flags_defined2"] = nil

local mats = {}

local function EnableFXAA()
	hook.Add("PostDrawEffects", shaderName, function()
		local rt = render.GetRenderTarget()

		if (rt and !mats[rt:GetName()]) then
			local rt_name = rt:GetName()
			mats[rt_name] = CreateMaterial("fxaa_" .. rt_name, shader, keyvalues)
			mats[rt_name]:SetTexture("$basetexture", rt)
		end

		render.UpdateScreenEffectTexture()
		render.CopyRenderTargetToTexture(screentexture)

		render.SetMaterial(rt and mats[rt:GetName()] or fxaa_mat)
		render.DrawScreenQuad()
	end)
end

local function InitFXAAParams()
	fxaa_mat = fxaa_mats[PLUGIN:GetOption("fxaa.quality")] or fxaa_mat
	fxaa_mat:SetFloat("$c0_x", PLUGIN:GetOption("fxaa.subpix"))
	fxaa_mat:SetFloat("$c0_y", PLUGIN:GetOption("fxaa.edgeThreshold"))
	fxaa_mat:SetFloat("$c0_z", PLUGIN:GetOption("fxaa.edgeThresholdMin"))
end

PLUGIN:BindToggle("fxaa.enabled", EnableFXAA, function()
	hook.Remove("PostDrawEffects", shaderName)
end)

PLUGIN:OnOptionChanged("fxaa.quality", shaderName, InitFXAAParams)
PLUGIN:OnOptionChanged("fxaa.subpix", shaderName, InitFXAAParams)
PLUGIN:OnOptionChanged("fxaa.edgeThreshold", shaderName, InitFXAAParams)
PLUGIN:OnOptionChanged("fxaa.edgeThresholdMin", shaderName, InitFXAAParams)

PLUGIN:OnClientReady("fxaa", InitFXAAParams)
