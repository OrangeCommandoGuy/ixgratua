ix.footstep.RegisterSet(ix.footstep.DEFAULT_SET, {
	name = "fsSetSurface"
})

ix.footstep.RegisterSet("heavy", {
	name = "fsSetHeavy",
	volume = 1.35,
	pitch = {82, 92},
	level = 82,
	minDelay = 0.26
})

ix.footstep.RegisterSet("light", {
	name = "fsSetLight",
	volume = 0.6,
	pitch = {104, 116},
	level = 68,
	minDelay = 0.16
})

ix.footstep.RegisterSet("silent", {
	name = "fsSetSilent",
	silent = true
})
