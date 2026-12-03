local shaderName = "PhysicalSky"

local function InitSun()
	local sun_list = ents.FindByClass("env_sun")

	if #sun_list > 1 then
		for i = 2, #sun_list do
			local sun = sun_list[i]
			if IsValid(sun) then
				sun:Remove()
			end
		end
	end

	local sun = sun_list[1]

	if !IsValid(sun) then
		sun = ents.Create("env_sun")
		sun:Spawn()
		sun:Activate()

		sun:Fire("SetColor", "214 191 160")
		sun:SetKeyValue("sun_dir", "-0.775411 -0.532113 0.339989" )
	end
end

hook.Add("InitPostEntity", shaderName, InitSun)

