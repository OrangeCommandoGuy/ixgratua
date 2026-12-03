local PLUGIN = PLUGIN

PLUGIN.name = "Display Chat Messages"
PLUGIN.description = "Displays what other characters saying above their heads (toggleable)."
PLUGIN.author = "AleXXX_007 & Aspect™"
PLUGIN.version = 1.2

ix.option.Add("chatDisplayEnabled", ix.type.bool, true, {
	category = "Chat Display"
})

ix.option.Add("chatDisplayLength", ix.type.number, 256, {
	category = "Chat Display",
	min = 10, max = 2048
})

ix.option.Add("chatDisplayDurationPerSymbol", ix.type.number, 0.65, {
	category = "Chat Display",
	min = 0.01, max = 2, decimals = 2
})

ix.option.Add("chatDisplayHoldMax", ix.type.number, 22, {
	category = "Chat Display",
	min = 2, max = 60, decimals = 1
})

ix.option.Add("chatDisplayScale", ix.type.number, 1, {
	category = "Chat Display",
	min = 0.4, max = 2.5, decimals = 2
})

ix.option.Add("chatDisplayOwnDisplayEnabled", ix.type.bool, true, {
	category = "Chat Display"
})

ix.command.Add("StaticCharActionSet", {
	description = "@staticCharActionSet",
	arguments = ix.type.text,
	OnRun = function(self, client, action)
		if (#action > 255) then
			return "@staticCharActionSetTooLong"
		end

		client:SetNetVar("staticAction", action)
		client:NotifyLocalized("staticActionSetMsg")
	end
})

ix.command.Add("StaticCharActionRemove", {
	description = "@staticCharActionRemove",
	OnRun = function(self, client)
		client:SetNetVar("staticAction", nil)
		client:NotifyLocalized("staticActionRemoveMsg")
	end
})

ix.lang.AddTable("english", {
	optChatDisplayEnabled = "Enable chat display",
	optdChatDisplayEnabled = "Whether text should appear above characters' heads when they speak.",
	optChatDisplayLength = "Max chat display length",
	optdChatDisplayLength = "The maximum length of the chat display.",
	optChatDisplayDurationPerSymbol = "Display duration",
	optdChatDisplayDurationPerSymbol = "How long messages linger. Scales with length, but with diminishing returns so a long line does not stay up for a minute.",
	optChatDisplayHoldMax = "Maximum display duration",
	optdChatDisplayHoldMax = "The longest a finished message will stay up for, in seconds, no matter how long it is.",
	optChatDisplayScale = "Display size",
	optdChatDisplayScale = "How large text above characters' heads is drawn.",
	optChatDisplayOwnDisplayEnabled = "Display own messages",
	optdChatDisplayOwnDisplayEnabled = "Whether your own messages should appear above your head.",
	staticCharActionSet = "Set your character's static action",
	staticCharActionRemove = "Remove your character's static action.",
	staticCharActionSetTooLong = "Your character's static action cannot be longer than 255 characters!",
	staticActionSetMsg = "You have set your character's static action.",
	staticActionRemoveMsg = "You have removed your character's static action.",
	chatDisplaySomethingIn = "%s something in %s"
})

ix.lang.AddTable("russian", {
	optChatDisplayEnabled = "Включить отображение чата",
	optdChatDisplayEnabled = "Показывать ли текст над головами персонажей, когда они говорят.",
	optChatDisplayLength = "Макс. длина отображаемого чата",
	optdChatDisplayLength = "Максимальная длина отображаемого сообщения.",
	optChatDisplayDurationPerSymbol = "Длительность показа",
	optdChatDisplayDurationPerSymbol = "Как долго висит сообщение. Растёт вместе с длиной, но всё медленнее, чтобы длинная реплика не висела минуту.",
	optChatDisplayHoldMax = "Макс. длительность показа",
	optdChatDisplayHoldMax = "Сколько секунд максимум висит дописанное сообщение, какой бы длинной ни была реплика.",
	optChatDisplayScale = "Размер отображения",
	optdChatDisplayScale = "Насколько крупно рисуется текст над головами персонажей.",
	optChatDisplayOwnDisplayEnabled = "Показывать свои сообщения",
	optdChatDisplayOwnDisplayEnabled = "Показывать ли ваши собственные сообщения над вашей головой.",
	staticCharActionSet = "Задать статичное действие персонажа",
	staticCharActionRemove = "Убрать статичное действие персонажа.",
	staticCharActionSetTooLong = "Статичное действие персонажа не может быть длиннее 255 символов!",
	staticActionSetMsg = "Вы задали статичное действие персонажа.",
	staticActionRemoveMsg = "Вы убрали статичное действие персонажа.",
	chatDisplaySomethingIn = "%s что-то на языке «%s»"
})

function PLUGIN:PlayerLoadedCharacter(client)
	client:SetNetVar("staticAction", nil)
end

if (SERVER) then return end

local HEAD_FONT = "ixGratuaHeadMessage"
local HEAD_FONT_BIG = "ixGratuaHeadMessageBig"
local HEAD_FONT_SMALL = "ixGratuaHeadMessageSmall"
local HEAD_SCALE = 0.05
local HEAD_RANGE = 300
local TYPE_CPS = 42
local RISE_TIME = 0.28
local HOLD_MIN = 6
local FACE_MIN_FLAT = 12

local stored = PLUGIN.chatDisplay or {}
PLUGIN.chatDisplay = stored

local function DurationFor(length)
	local reveal = length / TYPE_CPS
	local hold = math.Clamp(
		math.sqrt(length) * ix.option.Get("chatDisplayDurationPerSymbol") * 1.6,
		HOLD_MIN,
		ix.option.Get("chatDisplayHoldMax")
	)

	return reveal + hold
end

function PLUGIN:MessageReceived(client, messageInfo)
	if (IsValid(client) and ix.option.Get("chatDisplayEnabled", false)) then
		if (client == LocalPlayer() and !ix.option.Get("chatDisplayOwnDisplayEnabled", true)) then return end

		if (hook.Run("ShouldChatMessageDisplay", client, messageInfo) != false) then
			local class = ix.chat.classes[messageInfo.chatType]
			local maxLen = ix.option.Get("chatDisplayLength")
			local text = messageInfo.text

			if (class.langID) then
				local language = ix.languages:FindByID(class.langID)

				if (!language:PlayerCanSpeakLanguage(LocalPlayer())) then
					text = L("chatDisplaySomethingIn", class.sayType, language.name)
				end
			end

			local textLen = string.utf8len(text)

			if (textLen > maxLen) then
				text = utf8.sub(text, 1, maxLen).."..."
				textLen = maxLen + 3
			end

			local duration = DurationFor(textLen)

			stored[client] = {
				text = text,
				color = class and class.color or color_white,
				fadeTime = duration,
				chatType = messageInfo.chatType,
				born = CurTime(),
				duration = duration
			}
		end
	end
end

local whitelist = {
	["overwatch_radio"] = true,
	["request"] = true,
	["radio"] = true,
	["meL"] = true,
	["meC"] = true,
	["meD"] = true,
	["ic"] = true,
	["me"] = true,
	["w"] = true,
	["wd"] = true,
	["y"] = true,
	["roll"] = true
}

function PLUGIN:ShouldChatMessageDisplay(client, messageInfo)
	if (messageInfo.anonymous) then
		return false
	end

	local class = ix.chat.classes[messageInfo.chatType]

	if (!whitelist[messageInfo.chatType] and (!class or !class.langID)) then
		return false
	end

	if (LocalPlayer():EyePos():DistToSqr(client:EyePos()) >= 300 * 300) then
		return false
	end
end

local function MakeFonts()
	surface.CreateFont(HEAD_FONT, {font = "Sofia Sans", size = 38, weight = 700, extended = true, antialias = true})
	surface.CreateFont(HEAD_FONT_BIG, {font = "Sofia Sans", size = 52, weight = 900, extended = true, antialias = true})
	surface.CreateFont(HEAD_FONT_SMALL, {font = "Sofia Sans", size = 30, weight = 500, extended = true, antialias = true})
end

hook.Add("LoadFonts", "ixGratuaHeadMessageFont", MakeFonts)
MakeFonts()

local STYLES = {
	me  = {font = HEAD_FONT, wrap = 420, italicRule = true, prefix = "* "},
	it  = {font = HEAD_FONT_SMALL, wrap = 460, dim = 0.75, prefix = "* ", noRule = true},
	y   = {font = HEAD_FONT_BIG, wrap = 480, shake = 1.6, lift = 10},
	w   = {font = HEAD_FONT_SMALL, wrap = 340, dim = 0.6}
}

local DEFAULT_STYLE = {font = HEAD_FONT, wrap = 420}

local function StyleFor(chatType)
	return STYLES[chatType] or DEFAULT_STYLE
end

local headTops = {}

function ix.gratua.GetHeadMessageTop(entity)
	local entry = headTops[entity]
	if (!entry or CurTime() - entry.time > 0.25) then return end

	return entry.z
end

local function RevealLine(line, limit)
	local out, used = {}, 0

	for _, run in ipairs(line) do
		if (limit <= 0) then break end

		if (run.text) then
			local n = utf8.len(run.text) or #run.text

			if (n <= limit) then
				out[#out + 1] = run
				limit, used = limit - n, used + n
			else
				out[#out + 1] = {text = utf8.sub(run.text, 1, limit), color = run.color,
					fx = run.fx, font = run.font}
				used, limit = used + limit, 0
			end
		elseif (!run.newline) then
			out[#out + 1] = run
		end
	end

	return out, used
end

local function GlyphTotal(lines)
	local total = 0

	for _, line in ipairs(lines) do
		for _, run in ipairs(line) do
			if (run.text) then
				total = total + (utf8.len(run.text) or #run.text)
			end
		end
	end

	return total
end

local function HeadPlane(pos, camPos, upright)
	local dir = pos - camPos

	if (dir:Length2D() < FACE_MIN_FLAT) then return upright end

	local ang = dir:Angle()
	ang:RotateAroundAxis(ang:Forward(), 90)
	ang:RotateAroundAxis(ang:Right(), 90)

	return ang
end

local function DrawHeadMessage(entity, info, color, alpha, pos, ang, chatType)
	local text = info.text
	if (!text or text == "" or alpha <= 1 or !pos) then return end

	local style = StyleFor(chatType)
	local scale = HEAD_SCALE * ix.option.Get("chatDisplayScale", 1)
	local age = CurTime() - (info.born or 0)

	if (info.wrapFor != style.wrap or !info.lines) then
		local runs = ix.gratua.ParseMarkup(style.prefix and (style.prefix..text) or text)

		info.lines = ix.gratua.WrapRuns(runs, style.font, style.wrap)
		info.total = GlyphTotal(info.lines)
		info.wrapFor = style.wrap
	end

	local lines = info.lines
	local total = info.total

	local shownChars = math.min(total, math.floor(age * TYPE_CPS))
	if (shownChars < 1) then return end

	local rise = 1 - math.Clamp(age / RISE_TIME, 0, 1)
	local closing = 1 - math.Clamp((info.fadeTime or 1) / 0.4, 0, 1)
	local yOff = rise * -26 + closing * 14

	if (style.lift) then
		pos = pos + Vector(0, 0, style.lift * 0.1)
	end

	surface.SetFont(style.font)

	local _, lineH = surface.GetTextSize("W")
	local widest = 0

	for i = 1, #lines do
		widest = math.max(widest, ix.gratua.RunsWidth(lines[i], style.font))
	end

	local a = alpha * (style.dim or 1) * (1 - closing)
	local shake = style.shake and style.shake or 0
	local blockH = #lines * (lineH + 4)

	local top = -blockH + yOff

	headTops[entity] = {z = pos.z - top * scale, time = CurTime()}

	cam.Start3D2D(pos, ang, scale)
	cam.IgnoreZ(true)

	local y = top
	local remaining = shownChars
	local baseColor = Color(color.r, color.g, color.b)
	local caretW = 0

	for i = 1, #lines do
		if (remaining <= 0) then break end

		local visible, used = RevealLine(lines[i], remaining)
		remaining = remaining - used

		local lineW = ix.gratua.RunsWidth(visible, style.font)
		local sx = (shake > 0) and (math.sin(CurTime() * 34 + i) * shake) or 0

		ix.gratua.DrawRuns(
			visible,
			style.font,
			sx - lineW * 0.5,
			y,
			baseColor,
			nil,
			{alpha = a, shadow = 2}
		)

		caretW = lineW
		y = y + lineH + 4
	end

	if (shownChars < total) then
		surface.SetDrawColor(color.r, color.g, color.b, a)
		surface.DrawRect(caretW * 0.5 + 4, y - lineH - 2, 3, lineH)
	end

	if (!style.noRule) then
		local ruleW = widest * math.Clamp(shownChars / math.max(total, 1), 0.15, 1)
		surface.SetDrawColor(color.r, color.g, color.b, a * (style.italicRule and 0.7 or 0.45))
		surface.DrawRect(-ruleW * 0.5, y + 2, ruleW, 2)
	end

	cam.IgnoreZ(false)
	cam.End3D2D()
end

function PLUGIN:HUDPaint() end

function PLUGIN:PostDrawTranslucentRenderables(bSkybox)
	if (bSkybox) then return end

	local client = LocalPlayer()
	if (!IsValid(client)) then return end

	local clientPos = client:EyePos()
	local camPos = EyePos()
	local upright = EyeAngles()
	upright:RotateAroundAxis(upright:Forward(), 90)
	upright:RotateAroundAxis(upright:Right(), 90)
	upright = Angle(0, upright.y, 90)

	for _, target in ipairs(player.GetAll()) do
		local action = target:GetNetVar("staticAction")

		if (action and !stored[target]) then
			local pos = hook.Run("GetTypingIndicatorPosition", target)
			local distSqr = pos and clientPos:DistToSqr(pos)

			if (distSqr and distSqr <= HEAD_RANGE * HEAD_RANGE) then
				local faction = ix.faction.Get(target:Team())
				local accent = faction and faction.color or ix.gratua.colors.red

				target.ixActionInfo = target.ixActionInfo or {}
				local held = target.ixActionInfo

				if (held.text != action) then
					held.text, held.born, held.fadeTime = action, CurTime(), 99
				end

				DrawHeadMessage(
					target,
					held,
					accent,
					255 * (1 - distSqr * 0.003 * 0.003),
					pos,
					HeadPlane(pos, camPos, upright),
					"me"
				)
			end
		end
	end

	if (!ix.option.Get("chatDisplayEnabled", false) or !stored or table.IsEmpty(stored)) then return end

	local toRem = {}

	for target, info in pairs(stored) do
		if (IsValid(target)) then
			local pos = hook.Run("GetTypingIndicatorPosition", target)
			local distSqr = pos and clientPos:DistToSqr(pos)

			if (distSqr and distSqr <= HEAD_RANGE * HEAD_RANGE) then
				local alpha = 255 * (1 - distSqr * 0.003 * 0.003) * math.min(info.fadeTime, 1)

				DrawHeadMessage(
					target,
					info,
					info.color or ix.gratua.colors.tx,
					alpha,
					pos,
					HeadPlane(pos, camPos, upright),
					info.chatType
				)

				info.fadeTime = info.fadeTime - FrameTime()

				if (info.fadeTime <= 0) then
					toRem[#toRem + 1] = target
				end
			else
				toRem[#toRem + 1] = target
			end
		else
			toRem[#toRem + 1] = target
		end
	end

	for i = 1, #toRem do
		stored[ toRem[i] ] = nil
	end
end
