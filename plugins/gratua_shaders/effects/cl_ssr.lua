local render_GetPowerOfTwoTexture = render.GetPowerOfTwoTexture
local render_GetScreenEffectTexture = render.GetScreenEffectTexture
local Material = Material
local math_Clamp = math.Clamp
local pairs = pairs
local hook_GetTable = hook.GetTable
local table_Merge = table.Merge
local hook_Add = hook.Add
local LocalPlayer = LocalPlayer
local IsValid = IsValid
local timer_Simple = timer.Simple
local halo_RenderedEntity = halo.RenderedEntity
local render_GetRenderTarget = render.GetRenderTarget
local render_SetStencilEnable = render.SetStencilEnable
local render_SetStencilWriteMask = render.SetStencilWriteMask
local render_SetStencilTestMask = render.SetStencilTestMask
local render_SetStencilReferenceValue = render.SetStencilReferenceValue
local render_SetStencilCompareFunction = render.SetStencilCompareFunction
local render_SetStencilPassOperation = render.SetStencilPassOperation
local render_SetStencilFailOperation = render.SetStencilFailOperation
local render_SetStencilZFailOperation = render.SetStencilZFailOperation
local math_max = math.max
local hook_Remove = hook.Remove
local render_SetMaterial = render.SetMaterial
local render_DrawScreenQuad = render.DrawScreenQuad
local GetConVar = GetConVar
local render_GetViewSetup = render.GetViewSetup
local shaderlib = shaderlib
local hook_Run = hook.Run
local render_UpdateScreenEffectTexture = render.UpdateScreenEffectTexture
local render_CopyRenderTargetToTexture = render.CopyRenderTargetToTexture
local render_OverrideBlend = render.OverrideBlend
local tonumber = tonumber
local Matrix = Matrix
local RunConsoleCommand = RunConsoleCommand
local math_floor = math.floor

local PLUGIN = PLUGIN

local shaderName = "SSR"

local ssr_textures = {
	render_GetPowerOfTwoTexture(),
	render_GetScreenEffectTexture( 0 ),
}

local screentexture = render_GetScreenEffectTexture()
local mat_ssr = Material("pp/pp_ssr_low")
local texture_ssr = ssr_textures[math_Clamp(PLUGIN:GetOption("ssr.texture"),1,2)]
local mat_ssr_stencil = Material("pp/pp_ssr_stencil_low")
local debug_mode = false

local function ssr_setfloat(str, value)
	mat_ssr:SetFloat(str, value)
	mat_ssr_stencil:SetFloat(str, value)
end

local function ssr_setmatrix(str, matrix)
	mat_ssr:SetMatrix(str, matrix)
	mat_ssr_stencil:SetMatrix(str, matrix)
end

local function InitSSR()

	local ssr_mats = {
		Material("pp/pp_ssr_low");
		Material("pp/pp_ssr_medium");
		Material("pp/pp_ssr_high");
	}

	local ssr_stencil_mats = {
		Material("pp/pp_ssr_stencil_low");
		Material("pp/pp_ssr_stencil_medium");
		Material("pp/pp_ssr_stencil_high");
	}

	local hook_name = "PostBumpDraw"

	STENCIL_SSR = 0x30

	local white_classes = {}
	for name_hook, func in pairs(hook_GetTable()["ConfigClassesSSR"] or {}) do
		table_Merge(white_classes, func())
	end

	SSR_ENT_NUM = SSR_ENT_NUM or 0
	SSR_ENTS_INDEX = SSR_ENTS_INDEX or {}

	hook_Add("PostCleanupMap", shaderName, function()
		SSR_ENT_NUM = 0
		SSR_ENTS_INDEX = {}
	end)

	hook_Add( "OnEntityCreated", shaderName, function( ent )
		local ply = LocalPlayer()
		if !IsValid(ply) then return end
		local class = ent:GetClass()
		if class == "gmod_hands" then return end
		if ent:IsPlayer() then return end
		local model = ent:GetModel()

		if !white_classes[class] then return end

		SSR_ENT_NUM = SSR_ENT_NUM + 1
		SSR_ENTS_INDEX[ent:EntIndex()] = true

		timer_Simple(0, function()

			ent.RenderOverride = function(self, flags)
				if halo_RenderedEntity() == self then self:DrawModel(flags) return end

				local rt = render_GetRenderTarget()
				if rt and rt:GetName() == "_rt_waterreflection" then self:DrawModel(flags) return end

				render_SetStencilEnable( true )

			    render_SetStencilWriteMask(0xFF)
			    render_SetStencilTestMask(0xFF)
			    render_SetStencilReferenceValue(STENCIL_SSR)

			    render_SetStencilCompareFunction(STENCIL_ALWAYS)
			    render_SetStencilPassOperation(STENCIL_REPLACE)
			    render_SetStencilFailOperation(STENCIL_KEEP)
			    render_SetStencilZFailOperation(STENCIL_KEEP)

				self:DrawModel(flags)

				render_SetStencilEnable( false )
			end
		end)
	end )

	hook_Add("EntityRemoved", shaderName, function(ent)
		if !ent:IsValid() then return end

		local index = ent:EntIndex()

		if SSR_ENTS_INDEX[index] then
			SSR_ENT_NUM = math_max(0, SSR_ENT_NUM - 1)
		end
	end)

	hook_Add("ShutDown", shaderName, function()
		hook_Remove("EntityRemoved", shaderName)
	end)

	local function EnableStencilSSR()
		hook_Add("DrawStencilSSR", shaderName, function()
			render_SetStencilEnable(true)

			render_SetStencilPassOperation(STENCIL_KEEP)
			render_SetStencilFailOperation(STENCIL_KEEP)
			render_SetStencilZFailOperation(STENCIL_KEEP)
			render_SetStencilCompareFunction(STENCIL_EQUAL)

			render_SetStencilReferenceValue(STENCIL_SSR)

			render_SetMaterial(mat_ssr_stencil)
			render_DrawScreenQuad()

			render_SetStencilEnable(false)
		end)
	end

	local function EnableDebugMode()
	end

	local function EnableSSR()
		if !GSHADER then
			LocalPlayer():ChatPrint( "(Missing addon GShader library) Please install GShader library to correctly work of ssr https://steamcommunity.com/sharedfiles/filedetails/?id=3542644649." )
			return
		end

		if GetConVar("mat_aaquality"):GetInt() > 0 or GetConVar("mat_antialias"):GetInt() > 1  then
			LocalPlayer():ChatPrint( "CAUTION! SSR NOT WORKS WITH MSAA!!! MSAA NOT SUPPORT DEFERRED RENDER. Use SMAA or FXAA addon!" )
		end

		if !PLUGIN:GetOption("shaderlib.enabled") then PLUGIN:SetLocalOption("shaderlib.enabled", true) end
		if !PLUGIN:GetOption("shaderlib.depthBuffer") then PLUGIN:SetLocalOption("shaderlib.depthBuffer", true) end
		if !PLUGIN:GetOption("shaderlib.bumps") then PLUGIN:SetLocalOption("shaderlib.bumps", true) end

		if PLUGIN:GetOption("ssr.stencil") then EnableStencilSSR() end
		if PLUGIN:GetOption("ssr.debug") then EnableDebugMode() end

		hook_Add(hook_name, shaderName, function()
			local viewSetup = render_GetViewSetup()
			if !shaderlib.CanDrawEffects(viewSetup) then return end

			hook_Run("PreDrawSSR", viewSetup)

			local pos = viewSetup.origin

			local ViewProj = shaderlib.GetViewProjMatrix(viewSetup)
			ssr_setmatrix("$viewprojmat", ViewProj)

			ssr_setfloat("$c0_x", pos.x)
			ssr_setfloat("$c0_y", pos.y)
			ssr_setfloat("$c0_z", pos.z)

			ssr_setfloat("$c1_w", MATERIAL_FOG_MODE)

			render_UpdateScreenEffectTexture()
			render_CopyRenderTargetToTexture(screentexture)

			if !debug_mode then
				render_OverrideBlend(true, BLEND_ONE, BLEND_ONE, BLENDFUNC_ADD)
			end

			local nomask = PLUGIN:GetOption("ssr.noMask")
			render_SetMaterial(nomask and mat_ssr_stencil or mat_ssr)
			render_DrawScreenQuad()

			if SSR_ENT_NUM > 0 and !nomask then
				hook_Run("DrawStencilSSR")
			end

			render_OverrideBlend(false)
		end)
	end

	PLUGIN:OnOptionChanged( "ssr.enabled", shaderName, function( identifier )
		local enabled = identifier

		if enabled then
			EnableSSR()
		else
			hook_Remove("RenderScreenspaceEffects", shaderName)
			hook_Remove("PostBumpDraw", shaderName)
			hook_Remove("HUDPaint", shaderName)
			hook_Remove("PreDrawSSR", shaderName)
			hook_Remove("DrawStencilSSR", shaderName)
		end
	end )

	PLUGIN:OnOptionChanged( "ssr.stencil", shaderName, function( identifier )
		local enabled = identifier

		if enabled then
			EnableStencilSSR()
		else
			hook_Remove("DrawStencilSSR", shaderName)
		end
	end )

	PLUGIN:OnOptionChanged( "ssr.debug", shaderName, function( identifier )
		local enabled = identifier
		debug_mode = enabled

		if enabled then
			EnableDebugMode()
		else
			hook_Remove("HUDPaint", shaderName)
		end
	end )

	PLUGIN:OnOptionChanged( "ssr.intensity", shaderName, function( identifier )
		mat_ssr:SetFloat("$c1_y", identifier)
	end )

	PLUGIN:OnOptionChanged( "ssr.stencilIntensity", shaderName, function( identifier )
		mat_ssr_stencil:SetFloat("$c1_y", identifier)
	end )

	PLUGIN:OnOptionChanged( "ssr.contrast", shaderName, function( identifier )
		ssr_setfloat("$c3_w", identifier)
	end )

	PLUGIN:OnOptionChanged( "ssr.tintR", shaderName, function( identifier )
		ssr_setfloat("$c3_x", tonumber(identifier)/255 )
	end )

	PLUGIN:OnOptionChanged( "ssr.tintG", shaderName, function( identifier )
		ssr_setfloat("$c3_y", tonumber(identifier)/255)
	end )

	PLUGIN:OnOptionChanged( "ssr.tintB", shaderName, function( identifier )
		ssr_setfloat("$c3_z", tonumber(identifier)/255)
	end )

	local mData = Matrix()

	PLUGIN:OnOptionChanged( "ssr.saturationR", shaderName, function( identifier )
		mData:SetField(1, 1, tonumber(identifier)/255)
		ssr_setmatrix("$INVVIEWPROJMAT", mData)
	end )

	PLUGIN:OnOptionChanged( "ssr.saturationG", shaderName, function( identifier )
		mData:SetField(2, 1, tonumber(identifier)/255)
		ssr_setmatrix("$INVVIEWPROJMAT", mData)
	end )

	PLUGIN:OnOptionChanged( "ssr.saturationB", shaderName, function( identifier )
		mData:SetField(3, 1, tonumber(identifier)/255)
		ssr_setmatrix("$INVVIEWPROJMAT", mData)
	end )

	PLUGIN:OnOptionChanged( "ssr.length", shaderName, function( identifier )
		ssr_setfloat("$c2_x", identifier)
	end )

	PLUGIN:OnOptionChanged( "ssr.fresnel", shaderName, function( identifier )
		ssr_setfloat("$c1_x", identifier)
	end )

	PLUGIN:OnOptionChanged( "ssr.error", shaderName, function( identifier )
		ssr_setfloat("$c2_y", identifier)
	end )

	PLUGIN:OnOptionChanged( "ssr.threshold", shaderName, function( identifier )
		ssr_setfloat("$c2_z", identifier)
	end )

	local function InitParams()
		mat_ssr:SetFloat("$c1_y", PLUGIN:GetOption("ssr.intensity"))
		mat_ssr_stencil:SetFloat("$c1_y", PLUGIN:GetOption("ssr.stencilIntensity"))

		ssr_setfloat("$c2_x", PLUGIN:GetOption("ssr.length"))
		ssr_setfloat("$c3_w", PLUGIN:GetOption("ssr.contrast"))
		ssr_setfloat("$c3_x", PLUGIN:GetOption("ssr.tintR")/255)
		ssr_setfloat("$c3_y", PLUGIN:GetOption("ssr.tintG")/255)
		ssr_setfloat("$c3_z", PLUGIN:GetOption("ssr.tintB")/255)
		ssr_setfloat("$c1_x", PLUGIN:GetOption("ssr.fresnel"))
		ssr_setfloat("$c2_y", PLUGIN:GetOption("ssr.error"))
		ssr_setfloat("$c2_z", PLUGIN:GetOption("ssr.threshold"))

		mData:SetField(1, 1, PLUGIN:GetOption("ssr.saturationR")/255)
		mData:SetField(2, 1, PLUGIN:GetOption("ssr.saturationG")/255)
		mData:SetField(3, 1, PLUGIN:GetOption("ssr.saturationB")/255)
		ssr_setmatrix("$INVVIEWPROJMAT", mData)

		local i = math_Clamp(PLUGIN:GetOption("ssr.texture"),1,2)
		texture_ssr = ssr_textures[i]
		mat_ssr:SetTexture("$basetexture", texture_ssr)
		mat_ssr_stencil:SetTexture("$basetexture", texture_ssr)

		local lin = i == 1 and 1 or 0
		mat_ssr:SetInt("$linearead_basetexture", lin)
		mat_ssr_stencil:SetInt("$linearead_basetexture", lin)
	end

	PLUGIN:OnOptionChanged( "ssr.quality", shaderName, function( identifier )
		local i = tonumber(identifier)

		mat_ssr = ssr_mats[ i ]
		mat_ssr_stencil = ssr_stencil_mats[ i ]

		if PLUGIN:GetOption("ssr.auto") then
			RunConsoleCommand("r_ssr_length", lenght_t[i])
		end

		InitParams()
	end )

	PLUGIN:OnOptionChanged( "ssr.texture", shaderName, InitParams )

	timer_Simple(0, function()
		local i = math_Clamp( math_floor( PLUGIN:GetOption("ssr.quality") ), 1, #ssr_mats )
		mat_ssr = ssr_mats[ i ] or ssr_mats[ 1 ]
		mat_ssr_stencil = ssr_stencil_mats[ i ] or ssr_stencil_mats[ 1 ]
		if PLUGIN:GetOption("ssr.enabled") then EnableSSR()  end
		InitParams()
	end)

	SSR_INITED = true
end

PLUGIN:OnClientReady("ssr", InitSSR)

