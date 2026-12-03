local SUPERSEDED = {
	medical = true
}

hook.Add("PluginShouldLoad", "ixGratuaSupersede", function(uniqueID, path)
	if (SUPERSEDED[uniqueID] and path and path:find("helix/plugins", 1, true)) then
		return false
	end
end)
