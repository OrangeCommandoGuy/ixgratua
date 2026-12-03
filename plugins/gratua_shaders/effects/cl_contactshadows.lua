local PLUGIN = PLUGIN

local shaderName = "ContactShadows"

local n10_8 = 10^8
local dir_sky = vector_up * n10_8

GetRenderTargetEx( "_rt_PowerOfTwoFB",
    1024, 1024, RT_SIZE_DEFAULT, MATERIAL_RT_DEPTH_NONE,
    bit.bor(1,4,8,256,512), 0, IMAGE_FORMAT_RGBA8888
)

local function skyBoxVisible(pos)
	local client = LocalPlayer()

	local filter = {client, client:GetVehicle(), GetViewEntity()}

	local tr = util.TraceLine( {
		start = pos;
		endpos = pos + dir_sky;
		filter = filter;
		mask = MASK_SHOT_HULL;
	} )

	local sun = util.GetSunInfo()
	if !sun then return false end
	if !sun.enabled then return false end
	local dir = sun.direction

	local tr_sun = util.TraceLine( {
		start = pos;
		endpos = pos + dir * n10_8;
		filter = filter;
		mask = MASK_SHOT_HULL;
	} )

	return tr.HitSky or tr_sun.HitSky
end

local AmbientColor = render.GetAmbientLightColor()

local stencil_char = 125

local blacklist_rendergroups = {
	[RENDERGROUP_VIEWMODEL] = true,
	[RENDERGROUP_VIEWMODEL_TRANSLUCENT] = true,
}

local blacklist_rendermode = {
	[RENDERMODE_TRANSTEXTURE] = true;
	[RENDERMODE_NONE] = true;
}

contact_shadows_ents = contact_shadows_ents or {}
contact_shadows_index = contact_shadows_index or {}

hook.Add("OnEntityCreated", shaderName, function(ent)
	if !ent:IsValid() then return end
	if ent:GetNoDraw() then return end
	if blacklist_rendermode[ent:GetRenderMode()] then return end
	if blacklist_rendergroups[ent:GetRenderGroup()] then return end
	local model = ent:GetModel()
	if !model or model == "" then return end
	if IsUselessModel(model) then return end
	if string.find(model,".vmt") then return end
	if string.find(model,".bsp") then return end
	if string.find(model,"C_") then return end
	local class = ent:GetClass()
	if string.find(class,"C_") then return end
	local mats = ent:GetMaterials()
	if #mats <= 0 then return end
	local index = ent:EntIndex()
	if index <= -1 then return end
	if ent:IsPlayer() then return end
	if !ent:IsNPC() and !ent:IsNextBot() then return end
	ent.mins, ent.maxs = ent:GetModelBounds()

	local i = #contact_shadows_ents + 1
	contact_shadows_ents[i] = ent
	contact_shadows_index[index] = i
end)

hook.Add("EntityRemoved", shaderName, function(ent)
	if !ent:IsValid() then return end
	local index = ent:EntIndex()
	local id = contact_shadows_index[index]
	if !id then return end

	table.remove(contact_shadows_ents, id)

	contact_shadows_index[index] = nil
end)

hook.Add("ShutDown", shaderName, function()
	hook.Remove("EntityRemoved", shaderName)
end)

local function InitContactShadows()
	local mat 		= Material("pp/contact_shadows_gmod")
	local mat_sun 		= Material("pp/contact_shadows_gmod_sun")
	local mat_lights 		= Material("pp/contact_shadows_gmod_lights")

	local mat_char = Material("pp/contact_shadows_char")
	local mat_char_sun = Material("pp/contact_shadows_char_sun")
	local mat_char_lights = Material("pp/contact_shadows_char_lights")

	local mat_debug = Material("pp/contact_shadows_debug")
	local mat_char_debug = Material("pp/contact_shadows_char_debug")

	local function setFloat(k, v)
		mat_char:SetFloat(k,v)
		mat:SetFloat(k,v)
		mat_debug:SetFloat(k,v)
		mat_char_debug:SetFloat(k,v)

		mat_char_sun:SetFloat(k,v)
		mat_char_lights:SetFloat(k,v)
		mat_sun:SetFloat(k,v)
		mat_lights:SetFloat(k,v)
	end

	local function setMatrix(k, v)
		mat_char:SetMatrix(k,v)
		mat:SetMatrix(k,v)
		mat_debug:SetMatrix(k,v)
		mat_char_debug:SetMatrix(k,v)

		mat_char_sun:SetMatrix(k,v)
		mat_char_lights:SetMatrix(k,v)
		mat_sun:SetMatrix(k,v)
		mat_lights:SetMatrix(k,v)
	end

	local rt_size = 1
	local rt_w, rt_h = ScrW() * rt_size, ScrH() * rt_size

	local screentexture = render.GetScreenEffectTexture()
	local lightAtten = 0

	local function StartStencil(mask)
		render.SetStencilEnable(true)
		render.SetStencilPassOperation(STENCIL_KEEP)
		render.SetStencilFailOperation(STENCIL_KEEP)
		render.SetStencilZFailOperation(STENCIL_KEEP)

		render.SetStencilCompareFunction(IsValid(MW_CUSTOMIZEMENU) and STENCIL_LESSEQUAL or STENCIL_EQUAL)
		render.SetStencilReferenceValue(mask)
	end

	local dist = PLUGIN:GetOption("contact.charRenderDist")
	local config_dist = dist * dist

	local renderflags = STUDIO_RENDER + STUDIO_NOSHADOWS + STUDIO_SHADOWDEPTHTEXTURE

	local function drawEnt(ent, eyepos, view_pos, vew_angles,view_mins, view_maxs, no_pvs)
		if !IsValid(ent) then return 0 end
		if ent:GetNoDraw() then return 0 end
		local pos = ent:GetPos()

		if !no_pvs and pos:DistToSqr( eyepos ) > config_dist then return 0 end
		if !no_pvs and !NikNaks.CurrentMap:PVSCheck( eyepos, pos ) then return 0 end
		local ang = ent:GetAngles()
		if !no_pvs and ent.mins and !util.IsOBBIntersectingOBB(pos,ang,ent.mins, ent.maxs,view_pos, vew_angles,view_mins, view_maxs, 0) then return 0 end

		ent:DrawModel(renderflags)

		local childred = ent:GetChildren()
		if childred then
			for i = 1,#childred do
				local ent1 = childred[i]
				local isWeapon = ent1:IsWeapon()
				if isWeapon then
					if ent.GetActiveWeapon and ent:GetActiveWeapon() then
						if ent1 != ent:GetActiveWeapon() then return 0 end
					end

					ent1:DrawModel( flags )
					if isWeapon then continue end

					local childred2 = ent1:GetChildren()
					if childred2 then
						for i = 1,#childred2 do
							local ent2 = childred2[i]
							ent2:DrawModel( flags )
						end
					end
				end

			end
		end

		return 1
	end

	local pos = {}
	local t_dist = {}
	local light_num = 0
	local classname = {}
	local char_num = 0

	local function EnableDebugMode()
		hook.Add("HUDPaint", shaderName, function()
	    	for i = 1, light_num do
	    		local sc1 = pos[i]:ToScreen()
	    		local x,y = sc1.x, sc1.y

	    		draw.DrawText("Point lights count: "..light_num .. "\nCharacters num: " .. char_num, "BudgetLabel", ScrW() * 0.5,ScrH()*0.2, color_white, TEXT_ALIGN_CENTER)

	    		draw.DrawText("#"..i .. ": Pos: " .. tostring(pos[i]) .. "\n Distance: " .. t_dist[i] .. "\n Class:" .. (classname[i] or "error"), "BudgetLabel", x,y, color_white, TEXT_ALIGN_CENTER)
	    		surface.SetDrawColor(255,255,255)
	    		surface.DrawRect( x - 18, y - 18, 16, 16 )
	    		surface.SetDrawColor(0,0,0)
	    		surface.DrawOutlinedRect( x - 20, y - 20, 20, 20 )
	    		surface.DrawOutlinedRect( x - 18, y - 18, 16, 16 )
	    	end
		end)
	end

	local function EnableContactShadows()
		local client = LocalPlayer()

		if !GSHADER then
			if IsValid(client) then
				client:ChatPrint( "(Missing addon GShader library) Please install GShader library to correctly work of SSAO https://steamcommunity.com/sharedfiles/filedetails/?id=3542644649." )
			end
			return
		end

		if !PLUGIN:GetOption("shaderlib.enabled") then PLUGIN:SetLocalOption("shaderlib.enabled", true) end
		if !PLUGIN:GetOption("shaderlib.enabled") then PLUGIN:SetLocalOption("shaderlib.enabled", true) end
		if !PLUGIN:GetOption("shaderlib.bumps") then PLUGIN:SetLocalOption("shaderlib.bumps", true) end

		if PLUGIN:GetOption("contact.debug") then
			EnableDebugMode()
		end

		local function factor(dietime)
			local factor = (dietime - CurTime())*10
			factor = math.Clamp(factor, 0, 1)
			return factor
		end

		local t_0001 = {0,   0,   0,   1}

		local lightRadius = 512
		local lightRadius2 = lightRadius * lightRadius
		local dist_mul = 1
		local hdr = render.GetHDREnabled()
		local defaultRadius = 512

		local max_lights = 4

		local raw_light_data = NikNaks.CurrentMap:FindByClass("light")
		local light_map_data = {}

		local min_dist = 50

		for i = 1,#raw_light_data do
			local t = raw_light_data[i]
			if t.classname == "light_environment" then continue end

				local quad = t._quadratic_attn

				if t.origin == vector_origin then continue end
				local dist = t._light and string.ToColor(t._light).a or defaultRadius
				if dist < min_dist then continue end

				light_map_data[#light_map_data + 1] = { t.origin, dist, t.classname }
		end

		local key_to_remove = {}
		for i = 1, #light_map_data do

			for i2 = 1,#light_map_data do
				if light_map_data[i][3] == light_map_data[i2][3] then continue end

					if light_map_data[i][1]:Distance(light_map_data[i2][1]) < 100 then
							light_map_data[i][2] = math.max( light_map_data[i2][2], light_map_data[i][2] )

							key_to_remove[#key_to_remove + 1] = i
					end
			end
		end

		for i = 1,#key_to_remove do
			local key = key_to_remove[i]
			table.remove(light_map_data, key)
		end

		local delay = 0

		local lightsraw = light_map_data
		local viewst = {}
		hook.Add("PreDrawViewModel", shaderName, function()
			viewst = render.GetViewSetup()
		end)

		hook.Add("PreDrawEffects", shaderName, function()
			if !shaderlib.CanDrawEffects() then return end

			char_num = 0
			local eyepos = EyePos()
			local char_support = PLUGIN:GetOption("contact.char")
			local debug_mode = PLUGIN:GetOption("contact.debug")

			local viewSetup = render.GetViewSetup()
			local znear = viewSetup.znear

			render.UpdateScreenEffectTexture()
		   	render.CopyRenderTargetToTexture(screentexture)

		   	local client = LocalPlayer()

			viewSetup.znear = viewSetup.znear + 0.2

			local thirdperson = client:ShouldDrawLocalPlayer() or GetViewEntity() != client

			if char_support then
				cam.Start(viewSetup)
					render.SetStencilEnable(true)

					render.SetStencilWriteMask(stencil_char)
					render.SetStencilTestMask(stencil_char)
					render.SetStencilReferenceValue(stencil_char)

					render.SetStencilCompareFunction(STENCIL_ALWAYS)
					render.SetStencilPassOperation(STENCIL_REPLACE)
					render.SetStencilFailOperation(STENCIL_KEEP)
					render.SetStencilZFailOperation(STENCIL_KEEP)

					render.OverrideColorWriteEnable(true, false)

					local eyepos = viewSetup.origin
					local fov = math.cot( math.rad( viewSetup.fov * 0.5 ) )
					local zfar = viewSetup.zfar
					local halfH_far = zfar / fov
					local halfW_far = halfH_far * viewSetup.aspect
					local pos = eyepos + viewSetup.angles:Forward() * znear
					local view_mins = Vector(0, -halfW_far, -halfH_far)
					local view_maxs = Vector(zfar - znear,  halfW_far,  halfH_far)
					local angles = viewSetup.angles

					for _, ent in player.Iterator() do
					    if !ent:Alive() then continue end
					    if ent == client and !thirdperson then continue end
					    char_num = char_num + drawEnt(ent, eyepos, pos, angles,view_mins, view_maxs, true)
					end

					for i = 1, #contact_shadows_ents do
					    local ent = contact_shadows_ents[i]
					    char_num = char_num + drawEnt(ent, eyepos, pos, angles,view_mins, view_maxs)
					end

					render.OverrideColorWriteEnable(false, false)

					if char_num >= 0 then
						render.SetStencilCompareFunction(STENCIL_EQUAL)
						render.SetStencilPassOperation(STENCIL_KEEP)
						render.SetStencilFailOperation(STENCIL_KEEP)
						render.SetStencilZFailOperation(STENCIL_KEEP)
					else
						render.SetStencilPassOperation(STENCIL_KEEP)
					end
				cam.End()
			end

			local point_light_support = PLUGIN:GetOption("contact.points")

			if point_light_support then
				local lights

				local empty = !lightsraw[1]
				local ct = CurTime()

				if delay < ct then
					if !empty then
						table.sort( lightsraw, function(a, b) return eyepos:DistToSqr(a[1] ) < eyepos:DistToSqr(b[1] ) end )
					else
						lights = {}
					end

					delay = ct + 0.33
				end

				lights = {}
				for i = 1, math.min(#lightsraw, max_lights) do
					local lpos = lightsraw[i][1]
					if (!eyepos) then continue end
					if (!lpos) then continue end
					local safeNiknaks = pcall(NikNaks.CurrentMap.PVSCheck, NikNaks.CurrentMap, eyepos, lpos)
					if (!safeNiknaks) then
						continue
					end

					if !NikNaks.CurrentMap:PVSCheck( eyepos, lpos ) then continue end
					if eyepos:DistToSqr(lpos) > lightRadius2 then continue end
					lights[#lights + 1] = lightsraw[i]
				end

				light_num = #lights

				if light_num < 4 then
					local dlights = render.GetDynamicLights(false)
					if #dlights > 0 then

						table.Add(lights, dlights)
					end

					light_num = #lights
				end

				if char_num <= 0 then
					local near_table = {}

					for i = 1,light_num do
						if lights[i][4] then
							near_table[#near_table + 1] = lights[i]
							continue
						end
						local pos = lights[i][1]
						local r = lights[i][2]
						if !r then
							near_table[#near_table + 1] = lights[i]
							continue
						end
						local vec = Vector(r,r,r)
						local mins, maxs = pos - vec, pos + vec
						if !eyepos:WithinAABox( mins, maxs ) then continue end

						near_table[#near_table + 1] = lights[i]
					end

					light_num = #near_table
					lights = near_table
				end

				light_num = math.min(light_num, max_lights)

				setFloat("$c2_x", light_num)

				for i = 1,max_lights do
					local valid_light = lights[i]
					pos[i] = valid_light and (lights[i][1] or lights[i].pos) or vector_origin
					t_dist[i] = valid_light and ( lights[i][2] or (lights[i].size or 256) * factor(lights[i].dietime) ) * dist_mul or 0
					classname[i] = lights[i] and lights[i][3] or "error"

				end

				if char_num <= 0 then
					render.SetStencilEnable(false)
				end

				local cLightStruct = Matrix({
					{pos[1].x,pos[2].x,pos[3].x,pos[4].x};
					{pos[1].y,pos[2].y,pos[3].y,pos[4].y};
					{pos[1].z,pos[2].z,pos[3].z,pos[4].z};
					{t_dist[1],t_dist[2],t_dist[3],t_dist[4]}
				})

				setMatrix("$INVVIEWPROJMAT", cLightStruct)
			end

			local weapon_stencil = PLUGIN:GetOption("contact.weaponStencil")

			local ViewProj = shaderlib.GetViewProjMatrix(viewSetup)
			setMatrix("$viewprojmat", ViewProj)

			local sky_visible = skyBoxVisible( EyePos() )

			local sun_info = util.GetSunInfo()
			local dir = sun_info and sun_info.direction or vector_origin

			if dir.z <= 0.1 then
				sky_visible = false
			end

			lightAtten = Lerp(0.05, lightAtten, sky_visible and 1 or 0)

			setFloat("$c0_x", dir.x)
			setFloat("$c0_y", dir.y)
			setFloat("$c0_z", dir.z)

			setFloat("$c0_w", lightAtten)

			local sun_draw = lightAtten > 0.05
			local lights_draw = point_light_support and light_num > 0

			if !sun_draw and !lights_draw then return end
			local both = sun_draw and lights_draw

			local cur_char_mat = mat_char
			local cur_wep_mat = mat

			if !both then
				cur_char_mat = sun_draw and mat_char_sun or mat_char_lights
				cur_wep_mat = sun_draw and mat_sun or mat_lights
			end

			if char_support then
				if char_num > 0 then
					cam.Start2D()
						render.SetMaterial(debug_mode and mat_char_debug or cur_char_mat)
						render.DrawScreenQuad()
					cam.End2D()

				end
			end

			render.SetStencilEnable(false)

		   	if PLUGIN:GetOption("contact.weapon") and !thirdperson then
			   	if weapon_stencil then
					StartStencil(STENCIL_WEAPON)
				end

				cam.Start2D()
			    render.SetMaterial(debug_mode and mat_debug or mat)
			    render.DrawScreenQuad()
			    cam.End2D()

			    render.SetStencilEnable(false)
			end

		end)
	end

	PLUGIN:OnOptionChanged( "contact.enabled", shaderName, function( identifier )
		local state = identifier

		if state then
			EnableContactShadows()
		else
			hook.Remove("PreDrawEffects", shaderName)
			hook.Remove("HUDPaint", shaderName)

		end
	end )

	if PLUGIN:GetOption("contact.enabled") then EnableContactShadows() end

	local function SetShadowColor()
		local col = Vector(PLUGIN:GetOption("contact.r"), PLUGIN:GetOption("contact.g"), PLUGIN:GetOption("contact.b"))
		col = col/255

		setFloat("$c3_y", col.r)
		setFloat("$c3_z", col.g)
		setFloat("$c3_w", col.b)
	end

	local f = 0.0000001

	local function InitAmbientColor()
		PLUGIN:SetLocalOption("contact.r", AmbientColor.x*255)
		PLUGIN:SetLocalOption("contact.g", AmbientColor.y*255)
		PLUGIN:SetLocalOption("contact.b", AmbientColor.z*255)

		setFloat("$c3_y", AmbientColor.x*255)
		setFloat("$c3_z", AmbientColor.y*255)
		setFloat("$c3_w", AmbientColor.z*255)
	end

	local function setFloatChar(k,v)
		mat_char:SetFloat(k,v)
		mat_char_lights:SetFloat(k,v)
		mat_char_sun:SetFloat(k,v)
		mat_char_debug:SetFloat(k,v)
	end

	local function setFloatWep(k,v)
		mat_sun:SetFloat(k,v)
		mat:SetFloat(k,v)
		mat_debug:SetFloat(k,v)
		mat_lights:SetFloat(k,v)
	end

	local function InitParams()
		local wep_dist = PLUGIN:GetOption("contact.dist")
		setFloatWep("$c1_x", wep_dist)

		setFloat("$c1_y", PLUGIN:GetOption("contact.thickness"))
		setFloat("$c1_z", PLUGIN:GetOption("contact.delta") * f)
		setFloat("$c1_w", PLUGIN:GetOption("contact.power"))
		local char_tick = PLUGIN:GetOption("contact.charThickness")
		setFloatChar("$c1_y", char_tick)

		setFloatWep("$c2_Z", PLUGIN:GetOption("contact.softness") )

		local dist = PLUGIN:GetOption("contact.charDist")
		setFloatChar("$c1_x", dist)

		local soft_char = PLUGIN:GetOption("contact.charSoftness")
		setFloatChar("$c2_z", soft_char )

		if PLUGIN:GetOption("contact.auto") then
			InitAmbientColor()
		end

		SetShadowColor()
	end

	InitParams()

	PLUGIN:OnOptionChanged( "contact.debug", shaderName, function( identifier )
		local state = identifier

		if state then
			EnableDebugMode()
		else
			hook.Remove("HUDPaint", shaderName)
		end
	end )

	PLUGIN:OnOptionChanged( "contact.auto", shaderName, function( identifier )
		local state = identifier
		if state then
			InitAmbientColor()
			SetShadowColor()
		end
	end )

	PLUGIN:OnOptionChanged( "contact.power", shaderName, function( identifier )
		setFloat("$c1_w", identifier)
	end )

	PLUGIN:OnOptionChanged( "contact.dist", shaderName, function( identifier )
		setFloatWep("$c1_x", tonumber(identifier) )
	end )

	PLUGIN:OnOptionChanged( "contact.charDist", shaderName, function( identifier )
		setFloatChar("$c1_x", identifier)
	end )

	PLUGIN:OnOptionChanged( "contact.thickness", shaderName, function( identifier )
		setFloatWep("$c1_y", tonumber(identifier) )
	end )

	PLUGIN:OnOptionChanged( "contact.charThickness", shaderName, function( identifier )
		setFloatChar("$c1_y", tonumber(identifier) )
	end )

	PLUGIN:OnOptionChanged( "contact.delta", shaderName, function( identifier )
		setFloat("$c1_z", tonumber(identifier) * f )
	end )

	PLUGIN:OnOptionChanged( "contact.softness", shaderName, function( identifier )
		setFloatWep("$c2_z", tonumber(identifier) )
	end )

	PLUGIN:OnOptionChanged( "contact.charSoftness", shaderName, function( identifier )
		setFloatChar("$c2_z", tonumber(identifier) )
	end )

	PLUGIN:OnOptionChanged( "contact.charRenderDist", shaderName, function( identifier )
		dist = tonumber(identifier)
		config_dist = dist * dist
	end )

	PLUGIN:OnOptionChanged( "contact.r", shaderName, SetShadowColor )
	PLUGIN:OnOptionChanged( "contact.g", shaderName, SetShadowColor )
	PLUGIN:OnOptionChanged( "contact.b", shaderName, SetShadowColor )

	INITED_CONTACT_SHADOWS = true
end

PLUGIN:OnClientReady("contact", InitContactShadows)

