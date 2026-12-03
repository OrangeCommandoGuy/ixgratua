local GC = ix.gratua

ix.dlgops = ix.dlgops or {}

function ix.dlgops.ss(px)
	return GC.Scale(px)
end

local ss = ix.dlgops.ss

local function Clamp(value, low, high)
	if (value < low) then return low end
	if (value > high) then return high end

	return value
end

ix.dlgops.Clamp = Clamp

local PALETTE = {
	bg = {10, 8, 7},
	bg2 = {18, 14, 13},
	ink = {6, 5, 4},
	paneTop = {18, 14, 13},
	paneBot = {8, 6, 5},
	red = {232, 54, 42},
	redHot = {255, 77, 61},
	redMid = {178, 42, 33},
	amber = {244, 163, 42},
	cyan = {47, 195, 214},
	green = {95, 201, 76},
	violet = {167, 121, 232},
	tx = {242, 221, 214},
	txDim = {169, 137, 127},
	txFaint = {110, 87, 81}
}

ix.dlgops.palette = PALETTE

ix.dlgops.PANE = {12, 9, 8}

local MEASURED = {
	{2, 8},
	{6, 14},
	{12, 20},
	{19, 26},
	{26, 32},
	{33, 38},
	{40, 44},
	{46, 50},
	{53, 56},
	{60, 62}
}

local function CompensateOf(v)
	if (v <= 0) then return 0 end
	if (v >= 60) then return math.min(255, v + 2) end

	for i = 1, #MEASURED - 1 do
		local lo, hi = MEASURED[i], MEASURED[i + 1]

		if (v >= lo[1] and v <= hi[1]) then
			local t = (v - lo[1]) / math.max(1, hi[1] - lo[1])

			return lo[2] + (hi[2] - lo[2]) * t
		end
	end

	return v * 4
end

local COMPENSATED = {}

for v = 0, 255 do
	COMPENSATED[v] = math.Round(CompensateOf(v))
end

local colourCache = {}

local function Toned(r, g, b, a)
	r = COMPENSATED[math.Round(r)] or 0
	g = COMPENSATED[math.Round(g)] or 0
	b = COMPENSATED[math.Round(b)] or 0
	a = math.Round(a)

	local key = ((r * 256 + g) * 256 + b) * 256 + a
	local colour = colourCache[key]

	if (!colour) then
		colour = Color(r, g, b, a)
		colourCache[key] = colour
	end

	return colour
end

function ix.dlgops.Tone(rgb, alpha)
	return Toned(rgb[1], rgb[2], rgb[3], alpha or 255)
end

function ix.dlgops.Over(rgb, alpha, baseRGB)
	baseRGB = baseRGB or PALETTE.bg
	local a = alpha or 1
	local inv = 1 - a

	return Toned(
		rgb[1] * a + baseRGB[1] * inv,
		rgb[2] * a + baseRGB[2] * inv,
		rgb[3] * a + baseRGB[3] * inv,
		255
	)
end

local C = {}

for key, rgb in pairs(PALETTE) do
	C[key] = ix.dlgops.Tone(rgb)
end

ix.dlgops.C = C

function ix.dlgops.A(key, alpha)
	local rgb = PALETTE[key] or PALETTE.red

	return Toned(rgb[1], rgb[2], rgb[3], Clamp(alpha, 0, 255))
end

function ix.dlgops.Hover(panel)
	return GC.Anim(panel, "hover", GC.CursorOver(panel) and 1 or 0, GC.HOVER_SPEED_FAST or GC.HOVER_SPEED)
end

function ix.dlgops.Press(panel)
	local at = panel.ixPressed
	if (!at) then return 0 end

	local frac = 1 - Clamp((SysTime() - at) / 0.28, 0, 1)
	if (frac <= 0) then
		panel.ixPressed = nil
	end

	return frac
end

function ix.dlgops.Punch(panel)
	panel.ixPressed = SysTime()
end

function ix.dlgops.Enter(panel, time, delay)
	local t = (GC.Age(panel) - (delay or 0)) / (time or 0.22)

	return 1 - (1 - Clamp(t, 0, 1)) ^ 3
end

ix.dlgops.DrawTracked, ix.dlgops.TrackedWidth = GC.DrawTracked, GC.TrackedWidth

function ix.dlgops.L(key, ...)
	if (!isstring(key) or key == "") then return "" end

	return L(key, ...)
end

function ix.dlgops.Has(key)
	if (!isstring(key) or key == "") then return false end

	return L(key) != key
end

function ix.dlgops.Desc(key)
	if (!ix.dlgops.Has(key)) then return nil end

	return L(key)
end

ix.dlgops.LANG_COOKIE = "ixDlgEditorLang"

function ix.dlgops.EditLang()
	if (!ix.dlgops.editLang) then
		ix.dlgops.editLang = cookie.GetString(ix.dlgops.LANG_COOKIE, ix.dialogues.LANGUAGES[1])
	end

	return ix.dlgops.editLang
end

function ix.dlgops.SetEditLang(language)
	ix.dlgops.editLang = language
	cookie.Set(ix.dlgops.LANG_COOKIE, language)

	return language
end

function ix.dlgops.ToggleEditLang()
	local list = ix.dialogues.LANGUAGES
	local current = ix.dlgops.EditLang()

	for i, name in ipairs(list) do
		if (name == current) then return ix.dlgops.SetEditLang(list[i % #list + 1]) end
	end

	return ix.dlgops.SetEditLang(list[1])
end

function ix.dlgops.FieldKey(key)
	if (!isstring(key) or key == "") then return nil, nil end

	local base = "dlgf"..key:sub(1, 1):upper()..key:sub(2)

	return base, base.."D"
end

function ix.dlgops.Tooltip(panel, title, body, note)
	if (!IsValid(panel)) then return panel end

	panel._tooltip = (body != "" and body) or nil

	if (!isfunction(panel.SetHelixTooltip)) then return panel end

	if (!panel._tooltip) then
		panel:SetHelixTooltip(nil)

		return panel
	end

	panel:SetHelixTooltip(function(tooltip)
		local head = tooltip:AddRow("name")
		head:SetImportant()
		head:SetText(tostring(title or ""):utf8upper())
		head:SizeToContents()

		local text = tooltip:AddRow("description")
		text:SetText(tostring(body))
		text:SizeToContents()

		if (note and note != "") then
			local extra = tooltip:AddRow("note")
			extra:SetText(tostring(note))
			extra:SetBackgroundColor(GC.colors.amber)
			extra:SizeToContents()
		end
	end)

	return panel
end

local fitCache, fitCount = {}, 0

function ix.dlgops.Fit(text, font, maxw)
	text = tostring(text or "")
	maxw = math.floor(maxw or 0)

	if (maxw <= 0) then return "" end

	local key = font.."\1"..maxw.."\1"..text
	local hit = fitCache[key]
	if (hit) then return hit end

	if (fitCount > 4000) then
		fitCache, fitCount = {}, 0
	end

	local out = GC.editor.Ellipsize(text, font, maxw)
	fitCache[key] = out
	fitCount = fitCount + 1

	return out
end

local wrapCache, wrapCount = {}, 0

function ix.dlgops.WrapCount(text, font, maxw)
	text = tostring(text or "")
	maxw = math.floor(maxw or 0)

	if (maxw <= 0) then return 1 end

	local key = font.."\1"..maxw.."\1"..text
	local hit = wrapCache[key]
	if (hit) then return hit end

	if (wrapCount > 2000) then
		wrapCache, wrapCount = {}, 0
	end

	local out = GC.editor.WrapLineCount(text, font, maxw)
	wrapCache[key] = out
	wrapCount = wrapCount + 1

	return out
end

function ix.dlgops.WrapLines(text, font, maxw)
	text = tostring(text or "")
	maxw = math.floor(maxw or 0)

	if (maxw <= 0) then return {} end

	local key = "L\1"..font.."\1"..maxw.."\1"..text
	local hit = wrapCache[key]
	if (hit) then return hit end

	if (wrapCount > 2000) then
		wrapCache, wrapCount = {}, 0
	end

	local out = GC.editor.WrapLines(text, font, maxw)
	wrapCache[key] = out
	wrapCount = wrapCount + 1

	return out
end

local compileCache = {}

function ix.dlgops.HookBroken(code)
	if (!isstring(code) or string.Trim(code) == "") then return false end

	local hit = compileCache[code]
	if (hit != nil) then return hit end

	hit = isstring(CompileString("return function(...)\n"..code.."\nend", "dlg_hook_check", false))
	compileCache[code] = hit

	return hit
end

local markupCache = {}

function ix.dlgops.MarkupBroken(text)
	if (!isstring(text) or text == "") then return false end

	local hit = markupCache[text]
	if (hit != nil) then return hit end

	hit = #ix.dialogues.MarkupIssues(text) > 0
	markupCache[text] = hit

	return hit
end

function ix.dlgops.MarkupIssue(text)
	if (!isstring(text) or text == "") then return nil end

	local key = "#"..text
	local hit = markupCache[key]

	if (hit == nil) then
		hit = ix.dialogues.MarkupIssues(text)[1] or false
		markupCache[key] = hit
	end

	return hit or nil
end

local A, Over, Tone = ix.dlgops.A, ix.dlgops.Over, ix.dlgops.Tone

function ix.dlgops.KeyWidth(text, px)
	surface.SetFont(GC.GetFont("sub", px or 10.5))

	return math.max(ss(19), surface.GetTextSize(tostring(text or "")) + ss(8))
end

function ix.dlgops.DrawKey(text, x, y, tall, alpha, px)
	text = tostring(text or "")

	local font = GC.GetFont("sub", px or 10.5)
	surface.SetFont(font)

	local textW = surface.GetTextSize(text)
	local bx, by = math.Round(x), math.Round(y)
	local w = math.Round(math.max(ss(19), textW + ss(8)))
	local h = math.Round(tall or ss(19))

	h = h + h % 2

	surface.SetDrawColor(0, 0, 0, 90)
	surface.DrawRect(bx, by, w, h)
	surface.SetDrawColor(A("red", alpha or 66))
	surface.DrawOutlinedRect(bx, by, w, h, math.max(1, ss(1)))
	GC.DrawText(text, font, bx + w * 0.5, by + h * 0.5, C.txFaint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	return w
end

function ix.dlgops.FlatEntry(parent, style, px, inset, paintFrame)
	local entry = parent:Add("ixGratuaEntry")

	entry:SetEntryFont(style or "val", px or 15)
	entry:SetTextInsetRef(inset or 0)
	entry:SetFlat(true, paintFrame)

	return entry
end

function ix.dlgops.DrawPane(x, y, w, h)
	local top, bot = Over(PALETTE.paneTop, 1), Over(PALETTE.paneBot, 1)
	local band = math.max(1, math.floor(h / 48))

	for py = 0, h - 1, band do
		local t = py / math.max(1, h)
		surface.SetDrawColor(Lerp(t, top.r, bot.r), Lerp(t, top.g, bot.g), Lerp(t, top.b, bot.b), 255)
		surface.DrawRect(x, y + py, w, math.min(band, h - py))
	end
end

function ix.dlgops.DrawDottedRule(x, y, w, alpha)
	local dot = A("red", alpha or 36)
	local step = ss(4)
	local seg = math.max(1, ss(2))

	for px = 0, w - 1, step do
		surface.SetDrawColor(dot)
		surface.DrawRect(x + px, y, math.min(seg, w - px), 1)
	end
end

function ix.dlgops.DrawCaption(text, x, y, w, tone)
	local font = GC.GetFont("sub", 10.5)
	local used = ix.dlgops.DrawTracked(tostring(text or ""):utf8upper(), font, x, y, tone or C.txFaint, 0.14)

	local rx = x + used + ss(8)
	if (rx < x + w) then
		surface.SetDrawColor(A("red", 30))
		surface.DrawRect(rx, math.Round(y), x + w - rx, 1)
	end

	return used
end

function ix.dlgops.StateTone(state)
	if (state == "on" or state == "ok") then return C.green end
	if (state == "warn") then return C.amber end
	if (state == "bad") then return C.red end
	if (state == "info") then return C.cyan end

	return C.txFaint
end
