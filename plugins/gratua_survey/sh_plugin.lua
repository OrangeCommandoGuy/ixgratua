local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Survey"
PLUGIN.author = "Naast"
PLUGIN.description = "Configurable live poll / survey system: a metaobject registry of response "..
	"types and audiences, a GM constructor that builds any poll, a player overlay that collects "..
	"answers, and a staff results board that graphs them. DB-backed, broadcast over netstream."

ix.config.Add("surveyDefaultTimer", 60, "Default response timer (seconds) a freshly opened survey starts on.", nil, {
	data = {min = 0, max = 600},
	category = "survey"
})

ix.config.Add("surveyMaxChoices", 8, "Maximum number of options a multiple-choice survey may offer.", nil, {
	data = {min = 2, max = 16},
	category = "survey"
})

ix.config.Add("surveyHistory", 40, "How many closed surveys to keep available in the staff results board.", nil, {
	data = {min = 0, max = 250},
	category = "survey"
})

ix.config.Add("surveyGMTag", "ОПРОС МАСТЕРА", "The tag shown at the top of the player's poll card.", nil, {
	category = "survey"
})

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.IncludeDir(PLUGIN.folder.."/nets", true)
