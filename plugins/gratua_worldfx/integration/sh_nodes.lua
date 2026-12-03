if (!ix.event or !ix.event.RegisterNode) then return end

ix.event.RegisterNode("ambientToggle", {
	category = "fx",
	arguments = {
		{key = "target", type = "string"},
		{key = "scope", type = "string", default = "name"},
		{key = "state", type = "string", default = "on"},
		{key = "fade", type = "number", default = 0, max = 30, decimals = 1}
	}
})
