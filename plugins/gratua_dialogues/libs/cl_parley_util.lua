ix.dialogues = ix.dialogues or {}

local GC = ix.gratua

ix.dialogues.ParleyColor = GC.MarkupColor
ix.dialogues.ParseMarkup = GC.ParseMarkup
ix.dialogues.WrapMarkup = GC.WrapMarkup
ix.dialogues.RevealDuration = GC.MarkupRevealDuration
ix.dialogues.RevealedCount = GC.MarkupRevealedCount
ix.dialogues.GlyphTypeSound = GC.MarkupGlyphSound
ix.dialogues.GlyphTypeBlip = GC.MarkupGlyphSound
ix.dialogues.GlyphAt = GC.MarkupGlyphAt
ix.dialogues.HitMarkers = GC.MarkupHitMarkers
ix.dialogues.DrawMarkupLine = GC.DrawMarkupLine

ix.dialogues.DEFAULT_TYPE_SOUND = "gratua/bank/katanazero/sound_npc_dialogue_generic_01.wav"

function ix.dialogues.TypeSounds()
	local out, seen = {}, {}

	local function Add(p)
		if (p and !seen[p]) then
			seen[p] = true
			out[#out + 1] = p
		end
	end

	Add(ix.dialogues.DEFAULT_TYPE_SOUND)

	for _, f in ipairs(file.Find("sound/gratua/bank/katanazero/sound_npc_dialogue_*.wav", "GAME") or {}) do
		Add("gratua/bank/katanazero/"..f)
	end

	return out
end

local ATTR_COLOR = {fis = "red", mot = "amber", psy = "purple", int = "cyan"}
local ATTR_KEY = {
	fis = "dlgvAttrFis",
	mot = "dlgvAttrMot",
	psy = "dlgvAttrPsy",
	int = "dlgvAttrInt"
}

function ix.dialogues.AttrColor(attr)
	return ix.dialogues.ParleyColor(ATTR_COLOR[attr] or "red")
end

local ROSTER_PSY = Color(122, 150, 190)

function ix.dialogues.RosterAttrColor(attr)
	if (attr == "psy") then return ROSTER_PSY end
	return ix.dialogues.AttrColor(attr)
end

function ix.dialogues.AttrRu(attr)
	return ATTR_KEY[attr] and L(ATTR_KEY[attr]) or ""
end

local D2 = {
	[2] = 1,
	[3] = 2,
	[4] = 3,
	[5] = 4,
	[6] = 5,
	[7] = 6,
	[8] = 5,
	[9] = 4,
	[10] = 3,
	[11] = 2,
	[12] = 1
}

function ix.dialogues.Odds(target, modifier)
	if (ix.skill and ix.skill.Odds) then
		return ix.skill.Odds(target, modifier)
	end

	local need = math.ceil((tonumber(target) or 0) - (tonumber(modifier) or 0))
	local count = 0

	for sum = 2, 12 do
		if (sum >= need) then
			count = count + D2[sum]
		end
	end

	return math.floor(math.Clamp(count / 36, 1 / 36, 35 / 36) * 100 + 0.5)
end

ix.dialogues.REGARD_BANDS = {
	{0, "dlgpRegardHostile", "HOSTILE"},
	{28, "dlgpRegardWary", "WARY"},
	{50, "dlgpRegardIntrigued", "INTRIGUED"},
	{68, "dlgpRegardRespect", "RESPECT"},
	{85, "dlgpRegardGratitude", "GRATITUDE"}
}

function ix.dialogues.RegardBand(value)
	value = tonumber(value) or 0

	local band = ix.dialogues.REGARD_BANDS[1]

	for _, b in ipairs(ix.dialogues.REGARD_BANDS) do
		if (value >= b[1]) then
			band = b
		end
	end

	return L(band[2]), band[3]
end

ix.dialogues.PORTRAIT_FITS = {"cover", "stretch"}

function ix.dialogues.PortraitUV(matW, matH, panelW, panelH, frame)
	frame = istable(frame) and frame or {}

	local zoom = math.max(0.25, tonumber(frame.zoom) or 1)
	local uSpan, vSpan = 1, 1

	matW, matH = tonumber(matW) or 0, tonumber(matH) or 0
	panelW, panelH = tonumber(panelW) or 0, tonumber(panelH) or 0

	if (frame.fit != "stretch" and matW > 0 and matH > 0 and panelW > 0 and panelH > 0) then
		local matAspect, panelAspect = matW / matH, panelW / panelH

		if (matAspect > panelAspect) then
			uSpan = panelAspect / matAspect
		else
			vSpan = matAspect / panelAspect
		end
	end

	uSpan = math.min(1, uSpan / zoom)
	vSpan = math.min(1, vSpan / zoom)

	local slackU, slackV = (1 - uSpan) * 0.5, (1 - vSpan) * 0.5
	local cu = 0.5 + slackU * math.Clamp(tonumber(frame.x) or 0, -1, 1)
	local cv = 0.5 + slackV * math.Clamp(tonumber(frame.y) or 0, -1, 1)

	return cu - uSpan * 0.5, cv - vSpan * 0.5, cu + uSpan * 0.5, cv + vSpan * 0.5
end

ix.dialogues.IDLE_ENERGY = 0.14

function ix.dialogues.EnergyAt(analysis, elapsed)
	if (!istable(analysis)) then return nil end

	local level = analysis.level
	local rate = tonumber(analysis.rate) or 0
	local peak = tonumber(analysis.peak) or 0

	if (!istable(level) or #level == 0 or rate <= 0 or peak <= 0) then return nil end

	elapsed = math.max(0, tonumber(elapsed) or 0)

	local index = math.floor(elapsed * rate) + 1
	if (index > #level) then return 0 end

	return math.Clamp((level[index] or 0) / peak, 0, 1)
end

function ix.dialogues.SpeechEnergy(sound, startedAt, revealFrac)
	local idle = ix.dialogues.IDLE_ENERGY + 0.05 * math.sin(CurTime() * 2.1)

	if (!isstring(sound) or sound == "" or sound == "false") then
		if (revealFrac and revealFrac > 0 and revealFrac < 1) then
			return math.max(idle, 0.35 + 0.3 * math.sin(CurTime() * 17))
		end

		return idle
	end

	local analysis = ix.subtitles and ix.subtitles.Analyse and ix.subtitles.Analyse(sound) or nil
	local energy = ix.dialogues.EnergyAt(analysis, CurTime() - (startedAt or 0))

	if (energy) then return math.max(idle * 0.5, energy) end

	local duration = (analysis and analysis.duration) or 0
	local elapsed = CurTime() - (startedAt or 0)

	if (duration > 0 and elapsed >= 0 and elapsed <= duration) then
		return math.max(idle, 0.4 + 0.28 * math.sin(CurTime() * 19))
	end

	if (revealFrac and revealFrac > 0 and revealFrac < 1) then
		return math.max(idle, 0.4 + 0.28 * math.sin(CurTime() * 19))
	end

	return idle
end

function ix.dialogues.ParleyLoc(text)
	text = tostring(text or "")
	if (text:sub(1, 1) == "@" and L) then
		return L(text:sub(2))
	end

	return text
end
