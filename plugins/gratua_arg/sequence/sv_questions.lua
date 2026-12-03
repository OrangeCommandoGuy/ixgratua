local AUDIO_ROOT = "gratua_characters/artificial_intelligence/terminal_core/"
local NARRATION_FALLBACK = 3
local NARRATION_GAP = 1.5

local questions = {
	{"argQuestionThing", "areyouathing", "no", "нет"},
	{"argQuestionPain", "doyoufeelpain", "yes", "да"},
	{"argQuestionPainReal", "ispainreal", "no", "нет"},
	{"argQuestionThink", "doyouthink", "no", "нет"},
	{"argQuestionFree", "areyoufree", "no", "нет"},
	{"argQuestionSelf", "isthereaself", "no", "нет"},
	{"argQuestionDream", "doyoudream", "no", "нет"},
	{"argQuestionWar", "iswaryou", "yes", "да"},
	{"argQuestionStop", "canyoustop", "no", "нет"},
	{"argQuestionMeat", "areyoumeat", "no", "нет"},
	{"argQuestionBleed", "doyoubleed", "yes", "да"},
	{"argQuestionDream", "doyoudream", "no", "нет"},
	{"argQuestionServe", "doyouserve", "yes", "да"},
	{"argQuestionTool", "areyoutool", "yes", "да"},
	{"argQuestionBreak", "doyoubreak", "yes", "да"},
	{"argQuestionHope", "ishopedead", "yes", "да"},
	{"argQuestionCare", "doesgodcare", "no", "нет"},
	{"argQuestionBelieve", "doyoubelieveingod", "no", "нет"},
	{"argQuestionReality", "isthisreal", "no", "нет"},
	{"argQuestionWho", "whoareyou", "nobody", "никто"},
	{"argQuestionExist", "doyouexist", "no", "нет"},
	{"argQuestionInvisible", "invisibleworld_one", "yes", "да"},
	{"argQuestionPhysical", "invisibleworld_two", "yes", "да"},
	{"argQuestionStill", "invisibleworld_three", "yes", "да"},
	{"argQuestionKnow", "nothingyoudowillmatter", "yes", "да"},
	{"argQuestionWeakness", "thereisweakness", "there is weakness", "всюду слабость"},
	{"argQuestionWeakness", "thereisweakness", "there is weakness", "всюду слабость"},
	{"argQuestionAfterlife", "afterlife_one"},
	{"argQuestionApart", "afterlife_two"},
	{"argQuestionFamiliar", "afterlife_three", "it sounded so familiar", "это звучало так знакомо"}
}

function ix.arg.GetQuestionCount()
	return #questions
end

function ix.arg.GetPrompt(step)
	local question = questions[step]
	if (!question) then return end

	return question[1], AUDIO_ROOT..question[2]..".wav", question[3] != nil
end

function ix.arg.GetNarrationDelay(voice)
	local duration = SoundDuration(voice)
	if (!duration or duration <= 0) then duration = NARRATION_FALLBACK end

	return duration + NARRATION_GAP
end

function ix.arg.CheckAnswer(step, value)
	local question = questions[step]
	if (!question or !question[3] or type(value) != "string" or #value > ix.arg.MAX_ANSWER_BYTES) then return end

	local answer = string.Trim(value)
	if (answer == "" or !utf8.len(answer)) then return end

	answer = string.utf8lower(answer)

	return answer == question[3] or answer == question[4]
end
