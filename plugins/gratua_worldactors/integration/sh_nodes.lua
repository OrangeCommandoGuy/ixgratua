if (!ix.event or !ix.event.RegisterNode) then return end

ix.event.RegisterNode("actorState", {
	category = "spawn",
	arguments = {
		{key = "target", type = "string"},
		{key = "scope", type = "string", default = "name"},
		{key = "state", type = "string", default = "on"}
	}
})

ix.event.RegisterNode("actorKill", {
	category = "spawn",
	arguments = {
		{key = "target", type = "string"},
		{key = "scope", type = "string", default = "name"}
	}
})

ix.event.RegisterNode("actorSpeak", {
	category = "fx",
	arguments = {
		{key = "target", type = "string"},
		{key = "scope", type = "string", default = "name"},
		{key = "line", type = "number", default = 0}
	}
})

ix.event.RegisterNode("actorAnim", {
	category = "fx",
	arguments = {
		{key = "target", type = "string"},
		{key = "scope", type = "string", default = "name"},
		{key = "sequence", type = "string"},
		{key = "gesture", type = "bool", default = false},
		{key = "speed", type = "number", default = 1, max = 10, decimals = 2}
	}
})

ix.event.RegisterNode("actorDialogue", {
	category = "player",
	arguments = {
		{key = "target", type = "string"},
		{key = "scope", type = "string", default = "name"},
		{key = "dialogue", type = "string"}
	}
})

if (!ix.event.RegisterKind) then return end

ix.event.RegisterKind("actor", {
	arguments = {
		{key = "preset", type = "string"},
		{key = "name", type = "string"},
		{key = "label", type = "string"},
		{key = "health", type = "number"},
		{key = "mortal", type = "bool", default = false},
		{key = "dialogue", type = "string"}
	},
	Whitelist = function(class)
		return class == ix.actor.CLASS
	end
})
