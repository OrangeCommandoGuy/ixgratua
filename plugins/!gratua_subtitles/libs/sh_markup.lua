ix.subtitles = ix.subtitles or {}

ix.subtitles.COLOURS = {
	r = "red",
	x = "redhot",
	w = "white",
	k = "black",
	d = "gray",
	f = "faint",
	b = "blue",
	c = "cyan",
	g = "green",
	y = "yellow",
	a = "amber",
	o = "orange",
	p = "purple"
}

ix.subtitles.SPAN_END = "e"
ix.subtitles.LINE_BREAK = "n"

ix.subtitles.PALETTE = {
	red = {232, 54, 42},
	redhot = {255, 77, 61},
	white = {242, 221, 214},
	black = {6, 5, 4},
	gray = {169, 137, 127},
	faint = {126, 100, 92},
	blue = {94, 132, 214},
	cyan = {47, 195, 214},
	green = {95, 201, 76},
	yellow = {236, 214, 84},
	amber = {244, 163, 42},
	orange = {255, 125, 46},
	purple = {176, 106, 224}
}

local GLYPH = "()[%z\1-\127\194-\244][\128-\191]*()"

function ix.subtitles.GlyphCount(text)
	local count = 0

	for _ in tostring(text or ""):gmatch(GLYPH) do
		count = count + 1
	end

	return count
end

function ix.subtitles.ParseRuns(text)
	text = tostring(text or "")

	local runs, colour, buf = {}, nil, {}

	local function Flush()
		if (#buf > 0) then
			runs[#runs + 1] = {text = table.concat(buf), colour = colour}
			buf = {}
		end
	end

	local i, n = 1, #text
	while (i <= n) do
		local ch = text:sub(i, i)

		if (ch == "&" and i < n) then
			local c = text:sub(i + 1, i + 1)
			local bCode = true

			if (c == "&") then
				buf[#buf + 1] = "&"
				i = i + 2
				bCode = false
			elseif (c == ix.subtitles.SPAN_END) then
				Flush()
				colour = nil
				i = i + 2
			elseif (c == ix.subtitles.LINE_BREAK) then
				Flush()
				runs[#runs + 1] = {newline = true}
				i = i + 2
			elseif (ix.subtitles.COLOURS[c]) then
				Flush()
				colour = ix.subtitles.COLOURS[c]
				i = i + 2
			else
				buf[#buf + 1] = ch
				i = i + 1
				bCode = false
			end

			if (bCode and text:sub(i, i) == " ") then
				i = i + 1
			end
		elseif (ch == "\n") then
			Flush()
			runs[#runs + 1] = {newline = true}
			i = i + 1
		else
			buf[#buf + 1] = ch
			i = i + 1
		end
	end

	Flush()

	return runs
end

function ix.subtitles.Strip(text)
	local out = {}

	for _, run in ipairs(ix.subtitles.ParseRuns(text)) do
		if (run.newline) then
			out[#out + 1] = " "
		elseif (run.text) then
			out[#out + 1] = run.text
		end
	end

	return table.concat(out)
end

function ix.subtitles.WrapRuns(runs, measure, maxW)
	local lines, line, lineW = {}, {}, 0
	local spaceW = measure(" ")

	local function PushLine()
		lines[#lines + 1] = line
		line, lineW = {}, 0
	end

	local function Append(chunk, colour, bSpace)
		local width = measure(chunk)
		local sp = (bSpace and lineW > 0) and spaceW or 0

		if (lineW > 0 and lineW + sp + width > maxW) then
			PushLine()
			sp = 0
		end

		if (sp > 0) then
			local last = line[#line]
			if (last) then
				last.text = last.text.." "
			else
				line[1] = {text = " ", colour = colour}
			end

			lineW = lineW + sp
		end

		local last = line[#line]
		if (last and last.colour == colour) then
			last.text = last.text..chunk
		else
			line[#line + 1] = {text = chunk, colour = colour}
		end

		lineW = lineW + width
	end

	local bSpace = false

	for _, run in ipairs(runs) do
		if (run.newline) then
			PushLine()
			bSpace = false
		else
			local text = tostring(run.text)
			local pos = 1

			while (pos <= #text) do
				local at = string.find(text, " ", pos, true)
				local chunk = at and text:sub(pos, at - 1) or text:sub(pos)

				if (chunk != "") then
					Append(chunk, run.colour, bSpace)
					bSpace = false
				end

				if (!at) then break end

				bSpace = true
				pos = at + 1
			end
		end
	end

	if (#line > 0) then
		PushLine()
	end

	if (#lines == 0) then
		lines[1] = {}
	end

	return lines
end
