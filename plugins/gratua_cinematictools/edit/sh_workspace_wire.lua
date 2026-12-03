ix.cinematic.workspace = ix.cinematic.workspace or {}
ix.cinematic.workspace.wire = ix.cinematic.workspace.wire or {}

ix.cinematic.workspace.wire.CHUNK = 16 * 1024
ix.cinematic.workspace.wire.LIMIT = 512 * 1024
ix.cinematic.workspace.wire.TIMEOUT = 12
ix.cinematic.workspace.wire.INTERVAL = 0.04

local WIRE = ix.cinematic.workspace.wire

function ix.cinematic.workspace.wire.ValidToken(token)
	return isstring(token) and #token <= 64 and token:match("^%d+_%d+$") != nil
end

function ix.cinematic.workspace.wire.ValidSize(size)
	return isnumber(size) and size >= 1 and size <= WIRE.LIMIT and size == math.floor(size)
end

function ix.cinematic.workspace.wire.Receive(state, index, chunk)
	if (index != state.next or !isstring(chunk)) then return false end

	local expected = math.min(WIRE.CHUNK, state.bytes - (index - 1) * WIRE.CHUNK)
	if (expected <= 0 or #chunk != expected) then return false end

	state.parts[index] = chunk
	state.next = index + 1
	if (index * WIRE.CHUNK >= state.bytes) then
		local body = table.concat(state.parts)
		state.parts = nil
		return body
	end
end

function ix.cinematic.workspace.wire.Sender(body, send)
	local index = 1
	local count = math.ceil(#body / WIRE.CHUNK)

	return function()
		if (index > count) then return end

		local first = (index - 1) * WIRE.CHUNK + 1
		send(index, body:sub(first, first + WIRE.CHUNK - 1))
		index = index + 1
		if (index > count) then
			body = nil
			return true
		end
	end
end
