ENT.Base = "nb_scavenger"
ENT.Type = "nextbot"
ENT.PrintName = L("nbScavengerBryar")
ENT.Spawnable = false
ENT.forceUnitClass = "bryar"

list.Set("NPC", "nb_scavenger_bryar", {
	Name = ENT.PrintName,
	Class = "nb_scavenger_bryar",
	Category = L("nbScavengerCategory")
})
