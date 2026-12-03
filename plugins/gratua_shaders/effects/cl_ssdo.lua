local render_GetScreenEffectTexture = render.GetScreenEffectTexture
local ScrW = ScrW
local ScrH = ScrH
local GetRenderTargetEx = GetRenderTargetEx
local bit_bor = bit.bor
local Material = Material
local math_Clamp = math.Clamp
local math_Round = math.Round
local render_GetViewSetup = render.GetViewSetup
local shaderlib = shaderlib
local EyePos = EyePos
local Matrix = Matrix
local cam_Start2D = cam.Start2D
local render_UpdateScreenEffectTexture = render.UpdateScreenEffectTexture
local render_CopyRenderTargetToTexture = render.CopyRenderTargetToTexture
local render_CopyTexture = render.CopyTexture
local render_SetRenderTargetEx = render.SetRenderTargetEx
local render_SetMaterial = render.SetMaterial
local render_PushRenderTarget = render.PushRenderTarget
local render_Clear = render.Clear
local render_DrawScreenQuad = render.DrawScreenQuad
local render_PopRenderTarget = render.PopRenderTarget
local cam_End2D = cam.End2D
local hook_Remove = hook.Remove
local LocalPlayer = LocalPlayer
local GetConVar = GetConVar
local hook_Add = hook.Add
local tonumber = tonumber
local timer_Simple = timer.Simple

local PLUGIN = PLUGIN
local shaderName = "SSDO"

local function InitSSDO()
	local screentexture = render_GetScreenEffectTexture()

	local mul = 0.5
	local w,h = ScrW() * mul, ScrH() * mul

	local formats = {
		[0] = IMAGE_FORMAT_BGRA4444;
		[1] = IMAGE_FORMAT_RGBA8888;
		[2] = IMAGE_FORMAT_RGBA16161616F;
	}

	local image_format = formats[PLUGIN:GetOption("ssdo.format")]

	local ssdo_rt = GetRenderTargetEx("_rt_SSDO", w,h,
	    RT_SIZE_LITERAL,
	    MATERIAL_RT_DEPTH_NONE,
	    bit_bor(1,4,8,256,512),
	    0,
	    image_format
	)

	local ssdo_rt2 = GetRenderTargetEx("_rt_SSDO_filter", w,h,
	    RT_SIZE_LITERAL,
	    MATERIAL_RT_DEPTH_NONE,
	    bit_bor(1,4,8,256,512),
	    0,
	    image_format
	)

	local rt_half_depth = GetRenderTargetEx("_rt_HalfDepth", w,h,
	    RT_SIZE_LITERAL,
	    MATERIAL_RT_DEPTH_NONE,
	    bit_bor(1,4,8,256,512),
	    0,
	    IMAGE_FORMAT_R32F
	)

	local half_fb_format = PLUGIN:GetOption("ssdo.format") == 0 and IMAGE_FORMAT_RGB565 or IMAGE_FORMAT_BGRX8888

	local rt_half_fb = GetRenderTargetEx("_rt_HalfFB", w,h,
	    RT_SIZE_LITERAL,
	    MATERIAL_RT_DEPTH_NONE,
	    bit_bor(1,4,8,256,512),
	    0,
	    half_fb_format
	)

	local upsample_mat = Material("pp/ssdo_upsample")

	local ssdo_mats = {
		Material("pp/ssdo_very_low");
		Material("pp/ssdo_low");
		Material("pp/ssdo_medium");
		Material("pp/ssdo_hight");
	}

	local ssdo_mat = ssdo_mats[1]

	local function getssdoMat(i)
		i = i or math_Clamp( math_Round( PLUGIN:GetOption("ssdo.quality") ), 1, #ssdo_mats )
		ssdo_mat = ssdo_mats[i] or ssdo_mats[1]
	end

	getssdoMat(i)

	local pp_ssdo_v = Material("pp/ssdo_blur_v")
	local pp_ssdo_h = Material("pp/ssdo_blur_h")
	local ssdo_radius = 1

	local t_0001 = {0,   0,   0,   1}

	local function Renderssdo(viewSetup, viewProj, viewProjTr)
		viewSetup = viewSetup or render_GetViewSetup()
		if !shaderlib.CanDrawEffects(viewSetup) then return end
		viewProj = viewProj or shaderlib.GetViewProjMatrix(viewSetup)
		ssdo_mat:SetMatrix("$INVVIEWPROJMAT", viewProj )

		local eyepos = EyePos()

		pp_ssdo_v:SetFloat("$c3_x", eyepos.x)
		pp_ssdo_v:SetFloat("$c3_y", eyepos.y)
		pp_ssdo_v:SetFloat("$c3_z", eyepos.z)
		pp_ssdo_h:SetFloat("$c3_x", eyepos.x)
		pp_ssdo_h:SetFloat("$c3_y", eyepos.y)
		pp_ssdo_h:SetFloat("$c3_z", eyepos.z)

		ssdo_mat:SetFloat("$c3_y", MATERIAL_FOG_MODE )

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

		pp_ssdo_h:SetMatrix("$INVVIEWPROJMAT", mProj)
		pp_ssdo_v:SetMatrix("$INVVIEWPROJMAT", mProj)

		upsample_mat:SetFloat("$c0_x", eyepos.x)
	   	upsample_mat:SetFloat("$c0_y", eyepos.y)
	   	upsample_mat:SetFloat("$c0_z", eyepos.z)

		cam_Start2D()
			render_UpdateScreenEffectTexture()
			render_CopyRenderTargetToTexture(screentexture)

			render_CopyTexture(screentexture, rt_half_fb)

		    render_SetRenderTargetEx(0, ssdo_rt)
		    render_SetRenderTargetEx(1, rt_half_depth)
				render_SetMaterial(ssdo_mat)
			    shaderlib.DrawScreenQuad()
			render_SetRenderTargetEx(0)
		    render_SetRenderTargetEx(1)

			render_PushRenderTarget(ssdo_rt2)
				render_Clear(0,0,0,255)
				render_SetMaterial(pp_ssdo_h)
				render_DrawScreenQuad()
			render_PopRenderTarget()

			render_PushRenderTarget(ssdo_rt)
				render_Clear(0,0,0,255)
				render_SetMaterial(pp_ssdo_v)
				render_DrawScreenQuad()
			render_PopRenderTarget()

		   	render_SetMaterial(upsample_mat)
			render_DrawScreenQuad()
		cam_End2D()
	end

	local function getssdoHook(state)
		return "PostBumpDraw"
	end

	HOOK_ssdo = getssdoHook()

	local function CalcssdoRadius(radius, distance)
		radius = radius or PLUGIN:GetOption("ssdo.radius")
		distance = distance or PLUGIN:GetOption("ssdo.biasOffset")

		local g_rrd = (radius * radius * distance)
		ssdo_radius = radius

		ssdo_mat:SetFloat("$c1_x", radius)
		ssdo_mat:SetFloat("$c3_x", 1/g_rrd)
	end

	local function InitssdoParams()
		if !ssdo_mat then getssdoMat(i) end

		ssdo_mat:SetFloat("$c0_x", PLUGIN:GetOption("ssdo.bias"))
		ssdo_mat:SetFloat("$c2_x", PLUGIN:GetOption("ssdo.contrast"))
		ssdo_mat:SetFloat("$c3_z", PLUGIN:GetOption("ssdo.mul"))
		upsample_mat:SetFloat("$c3_x", PLUGIN:GetOption("ssdo.mul"))

		CalcssdoRadius(PLUGIN:GetOption("ssdo.radius"))
	end

	local function removeHooks()
		hook_Remove("PostBumpDraw",shaderName)
	end

	local function EnableDebugMode()
		upsample_mat:SetTexture("$texture3", "grey")
	end

	local function Enablessdo()
		if !GSHADER then
			LocalPlayer():ChatPrint( "(Missing addon GShader library) Please install GShader library to correctly work of ssdo https://steamcommunity.com/sharedfiles/filedetails/?id=3542644649." )
			return
		end

		if GetConVar("mat_aaquality"):GetInt() > 0 or GetConVar("mat_antialias"):GetInt() > 1  then
			LocalPlayer():ChatPrint( "CAUTION! SSDO NOT WORKS WITH MSAA!!! MSAA NOT SUPPORT DEFERRED RENDER. Use SMAA or FXAA addon!" )
		end

		if !PLUGIN:GetOption("shaderlib.enabled") then PLUGIN:SetLocalOption("shaderlib.enabled", true) end
		if !PLUGIN:GetOption("shaderlib.depthBuffer") then PLUGIN:SetLocalOption("shaderlib.depthBuffer", true) end
		if !PLUGIN:GetOption("shaderlib.bumps") then PLUGIN:SetLocalOption("shaderlib.bumps", true) end

		removeHooks()

		InitssdoParams()

		hook_Add(HOOK_ssdo, shaderName, function(viewSetup, viewProj)
			Renderssdo()
		end)

		if PLUGIN:GetOption("ssdo.debug") then
			EnableDebugMode()
		end
	end

	PLUGIN:OnOptionChanged( "ssdo.enabled", shaderName, function( identifier )
		local enabled = identifier

		if enabled then
			Enablessdo()
		else
			removeHooks()
		end
	end, shaderName )

	PLUGIN:OnOptionChanged( "ssdo.quality", shaderName, function( identifier )
		getssdoMat( math_Clamp( math_Round( tonumber(identifier ) ) , 1, #ssdo_mats) )
		InitssdoParams()
	end, shaderName )

	PLUGIN:OnOptionChanged( "ssdo.bias", shaderName, function( identifier )
		ssdo_mat:SetFloat("$c0_x", identifier)
	end, shaderName )

	PLUGIN:OnOptionChanged( "ssdo.biasOffset", shaderName, function( identifier )
		CalcssdoRadius(nil, tonumber(identifier))
	end, shaderName )

	PLUGIN:OnOptionChanged( "ssdo.contrast", shaderName, function( identifier )
		ssdo_mat:SetFloat("$c2_x", identifier)
	end, shaderName )

	PLUGIN:OnOptionChanged( "ssdo.mul", shaderName, function( identifier )
		ssdo_mat:SetFloat("$c3_z", identifier)
		upsample_mat:SetFloat("$c3_x", identifier)
	end, shaderName )

	PLUGIN:OnOptionChanged( "ssdo.radius", shaderName, function( identifier )
		local ssdo_radius = tonumber(identifier)
		CalcssdoRadius(ssdo_radius)
	end, shaderName )

	PLUGIN:OnOptionChanged( "ssdo.debug", shaderName, function( identifier )
		local enabled = identifier

		if enabled and PLUGIN:GetOption("ssdo.enabled") then
			EnableDebugMode()
		else
			upsample_mat:SetTexture("$texture3", "_rt_FullFrameFB")
		end

	end, shaderName )

	PLUGIN:OnOptionChanged( "ssdo.translucent", shaderName, function( identifier )
		local enabled = identifier

		HOOK_ssdo = getssdoHook(enabled)
		if !PLUGIN:GetOption("ssdo.enabled") then return end
		Enablessdo()
	end, shaderName )

	timer_Simple(0.1, function()
		InitssdoParams()
		if PLUGIN:GetOption("ssdo.enabled") then Enablessdo() end
	end)

	SSDO_INITED = true
end

PLUGIN:OnClientReady("ssdo", InitSSDO)
