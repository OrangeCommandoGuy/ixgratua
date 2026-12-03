local PLUGIN = PLUGIN

PLUGIN.name = "Character Classes"
PLUGIN.author = "Naast"
PLUGIN.description = "Class system for Gratua."

PLUGIN.slotBinds = {
	[KEY_G] = "first",
	[KEY_H] = "second",
	[KEY_N] = "ultimate"
}

ix.option.Add("abilityDefaultBinds", ix.type.bool, true, {
	category = "general",
	bNetworked = true
})

ix.config.Add(
	"traitCreationPoints",
	3,
	"Trait points granted at character creation; positive traits spend them, drawbacks refund them.",
	nil,
	{
		data = {min = 0, max = 20},
		category = "characterClasses"
	}
)

ix.config.Add(
	"traitCreationMax",
	5,
	"Hard cap on how many traits may be picked at character creation.",
	nil,
	{
		data = {min = 0, max = 20},
		category = "characterClasses"
	}
)

ix.config.Add(
	"skillCreationPoints",
	8,
	"Skill points distributable above starting levels at character creation.",
	nil,
	{
		data = {min = 0, max = 60},
		category = "characterClasses"
	}
)

ix.config.Add(
	"skillCreationCap",
	4,
	"Highest level any single skill may reach at character creation.",
	nil,
	{
		data = {min = 1, max = 20},
		category = "characterClasses"
	}
)

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)

ix.util.Include("cl_plugin.lua")
ix.util.Include("sv_hooks.lua")

ix.skill.LoadSkillsFromDir(PLUGIN.folder.."/skills")
ix.trait.LoadTraitsFromDir(PLUGIN.folder.."/traits")
ix.charclass.LoadClassesFromDir(PLUGIN.folder.."/charclasses")
ix.charclass.LoadAbilitiesFromDir(PLUGIN.folder.."/abilities")
