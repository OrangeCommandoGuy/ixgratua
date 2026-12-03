local render_GetHDREnabled = render.GetHDREnabled
local ScrH = ScrH
local render_GetScreenEffectTexture = render.GetScreenEffectTexture
local Material = Material
local GetRenderTargetEx = GetRenderTargetEx
local ScrW = ScrW
local bit_bor = bit.bor
local math_Clamp = math.Clamp
local shaderlib = shaderlib
local hook_Run = hook.Run
local render_PushRenderTarget = render.PushRenderTarget
local render_SetMaterial = render.SetMaterial
local render_DrawScreenQuad = render.DrawScreenQuad
local render_PopRenderTarget = render.PopRenderTarget
local render_OverrideBlend = render.OverrideBlend
local render_UpdateScreenEffectTexture = render.UpdateScreenEffectTexture
local render_CopyRenderTargetToTexture = render.CopyRenderTargetToTexture
local hook_Add = hook.Add
local render_DrawTextureToScreenRect = render.DrawTextureToScreenRect
local draw_DrawText = draw.DrawText
local RunConsoleCommand = RunConsoleCommand
local hook_Remove = hook.Remove
local LocalPlayer = LocalPlayer
local game_SinglePlayer = game.SinglePlayer
local GetConVar = GetConVar
local render_Clear = render.Clear
local render_GetToneMappingScaleLinear = render.GetToneMappingScaleLinear
local Matrix = Matrix
local print = print
local tonumber = tonumber
local math_Round = math.Round
local Vector = Vector
local CreateMaterial = CreateMaterial

local PLUGIN = PLUGIN

local shaderName = "PhysicallyBasedBloom"
local physbasedbloom = {}

local max_iterations = 16

local flags = render_GetHDREnabled() and CREATERENDERTARGETFLAGS_HDR or 0

function physbasedbloom.CalcMaxIterations()
	for i = 1,max_iterations do
		local s = 2^(i-1)
		local h = ScrH()/s

		if h < 2 then break end
		max_iterations = i
	end
end

physbasedbloom.CalcMaxIterations()

local image_format = PLUGIN:GetOption("pbb.format") == 1 and IMAGE_FORMAT_RGBA16161616F or IMAGE_FORMAT_RGB888

local screentexture = render_GetScreenEffectTexture()
local mask_mat 			= Material("pp/bloom_mask")
local chroma_mat 		= Material("pp/bloom_chromatic")
local chromatic_aberration = PLUGIN:GetOption("pbb.chromatic")
local bloom_mat_combine = Material("pp/bloom_combine")

local rt_emissive = GetRenderTargetEx("_rt_Emissive", ScrW(), ScrH(),
	RT_SIZE_FULL_FRAME_BUFFER,
	MATERIAL_RT_DEPTH_NONE,
	bit_bor(4,8,16,256,512,8388608),
	flags,
	IMAGE_FORMAT_RGB888
)

local options = {
	"pp/dirtmasktexture";
	"pp/lensdirt";
	"pp/fx_lensdirt";
	"pp/lensdirt_ins2";
}

local function OnSelectMat(material)
	local mat = Material(material)
	if mat:IsError() or !mat then
		mat = Material(options[1])
	end

	local basetexture 	= mat:GetTexture("$basetexture")
	bloom_mat_combine:SetTexture("$texture1", basetexture)
end

RT_BLOOM = RT_BLOOM or {}
BLOOM_MATS_DOWN = BLOOM_MATS_DOWN or {}
BLOOM_MATS_UP = BLOOM_MATS_UP or {}

local bloom_mips_count = PLUGIN:GetOption("pbb.iterations") or max_iterations
bloom_mips_count = math_Clamp(bloom_mips_count,1,max_iterations)
local rt_base_name = "_rt_pbb"
local bloom_up = Material("pp/bloom_up")
local bloom_up_keyvalues = bloom_up:GetKeyValues()
bloom_up_keyvalues["$flags2"] = nil
bloom_up_keyvalues["$flags_defined2"] = nil
bloom_up_keyvalues["$flags"] = nil
bloom_up_keyvalues["$flags_defined"] = nil
bloom_up_keyvalues["$pixshader"] = "bloom_up_ps30"

local bloom_down = Material("pp/bloom_down")
local bloom_down_keyvalues = bloom_down:GetKeyValues()
bloom_down_keyvalues["$flags2"] = nil
bloom_down_keyvalues["$flags_defined2"] = nil
bloom_down_keyvalues["$flags"] = nil
bloom_down_keyvalues["$flags_defined"] = nil

local function SetFloatMat(key, value)
	bloom_mat_combine:SetFloat(key, value)
end

local function SetTextureMat(key, value)
	bloom_mat_combine:SetTexture(key, value)
end

local function PhysicallyBasedBloom()
	if shaderlib and !shaderlib.CanDrawEffects() then return end
	hook_Run("PreDrawBloom")

	render_PushRenderTarget(RT_BLOOM[1])
		render_SetMaterial( BLOOM_MATS_DOWN[1] )
		render_DrawScreenQuad()
	render_PopRenderTarget()

	for i = 2, bloom_mips_count do
		render_PushRenderTarget(RT_BLOOM[i])
			render_SetMaterial( BLOOM_MATS_DOWN[i] )
			render_DrawScreenQuad()
		render_PopRenderTarget()
	end

	render_OverrideBlend( true, BLEND_ONE, BLEND_ONE, BLENDFUNC_ADD )

	for i = bloom_mips_count - 1, 1, -1 do
		render_PushRenderTarget(RT_BLOOM[i])
			render_SetMaterial( BLOOM_MATS_UP[i] )
			render_DrawScreenQuad()
		render_PopRenderTarget()
	end

	render_OverrideBlend( false )

	render_UpdateScreenEffectTexture()
	render_CopyRenderTargetToTexture(screentexture)
	render_SetMaterial( bloom_mat_combine )
	render_DrawScreenQuad()
end

local tonemap_value = 0

local function EnableDebugMode()
	hook_Add("HUDPaint", shaderName, function()
		render_DrawTextureToScreenRect(rt_emissive,  ScrW()-ScrW()/3,0, ScrW()/3, ScrH()/3)
		bloom_mat_combine:SetTexture("$basetexture", "black")

		draw_DrawText("Tonemap Linear Value: " .. tonemap_value, "BudgetLabel", ScrW()*0.5, ScrH()*0.2, color_white, TEXT_ALIGN_LEFT)
	end)
end

local function DisableBloom()
	RunConsoleCommand("mat_disable_bloom", old_mat_disable_bloom)

	hook_Remove("PreDrawEffects", shaderName)
	hook_Remove("RenderScreenspaceEffects", shaderName)
	hook_Remove("HUDPaint", shaderName)
	hook_Remove("PreDrawShadows", shaderName)
end

local function NotifyChangeResolution()
	DisableBloom()
	LocalPlayer():ChatPrint( "(Change screen resolution) Retry to "..(game_SinglePlayer() and "map" or "server").." for Physically Based Bloom works again." )
end

hook_Add( "OnScreenSizeChanged", shaderName, function( oldWidth, oldHeight, newWidth, newHeight )
	if newWidth == oldWidth and newHeight == oldHeight then return end
	CHANGED_RESOLUTION = true
	NotifyChangeResolution()
end )

local hook_mask = "PreDrawBloom"
local mask_mat = (PLUGIN:GetOption("pbb.sky") and GSHADER) and Material("pp/bloom_mask") or Material("pp/bloom_mask_no_sky")

function physbasedbloom.EnablePhysBasedBloom()
	if !PHYS_BASE_BLOOM_INITED then
		physbasedbloom.CalcMaxIterations()
		physbasedbloom.InitPhysBasedBloom()
	end

	if CHANGED_RESOLUTION then NotifyChangeResolution() return end

	if GSHADER and !PLUGIN:GetOption("shaderlib.depthBuffer") then PLUGIN:SetLocalOption("shaderlib.depthBuffer", true) end

	old_mat_disable_bloom = GetConVar("mat_disable_bloom"):GetInt()
	RunConsoleCommand("mat_disable_bloom", 1)

	hook_Add(hook_mask, shaderName, function()
		if shaderlib and !shaderlib.CanDrawEffects() then return end
		render_UpdateScreenEffectTexture()
		render_CopyRenderTargetToTexture(screentexture)

		render_PushRenderTarget(rt_emissive)
			render_Clear(0,0,0,0)
			render_SetMaterial(mask_mat)
			render_DrawScreenQuad()
		render_PopRenderTarget()

		if chromatic_aberration then
			render_PushRenderTarget(rt_emissive)
				render_SetMaterial(chroma_mat)
				render_DrawScreenQuad()
			render_PopRenderTarget()
		end

		tonemap_value = render_GetToneMappingScaleLinear().x
		local value = (PLUGIN:GetOption("pbb.tonemap") and tonemap_value or 1) * PLUGIN:GetOption("pbb.colorMultiply")
		SetFloatMat("$c1_w", value)
	end)

	hook_Add("RenderScreenspaceEffects", shaderName, PhysicallyBasedBloom)

	if PLUGIN:GetOption("pbb.debug") then EnableDebugMode() end
end

local function StartPBB()
	if PLUGIN:GetOption("pbb.enabled") then physbasedbloom.EnablePhysBasedBloom() end
end

PLUGIN:OnOptionChanged( "pbb.enabled", shaderName, function( identifier )
	local enabled = identifier

	if enabled then
		physbasedbloom.EnablePhysBasedBloom()
	else
		DisableBloom()
	end
end )

local bloom_matrix = Matrix()

local function InitMaskMatrix()
	mask_mat = (GSHADER and PLUGIN:GetOption("pbb.sky")) and Material("pp/bloom_mask") or Material("pp/bloom_mask_no_sky")
	local _Threshold = PLUGIN:GetOption("pbb.threshold")
	print(_Threshold)
	local _SoftThreshold = PLUGIN:GetOption("pbb.softThreshold")

	bloom_matrix:SetField( 1, 1, _Threshold )
	local knee = _Threshold * _SoftThreshold
	bloom_matrix:SetField( 3, 1, knee )
	local knee2 = 2 * knee
	bloom_matrix:SetField( 4, 1, knee2 )

	local knee4 = (4 * knee + 0.00001)
	bloom_matrix:SetField( 1, 2, knee2 )

	local _Intensity = PLUGIN:GetOption("pbb.thresholdIntensity")
	bloom_matrix:SetField( 2, 1, _Intensity )

	mask_mat:SetMatrix("$viewprojmat", bloom_matrix)
end

PLUGIN:OnOptionChanged( "pbb.threshold", shaderName, function( identifier )

	local value = tonumber(identifier)

	bloom_matrix:SetField( 1, 1, value )
	local knee = value * PLUGIN:GetOption("pbb.softThreshold")
	bloom_matrix:SetField( 3, 1, knee )
	local knee2 = 2 * knee
	bloom_matrix:SetField( 4, 1, knee2 )

	local knee4 = (4 * knee + 0.00001)
	bloom_matrix:SetField( 1, 2, knee2 )

	mask_mat:SetMatrix("$viewprojmat", bloom_matrix)
	print(value)
end )

PLUGIN:OnOptionChanged( "pbb.softThreshold", shaderName, function( identifier )

	local value = tonumber(identifier)
	local knee = PLUGIN:GetOption("pbb.threshold") * value
	bloom_matrix:SetField( 3, 1, knee )

	mask_mat:SetMatrix("$viewprojmat", bloom_matrix)
end )

PLUGIN:OnOptionChanged( "pbb.thresholdIntensity", shaderName, function( identifier )
	local value = tonumber(identifier)
	bloom_matrix:SetField( 1, 2, value )

	mask_mat:SetMatrix("$viewprojmat", bloom_matrix)
end )

PLUGIN:OnOptionChanged( "pbb.debug", shaderName, function( identifier )
	local enabled = identifier

	if enabled then
		EnableDebugMode()
	else
		bloom_mat_combine:SetTexture("$basetexture", "_rt_FullFrameFB")
		hook_Remove("HUDPaint", shaderName)
	end

end )

PLUGIN:OnOptionChanged( "pbb.r", shaderName, function( identifier )
	SetFloatMat("$c1_x", identifier/255)
end )

PLUGIN:OnOptionChanged( "pbb.g", shaderName, function( identifier )
	SetFloatMat("$c1_y", identifier/255)
end )

PLUGIN:OnOptionChanged( "pbb.b", shaderName, function( identifier )
	SetFloatMat("$c1_z", identifier/255)
end )

local function SetScaleBloom(key, value)
	for i = 1,bloom_mips_count do
		if BLOOM_MATS_UP[i] then
			BLOOM_MATS_UP[i]:SetFloat(key, value)
		end
	end
end

PLUGIN:OnOptionChanged( "pbb.scaleX", shaderName, function( identifier )
	SetScaleBloom("$c0_x", identifier)
end )

PLUGIN:OnOptionChanged( "pbb.scaleY", shaderName, function( identifier )
	SetScaleBloom("$c0_y", identifier)
end )

PLUGIN:OnOptionChanged( "pbb.scaleZ", shaderName, function( identifier )
	SetScaleBloom("$c0_z", identifier)
end )

PLUGIN:OnOptionChanged( "pbb.iterations", shaderName, function( identifier )
	bloom_mips_count = math_Clamp(math_Round(identifier), 1, max_iterations)
end )

PLUGIN:OnOptionChanged( "pbb.chromatic", shaderName, function( identifier )
	chromatic_aberration = identifier
end )

PLUGIN:OnOptionChanged( "pbb.strength", shaderName, function( identifier )
	SetFloatMat("$c2_w", identifier)
end )

PLUGIN:OnOptionChanged( "pbb.dirtIntensity", shaderName, function( identifier )
	SetFloatMat("$c3_x", identifier)
end )

local function getFinalColor(value, n)
	n = 1 + tonumber(n)/10
	chroma_mat:SetFloat(value, n)
end

PLUGIN:OnOptionChanged( "pbb.chromaR", shaderName, function( identifier )
	getFinalColor("$c0_x", identifier)
end )

PLUGIN:OnOptionChanged( "pbb.chromaG", shaderName, function( identifier )
	getFinalColor("$c0_y", identifier)
end )

PLUGIN:OnOptionChanged( "pbb.chromaB", shaderName, function( identifier )
	getFinalColor("$c0_z", identifier)
end )

PLUGIN:OnOptionChanged( "pbb.chromaPower", shaderName, function( identifier )
	chroma_mat:SetFloat("$c3_x", identifier)
end )

PLUGIN:OnOptionChanged( "pbb.sky", shaderName, function( identifier )
	local state = identifier
	mask_mat = (state and GSHADER) and Material("pp/bloom_mask") or Material("pp/bloom_mask_no_sky")
	InitMaskMatrix()
end )

local gamma = 1

local function UpdateCombine()
	bloom_mat_combine = PLUGIN:GetOption("pbb.dirt") and Material("pp/bloom_combine_dirt") or Material("pp/bloom_combine")
	local _ColorIntensity = Vector(PLUGIN:GetOption("pbb.r"),PLUGIN:GetOption("pbb.g"),PLUGIN:GetOption("pbb.b"))/255
	local _ColorMultiply = PLUGIN:GetOption("pbb.colorMultiply")

	SetFloatMat("$c1_x", _ColorIntensity.x)
	SetFloatMat("$c1_y", _ColorIntensity.y)
	SetFloatMat("$c1_z", _ColorIntensity.z)
	SetFloatMat("$c3_x", PLUGIN:GetOption("pbb.dirtIntensity"))
	SetFloatMat("$c2_w", PLUGIN:GetOption("pbb.strength"))
	SetFloatMat("$c1_x", (PLUGIN:GetOption("pbb.r")/255) ^ gamma)
	SetFloatMat("$c1_y", (PLUGIN:GetOption("pbb.g")/255) ^ gamma)
	SetFloatMat("$c1_z", (PLUGIN:GetOption("pbb.b")/255) ^ gamma)

	SetTextureMat("$texture2", RT_BLOOM[1])

	OnSelectMat( PLUGIN:GetOption("pbb.dirtTexture") )
end

PLUGIN:OnOptionChanged( "pbb.dirt", shaderName, function( identifier )
	UpdateCombine()
end )

local function InitChroma()
	getFinalColor("$c0_x", PLUGIN:GetOption("pbb.chromaR"))
	getFinalColor("$c0_y", PLUGIN:GetOption("pbb.chromaG"))
	getFinalColor("$c0_z", PLUGIN:GetOption("pbb.chromaG"))
	chroma_mat:SetFloat("$c3_x", PLUGIN:GetOption("pbb.chromaPower"))
end

function physbasedbloom.InitPhysBasedBloom()
	for i = 1,max_iterations do
		local s = 2^(i-1)
		local w = ScrW()/s
		local h = ScrH()/s

		RT_BLOOM[i] = GetRenderTargetEx(rt_base_name..i, w, h,
			RT_SIZE_LITERAL,
			MATERIAL_RT_DEPTH_NONE,
			bit_bor(4,8,256,512,16),
			flags,
			image_format
		)

		local is_first = i == 1

		BLOOM_MATS_DOWN[i] = is_first and Material("pp/bloom_down_first") or CreateMaterial("bloom_dow2n_"..i, "screenspace_general", bloom_down_keyvalues)
		BLOOM_MATS_DOWN[i]:SetFloat("$c0_y", 0.25)
		BLOOM_MATS_UP[i] = CreateMaterial("bloom_up"..i, "screenspace_general", bloom_up_keyvalues)
		BLOOM_MATS_UP[i]:SetFloat("$c0_x", PLUGIN:GetOption("pbb.scaleX"))
		BLOOM_MATS_UP[i]:SetFloat("$c0_y", PLUGIN:GetOption("pbb.scaleY"))
		BLOOM_MATS_UP[i]:SetFloat("$c0_z", PLUGIN:GetOption("pbb.scaleZ"))
	end

	BLOOM_MATS_DOWN[1]:SetTexture("$basetexture", rt_emissive)

	for i = 2, max_iterations do
		BLOOM_MATS_DOWN[i]:SetTexture("$basetexture", RT_BLOOM[i - 1])
	end

	for i = bloom_mips_count - 1, 1, -1 do
		BLOOM_MATS_UP[i]:SetTexture("$basetexture", RT_BLOOM[i + 1])
	end

	UpdateCombine()

	InitChroma()

	PHYS_BASE_BLOOM_INITED = true
end

print(PLUGIN.OnClientReady)
PLUGIN:OnClientReady("bloom", function()
	physbasedbloom.InitPhysBasedBloom()
	InitMaskMatrix()
	StartPBB()
end)

