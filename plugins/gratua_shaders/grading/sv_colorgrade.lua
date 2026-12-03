local PLUGIN = PLUGIN
local TRANSPORT = ix.colorgrade.TRANSPORT
local DATA_KEY = "ixMapColorGrade"
local STAGED_KEY = DATA_KEY.."Staged"
local BACKUP_KEY = DATA_KEY.."LastGood"
local DATA_VERSION = 1
local PRIVILEGE = "Helix - Manage Shaders"
local CHUNK_BYTES = TRANSPORT.CHUNK_BYTES
local MAX_DOCUMENT_BYTES = TRANSPORT.MAX_DOCUMENT_BYTES
local MAX_CHUNKS = TRANSPORT.MAX_CHUNKS
local MAX_PENDING_BYTES = 16777216
local MAX_PENDING_DOCUMENTS = 2
local MAX_MAP_LENGTH = TRANSPORT.MAX_MAP_LENGTH
local AUTH_TIMEOUT = 10
local TRANSFER_TIMEOUT = TRANSPORT.TRANSFER_TIMEOUT
local SYNC_DELAY = TRANSPORT.SYNC_DELAY
local EDIT_DELAY = 0.5
local CLOSE_DELAY = 0.1
local TICK_INTERVAL = TRANSPORT.TICK_INTERVAL
local CHUNK_BURST = 40
local CHUNKS_PER_SECOND = 40
local owner = {}

local function ReleaseClient(clientState)
	local authorization = clientState.authorization

	if (authorization) then
		authorization.answered = true
		authorization.callback = nil
		clientState.authorization = nil
	end

	clientState.upload = nil
	clientState.pendingDocument = nil
	clientState.reservedBytes = nil
end

for _, clientState in pairs(PLUGIN.colorGradeClients or {}) do
	ReleaseClient(clientState)
end

PLUGIN.colorGradeOwner = owner
PLUGIN.colorGradeClients = PLUGIN.colorGradeClients or {}

local isInteger = ix.colorgrade.IsInteger
local isToken = ix.colorgrade.IsToken
local decodeDocument = ix.colorgrade.DecodeDocument

local function IsActor(client)
	return IsValid(client) and client:IsPlayer() and client:IsAdmin()
end

local function ClientState(client)
	local state = PLUGIN.colorGradeClients[client]

	if (!state) then
		state = {limits = {}, chunkTokens = CHUNK_BURST, chunkTime = RealTime()}
		PLUGIN.colorGradeClients[client] = state
	end

	return state
end

local function Allow(client, name, delay)
	if (!IsValid(client) or !client:IsPlayer()) then return false end

	local state = ClientState(client)
	local now = RealTime()
	local previous = state.limits[name] or 0
	state.limits[name] = math.max(previous, now + delay)

	return now >= previous
end

local function Reply(client, request, errorKey, conflict)
	if (!IsValid(client) or !istable(request) or !isToken(request.requestID)) then return end

	netstream.Start(client, "ixColorGradeResult", {
		requestID = request.requestID,
		mapName = request.mapName,
		baseRevision = request.baseRevision,
		revision = PLUGIN.colorGradeState and PLUGIN.colorGradeState.revision,
		error = errorKey,
		conflict = conflict == true
	})
end

local function Current(request)
	local state = PLUGIN.colorGradeState

	return state and state.ready and state.mapName == game.GetMap()
		and request.mapName == state.mapName and request.baseRevision == state.revision
end

local function Authorize(client, request, callback)
	if (!IsActor(client)) then
		callback(false, "gradeNoAccess")

		return
	end

	local clientState = ClientState(client)

	if (clientState.authorization) then
		callback(false, "gradeBusy")

		return
	end

	local authorization = {
		requestID = request.requestID,
		deadline = RealTime() + AUTH_TIMEOUT,
		group = client:GetUserGroup(),
		steamID = client:SteamID64(),
		mapName = game.GetMap(),
		character = client.GetCharacter and client:GetCharacter(),
		callback = callback
	}

	clientState.authorization = authorization

	local function Complete(allowed)
		if (authorization.answered) then return end

		authorization.answered = true

		local currentState = PLUGIN.colorGradeClients[client]

		if (PLUGIN.colorGradeOwner != owner or !currentState
			or currentState.authorization != authorization) then return end

		currentState.authorization = nil
		local completed = authorization.callback
		authorization.callback = nil

		if (!IsActor(client) or client:SteamID64() != authorization.steamID
			or client:GetUserGroup() != authorization.group or game.GetMap() != authorization.mapName
			or (client.GetCharacter and !rawequal(client:GetCharacter(), authorization.character))) then
			completed(false, "gradeNoAccess")

			return
		end

		if (RealTime() > authorization.deadline) then
			completed(false, "gradeTimedOut")

			return
		end

		completed(allowed == true, allowed != true and "gradeNoAccess" or nil)
	end

	if (!CAMI or !isfunction(CAMI.PlayerHasAccess)) then
		Complete(false)

		return
	end

	local success = pcall(CAMI.PlayerHasAccess, client, PRIVILEGE, Complete)

	if (!success) then
		Complete(false)
	end
end

local function ReleaseUpload(clientState, retainReservation)
	clientState.upload = nil

	if (!retainReservation) then
		clientState.reservedBytes = nil
	end
end

local function PendingBytes()
	local bytes, documents = 0, 0

	for _, clientState in pairs(PLUGIN.colorGradeClients) do
		bytes = bytes + (clientState.reservedBytes or 0)

		if (clientState.reservedBytes) then
			documents = documents + 1
		end
	end

	return bytes, documents
end

local function QueueState(client, requestID, baseRevision, syncRequestID)
	local state = PLUGIN.colorGradeState
	if (!state or !state.ready or !IsValid(client)) then return end

	local clientState = ClientState(client)
	state.transferSequence = state.transferSequence + 1

	local transfer = {
		body = state.compressed,
		rawBytes = #state.encoded,
		mapName = state.mapName,
		revision = state.revision,
		transferID = state.transferSequence,
		count = math.ceil(#state.compressed / CHUNK_BYTES),
		nextIndex = 1,
		requestID = requestID,
		baseRevision = baseRevision,
		syncRequestID = syncRequestID,
		openID = clientState.openID,
		error = state.error
	}

	if (requestID) then
		clientState.receipt = transfer
	else
		clientState.sync = transfer
	end

	if (clientState.outgoing and !clientState.outgoing.requestID) then
		clientState.outgoing = nil
	end
end

local function Broadcast(publisher, request)
	for _, client in ipairs(player.GetAll()) do
		if (client == publisher and request) then
			QueueState(client, request.requestID, request.baseRevision)
		else
			QueueState(client)
		end
	end
end

local function EnvelopeMatches(left, right)
	if (!istable(left)) then return false end

	for key in pairs(left) do
		if (key != "version" and key != "mapName" and key != "revision" and key != "document") then return false end
	end

	return left.version == right.version and left.mapName == right.mapName
		and left.revision == right.revision and left.document == right.document
end

local function ReadStored(key)
	local missing = {}
	local success, stored = pcall(ix.data.Get, key, missing, false, false, true)

	if (!success) then return nil, "gradePersistenceFailed" end

	if (rawequal(stored, missing)) then
		local path = "helix/"..Schema.folder.."/"..game.GetMap().."/"..key..".txt"
		local checked, exists = pcall(file.Exists, path, "DATA")

		if (!checked) then return nil, "gradePersistenceFailed" end
		if (exists) then
			local readable, bytes = pcall(file.Read, path, "DATA")

			if (!readable or !isstring(bytes)) then return nil, "gradePersistenceFailed" end

			local decoded, raw = pcall(util.JSONToTable, bytes)

			if (!decoded or (istable(raw) and raw[1] != nil)) then
				return nil, "gradePersistenceFailed"
			end

			return nil, "gradeInvalidStored"
		end

		return nil
	end

	if (!istable(stored) or stored.version != DATA_VERSION or stored.mapName != game.GetMap()
		or !isToken(stored.revision) or !isstring(stored.document)
		or !EnvelopeMatches(stored, stored)) then return nil, "gradeInvalidStored" end

	local document = decodeDocument(stored.document)
	if (!document) then return nil, "gradeInvalidStored" end

	return stored, nil, document
end

local function ReadCommitted()
	local stored, reason, document = ReadStored(DATA_KEY)
	if (stored) then return stored, nil, document, DATA_KEY end

	local backup, backupError, restored = ReadStored(BACKUP_KEY)
	if (backup) then return backup, reason or "gradeInvalidStored", restored, BACKUP_KEY end

	return nil, reason or backupError
end

local function WriteVerified(key, envelope)
	local success = pcall(ix.data.Set, key, envelope, false, false)
	local stored, reason = ReadStored(key)

	return success and !reason and stored and EnvelopeMatches(stored, envelope) or false
end

local function ReadCanonicalBytes()
	local path = "helix/"..Schema.folder.."/"..game.GetMap().."/"..DATA_KEY..".txt"
	local readable, bytes = pcall(file.Read, path, "DATA")

	if (!readable) then return nil, "gradePersistenceFailed" end
	if (isstring(bytes)) then return bytes end

	local checked, exists = pcall(file.Exists, path, "DATA")

	if (!checked or exists) then return nil, "gradePersistenceFailed" end
end

local function CanonicalUnchanged(expected)
	local bytes, reason = ReadCanonicalBytes()

	if (reason) then return false, reason end
	if (bytes != expected) then return false, "gradeConflict", true end

	return true
end

local function RestoreCommitted(envelope, missingBaseline, candidate)
	local canonicalBytes, canonicalError = ReadCanonicalBytes()

	if (canonicalError) then return false end

	local current, currentError = ReadStored(DATA_KEY)

	if (currentError == "gradePersistenceFailed") then return false end
	if (current and EnvelopeMatches(current, envelope)) then return true, envelope end
	if (current and !EnvelopeMatches(current, candidate)) then return false, nil, true end
	if (missingBaseline and !current and !currentError) then return true end

	local unchanged, _, conflict = CanonicalUnchanged(canonicalBytes)

	if (!unchanged) then return false, nil, conflict end

	WriteVerified(DATA_KEY, envelope)

	local stored, reason = ReadStored(DATA_KEY)
	if (stored) then return EnvelopeMatches(stored, envelope), envelope end
	if (reason) then return false end

	local backup = ReadStored(BACKUP_KEY)

	return backup and EnvelopeMatches(backup, envelope) or false, envelope
end

local function Persist(document, request)
	if (!Current(request)) then return false, "gradeConflict", true end

	local state = PLUGIN.colorGradeState
	if (state.persistenceBlocked) then return false, "gradeCommitIndeterminate" end

	local canonicalBytes, canonicalError = ReadCanonicalBytes()

	if (canonicalError) then return false, canonicalError end

	local stored, storedError, _, source = ReadCommitted()

	if (storedError == "gradePersistenceFailed" or (!stored and storedError)) then
		return false, storedError
	end

	local recoveredBaseline = !state.persisted and stored and source == BACKUP_KEY
		and stored.document == state.encoded

	if (state.persisted and (!stored or !EnvelopeMatches(stored, state.persisted))
		or (!state.persisted and stored and !recoveredBaseline)) then return false, "gradeConflict", true end

	local encoded, reason = document:Encode()
	if (!encoded) then return false, reason end

	local compressed, body = pcall(util.Compress, encoded)
	if (!compressed or !isstring(body) or #body == 0 or #body > MAX_DOCUMENT_BYTES) then
		return false, "gradeDocumentTooLarge"
	end

	local sequence = state.sequence + 1
	local revision = state.epoch..":"..sequence
	local envelope = {
		version = DATA_VERSION,
		mapName = state.mapName,
		revision = revision,
		document = encoded
	}
	local previous = stored or {
		version = DATA_VERSION,
		mapName = state.mapName,
		revision = state.revision,
		document = state.encoded
	}

	if (!WriteVerified(STAGED_KEY, envelope)) then return false, "gradePersistenceFailed" end

	local unchanged, changeError, conflict = CanonicalUnchanged(canonicalBytes)

	if (!unchanged) then return false, changeError, conflict end

	if (stored) then
		local backup = ReadStored(BACKUP_KEY)
		local verified = backup and EnvelopeMatches(backup, previous)

		if (!verified and (source == BACKUP_KEY or !WriteVerified(BACKUP_KEY, previous))) then
			return false, "gradePersistenceFailed"
		end
	end

	unchanged, changeError, conflict = CanonicalUnchanged(canonicalBytes)

	if (!unchanged) then return false, changeError, conflict end

	if (!WriteVerified(DATA_KEY, envelope)) then
		local restored, baseline, recoveryConflict = RestoreCommitted(previous, !stored, envelope)

		if (recoveryConflict) then return false, "gradeConflict", true end

		if (restored) then
			state.persisted = baseline

			return false, "gradePersistenceFailed"
		end

		state.persistenceBlocked = true
		state.error = "gradeCommitIndeterminate"

		return false, "gradeCommitIndeterminate"
	end

	state.document = document
	state.encoded = encoded
	state.compressed = body
	state.sequence = sequence
	state.revision = revision
	state.persisted = envelope
	state.error = nil

	return true
end

function PLUGIN:LoadColorGrade()
	local mapName = game.GetMap()
	local document = ix.meta.colorgrade:New({})
	local stored, errorKey, restored = ReadCommitted()

	if (restored) then
		document = restored
	end

	local encoded, encodeError = document:Encode()
	if (!encoded) then
		error(encodeError)
	end

	local compressed = util.Compress(encoded)
	if (!isstring(compressed) or #compressed == 0 or #compressed > MAX_DOCUMENT_BYTES) then
		error("gradeDocumentTooLarge")
	end

	local epoch = tostring(os.time()).."-"..util.CRC(tostring(SysTime())..mapName..tostring({}))

	self.colorGradeState = {
		ready = true,
		mapName = mapName,
		document = document,
		encoded = encoded,
		compressed = compressed,
		epoch = epoch,
		sequence = 0,
		revision = epoch..":0",
		transferSequence = 0,
		persisted = stored,
		error = errorKey
	}

	for _, clientState in pairs(self.colorGradeClients) do
		ReleaseClient(clientState)
	end

	self.colorGradeClients = {}

	Broadcast()
end

function PLUGIN:OpenColorGrade(client)
	if (!Allow(client, "open", SYNC_DELAY)) then return end

	local state = self.colorGradeState

	if (!state or !state.ready) then
		client:NotifyLocalized("gradeNotReady")

		return
	end

	local request = {mapName = state.mapName, baseRevision = state.revision}

	Authorize(client, request, function(allowed, reason)
		if (!allowed) then
			if (IsValid(client)) then
				client:NotifyLocalized(reason or "gradeNoAccess")
			end

			return
		end

		if (!Current(request)) then
			client:NotifyLocalized("gradeConflict")

			return
		end

		local clientState = ClientState(client)
		state.openSequence = (state.openSequence or 0) + 1
		clientState.openID = state.epoch..":"..state.openSequence
		QueueState(client)
	end)
end

netstream.Hook("ixColorGradeSyncRequest", function(client, payload)
	if (!Allow(client, "sync", SYNC_DELAY)) then return end
	if (!istable(payload) or payload.mapName != game.GetMap() or !isToken(payload.requestID)) then return end

	QueueState(client, nil, nil, payload.requestID)
end)

netstream.Hook("ixColorGradePublishBegin", function(client, payload)
	if (!Allow(client, "begin", EDIT_DELAY)) then return end
	if (!istable(payload) or !isToken(payload.requestID) or !isToken(payload.baseRevision)
		or !isstring(payload.mapName) or #payload.mapName > MAX_MAP_LENGTH
		or !isInteger(payload.totalBytes, 1, MAX_DOCUMENT_BYTES)
		or !isInteger(payload.rawBytes, 1, MAX_DOCUMENT_BYTES)
		or !isInteger(payload.count, 1, MAX_CHUNKS)
		or payload.count != math.ceil(payload.totalBytes / CHUNK_BYTES)) then return end

	local request = {
		requestID = payload.requestID,
		baseRevision = payload.baseRevision,
		mapName = payload.mapName,
		totalBytes = payload.totalBytes,
		rawBytes = payload.rawBytes,
		count = payload.count
	}

	if (!Current(request)) then
		Reply(client, request, "gradeConflict", true)

		return
	end

	local clientState = ClientState(client)

	if (clientState.upload or clientState.reservedBytes or clientState.receipt
		or (clientState.outgoing and clientState.outgoing.requestID)) then
		Reply(client, request, "gradeBusy")

		return
	end

	Authorize(client, request, function(allowed, reason)
		if (!allowed) then
			Reply(client, request, reason or "gradeNoAccess")

			return
		end

		if (!Current(request)) then
			Reply(client, request, "gradeConflict", true)

			return
		end

		local reservedBytes = math.max(request.totalBytes * 2, request.totalBytes + request.rawBytes)
		local pendingBytes, pendingDocuments = PendingBytes()

		if (pendingBytes + reservedBytes > MAX_PENDING_BYTES or pendingDocuments >= MAX_PENDING_DOCUMENTS) then
			Reply(client, request, "gradeBusy")

			return
		end

		request.parts = {}
		request.received = 0
		request.nextIndex = 1
		request.deadline = RealTime() + TRANSFER_TIMEOUT
		clientState.upload = request
		clientState.reservedBytes = reservedBytes

		netstream.Start(client, "ixColorGradePublishReady", {
			requestID = request.requestID,
			mapName = request.mapName,
			baseRevision = request.baseRevision
		})
	end)
end)

netstream.Hook("ixColorGradePublishChunk", function(client, payload)
	if (!IsValid(client) or !client:IsPlayer()) then return end

	local clientState = ClientState(client)
	local now = RealTime()
	clientState.chunkTokens = math.min(
		CHUNK_BURST,
		clientState.chunkTokens + math.max(0, now - clientState.chunkTime) * CHUNKS_PER_SECOND
	)
	clientState.chunkTime = now

	if (clientState.chunkTokens < 1) then return end

	clientState.chunkTokens = clientState.chunkTokens - 1

	local upload = clientState.upload

	if (!upload or !istable(payload) or payload.requestID != upload.requestID
		or payload.mapName != upload.mapName or payload.baseRevision != upload.baseRevision) then return end

	if (!IsActor(client) or now > upload.deadline or !Current(upload)) then
		ReleaseUpload(clientState)
		Reply(client, upload, "gradeConflict", true)

		return
	end

	local remaining = upload.totalBytes - upload.received
	local expected = math.min(CHUNK_BYTES, remaining)

	if (payload.index != upload.nextIndex or !isstring(payload.data) or #payload.data != expected) then
		ReleaseUpload(clientState)
		Reply(client, upload, "gradeInvalidTransfer")

		return
	end

	upload.parts[upload.nextIndex] = payload.data
	upload.received = upload.received + #payload.data
	upload.nextIndex = upload.nextIndex + 1

	if (upload.nextIndex <= upload.count) then return end

	local body = table.concat(upload.parts)
	upload.parts = nil
	ReleaseUpload(clientState, true)

	local decompressed, text = pcall(util.Decompress, body, upload.rawBytes)

	if (!decompressed or !isstring(text) or #text != upload.rawBytes) then
		clientState.reservedBytes = nil

		Reply(client, upload, "gradeInvalidTransfer")

		return
	end

	local document, reason = decodeDocument(text)

	if (!document) then
		clientState.reservedBytes = nil

		Reply(client, upload, reason or "gradeInvalidDocument")

		return
	end

	clientState.pendingDocument = document

	Authorize(client, upload, function(allowed, authorizationError)
		if (!allowed) then
			clientState.pendingDocument = nil
			clientState.reservedBytes = nil

			Reply(client, upload, authorizationError or "gradeNoAccess")

			return
		end

		local success, saveError, conflict = Persist(clientState.pendingDocument, upload)
		clientState.pendingDocument = nil
		clientState.reservedBytes = nil

		if (!success) then
			Reply(client, upload, saveError or "gradePublishFailed", conflict)

			return
		end

		Broadcast(client, upload)
	end)
end)

netstream.Hook("ixColorGradeEditorClosed", function(client, payload)
	if (!Allow(client, "close", CLOSE_DELAY) or !istable(payload)) then return end

	local clientState = ClientState(client)

	if (payload.openID == clientState.openID) then
		clientState.openID = nil
		local authorization = clientState.authorization

		if (authorization and !authorization.requestID) then
			ReleaseClient(clientState)
		end
	end

	if (!isToken(payload.requestID)) then return end

	if (clientState.upload and clientState.upload.requestID == payload.requestID) then
		ReleaseUpload(clientState)
	end

	local authorization = clientState.authorization

	if (authorization and authorization.requestID == payload.requestID) then
		ReleaseClient(clientState)
	end
end)

timer.Create("ixColorGradeTransport", TICK_INTERVAL, 0, function()
	if (PLUGIN.colorGradeOwner != owner) then return end

	local now = RealTime()

	for client, clientState in pairs(PLUGIN.colorGradeClients) do
		if (!IsValid(client)) then
			ReleaseClient(clientState)
			PLUGIN.colorGradeClients[client] = nil

			continue
		end

		local authorization = clientState.authorization

		if (authorization and now > authorization.deadline) then
			authorization.answered = true
			clientState.authorization = nil
			local completed = authorization.callback
			authorization.callback = nil

			completed(false, "gradeTimedOut")
		end

		if (clientState.upload and now > clientState.upload.deadline) then
			Reply(client, clientState.upload, "gradeTimedOut")
			ReleaseUpload(clientState)
		end

		local transfer = clientState.outgoing

		if (!transfer) then
			transfer = clientState.receipt or clientState.sync
			clientState.outgoing = transfer

			if (clientState.receipt) then
				clientState.receipt = nil
			else
				clientState.sync = nil
			end
		end

		if (!transfer) then continue end

		local index = transfer.nextIndex
		local offset = (index - 1) * CHUNK_BYTES

		netstream.Start(client, "ixColorGradeStateChunk", {
			mapName = transfer.mapName,
			revision = transfer.revision,
			transferID = transfer.transferID,
			index = index,
			count = transfer.count,
			totalBytes = #transfer.body,
			rawBytes = transfer.rawBytes,
			data = transfer.body:sub(offset + 1, offset + CHUNK_BYTES),
			requestID = transfer.requestID,
			baseRevision = transfer.baseRevision,
			syncRequestID = transfer.syncRequestID,
			openID = transfer.openID,
			error = transfer.error
		})

		transfer.nextIndex = index + 1

		if (transfer.nextIndex > transfer.count) then
			clientState.outgoing = nil
		end
	end
end)
