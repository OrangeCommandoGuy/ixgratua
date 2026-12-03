ix.cinematic = ix.cinematic or {}
ix.cinematic.actionList = ix.cinematic.actionList or {}
ix.cinematic.storedCinemasters = ix.cinematic.storedCinemasters or {}

if (CLIENT) then
	ix.cinematic.currentCinemaster = ix.cinematic.currentCinemaster or false

	function ix.cinematic:SetMainCinemaster(cinemaster)
		ix.cinematic.currentCinemaster = cinemaster
	end

	function ix.cinematic:RemoveMainCinemaster()
		local cinemaster = ix.cinematic.currentCinemaster
		if (cinemaster) then
			cinemaster:Destroy()
		end

		ix.cinematic.currentCinemaster = nil
	end

	function ix.cinematic:GetCurrentCinemaster()
		return ix.cinematic.currentCinemaster
	end
end

function ix.cinematic:CreateNewCinemaster(sceneID, sceneData)
	if (ix.cinematic.storedCinemasters[sceneID]) then
		ix.cinematic.storedCinemasters[sceneID]:Destroy()
	end

	local cinemaster = ix.meta.cinemaster:New(sceneID, sceneData)

	ix.cinematic.storedCinemasters[sceneID] = cinemaster

	return cinemaster
end

function ix.cinematic.LoadCinematicActions(directory)
	ix.util.IncludeDir(directory, true)
end
