ix.cinematic = ix.cinematic or {}

ix.cinematic.trigger = ix.cinematic.trigger or {}

function ix.cinematic.trigger.Crossings(clips, prevT, t, valid)
	local out = {}

	for _, clip in ipairs(clips or {}) do
		local start = clip.t or 0
		if (start > prevT and start <= t and (!valid or valid(clip))) then
			out[#out + 1] = clip
		end
	end

	table.sort(out, function(a, b) return (a.t or 0) < (b.t or 0) end)

	return out
end

function ix.cinematic.trigger.Live(clips, t, valid)
	local out = {}

	for _, clip in ipairs(clips or {}) do
		local start = clip.t or 0
		if (t >= start and t <= start + (clip.dur or 0) and (!valid or valid(clip))) then
			out[#out + 1] = clip
		end
	end

	return out
end

function ix.cinematic.trigger.CrossingsOfKind(tl, kind, prevT, t, valid)
	local out = {}

	for _, track in ipairs((tl and tl.tracks) or {}) do
		if (track.kind == kind and !track.muted) then
			for _, clip in ipairs(ix.cinematic.trigger.Crossings(track.clips, prevT, t, valid)) do
				out[#out + 1] = clip
			end
		end
	end

	table.sort(out, function(a, b) return (a.t or 0) < (b.t or 0) end)

	return out
end

function ix.cinematic.trigger.LiveOfKind(tl, kind, t, valid)
	local out = {}

	for _, track in ipairs((tl and tl.tracks) or {}) do
		if (track.kind == kind and !track.muted) then
			for _, clip in ipairs(ix.cinematic.trigger.Live(track.clips, t, valid)) do
				out[#out + 1] = clip
			end
		end
	end

	return out
end
