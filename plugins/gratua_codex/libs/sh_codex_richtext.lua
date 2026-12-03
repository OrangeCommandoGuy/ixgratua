ix.codex = ix.codex or {}

local CLOSE_TAG = "[/t]"
local EXTRA_ACCENTS = {hot = true, violet = true}

function ix.codex.NormalizeTipColor(key)
	if (!isstring(key)) then return nil end

	key = string.lower((string.gsub(key, "^%s*(.-)%s*$", "%1")))
	if (key == "") then return nil end
	if (string.match(key, "^#%x%x%x%x%x%x$")) then return key end
	if (EXTRA_ACCENTS[key]) then return key end

	for _, accent in ipairs(ix.codex.accentKeys or {}) do
		if (accent == key) then return key end
	end
end

local function FindOpenTag(str, i)
	return (string.find(str, "%[t[%s=]", i))
end

local function FindTagEnd(str, i)
	local len = #str

	while (i <= len) do
		local char = string.sub(str, i, i)

		if (char == "\"" or char == "'") then
			local closing = string.find(str, char, i + 1, true)
			if (!closing) then return nil end

			i = closing + 1
		elseif (char == "]") then
			return i
		else
			i = i + 1
		end
	end
end

local function ReadValue(str, i)
	local char = string.sub(str, i, i)

	if (char == "\"" or char == "'") then
		local closing = string.find(str, char, i + 1, true)
		if (!closing) then return string.sub(str, i + 1), #str + 1 end

		return string.sub(str, i + 1, closing - 1), closing + 1
	end

	local stop = string.find(str, "[%s,;]", i)
	if (!stop) then return string.sub(str, i), #str + 1 end

	return string.sub(str, i, stop - 1), stop
end

function ix.codex.ParseTipAttributes(str)
	str = tostring(str or "")

	local out, i = {}, 1

	while (true) do
		local _, stop, key = string.find(str, "([%a_][%w_]*)%s*=%s*", i)
		if (!stop) then break end

		local value
		value, i = ReadValue(str, stop + 1)
		out[string.lower(key)] = value
	end

	return out
end

local function StripTipMarkup(str)
	local out, i = {}, 1
	local len = #str

	while (i <= len) do
		local openAt = FindOpenTag(str, i)
		local closeAt = string.find(str, CLOSE_TAG, i, true)

		if (openAt and (!closeAt or openAt < closeAt)) then
			local tagEnd = FindTagEnd(str, openAt + 1)
			if (!tagEnd) then break end

			out[#out + 1] = string.sub(str, i, openAt - 1)
			i = tagEnd + 1
		elseif (closeAt) then
			out[#out + 1] = string.sub(str, i, closeAt - 1)
			i = closeAt + #CLOSE_TAG
		else
			break
		end
	end

	out[#out + 1] = string.sub(str, i)

	return table.concat(out)
end

function ix.codex.StripRich(text)
	return StripTipMarkup(tostring(text or ""))
end

function ix.codex.HasRich(text)
	return FindOpenTag(tostring(text or ""), 1) != nil
end

function ix.codex.ParseRich(text)
	text = tostring(text or "")

	local plain, spans = {}, {}
	local len, i, size = 0, 1, #text

	while (i <= size) do
		local openAt = FindOpenTag(text, i)
		if (!openAt) then break end

		local tagEnd = FindTagEnd(text, openAt + 1)
		if (!tagEnd) then break end

		local closeAt = string.find(text, CLOSE_TAG, tagEnd + 1, true)
		if (!closeAt) then break end

		local before = string.sub(text, i, openAt - 1)
		plain[#plain + 1] = before
		len = len + #before

		local attributes = ix.codex.ParseTipAttributes(string.sub(text, openAt + 1, tagEnd - 1))
		local label = StripTipMarkup(string.sub(text, tagEnd + 1, closeAt - 1))
		local lead, trail = string.match(label, "^%s*"), string.match(label, "%s*$")
		local body = attributes.t or attributes.text or attributes.tip or ""
		local header = attributes.header or attributes.h or attributes.title

		if (#label > #lead + #trail and (body != "" or header)) then
			spans[#spans + 1] = {
				s = len + #lead + 1,
				e = len + #label - #trail,
				label = string.sub(label, #lead + 1, #label - #trail),
				text = body,
				header = header,
				clr = ix.codex.NormalizeTipColor(
					attributes.clr or attributes.color or attributes.col or attributes.accent
				)
			}
		end

		plain[#plain + 1] = label
		len = len + #label
		i = closeAt + #CLOSE_TAG
	end

	plain[#plain + 1] = string.sub(text, i)

	return table.concat(plain), spans
end

function ix.codex.SpanAt(spans, pos)
	for _, span in ipairs(spans or {}) do
		if (pos >= span.s and pos <= span.e) then return span end
	end
end

function ix.codex.SliceSpans(spans, from, to)
	local out = {}

	for _, span in ipairs(spans or {}) do
		local s, e = math.max(span.s, from), math.min(span.e, to)

		if (s <= e) then
			local slice = {}

			for k, v in pairs(span) do
				slice[k] = v
			end

			slice.s, slice.e = s - from + 1, e - from + 1
			out[#out + 1] = slice
		end
	end

	return out
end

function ix.codex.LineRuns(plain, spans, from, to, measure)
	local runs = {}
	local pos = from

	while (pos <= to) do
		local span = ix.codex.SpanAt(spans, pos)
		local stop = to

		if (span) then
			stop = math.min(to, span.e)
		else
			for _, other in ipairs(spans or {}) do
				if (other.s > pos and other.s - 1 < stop) then
					stop = other.s - 1
				end
			end
		end

		runs[#runs + 1] = {text = string.sub(plain, pos, stop), span = span}
		pos = stop + 1
	end

	local prefix = ""

	for _, run in ipairs(runs) do
		run.x = measure(prefix)
		prefix = prefix..run.text
		run.w = measure(prefix) - run.x
	end

	return runs
end

function ix.codex.WrapRich(plain, spans, measure, maxW, indent, indentLines)
	plain = tostring(plain or "")
	indent, indentLines = indent or 0, indentLines or 0

	local lines = {}
	local size, pos = #plain, 1
	local open, lineS, lineE = false, 1, 0

	while (true) do
		local sep = string.find(plain, " ", pos, true)
		local wordE = sep and (sep - 1) or size
		local limit = (#lines < indentLines) and (maxW - indent) or maxW

		if (open and measure(string.sub(plain, lineS, wordE)) > limit) then
			lines[#lines + 1] = {s = lineS, e = lineE}
			lineS, lineE = pos, wordE
		else
			if (!open) then
				lineS = pos
			end

			open, lineE = true, wordE
		end

		if (!sep) then break end

		pos = sep + 1
	end

	if (open and lineE >= lineS) then
		lines[#lines + 1] = {s = lineS, e = lineE}
	end

	for index, line in ipairs(lines) do
		line.indent = (index <= indentLines) and indent or 0
		line.text = string.sub(plain, line.s, line.e)
		line.runs = ix.codex.LineRuns(plain, spans, line.s, line.e, measure)
	end

	return lines
end

function ix.codex.ParagraphRanges(plain)
	local ranges, pos = {}, 1
	local size = #plain

	while (true) do
		local sep = string.find(plain, "\n", pos, true)
		ranges[#ranges + 1] = {s = pos, e = sep and (sep - 1) or size}
		if (!sep) then break end

		pos = sep + 1
	end

	return ranges
end

function ix.codex.TrimRange(plain, from, to)
	local _, lead = string.find(plain, "^%s*", from)
	from = math.min((lead or from - 1) + 1, to + 1)

	while (to >= from and string.match(string.sub(plain, to, to), "%s")) do
		to = to - 1
	end

	return from, to
end
