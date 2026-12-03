ix.event.RegisterNode("start", {category = "flow"})

ix.event.RegisterNode("onStop", {category = "flow"})

ix.event.RegisterNode("end", {category = "flow", terminal = true})

ix.event.RegisterNode("wait", {
	category = "flow",
	arguments = {
		{key = "seconds", type = "number", default = 1}
	}
})

ix.event.RegisterNode("waitForSignal", {
	category = "flow",
	arguments = {
		{key = "signal", type = "signal"}
	}
})

ix.event.RegisterNode("waitForCleared", {
	category = "flow",
	arguments = {
		{key = "selection", type = "string"}
	}
})

ix.event.RegisterNode("escort", {
	category = "flow",
	arguments = {
		{key = "tag", type = "escortTag", label = "eventEscortTag"}
	}
})

ix.event.RegisterNode("branch", {category = "flow", branching = true})

ix.event.RegisterNode("setVar", {
	category = "flow",
	arguments = {
		{key = "var", type = "string"},
		{key = "op", type = "string", default = "set"},
		{key = "value", type = "string"}
	}
})

ix.event.RegisterNode("fireHook", {
	category = "flow",
	arguments = {
		{key = "hook", type = "string"},
		{key = "value", type = "string"}
	}
})

ix.event.RegisterNode("toggleEvent", {
	category = "flow",
	arguments = {
		{key = "targetEvent", type = "event", label = "eventTargetEvent"},
		{
			key = "mode",
			type = "choice",
			label = "eventControlMode",
			default = "toggle",
			choices = {
				{value = "toggle", label = "eventControlFlip"},
				{value = "on", label = "eventControlOn"},
				{value = "off", label = "eventControlOff"}
			}
		}
	}
})
