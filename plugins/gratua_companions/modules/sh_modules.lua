ix.companion.RegisterModule("stabiliser", {
	nameKey = "cmpModStabiliser",
	descriptionKey = "cmpModStabiliserDesc",
	chassis = {"gc_companion_medical"},
	cost = 1
})

ix.companion.RegisterModule("revivearm", {
	nameKey = "cmpModReviveArm",
	descriptionKey = "cmpModReviveArmDesc",
	chassis = {"gc_companion_medical"},
	requires = {"stabiliser"},
	cost = 2
})

ix.companion.RegisterModule("bubbleemitter", {
	nameKey = "cmpModBubble",
	descriptionKey = "cmpModBubbleDesc",
	chassis = {"gc_companion_tech"},
	cost = 1
})

ix.companion.RegisterModule("barrierweave", {
	nameKey = "cmpModBarrier",
	descriptionKey = "cmpModBarrierDesc",
	chassis = {"gc_companion_tech"},
	requires = {"bubbleemitter"},
	cost = 2
})

ix.companion.RegisterModule("arcprojector", {
	nameKey = "cmpModArc",
	descriptionKey = "cmpModArcDesc",
	chassis = {"gc_companion_tech"},
	cost = 2
})

ix.companion.RegisterModule("hardenedplating", {
	nameKey = "cmpModPlating",
	descriptionKey = "cmpModPlatingDesc",
	cost = 1,
	armorBonus = 20
})
