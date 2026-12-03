local render_GetScreenEffectTexture = render.GetScreenEffectTexture
local ScrW = ScrW
local ScrH = ScrH
local GetRenderTargetEx = GetRenderTargetEx
local bit_bor = bit.bor
local Material = Material
local math_Clamp = math.Clamp
local math_Round = math.Round
local render_OverrideBlend = render.OverrideBlend
local render_SetMaterial = render.SetMaterial
local render_DrawScreenQuad = render.DrawScreenQuad
local Matrix = Matrix
local shaderlib = shaderlib
local hook_Run = hook.Run
local render_GetViewSetup = render.GetViewSetup
local EyePos = EyePos
local cam_Start2D = cam.Start2D
local render_UpdateScreenEffectTexture = render.UpdateScreenEffectTexture
local render_CopyRenderTargetToTexture = render.CopyRenderTargetToTexture
local render_PushRenderTarget = render.PushRenderTarget
local render_Clear = render.Clear
local render_PopRenderTarget = render.PopRenderTarget
local cam_End2D = cam.End2D
local hook_Remove = hook.Remove
local hook_Add = hook.Add
local LocalPlayer = LocalPlayer
local timer_Simple = timer.Simple

local PLUGIN = PLUGIN

local shaderName = "SSAOPlus"

local function InitSSAO()
	local screentexture = render_GetScreenEffectTexture()

	local upsampling = PLUGIN:GetOption("ssao.downsample")
	local mul = upsampling and 0.5 or 1
	local w,h = ScrW() * mul, ScrH() * mul

	local ssao_rt = GetRenderTargetEx("_rt_SSAO", w,h,
	    RT_SIZE_LITERAL,
	    MATERIAL_RT_DEPTH_NONE,
	    bit_bor(1,4,8,256,512),
	    0,
	    IMAGE_FORMAT_RGBA8888
	)

	local ssao_rt2 = GetRenderTargetEx("_rt_SSAO_filter", w,h,
	    RT_SIZE_LITERAL,
	    MATERIAL_RT_DEPTH_NONE,
	    bit_bor(1,4,8,256,512),
	    0,
	    IMAGE_FORMAT_RGBA8888
	)

	local upsample_mat = Material("pp/ssao_upsample")

	local ssao_mats = {
		Material("pp/pp_ssao_plus_very_low");
		Material("pp/pp_ssao_plus_low");
		Material("pp/pp_ssao_plus_medium");
		Material("pp/pp_ssao_plus_high");
	}

	local ssao_plus_mat = ssao_mats[1]

	local function getSSAOMat(i)
		i = i or math_Clamp( math_Round( PLUGIN:GetOption("ssao.quality") ), 1, #ssao_mats )
		ssao_plus_mat = ssao_mats[i] or ssao_mats[1]
	end

	getSSAOMat(i)

	local pp_ssao_v = upsampling and Material("pp/ssao_blury_up") or Material("pp/ssao_blury")
	local pp_ssao_h = Material("pp/ssao_blurx")
	local ssao_radius = 1

	local function RenderSecondPassSSAO()
	   	render_OverrideBlend( true, BLEND_DST_COLOR, BLEND_ONE_MINUS_SRC_ALPHA, BLENDFUNC_ADD )
		render_SetMaterial(upsampling and upsample_mat or pp_ssao_v)
		render_DrawScreenQuad()
		render_OverrideBlend( false )
	end

	local t_0001 = {0,   0,   0,   1}

    local function get_view_proj_matrix(viewSetup)
        local F = -viewSetup.angles:Forward()
        local R =  viewSetup.angles:Right()
        local U = -viewSetup.angles:Up()

        local mViewAng = Matrix({
            {R.x, R.y, R.z, 0},
            {U.x, U.y, U.z, 0},
            {F.x, F.y, F.z, 0},
            t_0001,
        })

        local mProj = shaderlib.GetProjMatrix(viewSetup)
        mProj:Mul(mViewAng)
        return mProj
    end

	local function RenderSSAO(viewSetup, viewProj, viewProjTr)

		local fallback = hook_Run("ShouldDrawAmbientOcclusion") == false
		if fallback then return end

		viewSetup = viewSetup or render_GetViewSetup()
		if !shaderlib.CanDrawEffects(viewSetup) then return end
		viewProj = viewProj or shaderlib.GetViewProjMatrix(viewSetup)

		local inv = get_view_proj_matrix(viewSetup):GetInverse()
		ssao_plus_mat:SetMatrix("$VIEWPROJMAT", inv )
		ssao_plus_mat:SetMatrix("$INVVIEWPROJMAT", viewProj )

		local eyepos = EyePos()

		ssao_plus_mat:SetFloat("$c2_y", eyepos.x)
		ssao_plus_mat:SetFloat("$c2_z", eyepos.y)
		ssao_plus_mat:SetFloat("$c2_w", eyepos.z)

		pp_ssao_v:SetFloat("$c3_x", eyepos.x)
		pp_ssao_v:SetFloat("$c3_y", eyepos.y)
		pp_ssao_v:SetFloat("$c3_z", eyepos.z)
		pp_ssao_h:SetFloat("$c3_x", eyepos.x)
		pp_ssao_h:SetFloat("$c3_y", eyepos.y)
		pp_ssao_h:SetFloat("$c3_z", eyepos.z)

		ssao_plus_mat:SetFloat("$c3_y", MATERIAL_FOG_MODE )

		local F = -viewSetup.angles:Forward()
        local R =  viewSetup.angles:Right()
        local U = -viewSetup.angles:Up()

        local mViewAng = Matrix({
            {R.x, R.y, R.z, 0},
            {U.x, U.y, U.z, 0},
            {F.x, F.y, F.z, 0},
            t_0001,
        })
		local mProj = shaderlib.GetProjMatrix(viewSetup)
        mProj:Mul(mViewAng)
        local invViewProj = mProj:GetInverse()

		pp_ssao_h:SetMatrix("$INVVIEWPROJMAT", invViewProj)
		pp_ssao_v:SetMatrix("$INVVIEWPROJMAT", invViewProj)

		cam_Start2D()
			render_UpdateScreenEffectTexture()
			render_CopyRenderTargetToTexture(screentexture)

		    render_PushRenderTarget(ssao_rt)
		    	render_Clear(255,255,255,255)
				render_SetMaterial(ssao_plus_mat)
			    render_DrawScreenQuad()
			render_PopRenderTarget()

			render_PushRenderTarget(ssao_rt2)
				render_Clear(0,0,0,255)
				render_SetMaterial(pp_ssao_h)
				render_DrawScreenQuad()
		   	render_PopRenderTarget()

		   	if upsampling then
			   	render_PushRenderTarget(ssao_rt)
					render_SetMaterial(pp_ssao_v)
				    render_DrawScreenQuad()
				render_PopRenderTarget()
			end

		   	RenderSecondPassSSAO()

		cam_End2D()
	end

	local function getSSAOHook(state)
		return (state or PLUGIN:GetOption("ssao.translucent")) and "PostDrawReconstructionPreEffects" or "PreDrawEffects"
	end

	HOOK_SSAO = getSSAOHook()

	local function CalcSSAORadius(radius, distance)
		radius = radius or PLUGIN:GetOption("ssao.radius")
		distance = distance or PLUGIN:GetOption("ssao.biasOffset")

		local g_rrd = (radius * radius * distance)
		ssao_radius = radius

		ssao_plus_mat:SetFloat("$c1_x", radius)
		ssao_plus_mat:SetFloat("$c3_x", 1/g_rrd)
	end

	local function InitSSAOParams()
		if !ssao_plus_mat then getSSAOMat(i) end

		ssao_plus_mat:SetFloat("$c0_x", PLUGIN:GetOption("ssao.bias"))
		ssao_plus_mat:SetFloat("$c2_x", PLUGIN:GetOption("ssao.contrast"))

		CalcSSAORadius(PLUGIN:GetOption("ssao.radius"))

		local c1x = upsampling and 4 or 2.5
		local c2x = upsampling and 1 or 15.0

		pp_ssao_v:SetFloat("$c1_x",c1x)
		pp_ssao_v:SetFloat("$c2_x",c2x)

		pp_ssao_h:SetFloat("$c1_x",c1x)
		pp_ssao_h:SetFloat("$c2_x",c2x)
	end

	local function removeHooks()
		hook_Remove("PostDrawReconstructionPreEffects",shaderName)
		hook_Remove("PostDrawViewModel",shaderName)
		hook_Remove("PreDrawEffects",shaderName)
		hook_Remove("PostDrawEffects", shaderName)
	end

	local function EnableDebugMode()
		hook_Add("PostDrawEffects", shaderName, function()
			render_Clear(255,255,255,255)
		   	RenderSecondPassSSAO()
		end)
	end

	local function EnableSSAO()
		if !GSHADER then
			LocalPlayer():ChatPrint( "(Missing addon GShader library) Please install GShader library to correctly work of SSAO https://steamcommunity.com/sharedfiles/filedetails/?id=3542644649." )
			return
		end

		if !PLUGIN:GetOption("shaderlib.enabled") then PLUGIN:SetLocalOption("shaderlib.enabled", true) end
		if !PLUGIN:GetOption("shaderlib.depthBuffer") then PLUGIN:SetLocalOption("shaderlib.depthBuffer", true) end

		removeHooks()

		InitSSAOParams()

		hook_Add(HOOK_SSAO, shaderName, function(viewSetup, viewProj)
			RenderSSAO()
		end)

		if PLUGIN:GetOption("ssao.debug") then
			EnableDebugMode()
		end
	end

	PLUGIN:OnOptionChanged( "ssao.enabled", shaderName, function( enabled )
		if enabled then
			EnableSSAO()
		else
			removeHooks()
		end
	end )

	PLUGIN:OnOptionChanged( "ssao.quality", shaderName, function( newValue )
		getSSAOMat( math_Clamp( math_Round( newValue ) , 1, #ssao_mats) )
		InitSSAOParams()
	end )

	PLUGIN:OnOptionChanged( "ssao.bias", shaderName, function( newValue )
		ssao_plus_mat:SetFloat("$c0_x", newValue)
	end )

	PLUGIN:OnOptionChanged( "ssao.biasOffset", shaderName, function( newValue )
		CalcSSAORadius(nil, newValue)
	end )

	PLUGIN:OnOptionChanged( "ssao.contrast", shaderName, function( newValue )
		ssao_plus_mat:SetFloat("$c2_x", newValue)
	end )

	PLUGIN:OnOptionChanged( "ssao.radius", shaderName, function( newValue )
		CalcSSAORadius(newValue)
	end )

	PLUGIN:OnOptionChanged( "ssao.debug", shaderName, function( enabled )
		if enabled and PLUGIN:GetOption("ssao.enabled") then
			EnableDebugMode()
		else
			hook_Remove("PostDrawEffects", shaderName)
		end
	end )

	PLUGIN:OnOptionChanged( "ssao.translucent", shaderName, function( enabled )
		HOOK_SSAO = getSSAOHook(enabled)
		if !PLUGIN:GetOption("ssao.enabled") then return end
		EnableSSAO()
	end )

	timer_Simple(0.1, function()
		InitSSAOParams()
		if PLUGIN:GetOption("ssao.enabled") then EnableSSAO() end
	end)

	SSAO_INITED = true
end

PLUGIN:OnClientReady("ssao", InitSSAO)
