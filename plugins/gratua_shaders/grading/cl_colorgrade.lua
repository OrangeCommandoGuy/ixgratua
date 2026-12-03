ix.colorgrade = ix.colorgrade or {}

local TRANSPORT = ix.colorgrade.TRANSPORT
local CHUNK_BYTES = TRANSPORT.CHUNK_BYTES
local MAX_DOCUMENT_BYTES = TRANSPORT.MAX_DOCUMENT_BYTES
local MAX_CHUNKS = TRANSPORT.MAX_CHUNKS
local TRANSFER_TIMEOUT = TRANSPORT.TRANSFER_TIMEOUT
local SYNC_TIMEOUT = 4
local SYNC_DELAY = TRANSPORT.SYNC_DELAY
local MAX_SYNC_ATTEMPTS = 4
local MAX_PROTOCOL_INTEGER = 2147483647
local TICK_INTERVAL = TRANSPORT.TICK_INTERVAL
local isInteger = ix.colorgrade.IsInteger
local isToken = ix.colorgrade.IsToken
local decodeDocument = ix.colorgrade.DecodeDocument

ix.colorgrade.syncSequence = ix.colorgrade.syncSequence or 0

local function RevisionParts(revision)
	if (!isToken(revision)) then return end

	local epoch, sequence = revision:match("^([%w%-]+):(%d+)$")
	sequence = tonumber(sequence)

	if (!epoch or !isInteger(sequence, 0, MAX_PROTOCOL_INTEGER)) then return end

	return epoch, sequence
end

function ix.colorgrade.RequestSync()
	local now = RealTime()
	if ((ix.colorgrade.nextSync or 0) > now) then return false end

	ix.colorgrade.nextSync = now + SYNC_DELAY
	ix.colorgrade.syncSequence = ix.colorgrade.syncSequence + 1

	local requestID = "sync:"..ix.colorgrade.syncSequence
	ix.colorgrade.syncPending = {
		requestID = requestID,
		mapName = game.GetMap(),
		deadline = now + SYNC_TIMEOUT,
		attempts = (ix.colorgrade.syncAttempts or 0) + 1
	}
	ix.colorgrade.syncAttempts = ix.colorgrade.syncPending.attempts

	netstream.Start("ixColorGradeSyncRequest", {
		mapName = game.GetMap(),
		requestID = requestID
	})

	return true
end

function ix.colorgrade.OpenEditor(payload)
	if (!istable(payload) or payload.mapName != game.GetMap() or !isToken(payload.openID)) then return end

	local session = ix.colorgrade.session

	if (session and (session.closed or session.mapName != payload.mapName)) then
		session:Close()
		session = nil
	end

	if (!session) then
		local document = payload.document or ix.colorgrade.published
		if (!document) then return end

		session = ix.meta.colorgradeSession:New(document, payload.mapName, payload.revision, payload.openID)
		if (!session) then return end

		ix.colorgrade.session = session
	else
		session.openID = payload.openID
	end

	ix.gui = ix.gui or {}

	local panel = ix.gui.colorGradeEditor

	if (!IsValid(panel)) then
		panel = vgui.Create("ixColorGradeEditor")
		ix.gui.colorGradeEditor = panel
	end

	if (IsValid(panel)) then
		panel:SetSession(session)

		if (panel.MakePopup) then
			panel:MakePopup()
		end
	end

	return panel
end

local function AcceptPublished(document, payload)
	if (payload.mapName != game.GetMap()) then return false end

	local epoch, sequence = RevisionParts(payload.revision)
	if (!epoch) then return false end

	local previousEpoch, previousSequence = RevisionParts(ix.colorgrade.revision)
	local request = ix.colorgrade.syncPending
	local requested = request and request.mapName == payload.mapName
		and request.requestID == payload.syncRequestID

	if (ix.colorgrade.mapName == payload.mapName and previousEpoch) then
		if (previousEpoch == epoch and sequence < previousSequence) then return false end

		if (previousEpoch != epoch and !requested) then
			ix.colorgrade.RequestSync()

			return false
		end
	end

	ix.colorgrade.published = document
	ix.colorgrade.revision = payload.revision
	ix.colorgrade.mapName = payload.mapName
	ix.colorgrade.statusError = payload.error

	if (requested) then
		ix.colorgrade.syncPending = nil
		ix.colorgrade.syncAttempts = 0
	end

	local session = ix.colorgrade.session

	if (session) then
		session:ObservePublished(document, payload.mapName, payload.revision)
	end

	return true
end

function ix.colorgrade.BeginPublish(session, pending)
	if (session != ix.colorgrade.session or session.closed or pending.mapName != game.GetMap()) then
		return false, "gradeConflict"
	end

	local encoded, encodeError = pending.snapshot:Encode()
	if (!encoded) then return false, encodeError end

	local compressed, body = pcall(util.Compress, encoded)
	if (!compressed or !isstring(body) or #body == 0 or #body > MAX_DOCUMENT_BYTES) then
		return false, "gradeDocumentTooLarge"
	end

	local transfer = {
		requestID = pending.requestID,
		mapName = pending.mapName,
		baseRevision = pending.baseRevision,
		body = body,
		rawBytes = #encoded,
		count = math.ceil(#body / CHUNK_BYTES),
		nextIndex = 1,
		ready = false,
		session = session
	}

	ix.colorgrade.upload = transfer

	netstream.Start("ixColorGradePublishBegin", {
		requestID = transfer.requestID,
		mapName = transfer.mapName,
		baseRevision = transfer.baseRevision,
		totalBytes = #body,
		rawBytes = transfer.rawBytes,
		count = transfer.count
	})

	return true
end

function ix.colorgrade.CancelPublish(session, pending)
	local upload = ix.colorgrade.upload

	if (upload and upload.session == session and upload.requestID == pending.requestID) then
		ix.colorgrade.upload = nil
	end

	netstream.Start("ixColorGradeEditorClosed", {
		openID = session.openID,
		requestID = pending.requestID
	})
end

function ix.colorgrade.CloseEditorSession(session)
	netstream.Start("ixColorGradeEditorClosed", {openID = session.openID})
end

netstream.Hook("ixColorGradePublishReady", function(payload)
	local upload = ix.colorgrade.upload
	local session = ix.colorgrade.session

	if (!istable(payload) or !upload or !session or upload.session != session
		or !session.pending or payload.requestID != upload.requestID
		or payload.mapName != upload.mapName or payload.baseRevision != upload.baseRevision) then return end

	upload.ready = true
end)

netstream.Hook("ixColorGradeResult", function(payload)
	if (!istable(payload) or !isToken(payload.requestID) or payload.mapName != game.GetMap()) then return end

	local session = ix.colorgrade.session
	if (!session) then return end

	local consumed = session:ConfirmPublish(payload)

	if (consumed) then
		local upload = ix.colorgrade.upload

		if (upload and upload.requestID == payload.requestID) then
			ix.colorgrade.upload = nil
		end

		if (payload.conflict) then
			ix.colorgrade.RequestSync()
		end
	end
end)

netstream.Hook("ixColorGradeStateChunk", function(payload)
	if (!istable(payload) or payload.mapName != game.GetMap() or !RevisionParts(payload.revision)
		or !isInteger(payload.transferID, 1, MAX_PROTOCOL_INTEGER)
		or !isInteger(payload.totalBytes, 1, MAX_DOCUMENT_BYTES)
		or !isInteger(payload.rawBytes, 1, MAX_DOCUMENT_BYTES)
		or !isInteger(payload.count, 1, MAX_CHUNKS)
		or payload.count != math.ceil(payload.totalBytes / CHUNK_BYTES)
		or !isInteger(payload.index, 1, payload.count) or !isstring(payload.data)
		or #payload.data != math.min(CHUNK_BYTES, payload.totalBytes - (payload.index - 1) * CHUNK_BYTES)
		or (payload.requestID != nil and !isToken(payload.requestID))
		or (payload.baseRevision != nil and !isToken(payload.baseRevision))
		or (payload.openID != nil and !isToken(payload.openID))
		or (payload.syncRequestID != nil and !isToken(payload.syncRequestID))) then return end

	local transfer = ix.colorgrade.download

	if (payload.index == 1) then
		local epoch = RevisionParts(payload.revision)
		local currentEpoch = RevisionParts(ix.colorgrade.revision)
		local pendingSync = ix.colorgrade.syncPending
		local requested = pendingSync and pendingSync.mapName == payload.mapName
			and pendingSync.requestID == payload.syncRequestID

		if (ix.colorgrade.mapName == payload.mapName and currentEpoch and currentEpoch != epoch
			and !requested) then
			ix.colorgrade.RequestSync()

			return
		end

		if (ix.colorgrade.lastTransferEpoch == epoch
			and payload.transferID <= (ix.colorgrade.lastTransferID or 0)) then return end

		ix.colorgrade.lastTransferEpoch = epoch
		ix.colorgrade.lastTransferID = payload.transferID
		transfer = {
			mapName = payload.mapName,
			revision = payload.revision,
			transferID = payload.transferID,
			totalBytes = payload.totalBytes,
			rawBytes = payload.rawBytes,
			count = payload.count,
			nextIndex = 1,
			parts = {},
			deadline = RealTime() + TRANSFER_TIMEOUT,
			requestID = payload.requestID,
			baseRevision = payload.baseRevision,
			syncRequestID = payload.syncRequestID,
			openID = payload.openID,
			error = payload.error
		}
		ix.colorgrade.download = transfer
	end

	if (!transfer or payload.transferID != transfer.transferID or payload.revision != transfer.revision
		or payload.mapName != transfer.mapName or payload.count != transfer.count
		or payload.totalBytes != transfer.totalBytes or payload.rawBytes != transfer.rawBytes
		or payload.requestID != transfer.requestID or payload.baseRevision != transfer.baseRevision
		or payload.openID != transfer.openID or payload.syncRequestID != transfer.syncRequestID
		or payload.index != transfer.nextIndex or RealTime() > transfer.deadline) then return end

	transfer.parts[transfer.nextIndex] = payload.data
	transfer.nextIndex = transfer.nextIndex + 1

	if (transfer.nextIndex <= transfer.count) then return end

	ix.colorgrade.download = nil

	local success, text = pcall(util.Decompress, table.concat(transfer.parts), transfer.rawBytes)

	if (!success or !isstring(text) or #text != transfer.rawBytes) then
		ix.colorgrade.statusError = "gradeInvalidTransfer"

		return
	end

	local document, reason = decodeDocument(text)

	if (!document) then
		ix.colorgrade.statusError = reason or "gradeInvalidDocument"

		return
	end

	local accepted = AcceptPublished(document, transfer)
	local session = ix.colorgrade.session

	if (transfer.requestID and session) then
		session:ConfirmPublish(transfer, document)
	end

	local openEpoch, openSequence = RevisionParts(transfer.openID)
	local previousOpenEpoch, previousOpenSequence = RevisionParts(ix.colorgrade.lastOpenID)

	if (accepted and openEpoch and (openEpoch != previousOpenEpoch or openSequence > previousOpenSequence)) then
		ix.colorgrade.lastOpenID = transfer.openID
		ix.colorgrade.OpenEditor({
			mapName = transfer.mapName,
			revision = transfer.revision,
			openID = transfer.openID,
			document = document
		})
	end
end)

timer.Create("ixColorGradeClientTransport", TICK_INTERVAL, 0, function()
	local session = ix.colorgrade.session

	if (session and !session.closed) then
		session:ExpirePending()

		if (session.mapName != game.GetMap()) then
			session:Close()
		end
	end

	local upload = ix.colorgrade.upload

	if (upload and (!session or session.closed or !session.pending
		or upload.requestID != session.pending.requestID or upload.session != session)) then
		ix.colorgrade.upload = nil
		upload = nil
	end

	if (upload and upload.ready) then
		local index = upload.nextIndex
		local offset = (index - 1) * CHUNK_BYTES

		netstream.Start("ixColorGradePublishChunk", {
			requestID = upload.requestID,
			mapName = upload.mapName,
			baseRevision = upload.baseRevision,
			index = index,
			data = upload.body:sub(offset + 1, offset + CHUNK_BYTES)
		})

		upload.nextIndex = index + 1

		if (upload.nextIndex > upload.count) then
			ix.colorgrade.upload = nil
		end
	end

	local now = RealTime()
	local download = ix.colorgrade.download

	if (download and now > download.deadline) then
		ix.colorgrade.download = nil
		ix.colorgrade.statusError = "gradeTimedOut"

		ix.colorgrade.RequestSync()
	end

	local pending = ix.colorgrade.syncPending

	if (pending and now > pending.deadline and !ix.colorgrade.download) then
		ix.colorgrade.syncPending = nil

		if ((ix.colorgrade.syncAttempts or 0) < MAX_SYNC_ATTEMPTS) then
			ix.colorgrade.RequestSync()
		end
	end
end)
