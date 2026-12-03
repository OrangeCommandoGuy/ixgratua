ix.lvs.persistedVehicleClasses = {
	"lvs_fakehover_aat",
	"lvs_fakehover_iftx",
	"lvs_repulsorlift_dropship",
	"lvs_repulsorlift_gunship",
	"lvs_starfighter_arc170",
	"lvs_starfighter_droidtrifighter",
	"lvs_starfighter_n1",
	"lvs_starfighter_vulturedroid",
	"lvs_starfighter_vwing",
	"lvs_walker_atte",
	"lvs_walker_hsd"
}

ix.lvs.savedVehicleClasses = ix.lvs.savedVehicleClasses or {}

function ix.lvs.GetVehicleClasses(stored)
	local classes = {}

	for class, entry in pairs(stored or {}) do
		local tbl = istable(entry) and entry.t or nil

		if (!istable(tbl) or tbl.Spawnable != true) then continue end
		if (!isfunction(tbl.GetVehicleType)) then continue end

		local bValid, vehicleType = pcall(tbl.GetVehicleType, tbl)

		if (!bValid or !isstring(vehicleType)) then continue end

		classes[#classes + 1] = class
	end

	table.sort(classes)

	return classes
end

function ix.lvs.BuildVehicleSaveData(vehicle, data)
	data = data or {}

	local saved = {
		hp = isfunction(vehicle.GetHP) and vehicle:GetHP() or nil,
		shield = isfunction(vehicle.GetShield) and vehicle:GetShield() or nil,
		fuel = isfunction(vehicle.GetFuel) and vehicle:GetFuel() or nil,
		team = isfunction(vehicle.GetAITEAM) and vehicle:GetAITEAM() or nil
	}

	if (isfunction(vehicle.GetAI)) then
		saved.ai = vehicle:GetAI()
	end

	data.lvs = saved

	return data
end

function ix.lvs.ApplyVehicleSaveData(vehicle, data)
	local saved = istable(data) and data.lvs or nil

	if (saved) then
		if (saved.hp != nil and isfunction(vehicle.SetHP)) then
			vehicle:SetHP(saved.hp)
		end

		if (saved.shield != nil and isfunction(vehicle.SetShield)) then
			vehicle:SetShield(saved.shield)
		end

		if (saved.fuel != nil and isfunction(vehicle.SetFuel)) then
			vehicle:SetFuel(saved.fuel)
		end

		if (saved.team != nil and isfunction(vehicle.SetAITEAM)) then
			vehicle:SetAITEAM(saved.team)
		end

		if (saved.ai != nil and isfunction(vehicle.SetAI)) then
			vehicle:SetAI(saved.ai)
		end
	end

	if (isfunction(vehicle.SetActive)) then
		vehicle:SetActive(false)
	end

	if (isfunction(vehicle.SetEngineActive)) then
		vehicle:SetEngineActive(false)
	end
end

function ix.lvs.ShouldSaveVehicle(vehicle)
	if (isfunction(vehicle.GetDestroyed) and vehicle:GetDestroyed()) then
		return false
	end

	return true
end

function ix.lvs.RegisterVehicleClass(class)
	if (!isstring(class) or ix.lvs.savedVehicleClasses[class]) then return false end
	if (!istable(ix.saveEnts)) then return false end

	ix.saveEnts:RegisterEntity(class, true, true, true, {
		ShouldSave = ix.lvs.ShouldSaveVehicle,
		OnSave = ix.lvs.BuildVehicleSaveData,
		OnRestore = ix.lvs.ApplyVehicleSaveData
	})

	ix.lvs.savedVehicleClasses[class] = true

	return true
end

function ix.lvs.SetupSaveEnts()
	if (!istable(ix.saveEnts) or !ix.lvs.IsAvailable()) then return end

	local registered = 0

	for _, class in ipairs(ix.lvs.persistedVehicleClasses) do
		if (ix.lvs.RegisterVehicleClass(class)) then
			registered = registered + 1
		end
	end

	return registered
end

function ix.lvs.SweepSaveEnts()
	if (!istable(ix.saveEnts) or !ix.lvs.IsAvailable()) then return end

	local registered = 0

	for _, class in ipairs(ix.lvs.GetVehicleClasses(scripted_ents.GetList())) do
		if (ix.lvs.RegisterVehicleClass(class)) then
			registered = registered + 1
		end
	end

	return registered
end
