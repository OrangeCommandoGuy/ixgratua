ix.event.RegisterNode("spawnEntities", {
	category = "spawn",
	arguments = {
		{key = "selection", type = "string"}
	}
})

ix.event.RegisterNode("despawn", {
	category = "spawn",
	arguments = {
		{key = "selection", type = "string"}
	}
})

ix.event.RegisterNode("wave", {
	category = "spawn",
	arguments = {
		{key = "selection", type = "string"},
		{key = "waves", type = "number", default = 3},
		{key = "delay", type = "number", default = 20}
	}
})

ix.event.RegisterNode("mapIO", {
	category = "map",
	arguments = {
		{key = "targetName", type = "string"},
		{key = "input", type = "string", default = "Trigger"},
		{key = "param", type = "string"},
		{key = "delay", type = "number", default = 0}
	}
})

ix.event.RegisterNode("doorControl", {
	category = "map",
	arguments = {
		{key = "targetName", type = "string"},
		{key = "action", type = "string", default = "open"}
	}
})

ix.event.RegisterNode("kickPlayers", {category = "player"})

ix.event.RegisterNode("music", {
	category = "fx",
	arguments = {
		{key = "track", type = "composition"},
		{key = "fade", type = "number", default = 2, max = 30, decimals = 1}
	}
})

ix.event.RegisterNode("particle", {
	category = "fx",
	arguments = {
		{key = "effect", type = "particle"},
		{key = "ref", type = "actor"},
		{key = "pos", type = "vector", hideIf = "ref"},
		{key = "loop", type = "bool", default = false}
	}
})

ix.event.RegisterNode("sound", {
	category = "fx",
	arguments = {
		{key = "sound", type = "sound"},
		{key = "ref", type = "actor"},
		{key = "pos", type = "vector", hideIf = "ref"},
		{key = "level", type = "number", default = 75, max = 180},
		{key = "pitch", type = "number", default = 100, max = 255},
		{key = "volume", type = "number", default = 1, max = 1, decimals = 2}
	}
})
