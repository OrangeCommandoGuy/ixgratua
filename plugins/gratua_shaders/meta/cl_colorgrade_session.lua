local SESSION = ix.meta.colorgradeSession or {}
SESSION.__index = SESSION

local MAX_HISTORY = 32
local REQUEST_TIMEOUT = 90

local function Snapshot(document)
	return document:Clone()
end

local function SameSmall(left, right)
	if (type(left) != type(right)) then return false end
	if (!istable(left)) then return left == right end
	if (getmetatable(left) == ix.meta.colorgrade and getmetatable(right) == ix.meta.colorgrade
		and left:GetLUTIdentity() != right:GetLUTIdentity()) then return false end

	for key, value in pairs(left) do
		if (!SameSmall(value, right[key])) then
			return false
		end
	end

	for key in pairs(right) do
		if (left[key] == nil) then return false end
	end

	return true
end

function SESSION:New(document, mapName, revision, openID)
	local cloned, reason = document:Clone()
	if (!cloned) then return nil, reason end

	ix.colorgrade.sessionSequence = (ix.colorgrade.sessionSequence or 0) + 1

	local session = setmetatable({}, self)
	session.id = tostring(ix.colorgrade.sessionSequence)
	session.document = cloned
	session.mapName = mapName
	session.baseRevision = revision
	session.openID = openID
	session.preview = true
	session.compare = "graded"
	session.split = 0.5
	session.freeze = false
	session.generation = 0
	session.requestSequence = 0
	session.conflict = false
	session.closed = false
	session.undo = {}
	session.redo = {}
	session.baseline = Snapshot(cloned)
	session.committed = Snapshot(cloned)

	return session
end

function SESSION:GetDocument()
	return self.document
end

function SESSION:NotifyChanged()
	if (!isfunction(self.OnChanged)) then return end

	local success, reason = pcall(self.OnChanged, self)

	if (!success) then
		ErrorNoHalt("[ix.colorgrade] "..tostring(reason).."\n")
	end
end

function SESSION:Changed(commit)
	self.generation = self.generation + 1
	self.error = nil

	if (commit != false) then
		self:Commit()
	end

	self:NotifyChanged()

	return true
end

function SESSION:Commit()
	if (self.closed) then return false end
	if (SameSmall(self.document, self.committed)) then return false end

	local current = Snapshot(self.document)

	self.undo[#self.undo + 1] = self.committed

	if (#self.undo > MAX_HISTORY) then
		table.remove(self.undo, 1)
	end

	self.committed = current
	self.redo = {}

	return true
end

function SESSION:Restore(snapshot)
	self.document = snapshot:Clone()
	self.generation = self.generation + 1
	self.error = nil
	self.committed = Snapshot(self.document)

	self:NotifyChanged()
end

function SESSION:SetParameter(key, value, commit)
	if (self.closed) then return false end

	local previous = self.document.params[key]
	if (!self.document:SetParameter(key, value)) then return false end
	if (previous == self.document.params[key]) then return false end

	self.document.enabled = true

	return self:Changed(commit)
end

function SESSION:ReplaceDocument(document)
	if (self.closed or getmetatable(document) != ix.meta.colorgrade) then return false, "gradeInvalidDocument" end

	local replacement, reason = document:Clone()

	if (!replacement) then return false, reason end
	if (SameSmall(self.document, replacement)) then return true end

	self.document = replacement

	return self:Changed()
end

function SESSION:SetCurve(channel, points, commit)
	if (self.closed) then return false end

	local previous = self.document.curves[channel]
	if (!self.document:SetCurve(channel, points)) then return false end
	if (SameSmall(previous, self.document.curves[channel])) then return false end

	self.document.enabled = true

	return self:Changed(commit)
end

function SESSION:SetMixer(index, values, commit)
	if (self.closed) then return false end

	local previous = self.document.mixer[index]
	if (!self.document:SetMixer(index, values)) then return false end
	if (SameSmall(previous, self.document.mixer[index])) then return false end

	self.document.enabled = true

	return self:Changed(commit)
end

function SESSION:SetEnabled(enabled)
	if (self.closed or !isbool(enabled) or self.document.enabled == enabled) then return false end

	self.document.enabled = enabled

	return self:Changed()
end

function SESSION:SetName(name)
	if (self.closed) then return false end

	local previous = self.document.name
	local accepted, reason = self.document:SetName(name)

	if (!accepted) then return false, reason end
	if (previous == self.document.name) then return false end

	return self:Changed()
end

function SESSION:SetLUT(text)
	if (self.closed) then return false end

	local success, reason = self.document:SetLUT(text)

	if (!success) then
		self.error = reason

		self:NotifyChanged()

		return false, reason
	end

	self.document.enabled = true

	return self:Changed()
end

function SESSION:ClearLUT()
	if (self.closed or !self.document:HasLUT()) then return false end

	self.document:ClearLUT()

	self.document.enabled = true

	return self:Changed()
end

function SESSION:ApplyPreset(id)
	if (self.closed) then return false end

	local document, reason = ix.colorgrade.Preset(id)

	if (!document) then
		self.error = reason or "gradeInvalidDocument"

		self:NotifyChanged()

		return false
	end

	self.document = document

	return self:Changed()
end

function SESSION:Reset(group)
	if (self.closed) then return false end

	local defaults = ix.meta.colorgrade:New({})
	if (!defaults) then return false end

	if (group == nil) then
		self.document = defaults
	elseif (group == "curves") then
		self.document.curves = defaults.curves
	elseif (group == "mixer") then
		self.document.mixer = defaults.mixer
	elseif (group == "lut") then
		self.document:ClearLUT()
	else
		local found = false

		for _, definition in ipairs(ix.colorgrade.PARAMETERS) do
			if (definition.group == group) then
				self.document.params[definition.key] = defaults.params[definition.key]
				found = true
			end
		end

		if (!found) then return false end
	end

	return self:Changed()
end

function SESSION:CanUndo()
	return !self.closed and (#self.undo > 0 or !SameSmall(self.document, self.committed))
end

function SESSION:CanRedo()
	return !self.closed and #self.redo > 0
end

function SESSION:Undo()
	if (self.closed) then return false end

	self:Commit()

	local previous = table.remove(self.undo)
	if (!previous) then return false end

	self.redo[#self.redo + 1] = self.committed
	self:Restore(previous)

	return true
end

function SESSION:Redo()
	if (!self:CanRedo()) then return false end
	if (!SameSmall(self.document, self.committed)) then
		self:Commit()

		return false
	end

	local following = table.remove(self.redo)
	self.undo[#self.undo + 1] = self.committed
	self:Restore(following)

	return true
end

function SESSION:IsDirty()
	return !SameSmall(self.document, self.baseline)
end

function SESSION:ObservePublished(document, mapName, revision)
	if (self.closed or self.mapName != mapName) then return end
	if (self.baseRevision == revision) then return end

	if (self.pending or self:IsDirty()) then
		self.conflict = true
	else
		self.document = document:Clone()
		self.baseRevision = revision
		self.baseline = Snapshot(self.document)
		self.committed = Snapshot(self.document)
		self.undo = {}
		self.redo = {}
		self.generation = self.generation + 1
		self.conflict = false
	end

	self:NotifyChanged()
end

function SESSION:Publish()
	if (self.closed or self.pending) then return false end

	self:Commit()
	self.requestSequence = self.requestSequence + 1

	local pending = {
		requestID = self.id..":"..self.requestSequence,
		mapName = self.mapName,
		baseRevision = self.baseRevision,
		generation = self.generation,
		snapshot = Snapshot(self.document),
		deadline = RealTime() + REQUEST_TIMEOUT
	}

	self.pending = pending
	self.error = nil

	local success, reason = ix.colorgrade.BeginPublish(self, pending)

	if (!success) then
		self.pending = nil
		self.error = reason or "gradeInvalidDocument"
	end

	self:NotifyChanged()

	return success == true
end

function SESSION:ConfirmPublish(payload, document)
	local pending = self.pending

	if (self.closed or !pending or payload.requestID != pending.requestID
		or payload.mapName != pending.mapName or payload.baseRevision != pending.baseRevision) then return false end

	if (RealTime() > pending.deadline) then
		self:ExpirePending()

		return false
	end

	if (document and payload.revision == pending.baseRevision) then return false end

	self.pending = nil

	if (!document) then
		self.error = payload.error or "gradePublishFailed"
		self.conflict = payload.conflict == true or self.conflict
	elseif (ix.colorgrade.mapName != payload.mapName or ix.colorgrade.revision != payload.revision) then
		self.error = "gradeConflict"
		self.conflict = true
	else
		self.baseRevision = payload.revision

		if (self.generation == pending.generation) then
			self.document = document:Clone()
			self.committed = Snapshot(self.document)
			self.baseline = Snapshot(self.document)
			self.undo = {}
			self.redo = {}
		else
			self.baseline = pending.snapshot
		end

		self.error = nil
		self.conflict = ix.colorgrade.revision != payload.revision
	end

	self:NotifyChanged()

	return true
end

function SESSION:ExpirePending()
	local pending = self.pending
	if (!pending or RealTime() <= pending.deadline) then return end

	ix.colorgrade.CancelPublish(self, pending)
	self.pending = nil
	self.error = "gradeTimedOut"

	self:NotifyChanged()
end

function SESSION:Revert()
	if (self.closed or self.pending or self.mapName != ix.colorgrade.mapName) then return false end
	if (!ix.colorgrade.published) then return false end

	self.document = ix.colorgrade.published:Clone()
	self.baseRevision = ix.colorgrade.revision
	self.baseline = Snapshot(self.document)
	self.committed = Snapshot(self.document)
	self.undo = {}
	self.redo = {}
	self.error = nil
	self.conflict = false
	self.generation = self.generation + 1

	self:NotifyChanged()

	return true
end

function SESSION:Close()
	if (self.closed) then return end

	self.closed = true

	if (self.pending) then
		ix.colorgrade.CancelPublish(self, self.pending)
		self.pending = nil
	end

	if (ix.colorgrade.session == self) then
		ix.colorgrade.session = nil
	end

	ix.colorgrade.CloseEditorSession(self)
	self:NotifyChanged()
end

ix.meta.colorgradeSession = SESSION
