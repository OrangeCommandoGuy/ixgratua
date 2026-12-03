ix.cinematic = ix.cinematic or {}

ix.cinematic.subscene = ix.cinematic.subscene or {}

ix.cinematic.subscene.MAX_DEPTH = 4
ix.cinematic.subscene.CONTRIBUTES = {
	audio = true,
	particle = true,
	fade = true,
	subtitle = true
}

function ix.cinematic.subscene.Resolve(tl, load, opts)
	opts = opts or {}

	local maxDepth = opts.maxDepth or ix.cinematic.subscene.MAX_DEPTH
	local out, problems = {}, {}

	local function Walk(doc, offset, depth, path)
		out[#out + 1] = {tl = doc, offset = offset, depth = depth}

		if (depth >= maxDepth) then
			for _, track in ipairs(doc.tracks or {}) do
				if (track.kind == "subscene" and #(track.clips or {}) > 0) then
					problems[#problems + 1] = {kind = "depth", scene = doc.uniqueID, limit = maxDepth}
					break
				end
			end

			return
		end

		for _, track in ipairs(doc.tracks or {}) do
			if (track.kind != "subscene" or track.muted) then continue end

			for _, clip in ipairs(track.clips or {}) do
				local id = clip.scene

				if (!isstring(id) or id == "") then
					problems[#problems + 1] = {kind = "empty", scene = doc.uniqueID}
					continue
				end

				if (path[id]) then
					problems[#problems + 1] = {kind = "cycle", scene = id, via = doc.uniqueID}
					continue
				end

				local child = load(id)
				if (!child) then
					problems[#problems + 1] = {kind = "missing", scene = id, via = doc.uniqueID}
					continue
				end

				path[id] = true
				Walk(child, offset + (clip.t or 0), depth + 1, path)
				path[id] = nil
			end
		end
	end

	Walk(tl, 0, 0, {[tostring(tl and tl.uniqueID or "")] = true})

	return out, problems
end

function ix.cinematic.subscene.Shift(doc, offset)
	local out = {uniqueID = doc.uniqueID, tracks = {}}

	for _, track in ipairs(doc.tracks or {}) do
		if (!ix.cinematic.subscene.CONTRIBUTES[track.kind] or track.muted) then continue end

		local copy = {kind = track.kind, clips = {}}
		for _, clip in ipairs(track.clips or {}) do
			local moved = table.Copy(clip)
			moved.t = (clip.t or 0) + offset
			copy.clips[#copy.clips + 1] = moved
		end

		out.tracks[#out.tracks + 1] = copy
	end

	return out
end

function ix.cinematic.subscene.Flatten(tl, load, opts)
	local resolved, problems = ix.cinematic.subscene.Resolve(tl, load, opts)
	local docs = {}

	for i, entry in ipairs(resolved) do
		if (i == 1) then
			docs[#docs + 1] = entry.tl
		else
			local shifted = ix.cinematic.subscene.Shift(entry.tl, entry.offset)
			if (#(shifted.tracks or {}) > 0) then
				docs[#docs + 1] = shifted
			end
		end
	end

	return docs, problems
end

function ix.cinematic.subscene.Describe(problem)
	if (problem.kind == "cycle") then
		return "'"..tostring(problem.scene).."' includes itself \xE2\x80\x94 skipped."
	end

	if (problem.kind == "missing") then
		return "'"..tostring(problem.scene).."' is not in the archive \xE2\x80\x94 skipped."
	end

	if (problem.kind == "depth") then
		return "Nesting deeper than "..tostring(problem.limit).." \xE2\x80\x94 stopped."
	end

	return "A sub-scene clip has no scene picked."
end
