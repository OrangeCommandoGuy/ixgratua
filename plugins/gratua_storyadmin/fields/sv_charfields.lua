ix.storyadmin.RegisterCharField("name", {
	column = "name",
	kind = "string",
	max = 70,
	setter = "SetName"
})

ix.storyadmin.RegisterCharField("description", {
	column = "description",
	kind = "string",
	max = 512,
	setter = "SetDescription"
})

ix.storyadmin.RegisterCharField("model", {
	column = "model",
	kind = "string",
	max = 160,
	setter = "SetModel"
})

ix.storyadmin.RegisterCharField("money", {
	column = "money",
	kind = "number",
	min = 0,
	max = 1000000000,
	setter = "SetMoney"
})

ix.storyadmin.RegisterCharField("faction", {
	column = "faction",
	kind = "faction",
	setter = "SetFaction"
})
