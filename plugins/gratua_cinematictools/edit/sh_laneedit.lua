local ipairs = ipairs
local math_abs = math.abs
local math_floor = math.floor
local ix = ix
local pairs = pairs
local table_sort = table.sort
local math_min = math.min
local math_max = math.max
local math_Clamp = math.Clamp
local table_remove = table.remove
local table_Copy = table.Copy

ix.cinematic = ix.cinematic or {}

ix.cinematic.edit = ix.cinematic.edit or {}

ix.cinematic.edit.SNAP_PIXELS = 10

function ix.cinematic.edit.NewSnapState()
	return {frame = true, edge = true}
end

function ix.cinematic.edit.Tolerance(pps)
	return (pps and pps > 0) and (ix.cinematic.edit.SNAP_PIXELS / pps) or 0.05
end

function ix.cinematic.edit.Candidates(tl, opts)
	opts = opts or {}
	local out = {}

	for _, track in ipairs((tl and tl.tracks) or {}) do
		if (opts.excludeTrack == track) then continue end

		for _, key in ipairs(track.keys or {}) do
			if (key != opts.exclude) then
				out[#out + 1] = key.t or 0
			end
		end

		for _, clip in ipairs(track.clips or {}) do
			if (clip == opts.exclude) then continue end

			out[#out + 1] = clip.t or 0

			if ((clip.dur or 0) > 0) then
				out[#out + 1] = (clip.t or 0) + clip.dur
			end
		end
	end

	if (opts.playhead) then
		out[#out + 1] = opts.playhead
	end

	if (opts.duration and opts.duration > 0) then
		out[#out + 1] = opts.duration
	end

	out[#out + 1] = 0

	return out
end

function ix.cinematic.edit.SnapTime(t, candidates, tolerance, snap, fps)
	snap = snap or ix.cinematic.edit.NewSnapState()

	if (snap.edge and candidates) then
		local best, bestD

		for _, candidate in ipairs(candidates) do
			local d = math_abs(candidate - t)
			if (d <= (tolerance or 0) and (!bestD or d < bestD)) then
				best, bestD = candidate, d
			end
		end

		if (best) then return best, best end
	end

	if (snap.frame and fps and fps > 0) then
		return math_floor(t * fps + 0.5) / fps, nil
	end

	return t, nil
end

function ix.cinematic.edit.ItemsOf(track, field)
	local list = track.keys or track.clips or {}
	if (!field or !track.keys or track.channel) then return list end

	return ix.cinematic.timeline.KeysWith(list, field)
end

function ix.cinematic.edit.SharedFields(item, field)
	local out = {}

	for _, entry in ipairs(ix.cinematic.timeline.XFORM_FIELDS) do
		if (entry.key != field and item[entry.key] != nil) then
			out[#out + 1] = entry.key
		end
	end

	return out
end

function ix.cinematic.edit.SplitForField(selection)
	local touched, split = {}, 0

	for _, entry in ipairs(selection or {}) do
		local field = entry.row and entry.row.field
		local item = entry.item
		if (!field or !item or !entry.track or entry.track.channel) then continue end

		local others = ix.cinematic.edit.SharedFields(item, field)
		if (#others == 0) then continue end

		local stay = {
			t = item.t,
			tm = item.tm,
			ti = item.ti,
			to = item.to,
			ease = item.ease
		}

		for _, other in ipairs(others) do
			stay[other] = item[other]
			item[other] = nil
		end

		if (field != "pos") then
			stay.tan, stay.pathIn, stay.pathOut = item.tan, item.pathIn, item.pathOut
			item.tan, item.pathIn, item.pathOut = nil, nil, nil
		end

		local list = ix.cinematic.edit.ItemsOf(entry.track)
		list[#list + 1] = stay
		touched[entry.track] = list
		split = split + 1
	end

	for _, list in pairs(touched) do
		table_sort(list, function(a, b) return (a.t or 0) < (b.t or 0) end)
	end

	return split
end

function ix.cinematic.edit.ItemEnd(item)
	return (item.t or 0) + (item.dur or 0)
end

function ix.cinematic.edit.InRange(item, t0, t1)
	local from = item.t or 0
	local to = ix.cinematic.edit.ItemEnd(item)

	return to >= t0 and from <= t1
end

function ix.cinematic.edit.BoxSelect(rows, resolve, rowFrom, rowTo, t0, t1, previous)
	if (t0 > t1) then
		t0, t1 = t1, t0
	end

	if (rowFrom > rowTo) then
		rowFrom, rowTo = rowTo, rowFrom
	end

	local out, seen = {}, {}

	for _, entry in ipairs(previous or {}) do
		out[#out + 1] = entry
		seen[entry.item] = true
	end

	for index = rowFrom, rowTo do
		local row = rows[index]
		local track = row and resolve(row)
		if (!track) then continue end

		for _, item in ipairs(ix.cinematic.edit.ItemsOf(track)) do
			if (!seen[item] and ix.cinematic.edit.InRange(item, t0, t1)) then
				out[#out + 1] = {track = track, item = item, row = row}
				seen[item] = true
			end
		end
	end

	return out
end

function ix.cinematic.edit.Bounds(selection)
	local lo, hi

	for _, entry in ipairs(selection or {}) do
		local from = entry.item.t or 0
		local to = ix.cinematic.edit.ItemEnd(entry.item)
		lo = lo and math_min(lo, from) or from
		hi = hi and math_max(hi, to) or to
	end

	return lo, hi
end

function ix.cinematic.edit.Resort(selection)
	local touched = {}

	for _, entry in ipairs(selection or {}) do
		touched[entry.track] = true
	end

	for track in pairs(touched) do
		local list = ix.cinematic.edit.ItemsOf(track)
		table_sort(list, function(a, b) return (a.t or 0) < (b.t or 0) end)
	end
end

function ix.cinematic.edit.Move(selection, dt)
	local lo = ix.cinematic.edit.Bounds(selection)
	if (!lo) then return 0 end

	if (lo + dt < 0) then
		dt = -lo
	end

	if (dt == 0) then return 0 end

	ix.cinematic.edit.SplitForField(selection)

	for _, entry in ipairs(selection) do
		entry.item.t = (entry.item.t or 0) + dt
	end

	ix.cinematic.edit.Resort(selection)

	return dt
end

function ix.cinematic.edit.Scale(selection, anchor, factor)
	if (!factor or factor <= 0) then return false end

	for _, entry in ipairs(selection or {}) do
		local item = entry.item
		item.t = math_max(0, anchor + ((item.t or 0) - anchor) * factor)

		if (item.dur) then
			item.dur = math_max(0, item.dur * factor)
		end
	end

	ix.cinematic.edit.Resort(selection)

	return true
end

function ix.cinematic.edit.Ripple(tl, from, delta, selection)
	if (!delta or delta == 0) then return false end

	local pinned = {}

	for _, entry in ipairs(selection or {}) do
		pinned[entry.item] = true
	end

	for _, track in ipairs((tl and tl.tracks) or {}) do
		local list = ix.cinematic.edit.ItemsOf(track)

		for _, item in ipairs(list) do
			if (!pinned[item] and (item.t or 0) >= from - 1e-4) then
				item.t = math_max(0, (item.t or 0) + delta)
			end
		end

		table_sort(list, function(a, b) return (a.t or 0) < (b.t or 0) end)
	end

	return true
end

function ix.cinematic.edit.ResizeClip(clip, edge, t, bStretch)
	if (!clip) then return end

	local from = clip.t or 0
	local to = from + (clip.dur or 0)

	if (edge == "left") then
		local nt = math_Clamp(t, 0, to)
		if (bStretch and (clip.dur or 0) > 0) then
			clip.timeScale = ((to - nt) / clip.dur) * (clip.timeScale or 1)
		end

		clip.t = nt
		clip.dur = to - nt
	else
		local nd = math_max(0, t - from)
		if (bStretch and (clip.dur or 0) > 0) then
			clip.timeScale = (nd / clip.dur) * (clip.timeScale or 1)
		end

		clip.dur = nd
	end

	return clip
end

function ix.cinematic.edit.Delete(selection)
	local removed = 0
	local touched, counted = {}, {}

	for _, entry in ipairs(selection or {}) do
		local field = entry.row and entry.row.field
		if (field and entry.item and entry.item[field] != nil and entry.track
			and !entry.track.channel) then
			entry.item[field] = nil
			if (field == "pos") then
				entry.item.tan, entry.item.pathIn, entry.item.pathOut = nil, nil, nil
			end

			removed = removed + 1
			counted[entry.item] = true

			if (#ix.cinematic.edit.SharedFields(entry.item, field) > 0
				or entry.item.v != nil) then continue end
		end

		touched[entry.track] = touched[entry.track] or {}
		touched[entry.track][entry.item] = true
	end

	for track, set in pairs(touched) do
		local list = ix.cinematic.edit.ItemsOf(track)

		for i = #list, 1, -1 do
			if (set[ list[i] ]) then
				if (!counted[ list[i] ]) then
					removed = removed + 1
				end

				table_remove(list, i)
			end
		end
	end

	return removed
end

function ix.cinematic.edit.Duplicate(selection, offset)
	local out = {}
	local touched = {}

	for _, entry in ipairs(selection or {}) do
		local copy = table_Copy(entry.item)
		copy.t = math_max(0, (entry.item.t or 0) + (offset or 0))

		local list = ix.cinematic.edit.ItemsOf(entry.track)
		list[#list + 1] = copy
		touched[entry.track] = list
		out[#out + 1] = {track = entry.track, item = copy, row = entry.row}
	end

	for _, list in pairs(touched) do
		table_sort(list, function(a, b) return (a.t or 0) < (b.t or 0) end)
	end

	return out
end

function ix.cinematic.edit.NudgeStep(fps, bCoarse)
	local step = 1 / ((fps and fps > 0) and fps or 30)

	return bCoarse and step * 5 or step
end
