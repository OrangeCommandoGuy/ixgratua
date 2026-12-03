ix.subtitles = ix.subtitles or {}

ix.subtitles.MIN_READ = 1.6
ix.subtitles.MAX_READ = 10
ix.subtitles.READ_CPS = 15
ix.subtitles.PAUSE_PER_STOP = 0.26
ix.subtitles.LEAD = 0.05

ix.subtitles.TAIL = 1.6
ix.subtitles.LINGER = 1.1
ix.subtitles.MIN_HOLD = 1.5

ix.subtitles.FADE_IN = 0.14
ix.subtitles.FADE_OUT = 0.3

function ix.subtitles.ReadTime(text)
	local plain = ix.subtitles.Strip(text)
	local glyphs = ix.subtitles.GlyphCount(plain)
	local stops = select(2, plain:gsub("[%.%!%?]", "")) or 0
	local readingTime = glyphs / ix.subtitles.READ_CPS
	local pauseTime = stops * ix.subtitles.PAUSE_PER_STOP

	return math.Clamp(readingTime + pauseTime, ix.subtitles.MIN_READ, ix.subtitles.MAX_READ)
end

function ix.subtitles.Sentences(text)
	text = tostring(text or "")

	local out, buf = {}, {}
	local i, n = 1, #text

	while (i <= n) do
		local ch = text:sub(i, i)
		buf[#buf + 1] = ch

		if (ch == "." or ch == "!" or ch == "?") then
			local run = text:match("^[%.%!%?]+", i) or ch
			if (#run > 1) then
				buf[#buf] = run
				i = i + #run
			else
				i = i + 1
			end

			local rest = text:sub(i)
			local bEllipsis = #run > 1 and run:sub(1, 1) == "."

			if (!bEllipsis and (rest == "" or rest:match("^%s"))) then
				out[#out + 1] = string.Trim(table.concat(buf))
				buf = {}
			end
		else
			i = i + 1
		end
	end

	local tail = string.Trim(table.concat(buf))
	if (tail != "") then
		out[#out + 1] = tail
	end

	if (#out == 0) then
		out[1] = string.Trim(text)
	end

	return out
end

ix.subtitles.MIN_BLOCK = 12

function ix.subtitles.MergeShort(blocks, minimum)
	minimum = minimum or ix.subtitles.MIN_BLOCK
	if (#blocks < 2) then return blocks end

	local out = {}

	for i = 1, #blocks do
		if (#out > 0 and ix.subtitles.GlyphCount(ix.subtitles.Strip(out[#out])) < minimum) then
			out[#out] = out[#out].." "..blocks[i]
		else
			out[#out + 1] = blocks[i]
		end
	end

	if (#out > 1 and ix.subtitles.GlyphCount(ix.subtitles.Strip(out[#out])) < minimum) then
		out[#out - 1] = out[#out - 1].." "..out[#out]
		out[#out] = nil
	end

	return out
end

ix.subtitles.MAX_BLOCK = 110
ix.subtitles.MAX_SECONDS = 6.5
ix.subtitles.SPLIT_PASSES = 3

ix.subtitles.CLAUSES = {
	{mark = ": ", min = 16},
	{mark = "; ", min = 16},
	{mark = " \xE2\x80\x94 ", min = 20},
	{mark = " - ", min = 20},
	{mark = ", ", min = 28}
}

local function CutClause(block)
	local glyphs = ix.subtitles.GlyphCount(ix.subtitles.Strip(block))
	local best, bestScore

	for _, clause in ipairs(ix.subtitles.CLAUSES) do
		local mark = clause.mark
		local at = 1

		while (true) do
			local found = string.find(block, mark, at, true)
			if (!found) then break end

			local cut = found + #mark - 1
			local head = ix.subtitles.GlyphCount(ix.subtitles.Strip(block:sub(1, cut)))
			local score = math.abs(head - glyphs * 0.5)

			if (head >= clause.min and glyphs - head >= clause.min
				and (!bestScore or score < bestScore)) then
				best, bestScore = cut, score
			end

			at = found + 1
		end
	end

	if (!best) then return nil end

	return string.Trim(block:sub(1, best)), string.Trim(block:sub(best + 1))
end

ix.subtitles.CutClause = CutClause

local function SplitInto(block, maximum, out)
	if (ix.subtitles.GlyphCount(ix.subtitles.Strip(block)) <= maximum) then
		out[#out + 1] = block
		return
	end

	local head, tail = CutClause(block)

	if (!head) then
		out[#out + 1] = block
		return
	end

	SplitInto(head, maximum, out)
	SplitInto(tail, maximum, out)
end

function ix.subtitles.SplitLong(blocks, maximum)
	maximum = maximum or ix.subtitles.MAX_BLOCK

	local out = {}

	for _, block in ipairs(blocks) do
		SplitInto(block, maximum, out)
	end

	return out
end

function ix.subtitles.SpeechTotal(segments)
	local speech = 0

	for _, seg in ipairs(segments) do
		speech = speech + math.max(0, seg.t1 - seg.t0)
	end

	return speech
end

function ix.subtitles.SpeechToWall(segments, s)
	local acc = 0

	for _, seg in ipairs(segments) do
		local span = math.max(0, seg.t1 - seg.t0)
		if (s <= acc + span) then return seg.t0 + (s - acc) end

		acc = acc + span
	end

	return segments[#segments] and segments[#segments].t1 or 0
end

ix.subtitles.SNAP_FRAC = 0.4
ix.subtitles.SNAP_MIN = 0.25
ix.subtitles.SNAP_MAX = 1.5

function ix.subtitles.CutAt(segments, s, span)
	local tol = math.Clamp((span or 0) * ix.subtitles.SNAP_FRAC, ix.subtitles.SNAP_MIN, ix.subtitles.SNAP_MAX)
	local acc, best, bestDelta = 0, nil, nil

	for i = 1, #segments - 1 do
		acc = acc + math.max(0, segments[i].t1 - segments[i].t0)

		local delta = math.abs(acc - s)
		if (!bestDelta or delta < bestDelta) then
			bestDelta, best = delta, i
		end
	end

	if (best and bestDelta <= tol) then
		return segments[best].t1, segments[best + 1].t0
	end

	local wall = ix.subtitles.SpeechToWall(segments, s)

	return wall, wall
end

function ix.subtitles.Distribute(blocks, segments, duration)
	local out = {}
	local weights, total = {}, 0

	for i, block in ipairs(blocks) do
		weights[i] = math.max(1, ix.subtitles.GlyphCount(ix.subtitles.Strip(block)))
		total = total + weights[i]
	end

	local speech = ix.subtitles.SpeechTotal(segments)

	if (#segments == 0 or speech <= 0) then
		local spent = 0

		for i = 1, #blocks do
			local at = (duration or 0) * (spent / total)
			spent = spent + weights[i]
			out[i] = {at = at, t1 = (duration or 0) * (spent / total)}
		end
	else
		local at = segments[1].t0
		local spent = 0

		for i = 1, #blocks do
			local finish, nextAt = segments[#segments].t1, nil

			if (i < #blocks) then
				spent = spent + weights[i]
				finish, nextAt = ix.subtitles.CutAt(
					segments,
					speech * (spent / total),
					speech * (weights[i] / total)
				)
			end

			out[i] = {at = at, t1 = math.max(finish, at + 0.05)}
			at = nextAt or at
		end
	end

	if (out[#out]) then
		out[#out].t1 = math.max(out[#out].t1, duration or 0)
	end

	return out
end

local function AuthoredSlots(blocks, duration)
	local out = {}

	for i, block in ipairs(blocks) do
		local at = math.max(0, tonumber(block.at) or 0)
		local following = blocks[i + 1] and math.max(at, tonumber(blocks[i + 1].at) or 0)

		out[i] = {
			at = at,
			t1 = following or math.max(duration or 0, at + ix.subtitles.ReadTime(block.text or ""))
		}
	end

	return out
end

function ix.subtitles.Cues(entry, analysis)
	entry = entry or {}

	local speaker = (entry.speaker != "" and entry.speaker) or nil
	local duration = analysis and analysis.duration or nil
	local blocks, slots

	if (istable(entry.blocks) and #entry.blocks > 0) then
		blocks = {}
		for i, block in ipairs(entry.blocks) do
			blocks[i] = isstring(block) and block or tostring(block.text or "")
		end

		slots = AuthoredSlots(entry.blocks, duration)
	elseif (!duration or duration <= 0) then
		local text = tostring(entry.text or "")
		if (string.Trim(ix.subtitles.Strip(text)) == "") then return {} end

		local dur = tonumber(entry.dur) or ix.subtitles.ReadTime(text)

		return {
			{
				text = text,
				speaker = speaker,
				speakerColor = entry.speakerColor,
				colour = entry.colour,
				at = 0,
				dur = dur
			}
		}
	else
		local text = tostring(entry.text or "")
		if (string.Trim(ix.subtitles.Strip(text)) == "") then return {} end

		blocks = (entry.bSplit == false) and {text}
			or ix.subtitles.SplitLong(ix.subtitles.MergeShort(ix.subtitles.Sentences(text)))
		slots = ix.subtitles.Distribute(blocks, analysis.segments or {}, duration)

		if (entry.bSplit != false) then
			for _ = 1, ix.subtitles.SPLIT_PASSES do
				local grown, bChanged = {}, false

				for i, block in ipairs(blocks) do
					local slot = slots[i]
					local head, tail

					if (slot and (slot.t1 - slot.at) > ix.subtitles.MAX_SECONDS) then
						head, tail = ix.subtitles.CutClause(block)
					end

					if (head) then
						grown[#grown + 1] = head
						grown[#grown + 1] = tail
						bChanged = true
					else
						grown[#grown + 1] = block
					end
				end

				if (!bChanged) then break end

				blocks = grown
				slots = ix.subtitles.Distribute(blocks, analysis.segments or {}, duration)
			end
		end
	end

	local out = {}

	for i, block in ipairs(blocks) do
		local slot = slots[i]

		if (slot and string.Trim(ix.subtitles.Strip(block)) != "") then
			local at = math.max(0, slot.at - ix.subtitles.LEAD)
			local following = slots[i + 1] and math.max(0, slots[i + 1].at - ix.subtitles.LEAD)

			local finish = following and (following + ix.subtitles.LINGER) or (slot.t1 + ix.subtitles.TAIL)

			out[#out + 1] = {
				text = block,
				speaker = speaker,
				speakerColor = entry.speakerColor,
				colour = entry.colour,
				at = at,
				dur = math.max(ix.subtitles.MIN_HOLD, finish - at)
			}
		end
	end

	return out
end

function ix.subtitles.Alpha(cue, t)
	local into = t - (cue.at or 0)
	local dur = cue.dur or 0

	if (into < 0 or into > dur) then return 0 end
	if (dur <= 0) then return 0 end

	local fadeIn = math.min(ix.subtitles.FADE_IN, dur * 0.4)
	local fadeOut = math.min(ix.subtitles.FADE_OUT, dur * 0.4)

	if (into < fadeIn and fadeIn > 0) then return into / fadeIn end
	if (into > dur - fadeOut and fadeOut > 0) then return (dur - into) / fadeOut end

	return 1
end

function ix.subtitles.Live(cue, t)
	local into = t - (cue.at or 0)

	return into >= 0 and into <= (cue.dur or 0)
end

function ix.subtitles.Duration(cues)
	local finish = 0

	for _, cue in ipairs(cues) do
		finish = math.max(finish, (cue.at or 0) + (cue.dur or 0))
	end

	return finish
end
