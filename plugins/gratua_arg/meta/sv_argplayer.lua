local ANSWER_CHECK_DELAY = 1.5

local ARGPLAYER = ix.meta.argPlayer or {}
ARGPLAYER.__index = ARGPLAYER
ix.meta.argPlayer = ARGPLAYER
ix.arg.revision = ix.arg.revision or 0

function ARGPLAYER:New(preview)
	local instance = setmetatable({}, self)
	instance:Enter("intro")
	if (preview) then instance.previewID = instance.token end

	return instance
end

function ARGPLAYER:Enter(phase, duration, step, reason, at)
	ix.arg.revision = ix.arg.revision + 1
	self.token = ix.arg.revision
	self.phase = phase
	self.at = at or CurTime()
	self.deadline = duration and (self.at + duration) or nil
	self.answerCorrect = nil
	self.answerReplyTo = nil
	self.step = step
	self.reason = reason
	self.ready = false
end

function ARGPLAYER:Begin()
	local duration = ix.arg.BOOT_LEAD + #ix.arg.bootLines * ix.arg.BOOT_INTERVAL + ix.arg.BOOT_TAIL
	self:Enter("boot", duration)
	self.bootAt = self.at
	self.transcript = {}
end

function ARGPLAYER:RememberPrompt(key)
	local transcript = self.transcript or {}
	if (#transcript >= ix.arg.LOG_LIMIT) then table.remove(transcript, 1) end

	transcript[#transcript + 1] = {
		key = key,
		at = self.at
	}
	self.transcript = transcript
end

function ARGPLAYER:ShowQuestion(step)
	local prompt, voice, canAnswer = ix.arg.GetPrompt(step)

	if (!voice) then
		self:Enter("ending", ix.arg.ENDING_DURATION)
		return
	end

	local duration = !canAnswer and ix.arg.GetNarrationDelay(voice) or nil

	self:Enter("quiz", duration, step)
	self:RememberPrompt(prompt)
end

function ARGPLAYER:SyncPassedRun(began, now)
	local exitAt = began + ix.arg.ENDING_DURATION
	if (now < exitAt) then
		self:Enter("ending", ix.arg.ENDING_DURATION, nil, nil, began)
	elseif (now < exitAt + ix.arg.EXIT_DURATION) then
		self:Enter("exit", ix.arg.EXIT_DURATION, nil, nil, exitAt)
	else
		self:Enter("lobby")
	end
end

function ARGPLAYER:Advance(now)
	if (!self.deadline or now < self.deadline) then return end

	local answeredToken = self.answerCorrect != nil and self.token or nil

	if (self.phase == "ending") then
		self:SyncPassedRun(self.at, now)
	elseif (self.phase == "exit") then
		self:Enter("lobby")
	elseif (self.answerCorrect == false) then
		self:ShowQuestion(1)
	else
		self:ShowQuestion((self.step or 0) + 1)
	end

	self.answerReplyTo = answeredToken

	return true
end

function ARGPLAYER:QueueAnswer(value)
	if (self.phase != "quiz" or self.deadline) then return end

	local correct = ix.arg.CheckAnswer(self.step, value)
	if (correct == nil) then return end

	self.answerCorrect = correct
	self.deadline = CurTime() + ANSWER_CHECK_DELAY
end

function ARGPLAYER:HandleAction(action, value)
	if (action == "begin" and self.phase == "intro") then
		self:Begin()
		return true
	end

	if (action == "ready" and self.phase == "lobby" and type(value) == "boolean" and self.ready != value) then
		self:Enter("lobby")
		self.ready = value
		return true
	end
end

function ARGPLAYER:Snapshot(includeReply)
	local prompt, voice, canAnswer = ix.arg.GetPrompt(self.step)

	return {
		phase = self.phase,
		token = self.token,
		at = self.at,
		step = self.step,
		total = ix.arg.GetQuestionCount(),
		prompt = prompt,
		voice = voice,
		canAnswer = canAnswer,
		reason = self.reason,
		answerReplyTo = includeReply and self.answerReplyTo or nil,
		isReady = self.ready
	}
end
