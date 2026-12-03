local PLUGIN = PLUGIN

local shaderName = "GShaderDDoF"

local function InitDDOF()
	local mat_coc = Material("pp/pp_coc")
	local mat_ddof_blur_near = Material("pp/pp_ddof_blur_near")
	local mat_ddof_blur_far = Material("pp/pp_ddof_blur_far")
	local mat_ddof_combine = Material("pp/pp_ddof_combine")
	local coc_max = Material("pp/pp_coc_max")
	local coc_combine = Material("pp/pp_coc_combine")
	local coc_debug = Material("pp/pp_coc_debug")

	local scrw, scrh = ScrW(), ScrH()

	local linux = render.GetDXLevel() == 92 or system.IsLinux() or system.IsOSX()
	local coc_size = 0.5

	local rt_coc = GetRenderTargetEx("_rt_CoC", scrw*coc_size, scrh*coc_size,
		RT_SIZE_LITERAL,
		MATERIAL_RT_DEPTH_NONE,
		bit.bor(4,8,256,512),
		0,
		linux and IMAGE_FORMAT_RGBA8888 or IMAGE_FORMAT_IA88
	)

	local rt_coc_near = GetRenderTargetEx("_rt_CoC_near", scrw*coc_size, scrh*coc_size,
		RT_SIZE_LITERAL,
		MATERIAL_RT_DEPTH_NONE,
		bit.bor(4,8,256,512),
		0,
		linux and IMAGE_FORMAT_RGBA8888 or IMAGE_FORMAT_I8
	)

	local dof_size = 0.5

	local dof_image_format = IMAGE_FORMAT_RGB888

	local rt_dof_near = GetRenderTargetEx("_rt_DoF_near", scrw*dof_size, scrh*dof_size,
		RT_SIZE_LITERAL,
		MATERIAL_RT_DEPTH_NONE,
		bit.bor(4,8,256,512),
		0,
		dof_image_format
	)

	local rt_dof_far = GetRenderTargetEx("_rt_DoF_far", scrw*dof_size, scrh*dof_size,
		RT_SIZE_LITERAL,
		MATERIAL_RT_DEPTH_NONE,
		bit.bor(4,8,256,512),
		0,
		dof_image_format
	)

	local aperture = PLUGIN:GetOption("ddof.aperture")
	mat_coc:SetFloat("$c2_z", aperture)
	local BokehRadius = PLUGIN:GetOption("ddof.radius")
	mat_ddof_blur_near:SetFloat("$c0_x", BokehRadius)
	mat_ddof_blur_far:SetFloat("$c0_x", BokehRadius)
	mat_ddof_blur_far:SetFloat("$c1_y", PLUGIN:GetOption("ddof.mul"))
	mat_ddof_blur_far:SetFloat("$c1_z", PLUGIN:GetOption("ddof.bias"))
	mat_ddof_blur_far:SetFloat("$c1_w", PLUGIN:GetOption("ddof.exposure"))

	PLUGIN:OnOptionChanged( "ddof.aperture", shaderName, function( identifier )
		mat_coc:SetFloat("$c2_z", identifier)
	end )

	PLUGIN:OnOptionChanged( "ddof.radius", shaderName, function( identifier )
		mat_ddof_blur_near:SetFloat("$c0_x", identifier)
		mat_ddof_blur_far:SetFloat("$c0_x", identifier)
	end )

	PLUGIN:OnOptionChanged( "ddof.mul", shaderName, function( identifier )
		mat_ddof_blur_near:SetFloat("$c1_y", identifier)
		mat_ddof_blur_far:SetFloat("$c1_y", identifier)
	end )

	PLUGIN:OnOptionChanged( "ddof.bias", shaderName, function( identifier )
		mat_ddof_blur_near:SetFloat("$c1_z", identifier)
		mat_ddof_blur_far:SetFloat("$c1_z", identifier)
	end )

	PLUGIN:OnOptionChanged( "ddof.exposure", shaderName, function( identifier )
		mat_ddof_blur_near:SetFloat("$c1_w", identifier)
		mat_ddof_blur_far:SetFloat("$c1_w", identifier)
	end )

	 temp_hitPos = vector_origin

	local screentexture = render.GetScreenEffectTexture()

	local debug_mode = PLUGIN:GetOption("ddof.debug")
	local hitPos = vector_origin

	local function EnableDDOF()
		if !GSHADER then
			LocalPlayer():ChatPrint( "(Missing addon GShader library) Please install GShader library to correctly work of ssr https://steamcommunity.com/sharedfiles/filedetails/?id=3542644649." )
			return
		end

		if GetConVar("mat_aaquality"):GetInt() > 0 then
			LocalPlayer():ChatPrint( "CAUTION! MSAA NOT SUPPORT DEFERRED RENDER. Use SMAA or FXAA addon!" )
		end

		if !PLUGIN:GetOption("shaderlib.enabled") then PLUGIN:SetLocalOption("shaderlib.enabled", true) end
		if !PLUGIN:GetOption("shaderlib.depthBuffer") then PLUGIN:SetLocalOption("shaderlib.depthBuffer", true) end

		hook.Add("PostDrawEffects", shaderName, function()
			if !shaderlib.CanDrawEffects() then return end
			if (ix.shadermask.Suppressed()) then return end

			render.UpdateScreenEffectTexture()
			render.CopyRenderTargetToTexture(screentexture)

			local enabled_3dsky	= game.Get3DSkyboxInfo()
			local skybox_scale	= enabled_3dsky and enabled_3dsky.scale or 1
			local sky_camera_pos	= enabled_3dsky and enabled_3dsky.origin or vector_origin

			local eyepos = EyePos()
			local viewSetup = render.GetViewSetup()

			if PLUGIN:GetOption("ddof.manual") then
				_FocusRange = PLUGIN:GetOption("ddof.focus")
			else
				local client = LocalPlayer()
				local forward = EyeAngles():Forward()
				local dir = forward * 100000000

				local tr = util.TraceLine({
				    start = eyepos;
				    endpos = eyepos + dir;
				    filter = {client:GetVehicle(), client:GetViewEntity() or client};
				    mask = MASK_BLOCKLOS_AND_NPCS;
				})

				hitPos = tr.HitPos
				local hitSky = tr.HitSky

				if hitSky and enabled_3dsky and GetConVar("r_3dsky"):GetBool() == true then
				    local eye_sky = sky_camera_pos + eyepos/skybox_scale

				    local tr = util.TraceLine({
					    start = eye_sky;
					    endpos = eye_sky + dir;
					    mask = MASK_BLOCKLOS_AND_NPCS;
					})

					hitPos = (tr.HitPos-sky_camera_pos)*skybox_scale
				end

				local temp_dist = temp_hitPos:Distance(hitPos)
				local adaptive_speed = 0.1 * (temp_dist / (1 + temp_dist))
				temp_hitPos = LerpVector(adaptive_speed, temp_hitPos, hitPos)
				_FocusRange = temp_hitPos:Distance(eyepos)
			end

			mat_coc:SetFloat("$c0_x", 1 / ( _FocusRange * PLUGIN:GetOption("ddof.near") ) )
			mat_coc:SetFloat("$c0_y", _FocusRange)

			local fov = viewSetup.fov
			fov = math.tan(math.rad(fov * 0.5))
			local aspect_ratio = viewSetup.aspect
			local sensor_width = 36.0
			sensor_width = sensor_width / aspect_ratio
			local focallength = sensor_width / (2 * fov)

			mat_coc:SetFloat("$c2_y", focallength)

			render.PushRenderTarget(rt_coc)
				render.Clear(0,0,0,0)
				render.SetMaterial(mat_coc)
				render.DrawScreenQuad()
			render.PopRenderTarget()

			render.PushRenderTarget(rt_coc_near)
				render.Clear(0,0,0,0)
				render.SetMaterial(coc_max)
				render.DrawScreenQuad()
			render.PopRenderTarget()

			render.PushRenderTarget(rt_coc)
				render.SetMaterial(coc_combine)
				render.DrawScreenQuad()
			render.PopRenderTarget()

			render.PushRenderTarget(rt_dof_near)
				render.Clear(0,0,0,0)
				render.SetMaterial(mat_ddof_blur_near)
				render.DrawScreenQuad()
			render.PopRenderTarget()

			render.PushRenderTarget(rt_dof_far)
				render.Clear(0,0,0,0)
				render.SetMaterial(mat_ddof_blur_far)
				render.DrawScreenQuad()
			render.PopRenderTarget()

			local bMasked = ix.shadermask.Begin()
				render.SetMaterial(mat_ddof_combine)
				render.DrawScreenQuad()
			if (bMasked) then ix.shadermask.Finish() end

		end)
	end

	local color_red = Color(255,0,0)

	local function EnableDebugMode()
		hook.Add("PreDrawHUD", shaderName, function()
			render.SetMaterial(coc_debug)
			render.DrawScreenQuad()

			if PLUGIN:GetOption("ddof.manual") then return end

			cam.Start3D()
				render.SetColorMaterial()
				render.DrawSphere(hitPos, 2, 16, 16, color_red)
			cam.End3D()
		end)
	end

	PLUGIN:OnOptionChanged( "ddof.debug", shaderName, function( identifier )
		local state = identifier

		debug_mode = state

		if state then
			EnableDebugMode()
		else
			hook.Remove("PreDrawHUD", shaderName)
		end
	end )

	if debug_mode then EnableDebugMode() end

	PLUGIN:OnOptionChanged( "ddof.enabled", shaderName, function( identifier )
		local state = identifier

		if state then
			EnableDDOF()
			if PLUGIN:GetOption("ddof.debug") then EnableDebugMode() end
		else
			hook.Remove("PostDrawEffects", shaderName)
			hook.Remove("PreDrawHUD", shaderName)
		end
	end )

	if PLUGIN:GetOption("ddof.enabled") then EnableDDOF() end

	DOF_INITED = true
end

PLUGIN:OnClientReady("ddof", InitDDOF)

