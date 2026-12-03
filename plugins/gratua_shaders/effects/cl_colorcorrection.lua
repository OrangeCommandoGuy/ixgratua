local PLUGIN = PLUGIN

local grade = {}

PLUGIN:BindRenderHook("cc.enabled", "RenderScreenspaceEffects", "ixShaders.colorcorrection", function()
	grade["$pp_colour_addr"] = PLUGIN:GetOption("cc.addR", 0)
	grade["$pp_colour_addg"] = PLUGIN:GetOption("cc.addG", 0)
	grade["$pp_colour_addb"] = PLUGIN:GetOption("cc.addB", 0)
	grade["$pp_colour_brightness"] = PLUGIN:GetOption("cc.brightness", 0)
	grade["$pp_colour_contrast"] = PLUGIN:GetOption("cc.contrast", 1)
	grade["$pp_colour_colour"] = PLUGIN:GetOption("cc.saturation", 1)
	grade["$pp_colour_mulr"] = PLUGIN:GetOption("cc.mulR", 0)
	grade["$pp_colour_mulg"] = PLUGIN:GetOption("cc.mulG", 0)
	grade["$pp_colour_mulb"] = PLUGIN:GetOption("cc.mulB", 0)

	DrawColorModify(grade)
end)
