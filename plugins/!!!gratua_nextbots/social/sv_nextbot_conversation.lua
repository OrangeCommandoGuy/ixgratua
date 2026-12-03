ix.nbConversation = ix.nbConversation or {}
ix.nbConversation.scripts = ix.nbConversation.scripts or {}
ix.nbConversation.sessions = ix.nbConversation.sessions or {}

ix.nbConversation.holdDefault = 2.5
ix.nbConversation.timerPrefix = "ixNbConv_"

function ix.nbConversation.Register(id, script)
	script.id = id
	ix.nbConversation.scripts[id] = script
end

function ix.nbConversation.Get(id)
	return ix.nbConversation.scripts[id]
end

function ix.nbConversation.NextLine(script, index)
	local lines = script and script.lines
	if (!lines or index > #lines) then return nil, index, true end

	return lines[index], index + 1, false
end

function ix.nbConversation.ParticipantsValid(bots)
	if (!bots or #bots < 2) then return false end

	for i = 1, #bots do
		if (!IsValid(bots[i]) or bots[i]:Health() <= 0) then return false end
	end

	return true
end

function ix.nbConversation.IsBusy(bot)
	return bot.nbConvSession != nil
end

local function OthersCentroid(bots, speaker)
	local sum, n = Vector(0, 0, 0), 0

	for i = 1, #bots do
		if (bots[i] != speaker and IsValid(bots[i])) then
			sum = sum + bots[i]:GetPos()
			n = n + 1
		end
	end

	return (n > 0) and (sum / n) or nil
end

function ix.nbConversation.Finish(session)
	if (session.finished) then return end
	session.finished = true

	timer.Remove(ix.nbConversation.timerPrefix..session.id)

	for i = 1, #session.bots do
		local bot = session.bots[i]
		if (IsValid(bot)) then
			bot.nbConvSession = nil
		end
	end

	ix.nbConversation.sessions[session.id] = nil

	if (session.onFinish) then
		session.onFinish()
	end
end

function ix.nbConversation.Step(session)
	if (session.finished) then return end

	if (!ix.nbConversation.ParticipantsValid(session.bots)) then
		ix.nbConversation.Finish(session)
		return
	end

	local line, nextIndex, done = ix.nbConversation.NextLine(session.script, session.index)
	if (done) then
		ix.nbConversation.Finish(session)
		return
	end

	session.index = nextIndex

	local speaker = session.bots[line.slot or 1]
	if (IsValid(speaker)) then
		local focus = OthersCentroid(session.bots, speaker)
		if (focus and speaker.FacePos) then
			speaker:FacePos(focus)
		end

		for i = 1, #session.bots do
			local bot = session.bots[i]
			if (bot != speaker and IsValid(bot) and bot.FacePos) then
				bot:FacePos(speaker:GetPos())
			end
		end

		if (line.gesture and speaker.DoGesture) then
			speaker:DoGesture(line.gesture)
		end

		if (line.sound) then
			speaker:EmitSound(line.sound, 70, math.random(95, 105), 1, CHAN_VOICE)
		end
	end

	timer.Create(ix.nbConversation.timerPrefix..session.id, line.hold or ix.nbConversation.holdDefault, 1, function()
		ix.nbConversation.Step(session)
	end)
end

function ix.nbConversation.Start(bots, script, onFinish)
	if (isstring(script)) then
		script = ix.nbConversation.Get(script)
	end

	if (!script or !ix.nbConversation.ParticipantsValid(bots)) then
		if (onFinish) then
			onFinish()
		end

		return
	end

	ix.nbConversation.nextID = (ix.nbConversation.nextID or 0) + 1

	local session = {
		id = ix.nbConversation.nextID,
		bots = bots,
		script = script,
		index = 1,
		onFinish = onFinish
	}
	ix.nbConversation.sessions[session.id] = session

	for i = 1, #bots do
		bots[i].nbConvSession = session
	end

	ix.nbConversation.Step(session)

	return session
end

ix.nbConversation.Register("ambient_smalltalk", {
	lines = {
		{slot = 1, gesture = "gesture_wave", hold = 2.5},
		{slot = 2, gesture = "gesture_nod",  hold = 2},
		{slot = 1, hold = 2.5},
		{slot = 2, gesture = "gesture_nod",  hold = 2},
		{slot = 1, hold = 2}
	}
})
