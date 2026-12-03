local DIALOGUE = ix.meta.dialogue

function DIALOGUE:NewFromPackage(payload)
	if (!istable(payload) or payload.uid == nil) then
		return
	end

	local dialogue = setmetatable({}, self)

	dialogue.uid = payload.uid
	dialogue.id = payload.defID or ""
	dialogue.rootEntity = isnumber(payload.rootEntity) and Entity(payload.rootEntity) or payload.rootEntity
	dialogue.initiator = isnumber(payload.initiator) and Entity(payload.initiator) or payload.initiator

	dialogue.phase = payload.phase
	dialogue.isGroup = payload.isGroup == true
	dialogue.selfRole = payload.selfRole
	dialogue.accent = payload.accent

	dialogue.participants = istable(payload.participants) and payload.participants or {}
	dialogue.observers = {}

	dialogue.history = {}
	dialogue.ctx = {
		flags = {},
		vars = istable(payload.vars) and payload.vars or {}
	}

	dialogue.closed = false
	dialogue.bClientMirror = true

	return dialogue
end

function DIALOGUE:GetDecisionRemaining()
	if (!self or !isnumber(self.decisionRemaining)) then return end

	return math.max(0, self.decisionRemaining - (CurTime() - (self.decisionSetAt or CurTime())))
end

function DIALOGUE:ApplySnapshot(snapshot)
	local definitionChanged = snapshot.defID and snapshot.defID != self.id
	local nodeChanged = snapshot.nodeID and snapshot.nodeID != self.nodeID
	local resumeDialogue = snapshot.phase and snapshot.phase != DIALOGUE.PHASE_RESOLVE

	if (definitionChanged or nodeChanged or resumeDialogue) then
		self.currentSpeaker = nil
	end

	self.id = snapshot.defID or self.id
	self.nodeID = snapshot.nodeID or self.nodeID
	self.phase = snapshot.phase or self.phase
	self.closed = snapshot.closed == true

	if (istable(snapshot.node)) then
		self.currentNode = snapshot.node
	end

	if (istable(snapshot.options)) then
		self.currentOptions = snapshot.options
	end

	if (istable(snapshot.participants)) then
		self.participants = snapshot.participants
	end

	self.selfCanVote = snapshot.selfCanVote
	self.selfVoted = snapshot.selfVoted
	self.selfLean = snapshot.selfLean
	self.votedCount = snapshot.votedCount
	self.voterCount = snapshot.voterCount

	if (isnumber(snapshot.regard)) then
		self.regard = snapshot.regard
	end

	self.floorHolder = snapshot.floorHolder
	self.leans = istable(snapshot.leans) and snapshot.leans or nil
	self.check = istable(snapshot.check) and snapshot.check or nil

	if (isnumber(snapshot.decisionRemaining)) then
		self.decisionRemaining = snapshot.decisionRemaining
		self.decisionTotal = snapshot.decisionTotal or self.decisionTotal
		self.decisionSetAt = CurTime()
	else
		self.decisionRemaining = nil
	end

	return self
end
