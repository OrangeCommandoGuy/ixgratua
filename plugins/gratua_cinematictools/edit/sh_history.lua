local table_Copy = table.Copy
local table_remove = table.remove
local ipairs = ipairs

ix.cinematic = ix.cinematic or {}

ix.cinematic.history = ix.cinematic.history or {}

ix.cinematic.history.LIMIT = 60

function ix.cinematic.history.New(limit)
	return {
		undo = {},
		redo = {},
		limit = limit or ix.cinematic.history.LIMIT
	}
end

function ix.cinematic.history.Snapshot(timeline, selection)
	if (!timeline) then return nil end

	return {
		data = table_Copy(timeline),
		selection = selection and table_Copy(selection) or nil
	}
end

function ix.cinematic.history.Push(stack, snapshot)
	if (!stack or !snapshot) then return false end

	stack.undo[#stack.undo + 1] = snapshot

	while (#stack.undo > (stack.limit or ix.cinematic.history.LIMIT)) do
		table_remove(stack.undo, 1)
	end

	stack.redo = {}

	return true
end

function ix.cinematic.history.CanUndo(stack) return stack != nil and #stack.undo > 0 end

function ix.cinematic.history.CanRedo(stack) return stack != nil and #stack.redo > 0 end

function ix.cinematic.history.Undo(stack, current)
	if (!ix.cinematic.history.CanUndo(stack)) then return nil end

	if (current) then
		stack.redo[#stack.redo + 1] = current
	end

	return table_remove(stack.undo)
end

function ix.cinematic.history.Redo(stack, current)
	if (!ix.cinematic.history.CanRedo(stack)) then return nil end

	if (current) then
		stack.undo[#stack.undo + 1] = current
	end

	return table_remove(stack.redo)
end

function ix.cinematic.history.Reset(stack)
	if (!stack) then return end

	stack.undo, stack.redo = {}, {}
end

function ix.cinematic.history.Depth(stack)
	if (!stack) then return 0, 0 end

	return #stack.undo, #stack.redo
end

function ix.cinematic.history.RebindSelection(timeline, selection, getTrack)
	local out = {}

	for _, entry in ipairs(selection or {}) do
		local track = entry.trackId and getTrack(timeline, entry.trackId)
		local list = track and (track.keys or track.clips)
		local item = list and list[entry.index]
		if (item) then
			out[#out + 1] = {track = track, item = item, row = entry.row}
		end
	end

	return out
end

function ix.cinematic.history.EncodeSelection(selection)
	local out = {}

	for _, entry in ipairs(selection or {}) do
		if (entry.track and entry.item) then
			local list = entry.track.keys or entry.track.clips

			for i, v in ipairs(list or {}) do
				if (v == entry.item) then
					out[#out + 1] = {trackId = entry.track.id, index = i, row = entry.row}

					break
				end
			end
		end
	end

	return out
end
