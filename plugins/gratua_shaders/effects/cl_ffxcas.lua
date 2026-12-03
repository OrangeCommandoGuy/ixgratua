local PLUGIN = PLUGIN

local shaderName = "FidelityFXCAS"

shaderlib = shaderlib or {}

local screentexture = render.GetScreenEffectTexture()
local mat = Material("pp/ffx_cas")
local mat_debug = Material("pp/ffx_cas_debug")

local function EnableSharpness()
	hook.Add("PreDrawHUD", shaderName, function()
		if (shaderlib) then if (!shaderlib.CanDrawEffects()) then return end end
		render.UpdateScreenEffectTexture()
		render.CopyRenderTargetToTexture(screentexture)
		local _debug = PLUGIN:GetOption("ffxcas.debug")
		render.SetMaterial(_debug and mat_debug or mat)
		render.DrawScreenQuad()
	end)
end

local function CalculateCAS()
	local CAS = PLUGIN:GetOption("ffxcas.factor")
	local peak = 1 / (3 * CAS - 8.)
	mat:SetFloat("$c0_x", peak)
	mat_debug:SetFloat("$c0_x", peak)
end

PLUGIN:BindToggle("ffxcas.enabled", EnableSharpness, function()
	hook.Remove("PreDrawHUD", shaderName)
end)

PLUGIN:OnOptionChanged("ffxcas.factor", shaderName, CalculateCAS)

PLUGIN:OnClientReady("ffxcas", CalculateCAS)
