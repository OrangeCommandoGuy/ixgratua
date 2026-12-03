ix.gratua = ix.gratua or {}

ix.gratua.markup = ix.gratua.markup or {}

ix.gratua.markup.fx = {
	{code = "1", id = "wave", ru = "волна"},
	{code = "2", id = "float", ru = "парение"},
	{code = "3", id = "wobble", ru = "качание"},
	{code = "4", id = "shake", ru = "тряска"},
	{code = "5", id = "shiver", ru = "дрожь"},
	{code = "6", id = "scramble", ru = "помехи"},
	{code = "7", id = "bounce", ru = "отскок"},
	{code = "8", id = "nod", ru = "кивок"},
	{code = "9", id = "rainbow", ru = "радуга"},
	{code = "0", id = "pulse", ru = "пульс"}
}

ix.gratua.markup.colors = {
	{code = "r", id = "red", ru = "красный"},
	{code = "x", id = "redhot", ru = "алый"},
	{code = "w", id = "white", ru = "белый"},
	{code = "k", id = "black", ru = "чёрный"},
	{code = "d", id = "gray", ru = "серый"},
	{code = "f", id = "faint", ru = "тусклый"},
	{code = "b", id = "blue", ru = "синий"},
	{code = "c", id = "cyan", ru = "циан"},
	{code = "g", id = "green", ru = "зелёный"},
	{code = "y", id = "yellow", ru = "жёлтый"},
	{code = "a", id = "amber", ru = "янтарный"},
	{code = "o", id = "orange", ru = "оранжевый"},
	{code = "p", id = "purple", ru = "пурпурный"}
}

ix.gratua.markup.hits = {
	{
		name = "e",
		ru = "акцент",
		path = "gratua/bank/katanazero/sound_ui_dialogue_emphasis_01.wav"
	},
	{
		name = "sh",
		ru = "осколки",
		path = "gratua/bank/katanazero/sound_ui_dialogue_shatter_01.wav"
	},
	{
		name = "sh2",
		ru = "осколки · 2",
		path = "gratua/bank/katanazero/sound_ui_dialogue_shatter_02.wav"
	},
	{
		name = "shq",
		ru = "осколки · тихо",
		path = "gratua/bank/katanazero/sound_ui_dialogue_shatter_quiet_01.wav"
	},
	{
		name = "beep",
		ru = "бип",
		path = "gratua/bank/katanazero/sound_changevolume_beep.wav"
	}
}

ix.gratua.markup.repls = {
	{
		name = "blip",
		ru = "блип",
		path = "gratua/bank/katanazero/sound_player_dialogue_blip_01.wav"
	}
}

ix.gratua.markup.HIT_ALIASES = {
	emphasis = "e",
	shatter = "sh",
	shatter2 = "sh2",
	shatterq = "shq"
}

local function Index(list, key)
	local out = {}

	for _, entry in ipairs(list) do
		out[ entry[key] ] = entry
	end

	return out
end

ix.gratua.markup.fxByCode = Index(ix.gratua.markup.fx, "code")
ix.gratua.markup.colorByCode = Index(ix.gratua.markup.colors, "code")
ix.gratua.markup.hitByName = Index(ix.gratua.markup.hits, "name")
ix.gratua.markup.replByName = Index(ix.gratua.markup.repls, "name")

ix.gratua.markup.SPAN_END = "e"
ix.gratua.markup.LINE_BREAK = "n"

function ix.gratua.MarkupSoundPath(kind, name)
	if (!isstring(name) or name == "") then return nil end

	if (kind == "hit") then
		local entry = ix.gratua.markup.hitByName[ix.gratua.markup.HIT_ALIASES[name] or name]
		if (entry) then return entry.path end
	else
		local entry = ix.gratua.markup.replByName[name]
		if (entry) then return entry.path end
	end

	return name:find("%.wav") and name or nil
end

function ix.gratua.DescribeMarkupCode(code)
	if (ix.gratua.markup.fxByCode[code]) then return "эффект", ix.gratua.markup.fxByCode[code].ru end
	if (ix.gratua.markup.colorByCode[code]) then return "цвет", ix.gratua.markup.colorByCode[code].ru end
	if (code == ix.gratua.markup.SPAN_END) then return "конец", "закрыть все стили" end
	if (code == ix.gratua.markup.LINE_BREAK) then return "перенос", "новая строка" end

	return nil
end

local GLYPH = "()[%z\1-\127\194-\244][\128-\191]*()"

function ix.gratua.GlyphCount(text)
	local count = 0

	for _ in tostring(text or ""):gmatch(GLYPH) do
		count = count + 1
	end

	return count
end

function ix.gratua.SplitAtGlyph(text, caret)
	text = tostring(text or "")
	if (caret <= 0) then return "", text end

	local count = 0
	for _, stop in text:gmatch(GLYPH) do
		count = count + 1
		if (count >= caret) then return text:sub(1, stop - 1), text:sub(stop) end
	end

	return text, ""
end

function ix.gratua.InsertMarkup(text, caret, token, bWrap)
	text = tostring(text or "")
	token = tostring(token or "")

	local length = ix.gratua.GlyphCount(text)
	caret = math.Clamp(math.floor(tonumber(caret) or length), 0, length)

	local head, tail = ix.gratua.SplitAtGlyph(text, caret)
	local insert = bWrap and (token.."&"..ix.gratua.markup.SPAN_END) or token
	local inner = ix.gratua.GlyphCount(bWrap and token or insert)

	return head..insert..tail, caret + inner
end

function ix.gratua.StripMarkup(text)
	local out = {}

	for _, run in ipairs(ix.gratua.ParseMarkup and ix.gratua.ParseMarkup(text) or {}) do
		if (run.newline) then
			out[#out + 1] = "\n"
		elseif (run.text) then
			out[#out + 1] = run.text
		end
	end

	return table.concat(out)
end

function ix.gratua.WrapMarkupSelection(text, selStart, selEnd, token)
	text = tostring(text or "")
	token = tostring(token or "")

	local length = ix.gratua.GlyphCount(text)
	selStart = math.Clamp(math.floor(tonumber(selStart) or 0), 0, length)
	selEnd = math.Clamp(math.floor(tonumber(selEnd) or 0), 0, length)

	if (selEnd < selStart) then
		selStart, selEnd = selEnd, selStart
	end
	if (selEnd <= selStart) then return ix.gratua.InsertMarkup(text, selEnd, token, true) end

	local head, rest = ix.gratua.SplitAtGlyph(text, selStart)
	local mid, tail = ix.gratua.SplitAtGlyph(rest, selEnd - selStart)

	if (tail:sub(1, 1) == " ") then
		mid = mid.." "
		tail = tail:sub(2)
	end

	local opened = head..token..mid.."&"..ix.gratua.markup.SPAN_END

	return opened..tail, ix.gratua.GlyphCount(opened)
end

function ix.gratua.MarkupLegend(text)
	text = tostring(text or "")

	local out, seen = {}, {}

	local function Add(token, kind, ru)
		if (seen[token]) then return end

		seen[token] = true
		out[#out + 1] = {token = token, kind = kind, ru = ru}
	end

	local i, n = 1, #text
	while (i <= n) do
		if (text:sub(i, i) == "&") then
			local c = text:sub(i + 1, i + 1)

			if (c == "&") then
				i = i + 2
			elseif ((c == "h" or c == "s") and text:sub(i + 2, i + 2) == "=") then
				local val = text:match("^([%w%./_]+)", i + 3)
				if (val) then
					local entry

					if (c == "h") then
						entry = ix.gratua.markup.hitByName[ix.gratua.markup.HIT_ALIASES[val] or val]
					end

					entry = entry or ix.gratua.markup.replByName[val]
					Add(
						"&"..c.."="..val,
						c == "h" and "удар" or "печать",
						entry and entry.ru or val
					)
					i = i + 3 + #val
				else
					i = i + 3
				end
			else
				local kind, ru = ix.gratua.DescribeMarkupCode(c)
				if (kind) then
					Add("&"..c, kind, ru)
				end
				i = i + 2
			end
		else
			i = i + 1
		end
	end

	return out
end

function ix.gratua.MarkupIssues(text)
	text = tostring(text or "")

	local issues, open, i, n = {}, 0, 1, #text
	while (i <= n) do
		if (text:sub(i, i) == "&") then
			local c = text:sub(i + 1, i + 1)

			if (c == "&") then
				i = i + 2
			elseif (c == ix.gratua.markup.SPAN_END) then
				if (open == 0) then
					issues[#issues + 1] = "&e без открытого стиля (позиция "..i..")"
				end
				open = 0
				i = i + 2
			elseif (c == ix.gratua.markup.LINE_BREAK) then
				i = i + 2
			elseif ((c == "h" or c == "s") and text:sub(i + 2, i + 2) == "=") then
				local val = text:match("^([%w%./_]+)", i + 3)
				if (!val) then
					issues[#issues + 1] = "&"..c.."= без имени (позиция "..i..")"
					i = i + 3
				else
					if (!ix.gratua.MarkupSoundPath(c == "h" and "hit" or "repl", val)) then
						issues[#issues + 1] = "неизвестный звук '"..val.."' (позиция "..i..")"
					end

					if (c == "s") then
						open = open + 1
					end

					i = i + 3 + #val
				end
			elseif (ix.gratua.markup.fxByCode[c] or ix.gratua.markup.colorByCode[c]) then
				open = open + 1
				i = i + 2
			else
				issues[#issues + 1] = "неизвестный код '&"..c.."' (позиция "..i..")"
				i = i + 2
			end
		else
			i = i + 1
		end
	end

	if (open > 0) then
		issues[#issues + 1] = "стиль не закрыт — добавьте &e"
	end

	return issues
end

function ix.gratua.MarkupLegendRows(legend, measure, limit, indent, gap)
	legend = istable(legend) and legend or {}
	indent = indent or 0
	gap = gap or 0

	local rows, cur, x = {}, {}, indent

	for _, entry in ipairs(legend) do
		local width = measure(entry.token.." "..entry.ru)

		if (#cur > 0 and x + width > limit) then
			rows[#rows + 1] = cur
			cur, x = {}, indent
		end

		cur[#cur + 1] = {entry = entry, x = x, w = width}
		x = x + width + gap
	end

	if (#cur > 0) then
		rows[#rows + 1] = cur
	end

	return rows
end

local NAMED

local function NamedColors()
	if (NAMED) then return NAMED end

	local c = ix.gratua.colors
	if (!c) then return {} end

	NAMED = {
		white = c.tx,
		black = c.ink,
		gray = c.txDim,
		grey = c.txDim,
		faint = c.txFaint,
		red = c.red,
		mainred = c.red,
		backmainred = c.redMid,
		redhot = c.redHot,
		blue = Color(90, 160, 255),
		cyan = c.cyan,
		green = c.green,
		yellow = Color(255, 214, 92),
		amber = c.amber,
		orange = Color(244, 140, 42),
		purple = c.purple,
		violet = c.purple
	}

	return NAMED
end

local function DefaultColor()
	return ix.gratua.colors and ix.gratua.colors.tx or nil
end

function ix.gratua.MarkupColor(name, fallback)
	if (IsColor(name)) then return name end
	if (!isstring(name) or name == "") then return fallback or DefaultColor() end

	local key = string.lower(string.Trim(name))
	local named = NamedColors()
	if (named[key]) then return named[key] end

	if (key:sub(1, 1) == "#") then
		key = key:sub(2)
	end

	if (#key == 6) then
		local r, g, b = tonumber(key:sub(1, 2), 16), tonumber(key:sub(3, 4), 16), tonumber(key:sub(5, 6), 16)
		if (r and g and b) then return Color(r, g, b) end
	end

	return fallback or DefaultColor()
end

local function FxOf(code)
	local entry = ix.gratua.markup.fxByCode[code]
	return entry and entry.id
end

local function ColorOf(code)
	local entry = ix.gratua.markup.colorByCode[code]
	return entry and entry.id
end

function ix.gratua.ParseMarkup(text)
	text = tostring(text or "")
	local runs, color, fx, repl, buf = {}, nil, nil, nil, {}

	local function Flush()
		if (#buf > 0) then
			runs[#runs + 1] = {
				text = table.concat(buf),
				color = color,
				fx = fx,
				repl = repl
			}
			buf = {}
		end
	end

	local i, n = 1, #text

	while (i <= n) do
		local ch = text:sub(i, i)

		if (ch == "&" and i < n) then
			local c = text:sub(i + 1, i + 1)
			local code = true

			if (c == "&") then
				buf[#buf + 1] = "&"
				i = i + 2
				code = false
			elseif (c == "e") then
				Flush()
				color, fx, repl = nil, nil, nil
				i = i + 2
			elseif (c == "n") then
				Flush()
				runs[#runs + 1] = {newline = true}
				i = i + 2
			elseif ((c == "h" or c == "s") and text:sub(i + 2, i + 2) == "=") then
				local val = text:match("^([%w%./_]+)", i + 3)
				local snd = val and ix.gratua.MarkupSoundPath(c == "h" and "hit" or "repl", val)
				if (!val) then
					buf[#buf + 1] = ch
					i = i + 1
					code = false
				elseif (c == "s") then
					Flush()
					repl = snd
					i = i + 3 + #val
				else
					Flush()
					if (snd) then
						runs[#runs + 1] = {hit = snd}
					end
					i = i + 3 + #val
				end
			elseif (FxOf(c)) then
				Flush()
				fx = FxOf(c)
				i = i + 2
			elseif (ColorOf(c)) then
				Flush()
				color = ix.gratua.MarkupColor(ColorOf(c))
				i = i + 2
			else
				buf[#buf + 1] = ch
				i = i + 1
				code = false
			end

			if (code and text:sub(i, i) == " ") then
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

local UTF8_GLYPH = "[%z\1-\127\194-\244][\128-\191]*"

ix.gratua.MARKUP_GLYPH = UTF8_GLYPH

local TYPE_BASE = 0.075
local TYPE_FX = {
	shake = 0.04,
	scramble = 0.020,
	shiver = 0.1,
	wobble = 0.04,
	pulse = 0.06,
	wave = 0.075,
	float = 0.04,
	bounce = 0.030,
	nod = 0.040,
	rainbow = 0.035
}
local TYPE_FX_SLOW = 1.2
local TYPE_PAUSE = {
	["."] = 1,
	["!"] = 2,
	["?"] = 2,
	["…"] = 4,
	[","] = 0.5,
	[";"] = 0.5,
	[":"] = 0.5,
	["—"] = 0.5,
	["–"] = 0.5
}
local function GlyphTime(fx, glyph)
	local t = (fx and TYPE_FX[fx]) or TYPE_BASE

	if (fx) then
		t = t * TYPE_FX_SLOW
	end

	return t + (TYPE_PAUSE[glyph] or 0)
end

ix.gratua.MarkupGlyphTime = GlyphTime

function ix.gratua.MarkupRevealDurationText(text)
	local total = 0

	for _, run in ipairs(ix.gratua.ParseMarkup(text) or {}) do
		if (run.text) then
			for glyph in string.gmatch(run.text, UTF8_GLYPH) do
				total = total + GlyphTime(run.fx, glyph)
			end
		end
	end

	return total
end

if (!CLIENT) then return end

local GC = ix.gratua

function ix.gratua.WrapRuns(runs, font, maxW)
	surface.SetFont(font)
	local lines, line, lineW = {}, {}, 0
	local spaceW = surface.GetTextSize(" ")

	local function PushLine()
		lines[#lines + 1] = line
		line, lineW = {}, 0
	end

	local function SameSpan(a, b)
		return a and b and a.text and b.text and a.color == b.color and a.fx == b.fx
			and a.repl == b.repl and a.font == b.font
			and a.authoredAurebesh == b.authoredAurebesh and a.aurResolved == b.aurResolved
	end

	local function AddWord(wordRuns, wordW, leadingSpace)
		local sp = (leadingSpace and lineW > 0) and spaceW or 0
		if (lineW > 0 and lineW + sp + wordW > maxW) then
			PushLine()
			sp = 0
		end

		if (sp > 0) then
			local last = line[#line]
			if (last and last.text) then
				last.text = last.text.." "
			else
				local first = wordRuns[1]
				line[#line + 1] = {
					text = " ",
					color = first and first.color,
					fx = first and first.fx,
					repl = first and first.repl,
					font = first and first.font,
					authoredAurebesh = first and first.authoredAurebesh,
					aurResolved = first and first.aurResolved
				}
			end
			lineW = lineW + sp
		end

		for _, r in ipairs(wordRuns) do
			if (r.hit or r.icon) then
				line[#line + 1] = r
			else
				local last = line[#line]
				if (SameSpan(last, r)) then
					last.text = last.text..r.text
				else
					line[#line + 1] = {
						text = r.text,
						color = r.color,
						fx = r.fx,
						repl = r.repl,
						font = r.font,
						authoredAurebesh = r.authoredAurebesh,
						aurResolved = r.aurResolved
					}
				end
			end
		end
		lineW = lineW + wordW
	end

	local curWord, curWordW, hadSpace = {}, 0, false

	local function FlushWord()
		if (#curWord > 0) then
			AddWord(curWord, curWordW, hadSpace)
			curWord, curWordW, hadSpace = {}, 0, false
		end
	end

	for _, run in ipairs(runs) do
		if (run.newline) then
			FlushWord()
			PushLine()
			hadSpace = false
		elseif (run.hit) then
			curWord[#curWord + 1] = run
		elseif (run.icon) then
			FlushWord()
			AddWord({run}, (run.lead or 0) + (run.size or 0) + (run.pad or 0), hadSpace)
			hadSpace = false
		else
			surface.SetFont(run.font or font)
			run = {
				text = GC.FontText(run.text, run.font or font, run.authoredAurebesh or run.aurResolved),
				color = run.color,
				fx = run.fx,
				repl = run.repl,
				font = run.font,
				authoredAurebesh = run.authoredAurebesh,
				aurResolved = run.aurResolved or (GC.aurFonts and GC.aurFonts[run.font or font])
			}

			local t, j = run.text, 1
			while (j <= #t) do
				local sp = t:find(" ", j, true)
				local chunk = sp and t:sub(j, sp - 1) or t:sub(j)
				if (chunk != "") then
					local last = curWord[#curWord]
					if (SameSpan(last, run)) then
						last.text = last.text..chunk
					else
						curWord[#curWord + 1] = {
							text = chunk,
							color = run.color,
							fx = run.fx,
							repl = run.repl,
							font = run.font,
							authoredAurebesh = run.authoredAurebesh,
							aurResolved = run.aurResolved
						}
					end
					curWordW = curWordW + surface.GetTextSize(chunk)
				end

				if (sp) then
					FlushWord()
					hadSpace = true
					j = sp + 1
				else
					break
				end
			end

			surface.SetFont(font)
		end
	end

	FlushWord()

	if (#line > 0) then
		lines[#lines + 1] = line
	end

	return lines
end

function ix.gratua.WrapMarkup(text, font, maxW)
	return ix.gratua.WrapRuns(ix.gratua.ParseMarkup(text), font, maxW)
end

local function FxGlyph(fx, x, t, color)
	if (fx == "shake") then
		local a = GC.Scale(0.87)
		return math.Rand(-a, a), math.Rand(-a, a), color
	elseif (fx == "shiver") then
		local a = GC.Scale(0.4)
		return math.Rand(-a, a), math.Rand(-a, a), color
	elseif (fx == "scramble") then
		local a = GC.Scale(3.6)
		return math.Rand(-a, a), math.Rand(-a, a), color
	elseif (fx == "wave") then
		return 0, math.sin(t * 4 + x * 0.045) * GC.Scale(1.7), color
	elseif (fx == "float") then
		return math.sin(t * 1.4 + x * 0.015) * GC.Scale(1.2), math.sin(t * 1.8 + x * 0.02) * GC.Scale(2.4), color
	elseif (fx == "wobble") then
		return math.cos(t * 5 + x * 0.05) * GC.Scale(1), math.sin(t * 7 + x * 0.05) * GC.Scale(1.2), color
	elseif (fx == "bounce") then
		return 0, -math.abs(math.sin(t * 7 + x * 0.06)) * GC.Scale(2), color
	elseif (fx == "nod") then
		return 0, math.sin(t * 3 + x * 0.03) * GC.Scale(1.5), color
	elseif (fx == "rainbow") then
		return 0, math.sin(t * 5 + x * 0.05) * GC.Scale(1.4), HSVToColor((t * 120 + x * 1.6) % 360, 0.65, 1)
	elseif (fx == "pulse") then
		return 0, 0, Color(color.r, color.g, color.b, math.floor(150 + math.sin(t * 7) * 95))
	end

	return 0, 0, color
end

ix.gratua.MarkupFxGlyph = FxGlyph

function ix.gratua.MarkupRevealDuration(lines)
	local total = 0
	for _, line in ipairs(lines or {}) do
		for _, run in ipairs(line) do
			if (run.text) then
				for glyph in string.gmatch(run.text, UTF8_GLYPH) do
					total = total + GlyphTime(run.fx, glyph)
				end
			end
		end
	end

	return total
end

function ix.gratua.MarkupRevealedCount(lines, elapsed)
	local total, count = 0, 0
	for _, line in ipairs(lines or {}) do
		for _, run in ipairs(line) do
			if (run.text) then
				for glyph in string.gmatch(run.text, UTF8_GLYPH) do
					if (total >= elapsed) then return count end
					total = total + GlyphTime(run.fx, glyph)
					count = count + 1
				end
			end
		end
	end

	return count
end

function ix.gratua.MarkupGlyphSound(lines, index)
	local i = 0
	for _, line in ipairs(lines or {}) do
		for _, run in ipairs(line) do
			if (run.text) then
				for _ in string.gmatch(run.text, UTF8_GLYPH) do
					i = i + 1
					if (i == index) then return run.repl end
				end
			end
		end
	end

	return nil
end

function ix.gratua.MarkupGlyphAt(lines, index)
	local i = 0
	for _, line in ipairs(lines or {}) do
		for _, run in ipairs(line) do
			if (run.text) then
				for glyph in string.gmatch(run.text, UTF8_GLYPH) do
					i = i + 1
					if (i == index) then return glyph end
				end
			end
		end
	end

	return nil
end

function ix.gratua.MarkupHitMarkers(lines)
	local markers, idx = {}, 0

	for _, line in ipairs(lines or {}) do
		for _, run in ipairs(line) do
			if (run.hit) then
				markers[#markers + 1] = {at = idx + 1, sound = run.hit}
			elseif (run.text) then
				for _ in string.gmatch(run.text, UTF8_GLYPH) do
					idx = idx + 1
				end
			end
		end
	end

	return markers
end

local OUTLINE_OFFSETS = {
	{-1, 0},
	{1, 0},
	{0, -1},
	{0, 1}
}

function ix.gratua.DrawRuns(runs, font, x, y, defaultColor, budget, opts)
	opts = opts or {}

	local t = CurTime()
	local alpha = opts.alpha or 255
	local shadow = opts.shadow
	local icons = opts.iconSet
	local lineH = opts.lineH

	budget = budget or math.huge
	surface.SetFont(font)

	local outline = opts.outline

	local function Put(text, runFont, px, py, color)
		local a = (color.a or 255) * alpha / 255

		if (outline) then
			local black = ColorAlpha(color_black, a)

			for _, o in ipairs(OUTLINE_OFFSETS) do
				GC.DrawText(
					text,
					runFont,
					px + o[1] * outline,
					py + o[2] * outline,
					black,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_TOP,
					true
				)
			end
		elseif (shadow) then
			GC.DrawText(
				text,
				runFont,
				px + shadow,
				py + shadow,
				ColorAlpha(color_black, a),
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP,
				true
			)
		end
		GC.DrawText(text, runFont, px, py, ColorAlpha(color, a), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, true)
	end

	for _, run in ipairs(runs or {}) do
		if (run.icon) then
			x = x + (run.lead or 0)

			if (run.size) then
				local size = run.size
				local iy = lineH and (y + (lineH - size) * 0.5) or y

				if (icons and icons != GC.Icons()) then
					icons:Draw(run.icon, x, iy, size, size, run.color or defaultColor, alpha / 255)
				else
					GC.DrawIcon(run.icon, x, iy, size, run.color or defaultColor, alpha / 255)
				end
			end

			x = x + (run.size or 0) + (run.pad or 0)
		elseif (run.text) then
			local runFont = run.font or font
			local text = GC.FontText(run.text, runFont, run.authoredAurebesh or run.aurResolved)
			local color = run.color or defaultColor
			local fx = run.fx

			surface.SetFont(runFont)

			if (!fx and budget == math.huge) then
				Put(text, runFont, x, y, color)
				x = x + surface.GetTextSize(text)
			else
				for glyph in string.gmatch(text, UTF8_GLYPH) do
					if (budget <= 0) then return budget, x end

					local ox, oy, dcol = 0, 0, color
					if (fx) then
						ox, oy, dcol = FxGlyph(fx, x, t, color)
					end

					Put(glyph, runFont, x + ox, y + oy, dcol)
					x = x + surface.GetTextSize(glyph)
					budget = budget - GlyphTime(fx, glyph)
				end
			end

			surface.SetFont(font)
		end
	end

	return budget, x
end

function ix.gratua.RunsWidth(runs, font)
	local w = 0

	surface.SetFont(font)

	for _, run in ipairs(runs or {}) do
		if (run.icon) then
			w = w + (run.lead or 0) + (run.size or 0) + (run.pad or 0)
		elseif (run.text) then
			surface.SetFont(run.font or font)
			w = w + surface.GetTextSize(GC.FontText(
				run.text,
				run.font or font,
				run.authoredAurebesh or run.aurResolved
			))
			surface.SetFont(font)
		end
	end

	return w
end

function ix.gratua.MarkupLineHeight(runs, font)
	local tallest = 0

	surface.SetFont(font)
	local _, base = surface.GetTextSize("W")
	tallest = base

	for _, run in ipairs(runs or {}) do
		if (run.font) then
			surface.SetFont(run.font)
			local _, h = surface.GetTextSize("W")
			tallest = math.max(tallest, h)
		elseif (run.icon and run.size) then
			tallest = math.max(tallest, run.size)
		end
	end

	return tallest
end

function ix.gratua.DrawMarkupLine(runs, font, x, y, defaultColor, budget)
	return (ix.gratua.DrawRuns(runs, font, x, y, defaultColor, budget))
end
