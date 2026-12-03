ENT.Base = "nb_base_fsm"
ENT.Type = "nextbot"
ENT.PrintName = L("nbScavengerMixed")
ENT.Spawnable = false
ENT.unitClassBase = true

ENT.nextbotModels = {
	"models/npc_hcn/starwars/bf/human/human_male.mdl",
	"models/npc_hcn/starwars/bf/human/human_male_2.mdl",
	"models/npc_hcn/starwars/bf/human/human_male_3.mdl",
	"models/npc_hcn/starwars/bf/human/human_male_4.mdl",
	"models/hcn/starwars/bf/zabrak/zabrak.mdl",
	"models/hcn/starwars/bf/zabrak/zabrak_2.mdl",
	"models/hcn/starwars/bf/zabrak/zabrak_3.mdl",
	"models/hcn/starwars/bf/zabrak/zabrak_4.mdl",
	"models/npc_hcn/starwars/bf/weequay/weequay.mdl",
	"models/npc_hcn/starwars/bf/weequay/weequay_2.mdl",
	"models/npc_hcn/starwars/bf/weequay/weequay_3.mdl",
	"models/npc_hcn/starwars/bf/weequay/weequay_4.mdl"
}

list.Set("NPC", "nb_scavenger", {
	Name = ENT.PrintName,
	Class = "nb_scavenger",
	Category = L("nbScavengerCategory")
})
