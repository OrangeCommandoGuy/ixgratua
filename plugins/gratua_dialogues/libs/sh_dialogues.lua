ix.dialogues = ix.dialogues or {}
ix.dialogues.definitions = ix.dialogues.definitions or {}

ix.dialogues.groupDefaults = {
	radius = 256,
	maxParticipants = 4,
	restrictToCrew = false,
	decisionTime = 20,
	lineTime = 6,
	resolveTime = 3,
	checkTime = 25,
	rollMin = 1,
	rollMax = 100
}

function ix.dialogues:Register(id, data)
	if (!isstring(id) or id == "") then
		ErrorNoHalt("Attempted to register dialogue with invalid ID.\n")

		return
	end

	if (!istable(data)) then
		ErrorNoHalt("Attempted to register dialogue '"..id.."' with invalid data.\n")

		return
	end

	data.id = id
	self.definitions[id] = data

	return data
end

function ix.dialogues:Get(id)
	return self.definitions[id]
end

function ix.dialogues:Has(id)
	return self.definitions[id] != nil
end

function ix.dialogues:GetDialogueIDs()
	local out = {}

	for id in pairs(self.definitions) do
		out[#out + 1] = id
	end

	table.sort(out)

	return out
end

function ix.dialogues:GetNode(defID, nodeID)
	local def = self:Get(defID)
	if (!def or !istable(def.nodes)) then return end

	return def.nodes[nodeID]
end

function ix.dialogues:GetStartNode(defID)
	local def = self:Get(defID)
	if (!def) then return end

	return def.start
end

function ix.dialogues:IsNodeSkippable(node, def)
	if (!istable(node)) then return false end
	if (node.skippable != nil) then return node.skippable end
	if (def and def.skippable != nil) then return def.skippable end

	return true
end

function ix.dialogues:IsGroupDefinition(def)
	return istable(def) and istable(def.group)
end

ix.dialogues.LANGUAGES = {"russian", "english"}
ix.dialogues.LANG_KEY = {russian = "ru", english = "en"}
ix.dialogues.LANG_ORDER = {"ru", "en"}

function ix.dialogues:LangKey(language)
	return self.LANG_KEY[tostring(language or ""):lower()] or "ru"
end

function ix.dialogues:IsLocalised(value)
	return istable(value) and (value.ru != nil or value.en != nil)
end

function ix.dialogues:LocValue(value, language)
	if (isstring(value)) then return value end
	if (!istable(value)) then return "" end

	local want = self:LangKey(language)
	local text = value[want]
	if (isstring(text) and text != "") then return text end

	for _, key in ipairs(self.LANG_ORDER) do
		local other = value[key]
		if (isstring(other) and other != "") then return other end
	end

	return ""
end

function ix.dialogues:SetLocValue(value, language, text)
	local key = self:LangKey(language)

	text = isstring(text) and text or ""

	local out = istable(value) and table.Copy(value) or nil

	if (out == nil) then
		out = isstring(value) and value != "" and {[self:LangKey(self.LANGUAGES[1])] = value} or {}
	end

	out[key] = text != "" and text or nil

	if (out.ru == nil and out.en == nil) then return nil end

	if (out.en == nil and out.ru != nil) then return out.ru end

	return out
end

function ix.dialogues:LocRaw(value, language)
	local key = self:LangKey(language)

	if (isstring(value)) then
		return (key == self:LangKey(self.LANGUAGES[1])) and value or ""
	end

	if (!istable(value)) then return "" end

	return isstring(value[key]) and value[key] or ""
end

function ix.dialogues:IsNodeInstant(node)
	if (!istable(node)) then return false end
	if (node.typewriter != nil) then return node.typewriter == false end

	return isstring(node.sound) and node.sound != ""
end

function ix.dialogues:GetPortraitFrame(node, def)
	local out, bAny = {}, false

	for _, key in ipairs({"portraitZoom", "portraitX", "portraitY", "portraitFit"}) do
		local value = istable(node) and node[key]
		if (value == nil and istable(def)) then
			value = def[key]
		end

		if (value != nil) then
			out[key] = value
			bAny = true
		end
	end

	if (!bAny) then return nil end

	local zoom, x, y = tonumber(out.portraitZoom), tonumber(out.portraitX), tonumber(out.portraitY)

	return {
		zoom = zoom and math.Clamp(zoom, 0.25, 4) or nil,
		x = x and math.Clamp(x, -1, 1) or nil,
		y = y and math.Clamp(y, -1, 1) or nil,
		fit = (out.portraitFit == "stretch") and "stretch" or nil
	}
end

function ix.dialogues:GetGroupConfig(def)
	if (!self:IsGroupDefinition(def)) then return end

	local cfg = {}

	for key, value in pairs(self.groupDefaults) do
		cfg[key] = value
	end

	for key, value in pairs(def.group) do
		cfg[key] = value
	end

	return cfg
end

ix.dialogues.LINE_TAIL = 0.9

function ix.dialogues:SoundLength(sound, soundDuration)
	local authored = isnumber(soundDuration) and soundDuration > 0 and soundDuration or 0

	if (!isstring(sound) or sound == "" or sound == "false") then return authored end

	local analysis = ix.subtitles and isfunction(ix.subtitles.Analyse) and ix.subtitles.Analyse(sound) or nil
	local measured = (analysis and tonumber(analysis.duration)) or 0

	return math.max(authored, measured)
end

function ix.dialogues:TypeTime(text)
	text = self:LocValue(text)

	if (ix.gratua and isfunction(ix.gratua.MarkupRevealDurationText)) then
		return ix.gratua.MarkupRevealDurationText(text)
	end

	return 0
end

function ix.dialogues:ComputeReadTime(text, soundDuration, sound, bInstant)
	text = self:LocValue(text)
	text = tostring(text or "")

	local minReadTime = 3.5
	local readSpeed = 9
	local len = utf8.len(text) or #text

	local baseTime = math.max(minReadTime, len / readSpeed)
	local pauseCount = select(2, text:gsub("[.!?]", "")) or 0
	local readTime = baseTime + (pauseCount * 0.45)

	local instant = bInstant or self:IsNodeInstant({sound = sound, text = text})
	local typeTime = instant and 0 or self:TypeTime(text)
	readTime = math.max(readTime, typeTime + self.LINE_TAIL)

	local length = self:SoundLength(sound, soundDuration)
	if (length > 0) then
		readTime = math.max(readTime, length + self.LINE_TAIL)
	end

	return readTime
end

ix.dialogues.REVEAL_GAP = 0.12
ix.dialogues.FACT_REVEAL = 0.5
ix.dialogues.FACT_ROW_REVEAL = 0.25

function ix.dialogues:VoiceRevealTime(voice, language)
	if (!istable(voice)) then return 0 end

	return math.max(
		self:TypeTime(self:LocValue(voice.tx or voice.text, language)),
		self:TypeTime(self:LocValue(voice.txFail, language))
	)
end

function ix.dialogues:CalculateNodeRevealTime(node, language, rolls)
	if (!istable(node)) then return 0 end

	local total = self:IsNodeInstant(node) and 0 or self:TypeTime(self:LocValue(node.text, language))

	for i, voice in ipairs(istable(node.voices) and node.voices or {}) do
		local rolled = rolls and rolls[i]

		if (!rolled or rolled.ok or self:HasVoiceFailBody(voice)) then
			total = total + self.REVEAL_GAP + self:VoiceRevealTime(voice, language)
		end
	end

	if (istable(node.fact)) then
		local rows = istable(node.fact.rows) and #node.fact.rows or 0
		total = total + self.REVEAL_GAP + self.FACT_REVEAL + (rows * self.FACT_ROW_REVEAL)
	end

	return total
end

function ix.dialogues:NodeRevealTime(node, language, session)
	if (session) then
		return ix.meta.dialogue.NodeRevealTime(session, node, language)
	end

	return self:CalculateNodeRevealTime(node, language)
end

function ix.dialogues:NodeHoldTime(node, language, session)
	if (session) then
		return ix.meta.dialogue.NodeHoldTime(session, node, language)
	end

	if (!istable(node)) then return 0 end

	return math.max(
		self:ComputeReadTime(node.text, node.soundDuration, node.sound),
		self:CalculateNodeRevealTime(node, language) + self.LINE_TAIL
	)
end

function ix.dialogues:AnswerHoldTime(text)
	return self:ComputeReadTime(text, nil, nil, true)
end

function ix.dialogues:PendingRevealTime(session, language)
	if (!session) then return 0 end

	return ix.meta.dialogue.PendingRevealTime(session, language)
end

function ix.dialogues:PlayerInDialogue(client)
	return IsValid(client) and client.ixCurrentDialogue != nil
end

function ix.dialogues:EnrichCheck(check)
	if (!istable(check)) then return end

	local skill = ix.skill and ix.skill.Get and ix.skill.Get(check.skill)
	local attr = check.attr or (skill and skill:GetAttribute()) or "fis"
	local attrData = ix.skill and ix.skill.ATTRIBUTES and ix.skill.ATTRIBUTES[attr]

	local target = tonumber(check.target) or 10
	local diff = (ix.skill and ix.skill.Difficulty) and ix.skill.Difficulty(target) or nil

	return {
		skill = check.skill,
		attr = attr,
		sk = check.sk or (skill and skill:GetName()) or (isstring(check.skill) and string.upper(check.skill)) or "",
		aur = check.aur or (skill and skill.aur) or "",
		color = check.color or (attrData and attrData.color) or "red",
		target = target,
		base = tonumber(check.base) or 0,
		assists = check.assists == true,
		diff = check.diff or (diff and diff.ru) or "",
		diffAur = check.diffAur or (diff and diff.aur) or "",
		to = istable(check.to) and check.to or {}
	}
end

function ix.dialogues:SafeHook(fn, label, ...)
	if (!isfunction(fn)) then return true, nil end

	local ok, result = pcall(fn, ...)

	if (!ok) then
		ErrorNoHalt("[ixDialogue] hook error in "..tostring(label)..": "..tostring(result).."\n")

		return false, nil
	end

	return true, result
end

function ix.dialogues:SafeCondition(fn, label, ...)
	local ok, result = self:SafeHook(fn, label, ...)
	if (!ok) then return false end

	return result != false
end

function ix.dialogues:ResolveVoiceBody(voice, bCheckOk, language)
	local body = self:LocValue(voice.tx or voice.text, language)

	if (voice.res != "both") then
		return voice.res, body
	end

	if (bCheckOk == nil) then
		return nil, body
	end

	if (bCheckOk) then
		return "pass", body
	end

	local failBody = self:LocValue(voice.txFail, language)

	return "fail", (failBody != "" and failBody) or body
end

function ix.dialogues:HasVoiceFailBody(voice)
	if (!istable(voice) or voice.res != "both") then return false end

	return self:LocValue(voice.txFail) != ""
end

function ix.dialogues:VoiceOutcome(session, voice, bHeard)
	return ix.meta.dialogue.VoiceOutcome(session, voice, bHeard)
end

ix.dialogues.VOICE_DIE = 20

function ix.dialogues:RollVoice(session, nodeID, index, voice, floorChar)
	return ix.meta.dialogue.RollVoice(session, nodeID, index, voice, floorChar)
end

function ix.dialogues:EnrichVoice(voice, floorChar, bCheckOk, language)
	if (!istable(voice)) then return end

	local req = voice.require
	if (istable(req) and floorChar) then
		if (req.skill and isfunction(floorChar.GetSkillModifier)) then
			if (floorChar:GetSkillModifier(req.skill) < (tonumber(req.level) or 0)) then
				return nil
			end
		end

		if (req.trait and isfunction(floorChar.HasTrait) and !floorChar:HasTrait(req.trait)) then
			return nil
		end

		if (req.notrait and isfunction(floorChar.HasTrait) and floorChar:HasTrait(req.notrait)) then
			return nil
		end
	end

	local skill = (voice.skill and ix.skill and ix.skill.Get) and ix.skill.Get(voice.skill)
	local attr = voice.attr or (skill and skill:GetAttribute()) or "fis"
	local attrData = ix.skill and ix.skill.ATTRIBUTES and ix.skill.ATTRIBUTES[attr]
	local res, tx = self:ResolveVoiceBody(voice, bCheckOk, language)
	local authoredAur = isstring(voice.aur) and voice.aur != ""

	return {
		sk = voice.sk or (skill and skill:GetName()) or "",
		aur = authoredAur and voice.aur or (skill and skill.aur) or "",
		authoredAur = authoredAur,
		attr = attr,
		color = voice.color or (attrData and attrData.color) or "red",
		res = res,
		tx = tx
	}
end
