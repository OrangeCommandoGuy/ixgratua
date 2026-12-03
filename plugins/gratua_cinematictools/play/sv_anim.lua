ix.cinematic = ix.cinematic or {}

local function Gate(client)
	return ix.cinematic.CanManage and ix.cinematic.CanManage(client)
end

function ix.cinematic.SaveAnimGenders()
	ix.data.Set("cineAnimGenders", ix.cinematic.anim.genders or {}, false, false)
end

function ix.cinematic.LoadAnimGenders()
	local stored = ix.data.Get("cineAnimGenders", nil, false, false)
	ix.cinematic.anim.genders = istable(stored) and stored or {}
end

function ix.cinematic.BroadcastAnimGenders(target)
	netstream.Start(target, "ixCineAnimGenders", ix.cinematic.anim.genders or {})
end

hook.Add("PlayerInitialSpawn", "ixCineAnimGenders", function(client)
	if (!ix.cinematic.anim.genders or table.Count(ix.cinematic.anim.genders) == 0) then
		ix.cinematic.LoadAnimGenders()
	end

	timer.Simple(3, function()
		if (IsValid(client)) then
			ix.cinematic.BroadcastAnimGenders(client)
		end
	end)
end)

netstream.Hook("ixCineAnimGenderSet", function(client, model, gender)
	if (!Gate(client)) then return end
	if (!isstring(model) or model == "" or #model > 260) then return end
	if (gender != nil and gender != ix.cinematic.anim.MALE and gender != ix.cinematic.anim.FEMALE) then return end

	if (!ix.cinematic.anim.SetGender(model, gender)) then return end

	ix.cinematic.SaveAnimGenders()
	ix.cinematic.BroadcastAnimGenders()
end)

netstream.Hook("ixCineAnimGenderList", function(client)
	if (!Gate(client)) then return end

	ix.cinematic.BroadcastAnimGenders(client)
end)
