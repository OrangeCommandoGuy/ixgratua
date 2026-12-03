local Material = Material
local math_Clamp = math.Clamp
local math_Round = math.Round
local render_GetHDREnabled = render.GetHDREnabled
local GetRenderTargetEx = GetRenderTargetEx
local ScrW = ScrW
local ScrH = ScrH
local bit_bor = bit.bor
local render_GetScreenEffectTexture = render.GetScreenEffectTexture
local Color = Color
local shaderlib = shaderlib
local render_GetViewSetup = render.GetViewSetup
local render_UpdateScreenEffectTexture = render.UpdateScreenEffectTexture
local render_CopyRenderTargetToTexture = render.CopyRenderTargetToTexture
local render_PushRenderTarget = render.PushRenderTarget
local render_Clear = render.Clear
local render_SetMaterial = render.SetMaterial
local render_DrawScreenQuad = render.DrawScreenQuad
local render_PopRenderTarget = render.PopRenderTarget
local gui_MousePos = gui.MousePos
local render_SetScissorRect = render.SetScissorRect
local surface_SetDrawColor = surface.SetDrawColor
local surface_DrawLine = surface.DrawLine
local draw_DrawText = draw.DrawText
local hook_Add = hook.Add
local hook_Remove = hook.Remove
local pairs = pairs

local PLUGIN = PLUGIN

local shaderName = "SMAA"
shaderlib = shaderlib or {}

local edge_detect_mats = {
	Material("shaders/SMAAEdgeDetection_color"),
	Material("shaders/SMAAEdgeDetection_luma"),
	Material("shaders/smaaedgedetection_depth"),
}

local SMAAEdgeDetection = edge_detect_mats[ math_Clamp( math_Round( PLUGIN:GetOption("smaa.edgeDetect") + 1 ), 0, 3 ) ]

local SMAABlendingWeight = Material("shaders/SMAABlendingWeight")
local SMAANeighborhood = Material("shaders/SMAANeighborhood")

local rtFlags = render_GetHDREnabled() and CREATERENDERTARGETFLAGS_HDR or 0

IMAGE_FORMAT_IA88 = 6

local rt = GetRenderTargetEx("_rt_SMAAEdgeDetection", ScrW(), ScrH(),
	RT_SIZE_FULL_FRAME_BUFFER,
	MATERIAL_RT_DEPTH_NONE,
	bit_bor(4, 8, 256, 512),
	rtFlags,
	IMAGE_FORMAT_IA88
)

IMAGE_FORMAT_BGRA4444 = 19

local format = PLUGIN:GetOption("smaa.weightFormat") and IMAGE_FORMAT_BGRA4444 or IMAGE_FORMAT_RGBA8888

local rt2 = GetRenderTargetEx("_rt_SMAABlendingWeight", ScrW(), ScrH(),
	RT_SIZE_FULL_FRAME_BUFFER,
	MATERIAL_RT_DEPTH_NONE,
	bit_bor(4, 8, 256, 512),
	rtFlags,
	format
)

local screentexture = render_GetScreenEffectTexture()

local COMPARE_SMAA
local DEBUG_MAT

local color_0_255_0 = Color( 0, 255, 0, 255 )
local color_0_255_255 = Color( 0, 255, 255, 255 )
local color_red = Color( 255, 0, 0 )

local function SMAA()
	if (shaderlib) then if (!shaderlib.CanDrawEffects( render_GetViewSetup() )) then return end end

	render_UpdateScreenEffectTexture()
	render_CopyRenderTargetToTexture(screentexture)

	render_PushRenderTarget(rt)
		render_Clear(0,0,0,0)
		render_SetMaterial(SMAAEdgeDetection)
		render_DrawScreenQuad()
	render_PopRenderTarget()

	render_PushRenderTarget(rt2)
		render_Clear(0,0,0,0)
		render_SetMaterial(SMAABlendingWeight)
		render_DrawScreenQuad()
	render_PopRenderTarget()

	if (COMPARE_SMAA) then
		local x, y = gui_MousePos()

		render_SetMaterial(DEBUG_MAT or SMAANeighborhood)
		render_SetScissorRect( 0, 0, x, ScrH(), true )
			render_DrawScreenQuad()
		render_SetScissorRect( 0, 0, 0, 0, false )

		surface_SetDrawColor( color_red )
		surface_DrawLine(x, 0, x, ScrH() )

		draw_DrawText("SMAA", "BudgetLabel", math_Clamp(100, 0, x - 10), 50, color_0_255_0, TEXT_ALIGN_RIGHT)
		draw_DrawText("DEFAULT", "BudgetLabel", math_Clamp(ScrW() - 100, x + 10, ScrW()), 50, color_0_255_255, TEXT_ALIGN_LEFT)
	else
		render_SetMaterial(DEBUG_MAT or SMAANeighborhood)
		render_DrawScreenQuad()
	end
end

local hookname = "PostDrawEffects"

PLUGIN:BindToggle("smaa.enabled", function()
	hook_Add(hookname, shaderName, SMAA)
end, function()
	hook_Remove(hookname, shaderName)
end)

local DebugTextures = {
	SMAAEdgeDetection,
	SMAABlendingWeight,
}

DEBUG_MAT = DebugTextures[ PLUGIN:GetOption("smaa.debug") ]
PLUGIN:OnOptionChanged("smaa.debug", shaderName, function(newValue)
	DEBUG_MAT = DebugTextures[ newValue ]
end)

local SMAAConfig = {
	["smaa.threshold"]           = "$c0_x",
	["smaa.maxSearchSteps"]      = "$c0_y",
	["smaa.maxSearchStepsDiag"]  = "$c0_z",
	["smaa.cornerRounding"]      = "$c0_w",
}

local function SMAASetFloat(value, _, key)
	if (key == "smaa.threshold" and PLUGIN:GetOption("smaa.edgeDetect") == 2) then
		value = value * 0.025 * 0.1
	end

	local param = SMAAConfig[key]
	SMAAEdgeDetection:SetFloat(param, value)
	SMAABlendingWeight:SetFloat(param, value)
	SMAANeighborhood:SetFloat(param, value)
end

local function InitSMAAParams()
	for key in pairs(SMAAConfig) do
		SMAASetFloat(PLUGIN:GetOption(key), nil, key)
	end
end

PLUGIN:OnOptionChanged("smaa.threshold", shaderName, SMAASetFloat)
PLUGIN:OnOptionChanged("smaa.maxSearchSteps", shaderName, SMAASetFloat)
PLUGIN:OnOptionChanged("smaa.maxSearchStepsDiag", shaderName, SMAASetFloat)
PLUGIN:OnOptionChanged("smaa.cornerRounding", shaderName, SMAASetFloat)

PLUGIN:OnOptionChanged("smaa.edgeDetect", shaderName, function(newValue)
	SMAAEdgeDetection = edge_detect_mats[ newValue + 1 ]
	DebugTextures[1] = SMAAEdgeDetection
	DEBUG_MAT = DebugTextures[ PLUGIN:GetOption("smaa.debug") ]
	InitSMAAParams()
end)

COMPARE_SMAA = PLUGIN:GetOption("smaa.debugShow")
PLUGIN:OnOptionChanged("smaa.debugShow", shaderName, function(newValue)
	COMPARE_SMAA = newValue
end)

PLUGIN:OnClientReady("smaa", InitSMAAParams)
