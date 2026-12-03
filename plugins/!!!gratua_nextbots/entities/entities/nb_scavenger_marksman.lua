ENT.Base = "nb_scavenger"
ENT.Type = "nextbot"
ENT.PrintName = L("nbScavengerMarksman")
ENT.Spawnable = false
ENT.forceUnitClass = "marksman"

list.Set("NPC", "nb_scavenger_marksman", {
	Name = ENT.PrintName,
	Class = "nb_scavenger_marksman",
	Category = L("nbScavengerCategory")
})
