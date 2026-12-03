local SURVEY = ix.meta.survey or {}
SURVEY.__index = SURVEY

function SURVEY:New(data)
	data = data or {}
	data.settings = istable(data.settings) and data.settings or {}
	data.responses = istable(data.responses) and data.responses or {}
	data.recipients = istable(data.recipients) and data.recipients or {}

	local questions = istable(data.questions) and data.questions or {}
	for i, question in ipairs(questions) do
		questions[i] = ix.meta.surveyquestion:New(question)
	end
	data.questions = questions

	return setmetatable(data, self)
end

function SURVEY:__tostring()
	return "survey["..tostring(self.id or "?").."]"
end

function SURVEY:GetID() return self.id end
function SURVEY:GetTitle() return tostring(self.title != nil and self.title or L("surveySurvey")) end
function SURVEY:GetAuthorName() return tostring(self.authorName != nil and self.authorName or "GM") end
function SURVEY:GetCreated() return tonumber(self.created) or 0 end
function SURVEY:GetClosed() return tonumber(self.closed) or 0 end
function SURVEY:IsActive() return self:GetClosed() == 0 end

function SURVEY:GetQuestions() return istable(self.questions) and self.questions or {} end
function SURVEY:GetQuestionCount() return #self:GetQuestions() end

function SURVEY:GetQuestion(id)
	for _, q in ipairs(self:GetQuestions()) do
		if (q:GetID() == id) then return q end
	end
end

function SURVEY:GetTimer()
	local t = tonumber(self.timer)
	if (t == nil) then
		t = ix.config.Get("surveyDefaultTimer", 60)
	end
	return math.max(0, t)
end

function SURVEY:GetSetting(key, default)
	local value = self.settings and self.settings[key]
	if (value != nil) then return value end
	return default
end

function SURVEY:IsAnonymous() return self:GetSetting("anon", true) and true or false end
function SURVEY:ShowsResults() return self:GetSetting("results", true) and true or false end
function SURVEY:AllowsComment() return self:GetSetting("comment", false) and true or false end
function SURVEY:IsRequired() return self:GetSetting("required", false) and true or false end

function SURVEY:GetRecipients() return istable(self.recipients) and self.recipients or {} end
function SURVEY:GetRecipientCount() return #self:GetRecipients() end

function SURVEY:IsRecipient(steamID)
	for _, id in ipairs(self:GetRecipients()) do
		if (id == steamID) then return true end
	end
	return false
end

function SURVEY:GetResponses() return istable(self.responses) and self.responses or {} end
function SURVEY:GetResponseCount() return table.Count(self:GetResponses()) end
function SURVEY:HasResponded(steamID) return self:GetResponses()[steamID] != nil end

function SURVEY:GetResults(bIncludeIdentities)
	local responses = self:GetResponses()
	local reveal = bIncludeIdentities and !self:IsAnonymous()
	local perQuestion = {}

	for _, question in ipairs(self:GetQuestions()) do
		local answers = {}
		for _, response in pairs(responses) do
			local value = response.answers and response.answers[question:GetID()]
			if (value != nil) then
				answers[#answers + 1] = {value = value, name = reveal and response.name or nil}
			end
		end
		perQuestion[#perQuestion + 1] = question:Aggregate(answers)
	end

	local results = {
		id = self.id,
		title = self:GetTitle(),
		total = self:GetResponseCount(),
		recipients = self:GetRecipientCount(),
		active = self:IsActive(),
		anonymous = self:IsAnonymous(),
		questions = perQuestion
	}

	if (reveal) then
		results.participants = {}
		for _, response in pairs(responses) do
			results.participants[#results.participants + 1] = response.name or "—"
		end
		table.sort(results.participants)
	end

	if (self:AllowsComment()) then
		results.comments = {}
		for _, response in pairs(responses) do
			if (response.comment and response.comment != "") then
				results.comments[#results.comments + 1] = {
					name = self:IsAnonymous() and L("surveyAnonymous") or (response.name or "—"),
					text = response.comment
				}
			end
		end
	end

	return results
end

local function CleanQuestions(questions)
	local out = {}
	for i, q in ipairs(questions) do
		out[i] = {id = q.id, text = q.text, type = q.type, config = q.config or {}}
	end
	return out
end

function SURVEY:GetSaveData()
	return {
		id = self.id,
		title = self.title,
		questions = CleanQuestions(self:GetQuestions()),
		settings = self.settings or {},
		timer = self.timer,
		audience = self.audience,
		author = self.author,
		authorName = self.authorName,
		tag = self.tag,
		created = self.created,
		closed = self.closed or 0,
		recipients = self.recipients or {},
		responses = self.responses or {}
	}
end

function SURVEY:GetClientPayload()
	return {
		id = self.id,
		title = self.title,
		questions = CleanQuestions(self:GetQuestions()),
		settings = self.settings or {},
		timer = self:GetTimer(),
		authorName = self.authorName,
		tag = self.tag
	}
end

function SURVEY:GetBuilderSample()
	return {
		title = self:GetTitle(),
		questions = CleanQuestions(self:GetQuestions()),
		settings = {
			anon = self:IsAnonymous(),
			results = self:ShowsResults(),
			comment = self:AllowsComment(),
			required = self:IsRequired()
		},
		timer = self:GetTimer(),
		audience = self.audience
	}
end

function SURVEY:GetSummary()
	return {
		id = self.id,
		title = self:GetTitle(),
		questions = self:GetQuestionCount(),
		authorName = self:GetAuthorName(),
		created = self:GetCreated(),
		active = self:IsActive(),
		responses = self:GetResponseCount(),
		recipients = self:GetRecipientCount()
	}
end

if (SERVER) then
	function SURVEY:GetRecipientPlayers()
		local set = {}
		for _, steamID in ipairs(self:GetRecipients()) do set[steamID] = true end

		local out = {}
		for _, client in ipairs(player.GetAll()) do
			if (IsValid(client) and set[client:SteamID64()]) then
				out[#out + 1] = client
			end
		end

		return out
	end

	function SURVEY:AddResponse(client, answers, comment)
		if (!self:IsActive()) then return false, "closed" end
		if (!IsValid(client)) then return false, "invalid" end

		local steamID = client:SteamID64()
		if (!self:IsRecipient(steamID)) then return false, "not_recipient" end
		if (self:HasResponded(steamID)) then return false, "duplicate" end

		answers = istable(answers) and answers or {}
		local validated, answered = {}, 0

		for _, question in ipairs(self:GetQuestions()) do
			local raw = answers[question:GetID()]
			if (raw != nil) then
				local clean = question:Validate(raw)
				if (clean != nil) then
					validated[question:GetID()] = clean
					answered = answered + 1
				elseif (self:IsRequired()) then
					return false, "invalid"
				end
			elseif (self:IsRequired()) then
				return false, "incomplete"
			end
		end

		if (answered == 0) then return false, "empty" end

		local entry = {answers = validated, time = os.time()}

		if (self:AllowsComment() and isstring(comment)) then
			local trimmed = string.sub(string.Trim(comment), 1, 300)
			if (trimmed != "") then
				entry.comment = trimmed
			end
		end

		if (!self:IsAnonymous()) then
			local character = client:GetCharacter()
			entry.name = character and character:GetName() or client:Nick()
			entry.steamID = steamID
		end

		self.responses = self.responses or {}
		self.responses[steamID] = entry

		return true
	end

	function SURVEY:Close()
		if (!self:IsActive()) then return false end
		self.closed = os.time()
		return true
	end
end

ix.meta.survey = SURVEY
