ix.subtitles = ix.subtitles or {}

ix.subtitles.entries = ix.subtitles.entries or {}
ix.subtitles.nextID = ix.subtitles.nextID or 0

function ix.subtitles.Enabled()
	if (!ix.option) then return true end
	return ix.option.Get("subtitles", true) != false
end

function ix.subtitles.ResolveText(data)
	if (isstring(data.text) and data.text != "") then return data.text end
	if (isstring(data.phrase) and data.phrase != "") then return L(data.phrase) end

	return ""
end

function ix.subtitles.Add(data)
	if (isstring(data)) then
		data = {text = data}
	end

	if (!istable(data)) then return 0 end

	if (data.phrase or data.speakerPhrase) then
		data = table.Copy(data)
		data.text = ix.subtitles.ResolveText(data)

		if (data.speakerPhrase) then
			data.speaker = L(data.speakerPhrase)
		end
	end

	local cues = ix.subtitles.Cues(data, data.sound and ix.subtitles.Analyse(data.sound) or nil)
	if (#cues == 0) then return 0 end

	local length = ix.subtitles.Duration(cues)
	if (!ix.subtitles.Enabled()) then return length end

	ix.subtitles.nextID = ix.subtitles.nextID + 1

	local start = CurTime() + math.max(0, tonumber(data.at) or 0)

	if (data.key) then
		for i = #ix.subtitles.entries, 1, -1 do
			local other = ix.subtitles.entries[i]
			if (other.source == (data.source or "generic") and other.key == data.key) then
				table.remove(ix.subtitles.entries, i)
			end
		end
	end

	ix.subtitles.entries[#ix.subtitles.entries + 1] = {
		id = ix.subtitles.nextID,
		source = data.source or "generic",
		key = data.key,
		cues = cues,
		start = start,
		finish = start + length
	}

	return length
end

function ix.subtitles.AddList(list, source)
	local finish = 0

	for _, data in ipairs(list or {}) do
		local copy = isstring(data) and {text = data} or table.Copy(data)
		copy.source = source or copy.source

		local at = math.max(0, tonumber(copy.at) or 0)
		finish = math.max(finish, at + ix.subtitles.Add(copy))
	end

	return finish
end

function ix.subtitles.Sync(source, list)
	if (!isstring(source)) then return end

	local seen = {}

	for _, data in ipairs(list or {}) do
		local key = data.key or data.text

		if (key and !seen[key]) then
			seen[key] = true

			local bLive = false
			for _, entry in ipairs(ix.subtitles.entries) do
				if (entry.source == source and entry.key == key) then
					bLive = true
					break
				end
			end

			if (!bLive) then
				local copy = table.Copy(data)
				copy.source, copy.key = source, key
				ix.subtitles.Add(copy)
			end
		end
	end

	for i = #ix.subtitles.entries, 1, -1 do
		local entry = ix.subtitles.entries[i]
		if (entry.source == source and !seen[entry.key]) then
			table.remove(ix.subtitles.entries, i)
		end
	end
end

function ix.subtitles.Clear(source)
	if (!source) then
		ix.subtitles.entries = {}
		return
	end

	for i = #ix.subtitles.entries, 1, -1 do
		if (ix.subtitles.entries[i].source == source) then
			table.remove(ix.subtitles.entries, i)
		end
	end
end

function ix.subtitles.Count()
	return #ix.subtitles.entries
end

function ix.subtitles.Visible(now, source)
	now = now or CurTime()

	local out = {}

	for i = #ix.subtitles.entries, 1, -1 do
		local entry = ix.subtitles.entries[i]

		if (now > entry.finish) then
			table.remove(ix.subtitles.entries, i)
		elseif (!source or entry.source == source) then
			local t = now - entry.start

			for _, cue in ipairs(entry.cues) do
				if (ix.subtitles.Live(cue, t)) then
					out[#out + 1] = {
						id = entry.id,
						cue = cue,
						alpha = ix.subtitles.Alpha(cue, t)
					}
				end
			end
		end
	end

	table.sort(out, function(a, b)
		if (a.id == b.id) then return (a.cue.at or 0) < (b.cue.at or 0) end

		return a.id < b.id
	end)

	return out
end

netstream.Hook("ixSubtitle", function(data)
	if (istable(data) or isstring(data)) then
		ix.subtitles.Add(data)
	end
end)

netstream.Hook("ixSubtitleClear", function(source)
	ix.subtitles.Clear(isstring(source) and source or nil)
end)
