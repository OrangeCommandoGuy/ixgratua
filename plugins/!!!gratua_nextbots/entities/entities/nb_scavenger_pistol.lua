ENT.Base = "nb_scavenger"
ENT.Type = "nextbot"
ENT.PrintName = L("nbScavengerPistol")
ENT.Spawnable = false
ENT.forceUnitClass = "pistol"

list.Set("NPC", "nb_scavenger_pistol", {
	Name = ENT.PrintName,
	Class = "nb_scavenger_pistol",
	Category = L("nbScavengerCategory")
})
