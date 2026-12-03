local PLUGIN = PLUGIN

shaderlib = shaderlib or {}

local libName = "shaderlib"

STORE_DEPTH_HOOKS = STORE_DEPTH_HOOKS or table.Copy( hook.GetTable()["NeedsDepthPass"] )

local debug_mode = PLUGIN:GetOption("shaderlib.debug")

local function DisableDepthBuffer(ply)
	STORE_DEPTH_HOOKS = table.Copy( hook.GetTable()["NeedsDepthPass"] )

	for hook_name, func in pairs(STORE_DEPTH_HOOKS) do
		hook.Remove("NeedsDepthPass", hook_name)
		if IsValid(ply) and debug_mode then
			ply:PrintMessage( HUD_PRINTTALK, "Removed NeedsDepthPass "..hook_name.." hook." )
		end
	end
end

PLUGIN:OnOptionChanged("shaderlib.depthBuffer", libName, function(enable)
	local ply = LocalPlayer()

	if enable then
		for hook_name, func in pairs(STORE_DEPTH_HOOKS) do
			hook.Add("NeedsDepthPass", hook_name, func)
			if debug_mode then
				ply:PrintMessage( HUD_PRINTTALK, "Added NeedsDepthPass "..hook_name.." hook." )
			end
			hook.Add("NeedsDepthPass", libName, function() return true end)
		end
	else
		DisableDepthBuffer(ply)
	end
end)

local rt_Decode_Tangents
local rt_Decode_Normals

local debug_decode = PLUGIN:GetOption("shaderlib.debugDecode")

local wn_formats = {
    [24] = "IMAGE_FORMAT_RGBA16161616F";
    [29] = "IMAGE_FORMAT_RGBA32323232F";
    [2] = "IMAGE_FORMAT_RGB888";
}

local n_format_decode

local function InitTestRT()
	if !debug_decode then return end

	rt_Decode_Tangents = GetRenderTargetEx("_rt_Decode_Tangents", ScrW(), ScrH(),
	    RT_SIZE_FULL_FRAME_BUFFER,
	    MATERIAL_RT_DEPTH_NONE,
	    bit.bor(4, 8, 256, 512, 32768, 8388608),
	    0,
	    IMAGE_FORMAT_RGBA32323232F
	)

	rt_Decode_Normals = GetRenderTargetEx("_rt_Decode_Normals", ScrW(), ScrH(),
	    RT_SIZE_FULL_FRAME_BUFFER,
	    MATERIAL_RT_DEPTH_NONE,
	    bit.bor(4, 8, 256, 512, 32768, 8388608),
	    0,
	    IMAGE_FORMAT_RGBA32323232F
	)
end

local function InitParams()
	shaderlib.normals_smooth = PLUGIN:GetOption("shaderlib.wnSmooth")
	NW_IMG = NW_IMG or shaderlib.GetWorldNormalsImageFormat()
	NM_IMG_FORMAT = wn_formats[NW_IMG]

	local function EnableReconstruction()
		if BRANCH != "dev" and BRANCH != "x86-64" and game.SinglePlayer() then
			if IsValid(LocalPlayer()) then
				LocalPlayer():ChatPrint( "Warning! USE x86-64 or dev version of GMOD. HERE FIXES FOR DEPTH BUFFER OF GMOD FOR MW BASE AND OTHER ADDONS!!!!!!! MAIN WILL BE UPDATED SOON!!!!!!!!" )
			end
		end

		local value = GetConVar("mat_viewportscale"):GetFloat()
		if value < 1 then
			if IsValid(LocalPlayer()) then
				LocalPlayer():ChatPrint( "Warning! Your mat_viewportscale is " .. value .. "! Set it to 1! Or shaders broke!" )
			end
		end

		local hook_name = "PreDrawTranslucentRenderables"

		hook.Add("PreDrawOpaqueRenderables", "WriteFogMode", function() MATERIAL_FOG_MODE = render.GetFogMode() - 1 end)

		hook.Add(hook_name, libName, function(isDrawingDepth, isDrawSkybox, isDraw3DSkybox)
			shaderlib.DrawReconstruction(isDrawingDepth, isDrawSkybox, isDraw3DSkybox)
		end)
	end

	if PLUGIN:GetOption("shaderlib.enabled") then EnableReconstruction() end
	if PLUGIN:GetOption("shaderlib.bumps") then hook.Run("ActivateGShaderBumps") end

	if !PLUGIN:GetOption("shaderlib.depthBuffer") then DisableDepthBuffer(LocalPlayer()) end

	PLUGIN:OnOptionChanged("shaderlib.wnSmooth", libName, function(newValue)
		shaderlib.normals_smooth = newValue
	end)

	local nm_mats = {
		[0] = Material("pp/wpn_reconstruction_simple");
		[1] = Material("pp/wpn_reconstruction_3tap");
		[2] = Material("pp/wpn_reconstruction_4tap");
		[3] = Material("pp/wpn_reconstruction_improved");
		[4] = Material("pp/wpn_reconstruction_accurate");
	}

	local function initoffset()
		for i = 0, 4 do
			nm_mats[i]:SetFloat("$c1_x", PLUGIN:GetOption("shaderlib.tapOffset") )
		end
	end

	timer.Simple(0, function()
		initoffset()
	end)
	PLUGIN:OnOptionChanged("shaderlib.tapOffset", libName, initoffset)

	local function getCurrentMethodMat(i)
		i = math.Clamp(math.Round(i), 0, 4)
		shaderlib.mat_wpndepth 	= nm_mats[i]
	end

	timer.Simple(0, function()
		getCurrentMethodMat( PLUGIN:GetOption("shaderlib.wnReconstruction") )
	end)

	PLUGIN:OnOptionChanged("shaderlib.wnReconstruction", libName, function(newValue)
		getCurrentMethodMat( newValue )
	end)

	PLUGIN:OnOptionChanged("shaderlib.debugDecode", libName, function(newValue)
		debug_decode = newValue

		InitTestRT()
	end)

	local debug_hook = "HUDPaint"

	function shaderlib.EnableDebugMode()
		local decode_mat = Material("pp/decode_normals_tangents")

		InitTestRT()

		local wp_name = shaderlib.rt_WPDepth:GetName() .." " .. shaderlib.rt_WPDepth:Width() .. "x" .. shaderlib.rt_WPDepth:Height() .. "\n".."IMAGE_FORMAT_RGBA32323232F" .."\n.RGB — WorldPos\n.A  — Depth"
		local nm_name = shaderlib.rt_NormalsTangents:GetName() .." " .. shaderlib.rt_NormalsTangents:Width() .. "x" .. shaderlib.rt_NormalsTangents:Height() .. "\n"..NM_IMG_FORMAT.. " (Encode)\n.RG — Normals\n.B — Tangents"
		if PLUGIN:GetOption("shaderlib.wnFormat") != 2 then
			nm_name = nm_name .. "\n.A — Sign"
		end

		local bm_name = shaderlib.rt_Bump:GetName() .." " .. shaderlib.rt_Bump:Width() .. "x" .. shaderlib.rt_Bump:Height() .. "\n".."IMAGE_FORMAT_RGBA8888".. "\n.RGB — Bumps\n.A — Specular mask"

		local depth_buffer = render.GetResolvedFullFrameDepth()
		local depth_name = depth_buffer:GetName() .." " .. depth_buffer:Width() .. "x" .. depth_buffer:Height() .. "\n".."IMAGE_FORMAT_R32F".. "\n.R — Depth"

		local dc_name_format = wn_formats[n_format_decode]

		local hdr = render.GetHDREnabled()

	    hook.Add(debug_hook, libName, function()
	    	cam.Start2D()
	    	local scale = PLUGIN:GetOption("shaderlib.debugScale")/3
	        local scrw = ScrW() * scale
	        local scrh = ScrH() * scale

	        local x = ScrW()-scrw

	        render.DrawTextureToScreenRect(shaderlib.rt_WPDepth, x, 0, scrw, scrh)

	        draw.DrawText(wp_name, "DebugOverlay", x, 0, color_white)

	        render.DrawTextureToScreenRect(shaderlib.rt_NormalsTangents, x, scrh, scrw, scrh)
	        draw.DrawText(nm_name, "DebugOverlay", x, scrh, color_white)

	        local x2 = ScrW()-scrw*2

	        render.DrawTextureToScreenRect(depth_buffer, x2, 0, scrw, scrh)
	        draw.DrawText(depth_name, "DebugOverlay", x2, 0, color_white)

	        if shaderlib.rt_Lightmaps then
		        local lightmap_name = shaderlib.rt_Lightmaps:GetName() .." " .. shaderlib.rt_Lightmaps:Width() .. "x" .. shaderlib.rt_Lightmaps:Height() .. "\n"..( hdr and "IMAGE_FORMAT_RGBA16161616F"  or "IMAGE_FORMAT_RGBA8888" )
		        render.DrawTextureToScreenRect(shaderlib.rt_Lightmaps, x2, scrh, scrw, scrh)
		        draw.DrawText(lightmap_name, "DebugOverlay", x2, scrh, color_white)
		    end

	        local x3 = ScrW()-scrw*3

        	render.DrawTextureToScreenRect(shaderlib.rt_Bump, x, scrh*2, scrw, scrh)
        	draw.DrawText(bm_name, "DebugOverlay", x, scrh*2, color_white)

	        if debug_decode then
	        	render.PushRenderTarget(rt_Decode_Normals) render.Clear(0,0,0,0) render.PopRenderTarget()
    			render.PushRenderTarget(rt_Decode_Tangents) render.Clear(0,0,0,0) render.PopRenderTarget()

	        	render.SetRenderTargetEx(0, rt_Decode_Normals)
		        render.SetRenderTargetEx(1, rt_Decode_Tangents)

		        render.SetMaterial(decode_mat)
		        shaderlib.DrawScreenQuad()

		        render.SetRenderTargetEx(0)
		        render.SetRenderTargetEx(1)

		        render.DrawTextureToScreenRect(rt_Decode_Tangents, x3, 0, scrw, scrh)
		        draw.DrawText(rt_Decode_Tangents:GetName().." (Decode debug) ".. rt_Decode_Tangents:Width().. "x".. rt_Decode_Tangents:Height() .. "\n".."IMAGE_FORMAT_RGBA32323232F", "DebugOverlay", x3, 0, color_white)

		        render.DrawTextureToScreenRect(rt_Decode_Normals, x3, scrh, scrw, scrh)
		        draw.DrawText(rt_Decode_Normals:GetName().." (Decode debug) ".. rt_Decode_Normals:Width().. "x".. rt_Decode_Normals:Height() .. "\n".."IMAGE_FORMAT_RGBA32323232F", "DebugOverlay", x3, scrh, color_white)
		    end
		    cam.End2D()
	    end)
	end

	PLUGIN:OnOptionChanged("shaderlib.enabled", libName, function(enable)
		if enable then
			EnableReconstruction()

			if PLUGIN:GetOption("shaderlib.debug") then shaderlib.EnableDebugMode() end
		else
			hook.Remove("PreDrawOpaqueRenderables", "WriteFogMode")
			hook.Remove("HUDPaint", libName)
			hook.Remove("PreDrawTranslucentRenderables", libName)
		end
	end)

	PLUGIN:OnOptionChanged("shaderlib.bumps", libName, function(enable)
		if enable then
			hook.Run("ActivateGShaderBumps")
		else
			hook.Remove("PreDrawEffects", "GshaderBumps")

			hook.Add("PreRender", libName, function()
				render.PushRenderTarget(shaderlib.rt_Bump)
				render.Clear(0,0,0,0)
				render.PopRenderTarget()
				hook.Remove("PreRender", libName)
			end)
		end
	end)

	PLUGIN:OnOptionChanged("shaderlib.debug", libName, function(state)
		debug_mode = state

		if state then
			shaderlib.EnableDebugMode()
		else
			hook.Remove(debug_hook, libName)
		end
	end)

	PLUGIN:OnOptionChanged("shaderlib.translucentCrutch", libName, function(state)
		if state then
			hook.Run("EnableTranslucentCrutch")
		else
			hook.Remove("PostCleanupMap", "TranslucentHack")
			hook.Remove("OnEntityCreated", "TranslucentHack")
		end
	end)

	if PLUGIN:GetOption("shaderlib.debug") and PLUGIN:GetOption("shaderlib.enabled") then shaderlib.EnableDebugMode() end
end

hook.Add("InitPostReconstruction", libName, InitParams)

if PLUGIN:GetOption("shaderlib.translucentCrutch") then
	hook.Run("EnableTranslucentCrutch")
end
