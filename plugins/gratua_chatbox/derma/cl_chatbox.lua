local mainColor = Color(223, 62, 50)
local backMainColor = Color(201, 50, 35)
local backgroundColor = Color(22, 22, 22)

local PLUGIN = PLUGIN or ix.plugin.list["gratua_chatbox"]

local animationTime = 0.5
local chatBorder = 32
local sizingBorder = 20

local function GrabSize()
	return math.max(sizingBorder, ix.gratua.Scale(22))
end
local maxChatEntries = 100

local function TipScale()
	return ix.option.Get("chatTipScale", 1)
end

local function TipFont(style, px)
	local GC = ix.gratua

	return GC.GetFont(style or "cond", px * TipScale())
end

local function TipPx(px)
	return math.max(1, ix.gratua.Scale(px * TipScale()))
end

local function TipChipHeight()
	surface.SetFont(TipFont("cond", 13))

	local _, textHeight = surface.GetTextSize("W")

	return textHeight + TipPx(8)
end

local function DrawPreviewChip(x, y, text, color)
	local GC = ix.gratua
	local font = TipFont("cond", 13)

	surface.SetFont(font)
	local textWidth, textHeight = surface.GetTextSize(text)
	local width = textWidth + TipPx(14)
	local height = textHeight + TipPx(8)

	if (GC) then
		local n = GC.Notch(TipPx(5), "tr")
		GC.DrawNotchedRect(x, y, width, height, GC.WithAlpha(GC.colors.ink, 235), n)
		GC.DrawNotchedBorder(x, y, width, height, GC.WithAlpha(color or GC.colors.red, 170), TipPx(1), n)
	else
		surface.SetDrawColor(backgroundColor)
		surface.DrawRect(x, y, width, height)
	end

	surface.SetTextColor(GC and GC.colors.tx or color_white)
	surface.SetTextPos(x + width * 0.5 - textWidth * 0.5, y + height * 0.5 - textHeight * 0.5)
	surface.DrawText(text)

	return width
end

local function DrawCommStat(panel, width, height, alpha)
	local GC = ix.gratua
	local h = panel.commStatH or 0

	if (h < 1 or height < h * 2) then
		return
	end

	local c = GC.colors
	local padL = GC.Scale(20)
	local topPad = GC.Scale(34)
	local lineH = GC.Scale(18)
	local gap = GC.Scale(4)
	local dotR = GC.Scale(4)
	local condFont = GC.GetFont("cond", 15)
	local aurFont = GC.GetFont("aur", 11)

	local tabs = panel.tabs
	local channelCount = tabs and table.Count(tabs:GetTabs()) or 0
	local activeChannel = (tabs and tabs:GetActiveTabID()) or "—"
	local prefix = IsValid(panel.prefix) and panel.prefix:GetText() or ""

	if (prefix == "") then
		prefix = tostring(activeChannel)
	end

	local function Line(y, dotColor, bPulse, key, value, valueColor, aur)
		local cy = y + lineH * 0.5
		local pulse = bPulse and (0.4 + 0.6 * math.abs(math.sin(CurTime() * 2.2))) or 1

		GC.DrawPoly({
			{x = padL + dotR, y = cy - dotR, u = 0, v = 0},
			{x = padL + dotR * 2, y = cy, u = 0, v = 0},
			{x = padL + dotR, y = cy + dotR, u = 0, v = 0},
			{x = padL, y = cy, u = 0, v = 0}
		}, GC.WithAlpha(dotColor, alpha * pulse))

		local x = padL + dotR * 2 + GC.Scale(12)
		GC.DrawText(key, condFont, x, cy, GC.WithAlpha(c.red, alpha), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		surface.SetFont(condFont)
		x = x + surface.GetTextSize(key) + GC.Scale(10)

		GC.DrawText(
			tostring(value):utf8upper(),
			condFont,
			x,
			cy,
			GC.WithAlpha(valueColor, alpha),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
		GC.DrawText(
			aur,
			aurFont,
			width - padL,
			cy,
			GC.WithAlpha(c.txFaint, alpha),
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	end

	Line(
		topPad,
		c.red,
		true,
		L("chatRadioChannels"),
		activeChannel,
		c.cyan,
		channelCount..(channelCount == 1 and " CHANNEL LIVE" or " CHANNELS LIVE")
	)
	Line(topPad + lineH + gap, c.green, false, L("chatTransmission"), prefix, c.green, "PTT · OPEN MIC")
end

local function DrawTransmissionRail(x, y, w, h, dim, hot)
	local GC = ix.gratua
	if (w <= 0) then return end

	local step = math.max(2, GC.Scale(7))
	local barW = math.max(1, GC.Scale(2))
	local t = CurTime()
	local px = x

	while (px < x + w) do
		local u = (px - x) / GC.Scale(70)
		local s = math.Clamp((math.sin(u * 6 - t * 5) + math.sin(u * 13 - t * 3)) * 0.25 + 0.5, 0, 1)
		local bh = math.max(GC.Scale(2), h * (0.18 + 0.82 * s))
		surface.SetDrawColor(s > 0.72 and hot or dim)
		surface.DrawRect(px, y + h - bh, barW, bh)
		px = px + step
	end
end

local function DrawChatHead(panel, width, alpha)
	local GC = ix.gratua
	local c = GC.colors
	local tabH = GC.Scale(26)
	local slant = GC.Scale(16)
	local pad = GC.Scale(12)

	surface.SetFont(GC.GetFont("disp", 18))
	local tw = surface.GetTextSize(L("chatCommsTitle"))
	local aw = GC.AurTextSize("COMMS · CHAT", GC.GetFont("aur", 11))
	local tabW = pad + tw + GC.Scale(10) + aw + pad + slant

	GC.DrawPoly({
		{x = 0, y = 0, u = 0, v = 0},
		{x = tabW, y = 0, u = 0, v = 0},
		{x = tabW - slant, y = tabH, u = 0, v = 0},
		{x = 0, y = tabH, u = 0, v = 0}
	}, GC.WithAlpha(c.red, alpha))

	GC.DrawText(
		L("chatCommsTitle"),
		GC.GetFont("disp", 18),
		pad,
		tabH * 0.5,
		GC.WithAlpha(c.ink, alpha),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
	GC.DrawAurText(
		"COMMS · CHAT",
		GC.GetFont("aur", 11),
		pad + tw + GC.Scale(10),
		tabH * 0.5 + GC.Scale(1),
		GC.WithAlpha(c.ink, alpha * 0.72),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	local railX, railW = tabW + GC.Scale(8), width - tabW - GC.Scale(44)
	DrawTransmissionRail(
		railX,
		tabH * 0.5 - GC.Scale(7),
		railW,
		GC.Scale(14),
		GC.WithAlpha(c.redLine, alpha * 0.7),
		GC.WithAlpha(c.red, alpha)
	)
end

local CHANNELS = {
	ic                   = {tag = "chatChanIC",      clr = "tx",      icon = "ic",         body = "tx"},
	ooc                  = {tag = "chatChanOOC",     clr = "cyan",    icon = "ooc",        body = "cyanBody"},
	looc                 = {tag = "chatChanLOOC",    clr = "cyan",    icon = "looc",       body = "cyanBody"},
	me                   = {tag = "chatChanMe",      clr = "amber",   icon = "me",         body = "amberBody", italic = true},
	meC                  = {tag = "chatChanMe",      clr = "amber",   icon = "me",         body = "amberBody", italic = true},
	meL                  = {tag = "chatChanMe",      clr = "amber",   icon = "me",         body = "amberBody", italic = true},
	meD                  = {tag = "chatChanMe",      clr = "amber",   icon = "me",         body = "amberBody", italic = true},
	it                   = {tag = "chatChanIt",      clr = "violet",  icon = "it",         body = "violetBody", italic = true},
	yell                 = {tag = "chatChanYell",    clr = "redHot",  icon = "yell",       body = "redBody"},
	y                    = {tag = "chatChanYell",    clr = "redHot",  icon = "yell",       body = "redBody"},
	whisper              = {tag = "chatChanWhisper", clr = "txFaint", icon = "whisper",    body = "whisperBody"},
	w                    = {tag = "chatChanWhisper", clr = "txFaint", icon = "whisper",    body = "whisperBody"},
	wd                   = {tag = "chatChanWhisper", clr = "txFaint", icon = "whisper",    body = "whisperBody"},
	pm                   = {tag = "chatChanPM",      clr = "green",   icon = "pm",         body = "greenBody"},
	clan                 = {tag = "chatChanClan",    clr = "green",   icon = "clan",       body = "greenBody"},
	radio                = {tag = "chatChanRadio",   clr = "cyan",    icon = "radio",      body = "radioBody"},
	radio_eavesdrop      = {tag = "chatChanRadio",   clr = "cyan",    icon = "radio",      body = "radioBody"},
	radio_eavesdrop_yell = {tag = "chatChanRadio",   clr = "cyan",    icon = "radio",      body = "radioBody"},
	overwatch_radio      = {tag = "chatChanRadio",   clr = "hot",     icon = "broadcast",  body = "hotBody"},
	request              = {tag = "chatChanIC",      clr = "hot",     icon = "request",    body = "hotBody"},
	roll                 = {tag = "chatChanIC",      clr = "amber",   icon = "roll",       body = "amberBody"},
	connect              = {tag = "chatChanSystem",  clr = "green",   icon = "connect",    body = "greenBody"},
	disconnect           = {tag = "chatChanSystem",  clr = "red",     icon = "disconnect", body = "redBody"}
}

local BODY = {
	cyanBody    = Color(150, 214, 224),
	amberBody   = Color(233, 190, 132),
	violetBody  = Color(196, 168, 233),
	redBody     = Color(240, 158, 148),
	greenBody   = Color(166, 214, 156),
	radioBody   = Color(128, 196, 208),
	hotBody     = Color(240, 178, 140),
	whisperBody = Color(150, 140, 146)
}

local function ChannelInfo()
	local cls = CHAT_CLASS

	return cls and CHANNELS[cls.uniqueID] or nil, cls
end

local function ChannelColors()
	local GC = ix.gratua
	local info, cls = ChannelInfo()

	if (!info) then
		local accent = (cls and cls.color) or GC.colors.txDim
		return accent, cls and cls.color or GC.colors.txDim, "system", false
	end

	local accent = GC.colors[info.clr] or GC.colors.red
	local body = BODY[info.body] or GC.colors[info.body] or GC.colors.txDim

	return accent, body, info.icon, info.italic
end

local function InputChannelIcon(chatClass)
	local info = CHANNELS[chatClass]
	return info and info.icon or "ic"
end

local function InputChannelLabel(chatClass)
	if (!chatClass) then return L("chatChanIC") end
	local info = CHANNELS[chatClass]
	return info and L(info.tag) or tostring(chatClass):utf8upper()
end

local PANEL = {}

AccessorFunc(PANEL, "fadeDelay", "FadeDelay", FORCE_NUMBER)
AccessorFunc(PANEL, "fadeDuration", "FadeDuration", FORCE_NUMBER)

function PANEL:Init()
	self.text = ""
	self.alpha = 255
	self.introFrac = 1
	self.fadeDelay = 15
	self.fadeDuration = 5
end

function PANEL:Rewrap(width)
	local GC = ix.gratua

	width = width or self:GetWide()

	if (width < 8) then return end

	self.wrapWidth = width
	self.lines = GC.WrapRuns(self.runs, self.font, width)
	self.lineH = math.max(GC.MarkupLineHeight(self.runs, self.font), 1)

	self:SetTall(math.max(#self.lines, 1) * self.lineH)
end

function PANEL:SetRuns(runs, font, color, accent)
	local GC = ix.gratua

	self.runs = runs
	self.font = font
	self.color = color or GC.colors.txDim
	self.accent = accent or GC.colors.red
	self.born = CurTime()

	self:Rewrap(self:GetWide())

	self.introFrac = 0
	self:CreateAnimation(0.35, {
		index = 8,
		target = {introFrac = 1},
		easing = "outQuint"
	})

	timer.Simple(self.fadeDelay, function()
		if (!IsValid(self)) then
			return
		end

		self:CreateAnimation(self.fadeDuration, {
			index = 3,
			target = {alpha = 0}
		})
	end)

	local parent = self:GetParent()
	if (!parent) then return end
	local parentParent = parent:GetParent()
	if (!parentParent) then return end
	if (!parentParent.ScrollToBottom) then return end

	if (!ix.option.Get("disableAutoScrollChat", false)) then
		self:GetParent():GetParent():ScrollToBottom()
	end
end

function PANEL:PerformLayout(width, height)
	if (IsValid(ix.gui.chat) and ix.gui.chat.bSizing) then return end
	if (!self.runs or width == self.wrapWidth) then return end

	self:Rewrap(width)
end

function PANEL:Paint(width, height)
	if (!self.lines) then return end

	local GC = ix.gratua
	local newAlpha

	if (IsValid(ix.gui.characterMenu)) then
		newAlpha = math.min(255 - ix.gui.characterMenu.currentAlpha, self.alpha)
	elseif (IsValid(ix.gui.menu)) then
		newAlpha = math.min(255 - ix.gui.menu.currentAlpha, self.alpha)
	elseif (ix.gui.chat:GetActive()) then
		newAlpha = math.max(ix.gui.chat.alpha, self.alpha)
	else
		newAlpha = self.alpha
	end

	local intro = self.introFrac or 1
	newAlpha = newAlpha * intro

	if (newAlpha < 1) then
		return
	end

	local slideX = GC.Scale(12) * (1 - intro)
	local lineH = self.lineH or 1
	local bOutline = ix.option.Get("chatOutline", false)
	local stroke = math.max(1, GC.Scale(1))
	local icons = GC.Icons()
	local y = 0

	for i = 1, #self.lines do
		GC.DrawRuns(self.lines[i], self.font, slideX, y, self.color, nil, {
			alpha = newAlpha,
			shadow = !bOutline and stroke or nil,
			outline = bOutline and stroke or nil,
			iconSet = icons,
			lineH = lineH
		})

		y = y + lineH
	end
end

vgui.Register("ixChatMessage", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "bActive", "Active", FORCE_BOOL)
AccessorFunc(PANEL, "bUnread", "Unread", FORCE_BOOL)

function PANEL:Init()
	self:SetFont("ixChatFont")
	self:SetContentAlignment(5)

	self.unreadAlpha = 0
end

function PANEL:SetUnread(bValue)
	self.bUnread = bValue

	self:CreateAnimation(animationTime, {
		index = 4,
		target = {unreadAlpha = bValue and 1 or 0},
		easing = "outQuint"
	})
end

function PANEL:SizeToContents()
	local width, height = self:GetContentSize()
	self:SetSize(width + SScaleMin(12 / 3), height + SScaleMin(6 / 3))
end

function PANEL:Paint(width, height)
	local GC = ix.gratua

	if (!GC) then
		surface.SetDrawColor(self:GetActive() and mainColor or Color(0, 0, 0, 100))
		surface.DrawRect(0, 0, width, height)
		return
	end

	if (self:GetActive()) then
		surface.SetDrawColor(GC.colors.red)
		surface.DrawRect(0, 0, width, height)
		self:SetTextColor(GC.colors.ink)
	else
		surface.SetDrawColor(GC.WithAlpha(GC.colors.ink, 140))
		surface.DrawRect(0, 0, width, height)
		self:SetTextColor(self:IsHovered() and GC.colors.tx or GC.colors.txDim)
	end

	if (self.unreadAlpha and self.unreadAlpha > 0) then
		surface.SetDrawColor(GC.WithAlpha(GC.colors.amber, self.unreadAlpha * 255))
		surface.DrawRect(0, height - GC.Scale(2), width, GC.Scale(2))
	end
end

vgui.Register("ixChatboxTabButton", PANEL, "DButton")

PANEL = {}

function PANEL:Init()
	self.buttons = self:Add("Panel")
	self.buttons:Dock(TOP)
	self.buttons:DockPadding(1, 1, 0, 0)
	self.buttons.OnMousePressed = ix.util.Bind(ix.gui.chat, ix.gui.chat.OnMousePressed)
	self.buttons.OnMouseReleased = ix.util.Bind(ix.gui.chat, ix.gui.chat.OnMouseReleased)
	self.buttons.Paint = function(this, w, h)
		local GC = ix.gratua

		if (!GC) then
			surface.SetDrawColor(Color(22, 22, 22, 100))
			surface.DrawRect(0, 0, w, h)
			return
		end

		surface.SetDrawColor(GC.WithAlpha(GC.colors.ink, 150))
		surface.DrawRect(0, 0, w, h)

		GC.DrawTickRail(0, h - GC.Scale(3), w, GC.Scale(3), GC.WithAlpha(GC.colors.redLine, 120))
	end

	self.tabs = {}
end

function PANEL:GetTabs()
	return self.tabs
end

function PANEL:AddTab(id, filter)
	local button = self.buttons:Add("ixChatboxTabButton")
	button:Dock(LEFT)
	button:SetText(id)
	button:SetActive(false)
	button:SetMouseInputEnabled(true)
	button:SizeToContents()

	button.DoClick = function(this)
		self:SetActiveTab(this:GetText())
	end

	local panel = self:Add("ixChatboxHistory")
	panel:SetButton(button)
	panel:SetID(id)
	panel:Dock(FILL)
	panel:SetVisible(false)
	panel:SetFilter(filter or {})

	button.DoRightClick = function(this)
		ix.gui.chat:OnTabRightClick(this, panel, id)
	end

	self.tabs[id] = panel
	return panel
end

function PANEL:RemoveTab(id)
	local tab = self.tabs[id]

	if (!tab) then
		return
	end

	tab:GetButton():Remove()
	tab:Remove()

	self.tabs[id] = nil

	if (table.IsEmpty(self.tabs)) then
		self:AddTab(L("chat"), {})
		self:SetActiveTab(L("chat"))
	elseif (id == self:GetActiveTabID()) then
		self:SetActiveTab(next(self.tabs))
	end
end

function PANEL:RenameTab(id, newID)
	local tab = self.tabs[id]

	if (!tab) then
		return
	end

	tab:GetButton():SetText(newID)
	tab:GetButton():SizeToContents()

	self.tabs[id] = nil
	self.tabs[newID] = tab
end

function PANEL:SetActiveTab(id)
	local tab = self.tabs[id]

	if (!tab) then
		error("attempted to set non-existent active tab")
	end

	for _, v in ipairs(self.buttons:GetChildren()) do
		v:SetActive(v:GetText() == id)
	end

	for _, v in pairs(self.tabs) do
		v:SetVisible(v:GetID() == id)
	end

	tab:GetButton():SetUnread(false)

	self.activeTab = id
	self:OnTabChanged(tab)
end

function PANEL:GetActiveTabID()
	return self.activeTab
end

function PANEL:GetActiveTab()
	return self.tabs[self.activeTab]
end

function PANEL:OnTabChanged(panel)
end

vgui.Register("ixChatboxTabs", PANEL, "EditablePanel")

PANEL = {}

AccessorFunc(PANEL, "filter", "Filter")
AccessorFunc(PANEL, "id", "ID", FORCE_STRING)
AccessorFunc(PANEL, "button", "Button")

function PANEL:Init()
	self:DockMargin(SScaleMin(4 / 3), SScaleMin(2 / 3), SScaleMin(4 / 3), SScaleMin(4 / 3))
	self:SetPaintedManually(true)

	local bar = self:GetVBar()
	bar:SetWide(0)

	self.entries = {}
	self.filter = {}
end

DEFINE_BASECLASS("Panel")
function PANEL:SetVisible(bState)
	self:GetCanvas():SetVisible(bState)
	BaseClass.SetVisible(self, bState)
end

DEFINE_BASECLASS("DScrollPanel")
function PANEL:PerformLayout(width, height)
	local bar = self:GetVBar()
	local bScroll = !ix.gui.chat:GetActive() or bar.Scroll == bar.CanvasSize

	BaseClass.PerformLayout(self, width, height)

	if (bScroll) then
		self:ScrollToBottom()
	end
end

function PANEL:ScrollToBottom()
	local bar = self:GetVBar()
	bar:SetScroll(bar.CanvasSize)
end

local function EmitText(runs, text, color, font, hlFont, italic)
	local GC = ix.gratua
	local base = italic and hlFont or font

	local function Push(chunk, chunkFont)
		if (chunk == "") then return end

		for _, run in ipairs(GC.ParseMarkup(chunk)) do
			run.font = run.font or chunkFont
			run.color = run.color or color
			runs[#runs + 1] = run
		end
	end

	local pos = 1

	while (true) do
		local s, e = text:find("%b**", pos)

		if (!s) then break end

		local inner = text:sub(s + 1, e - 1)

		if (inner:find("%S")) then
			Push(text:sub(pos, s - 1), base)
			Push(inner, hlFont)
		else
			Push(text:sub(pos, e), base)
		end

		pos = e + 1
	end

	Push(text:sub(pos), base)
end

local function BuildRuns(elements, ctx)
	local GC = ix.gratua
	local c = GC.colors
	local scale = ix.option.Get("chatFontScale", 1.5)

	local bodyFont = GC.GetFont("cond", math.Round(10 * scale))
	local hlFont = GC.GetFont("label", math.Round(10 * scale))
	local metaFont = GC.GetFont("label", math.max(8, math.Round(6 * scale)))
	local iconSize = math.Round(GC.Scale(11 * scale))
	local iconLead = math.Round(iconSize * 0.34)
	local iconGap = math.Round(iconSize * 0.28)

	local runs = {}

	runs[#runs + 1] = {text = ctx.stamp, font = metaFont, color = c.txFaint}

	if (ctx.iconKey and GC.HasIcon(ctx.iconKey)) then
		runs[#runs + 1] = {icon = ctx.iconKey, size = iconSize, lead = iconLead, pad = iconGap,
			color = ctx.bodyColor}
	end

	local current = ctx.bodyColor

	for _, v in ipairs(elements) do
		if (type(v) == "IMaterial") then
			local key = GC.IconKeyForMaterial(v)

			if (key) then
				runs[#runs + 1] = {icon = key, size = iconSize, pad = iconGap, color = ctx.bodyColor}
			end
		elseif (istable(v) and v.r and v.g and v.b) then
			if (!ctx.bClassMsg) then
				current = v
			end
		elseif (type(v) == "Player") then
			runs[#runs + 1] = {text = v:GetName(), font = hlFont, color = team.GetColor(v:Team())}
			current = ctx.bodyColor
		else
			EmitText(runs, tostring(v), current, bodyFont, hlFont, ctx.italic)
		end
	end

	return runs, bodyFont
end

function PANEL:AddLine(elements, bShouldScroll)
	local accent, bodyColor, iconKey, italic = ChannelColors()

	local ctx = {
		stamp = os.date("%H:%M"),
		accent = accent,
		bodyColor = bodyColor,
		iconKey = iconKey,
		italic = italic,
		bClassMsg = CHAT_CLASS != nil
	}

	local runs, bodyFont = BuildRuns(elements, ctx)

	local panel = self:Add("ixChatMessage")
	panel:Dock(TOP)
	panel:DockMargin(SScaleMin(10 / 3), 0, SScaleMin(10 / 3), 0)
	panel:InvalidateParent(true)

	panel.elements = elements
	panel.ctx = ctx

	panel:SetRuns(runs, bodyFont, bodyColor, accent)

	if (#self.entries >= maxChatEntries) then
		local oldPanel = table.remove(self.entries, 1)

		if (IsValid(oldPanel)) then
			oldPanel:Remove()
		end
	end

	self.entries[#self.entries + 1] = panel

	return panel
end

function PANEL:RestyleAll()
	for i = 1, #self.entries do
		local panel = self.entries[i]

		if (IsValid(panel) and panel.elements and panel.ctx) then
			local runs, bodyFont = BuildRuns(panel.elements, panel.ctx)

			panel:SetRuns(runs, bodyFont, panel.ctx.bodyColor, panel.ctx.accent)
		end
	end

	self:InvalidateLayout(true)
end

vgui.Register("ixChatboxHistory", PANEL, "DScrollPanel")

PANEL = {}
DEFINE_BASECLASS("DTextEntry")

function PANEL:Init()
	self:SetFont("ixChatFont")
	self:SetUpdateOnType(true)
	self:SetHistoryEnabled(true)

	self.History = ix.chat.history
	self.m_bLoseFocusOnClickAway = false
end

function PANEL:SetFont(font)
	BaseClass.SetFont(self, font)

	surface.SetFont(font)
	local _, height = surface.GetTextSize("W@")

	self:SetTall(height + SScaleMin(8 / 3))
end

function PANEL:AllowInput(newCharacter)
	local text = self:GetText()
	local maxLength = ix.config.Get("chatMax")

	if (string.len(text..newCharacter) > maxLength) then
		surface.PlaySound("common/talk.wav")
		return true
	end
end

function PANEL:Think()
	local text = self:GetText()
	local maxLength = ix.config.Get("chatMax", 256)

	if (text:utf8len() > maxLength) then
		local newText = text:utf8sub(0, maxLength)

		self:SetText(newText)
		self:SetCaretPos(newText:utf8len())
	end
end

function PANEL:Paint(width, height)
	local GC = ix.gratua

	if (!GC) then
		self:DrawTextEntryText(mainColor, mainColor, mainColor)
		return
	end

	self:DrawTextEntryText(GC.colors.tx, GC.WithAlpha(GC.colors.red, 90), GC.colors.red)
end

vgui.Register("ixChatboxEntry", PANEL, "DTextEntry")

PANEL = {}

AccessorFunc(PANEL, "text", "Text", FORCE_STRING)
AccessorFunc(PANEL, "padding", "Padding", FORCE_NUMBER)
AccessorFunc(PANEL, "backgroundColor", "BackgroundColor")
AccessorFunc(PANEL, "textColor", "TextColor")

function PANEL:Init()
	self.text = ""
	self.padding = SScaleMin(4 / 3)
	self.currentWidth = 0
	self.currentMargin = 0
	self.backgroundColor = ix.config.Get("color")
	self.textColor = color_white
	self.icon = "ic"
	self.accent = ix.gratua.colors.green

	self:SetWide(0)
	self:DockMargin(0, 0, 0, 0)
end

function PANEL:SetChannel(chatType)
	local GC = ix.gratua
	local info = CHANNELS[chatType]

	self.icon = InputChannelIcon(chatType)
	self.accent = info and (GC.colors[info.clr] or GC.colors.green) or GC.colors.green
end

function PANEL:SetText(text)
	self:SetVisible(true)

	if (!isstring(text) or text == "") then
		self:CreateAnimation(animationTime, {
			index = 9,
			easing = "outQuint",
			target = {
				currentWidth = 0,
				currentMargin = 0
			},

			Think = function(animation, panel)
				panel:SetWide(panel.currentWidth)
				panel:DockMargin(0, 0, panel.currentMargin, 0)
			end,

			OnComplete = function(animation, panel)
				panel:SetVisible(false)
				self.text = ""
			end
		})
	else
		text = tostring(text)

		local GC = ix.gratua
		surface.SetFont(GC.GetFont("disp", 16))
		local textWidth = surface.GetTextSize(text)
		local extra = GC.Scale(30) + GC.Scale(20)

		self:CreateAnimation(animationTime, {
			index = 9,
			easing = "outQuint",
			target = {
				currentWidth = textWidth + extra,
				currentMargin = GC and GC.Scale(6) or SScaleMin(4 / 3)
			},

			Think = function(animation, panel)
				panel:SetWide(panel.currentWidth)
				panel:DockMargin(0, 0, panel.currentMargin, 0)
			end
		})

		self.text = text
	end
end

function PANEL:Paint(width, height)
	local GC = ix.gratua
	local font = GC.GetFont("disp", 16)

	surface.SetFont(font)
	local textWidth, textHeight = surface.GetTextSize(self.text)

	local slant = GC.Scale(14)
	local verts = {
		{x = 0, y = 0, u = 0, v = 0},
		{x = width - slant, y = 0, u = 0, v = 0},
		{x = width, y = height, u = 0, v = 0},
		{x = 0, y = height, u = 0, v = 0}
	}
	local accent = self.accent or GC.colors.green

	GC.DrawPoly(verts, GC.colors.ink)
	GC.DrawPoly(verts, GC.WithAlpha(accent, 20))
	GC.StrokeClosed(verts, GC.WithAlpha(accent, 210), math.max(1, GC.Scale(2)))

	local iconSize = math.Round(GC.Scale(15))
	local gap = GC.Scale(6)
	local block = iconSize + gap + textWidth
	local x = (width - slant) * 0.5 - block * 0.5

	if (GC.DrawIcon(self.icon, x, height * 0.5 - iconSize * 0.5, iconSize, accent, 1)) then
		x = x + iconSize + gap
	else
		x = (width - slant) * 0.5 - textWidth * 0.5
	end

	surface.SetTextColor(accent.r, accent.g, accent.b, 255)
	surface.SetTextPos(x, height * 0.5 - textHeight * 0.5)
	surface.DrawText(self.text)
end

vgui.Register("ixChatboxPrefix", PANEL, "Panel")

PANEL = {}
DEFINE_BASECLASS("Panel")

AccessorFunc(PANEL, "targetHeight", "TargetHeight", FORCE_NUMBER)
AccessorFunc(PANEL, "command", "Command", FORCE_STRING)

function PANEL:Init()
	self:SetTall(0)
	self:SetVisible(false, true)

	self.height = 0
	self.targetHeight = TipChipHeight()
	self.margin = 0

	self.command = ""
end

function PANEL:SetCommand(command)
	if (command == "") then
		self.command = ""
		ix.chat.currentCommand = ""

		return
	end

	local commandTable = ix.command.list[command]

	if (!commandTable) then
		return
	end

	self.command = command
	self.commandTable = commandTable
	self.arguments = {}

	ix.chat.currentCommand = command:lower()
end

function PANEL:UpdateArguments(text)
	if (self.command == "") then
		ix.chat.currentArguments = {}
		return
	end

	local commandName = text:match("(/(%w+)%s)") or self.command
	local givenArguments = ix.command.ExtractArgs(text:utf8sub(commandName:utf8len()))
	local commandArguments = self.commandTable.arguments or {}
	local arguments = {}

	for k, v in ipairs(givenArguments) do
		if (k == #commandArguments) then
			arguments[#arguments + 1] = table.concat(givenArguments, " ", k)
			break
		end

		arguments[#arguments + 1] = v
	end

	self.arguments = arguments
	ix.chat.currentArguments = table.Copy(arguments)
end

function PANEL:IsOpen()
	return self.bOpen
end

function PANEL:SetVisible(bValue, bForce)
	if (bForce) then
		BaseClass.SetVisible(self, bValue)
		return
	end

	BaseClass.SetVisible(self, true)
	self.bOpen = bValue

	self.targetHeight = TipChipHeight()

	self:CreateAnimation(animationTime * 0.5, {
		index = 5,
		target = {
			height = bValue and self.targetHeight or 0,
			margin = bValue and 4 or 0
		},
		easing = "outQuint",

		Think = function(animation, panel)
			local GC = ix.gratua
			local side = GC and GC.Scale(4) or 4

			panel:SetTall(math.ceil(panel.height))
			panel:DockMargin(side, 0, side, math.ceil(panel.margin))
		end,

		OnComplete = function(animation, panel)
			BaseClass.SetVisible(panel, bValue)
		end
	})
end

function PANEL:Paint(width, height)
	local command = self.commandTable

	if (!command) then
		return
	end

	local GC = ix.gratua
	local color = GC and GC.colors.red or ix.config.Get("color")
	surface.SetFont(TipFont("cond", 13))

	local x = DrawPreviewChip(0, 0, "/"..command.name, color) + TipPx(6)

	if (istable(command.arguments)) then
		for k, v in ipairs(command.arguments) do
			local bOptional = bit.band(v, ix.type.optional) > 0
			local argType = bOptional and bit.bxor(v, ix.type.optional) or v

			x = x + DrawPreviewChip(
				x,
				0,
				string.format(bOptional and "[%s: %s]" or "<%s: %s>", command.argumentNames[k], ix.type[argType]),
				(k <= #self.arguments) and color
					or (bOptional and (GC and GC.WithAlpha(GC.colors.txFaint, 90) or Color(0, 0, 0, 66))
						or ColorAlpha(color, 100))
			) + TipPx(6)
		end
	end
end

vgui.Register("ixChatboxPreview", PANEL, "Panel")

PANEL = {}
DEFINE_BASECLASS("Panel")

AccessorFunc(PANEL, "maxEntries", "MaxEntries", FORCE_NUMBER)

function PANEL:Init()
	self:SetVisible(false, true)
	self:SetMouseInputEnabled(true)

	self.maxEntries = 20
	self.currentAlpha = 0

	self.commandIndex = 0
	self.commands = {}
	self.commandPanels = {}
end

function PANEL:GetCommands()
	return self.commands
end

function PANEL:IsOpen()
	return self.bOpen
end

function PANEL:SetVisible(bValue, bForce)
	if (bForce) then
		BaseClass.SetVisible(self, bValue)
		return
	end

	BaseClass.SetVisible(self, true)
	self.bOpen = bValue

	self:CreateAnimation(animationTime, {
		index = 6,
		target = {
			currentAlpha = bValue and 255 or 0
		},
		easing = "outQuint",

		Think = function(animation, panel)
			panel:SetAlpha(math.ceil(panel.currentAlpha))
		end,

		OnComplete = function(animation, panel)
			BaseClass.SetVisible(panel, bValue)

			if (!bValue) then
				self.commands = {}
			end
		end
	})
end

function PANEL:Update(text)
	local commands = ix.command.FindAll(text, true, true, true)

	self.commandIndex = 0
	self.commands = {}

	for _, v in ipairs(self.commandPanels) do
		v:Remove()
	end

	self.commandPanels = {}

	local i = 1
	local bSelected

	for _, v in ipairs(commands) do
		if (v.OnCheckAccess and !v:OnCheckAccess(LocalPlayer())) then
			continue
		end

		local panel = self:Add("ixChatboxAutocompleteEntry")
		panel:SetCommand(v)

		if (!bSelected and text:utf8lower():utf8sub(1, v.uniqueID:utf8len()) == v.uniqueID) then
			panel:SetHighlighted(true)

			self.commandIndex = i
			bSelected = true
		end

		self.commandPanels[i] = panel
		self.commands[i] = v

		if (i == self.maxEntries) then
			break
		end

		i = i + 1
	end
end

function PANEL:SelectNext()
	if (self.commandIndex == #self.commands) then
		self.commandIndex = 1
	else
		self.commandIndex = self.commandIndex + 1
	end

	for k, v in ipairs(self.commandPanels) do
		if (k == self.commandIndex) then
			v:SetHighlighted(true)
			self:ScrollToChild(v)
		else
			v:SetHighlighted(false)
		end
	end

	return "/"..self.commands[self.commandIndex].uniqueID
end

function PANEL:Paint(width, height)
	local GC = ix.gratua
	ix.util.DrawBlur(self)

	if (!GC) then
		surface.SetDrawColor(0, 0, 0, 200)
		surface.DrawRect(0, 0, width, height)
		return
	end

	local n = GC.Notch(GC.Scale(10), "tr")
	GC.DrawNotchedRect(0, 0, width, height, GC.WithAlpha(GC.colors.ink, 235), n)
	GC.DrawNotchedBorder(0, 0, width, height, GC.colors.redLine, 1, n)
end

vgui.Register("ixChatboxAutocomplete", PANEL, "DScrollPanel")

PANEL = {}

AccessorFunc(PANEL, "bSelected", "Highlighted", FORCE_BOOL)

function PANEL:Init()
	self:Dock(TOP)

	self.name = self:Add("DLabel")
	self.name:Dock(TOP)
	self.name:DockMargin(TipPx(4), TipPx(4), 0, 0)
	self.name:SetContentAlignment(4)
	self.name:SetTextColor(ix.gratua and ix.gratua.colors.red or ix.config.Get("color"))
	self.name:SetExpensiveShadow(1, color_black)

	self.description = self:Add("DLabel")
	self.description:Dock(BOTTOM)
	self.description:DockMargin(TipPx(4), TipPx(4), 0, TipPx(4))
	self.description:SetContentAlignment(4)
	self.description:SetTextColor(ix.gratua and ix.gratua.colors.txDim or color_white)
	self.description:SetExpensiveShadow(1, color_black)

	self.highlightAlpha = 0

	self:ApplyTipFonts()
end

function PANEL:ApplyTipFonts()
	self.name:SetFont(TipFont("label", 13))
	self.description:SetFont(TipFont("cond", 12))
end

function PANEL:SetHighlighted(bValue)
	self:CreateAnimation(animationTime * 2, {
		index = 7,
		target = {highlightAlpha = bValue and 1 or 0},
		easing = "outQuint"
	})

	self.bHighlighted = true
end

function PANEL:SetCommand(command)
	local description = command:GetDescription()

	self.name:SetText("/"..command.name)

	if (description and description != "") then
		self.description:SetText(command:GetDescription())
	else
		self.description:SetVisible(false)
	end

	self:SizeToContents()
	self.command = command
end

function PANEL:SizeToContents()
	local bDescriptionVisible = self.description:IsVisible()
	local _, height = self.name:GetContentSize()

	self.name:SetTall(height)

	if (bDescriptionVisible) then
		_, height = self.description:GetContentSize()
		self.description:SetTall(height)
	else
		self.description:SetTall(0)
	end

	local GC = ix.gratua
	local pad = bDescriptionVisible and 12 or 8

	self:SetTall(self.name:GetTall() + self.description:GetTall() + TipPx(pad))
end

function PANEL:Paint(width, height)
	local GC = ix.gratua
	if (!GC) then return end

	if (self.highlightAlpha and self.highlightAlpha > 0) then
		surface.SetDrawColor(GC.WithAlpha(GC.colors.red, self.highlightAlpha * 45))
		surface.DrawRect(0, 0, width, height)

		surface.SetDrawColor(GC.WithAlpha(GC.colors.red, self.highlightAlpha * 255))
		surface.DrawRect(0, 0, GC.Scale(3), height)
	end

	surface.SetDrawColor(GC.WithAlpha(GC.colors.redLine, 60))
	surface.DrawRect(0, height - 1, width, 1)
end

vgui.Register("ixChatboxAutocompleteEntry", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "bActive", "Active", FORCE_BOOL)

function PANEL:Init()
	ix.gui.chat = self

	local GC = ix.gratua

	self:SetSize(self:GetDefaultSize())
	self:SetPos(self:GetDefaultPosition())

	local entryPanel = self:Add("Panel")
	self.entryPanel = entryPanel
	entryPanel:SetZPos(1)
	entryPanel:Dock(BOTTOM)
	entryPanel:DockMargin(0, GC and GC.Scale(8) or SScaleMin(4 / 3), 0, 0)
	entryPanel:SetTall(GC and GC.Scale(38) or 28)

	self.prefix = entryPanel:Add("ixChatboxPrefix")
	self.prefix:Dock(LEFT)

	local box = entryPanel:Add("Panel")
	self.inputBox = box
	box:Dock(FILL)
	box:DockMargin(GC and GC.Scale(6) or SScaleMin(4 / 3), 0, 0, 0)
	box.Paint = function(_, w, h)
		local GC = ix.gratua

		if (!GC) then
			surface.SetDrawColor(backgroundColor)
			surface.DrawRect(0, 0, w, h)
			return
		end

		local n = GC.Notch(GC.Scale(12), "tr bl")
		GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(GC.colors.ink, 248), n)
		GC.DrawNotchedBorder(0, 0, w, h, GC.colors.redLine, math.max(1, GC.Scale(2)), n)
	end

	if (GC) then
		self.sayPrompt = box:Add("DLabel")
		self.sayPrompt:Dock(LEFT)
		self.sayPrompt:DockMargin(GC.Scale(12), 0, GC.Scale(6), 0)
		self.sayPrompt:SetFont(GC.GetFont("disp", 15))
		self.sayPrompt:SetText(L("chatSayPrefix"))
		self.sayPrompt:SetTextColor(GC.colors.red)
		self.sayPrompt:SizeToContents()
	end

	self.entry = box:Add("ixChatboxEntry")
	self.entry:Dock(FILL)
	self.entry:DockMargin(0, 0, GC and GC.Scale(10) or 4, 0)
	self.entry.bTransparent = true
	self.entry.OnValueChange = ix.util.Bind(self, self.OnTextChanged)
	self.entry.OnKeyCodeTyped = ix.util.Bind(self, self.OnKeyCodeTyped)
	self.entry.OnEnter = ix.util.Bind(self, self.OnMessageSent)

	if (GC) then
		self.entry:SetFont(GC.GetFont("cond", 16))
	end

	self.preview = self:Add("ixChatboxPreview")
	self.preview:SetZPos(2)
	self.preview:Dock(BOTTOM)
	self.preview:SetTargetHeight(GC and GC.Scale(22) or self.entry:GetTall())

	self.tabs = self:Add("ixChatboxTabs")
	self.tabs:Dock(FILL)
	self.tabs.OnTabChanged = ix.util.Bind(self, self.OnTabChanged)

	self.commStatH = GC and GC.Scale(76) or 0
	self.tabs:DockMargin(0, self.commStatH, 0, 0)

	self.autocomplete = self.tabs:Add("ixChatboxAutocomplete")
	self.autocomplete:Dock(FILL)
	self.autocomplete:DockMargin(SScaleMin(4 / 3), SScaleMin(3 / 3), SScaleMin(4 / 3), SScaleMin(4 / 3))
	self.autocomplete:SetZPos(3)

	self.alpha = 0
	self:SetActive(false)

	-- luacheck: globals chat
	chat.GetChatBoxPos = function()
		return self:GetPos()
	end

	chat.GetChatBoxSize = function()
		return self:GetSize()
	end
end

function PANEL:GetDefaultSize()
	local GC = ix.gratua
	local width = ScrW() * 0.4

	return math.min(width, GC and GC.Scale(860) or width), ScrH() * 0.375
end

function PANEL:GetDefaultPosition()
	return chatBorder, ScrH() - self:GetTall() - chatBorder
end

DEFINE_BASECLASS("Panel")
function PANEL:SetAlpha(amount, duration)
	self:CreateAnimation(duration or animationTime, {
		index = 1,
		target = {alpha = amount},
		easing = "outQuint",

		Think = function(animation, panel)
			BaseClass.SetAlpha(panel, panel.alpha)
		end
	})
end

function PANEL:SizingInBounds()
	local screenX, screenY = self:LocalToScreen(0, 0)
	local mouseX, mouseY = gui.MousePos()

	local grab = GrabSize()

	return mouseX > screenX + self:GetWide() - grab and mouseY > screenY + self:GetTall() - grab
end

function PANEL:DraggingInBounds()
	local _, screenY = self:LocalToScreen(0, 0)
	local mouseY = gui.MouseY()

	local dragH = self.bTabBarHidden and (self.commStatH or 0) or self.tabs.buttons:GetTall()

	return mouseY > screenY and mouseY < screenY + dragH
end

function PANEL:UpdateTabBar()
	local strip = self.tabs.buttons
	local hide = table.Count(self.tabs:GetTabs()) <= 1

	self.bTabBarHidden = hide
	strip:SetVisible(!hide)

	if (hide) then
		strip:SetTall(0)
	else
		local th = 0

		for _, b in ipairs(strip:GetChildren()) do
			th = math.max(th, b:GetTall())
		end

		strip:SetTall(th + SScaleMin(2 / 3))
	end

	self.tabs:InvalidateLayout(true)
end

function PANEL:SetActive(bActive)
	if (bActive) then
		self:SetAlpha(255)
		self:MakePopup()
		self.entry:RequestFocus()

		input.SetCursorPos(self:LocalToScreen(-1, -1))

		hook.Run("StartChat")
		self:ApplyChannel("")
	else
		if (self.bSizing or self.DragOffset) then
			self:OnMouseReleased(MOUSE_LEFT)
		end

		self:SetAlpha(0)
		self:SetMouseInputEnabled(false)
		self:SetKeyboardInputEnabled(false)

		self.autocomplete:SetVisible(false)
		self.preview:SetVisible(false)
		self.entry:SetText("")
		self.preview:SetCommand("")
		self:ApplyChannel("")

		CloseDermaMenus()
		gui.EnableScreenClicker(false)

		hook.Run("FinishChat")
	end

	local tab = self.tabs:GetActiveTab()

	if (tab) then
		tab:ScrollToBottom()
	end

	self.bActive = tobool(bActive)
end

function PANEL:SetupTabs(tabs)
	if (!tabs or table.IsEmpty(tabs)) then
		self.tabs:AddTab(L("chat"), {})
		self.tabs:SetActiveTab(L("chat"))
		self:UpdateTabBar()

		return
	end

	for id, filter in pairs(tabs) do
		self.tabs:AddTab(id, filter)
	end

	self.tabs:SetActiveTab(next(tabs))
	self:UpdateTabBar()
end

function PANEL:SetupPosition(info)
	local x, y, width, height

	if (!istable(info)) then
		x, y = self:GetDefaultPosition()
		width, height = self:GetDefaultSize()
	else
		width = math.Clamp(info[3], 32, ScrW() - chatBorder * 2)
		height = math.Clamp(info[4], 32, ScrH() - chatBorder * 2)
		x = math.Clamp(info[1], 0, ScrW() - width)
		y = math.Clamp(info[2], 0, ScrH() - height)
	end

	self:SetSize(width, height)
	self:SetPos(x, y)

	PLUGIN:SavePosition()
end

function PANEL:OnMousePressed(key)
	if (key == MOUSE_RIGHT) then
		local menu = DermaMenu()
			menu:AddOption(L("chatNewTab"), function()
				if (IsValid(ix.gui.chatTabCustomize)) then
					ix.gui.chatTabCustomize:Remove()
				end

				local panel = vgui.Create("ixChatboxTabCustomize")
				panel.OnTabCreated = ix.util.Bind(self, self.OnTabCreated)
			end)

			menu:AddOption(L("chatMarkRead"), function()
				for _, v in pairs(self.tabs:GetTabs()) do
					v:GetButton():SetUnread(false)
				end
			end)

			menu:AddSpacer()

			menu:AddOption(L("chatReset"), function()
				local x, y = self:GetDefaultPosition()
				local width, height = self:GetDefaultSize()

				self:SetSize(width, height)
				self:SetPos(x, y)

				ix.option.Set("chatPosition", "")
				hook.Run("ChatboxPositionChanged", x, y, width, height)
			end)

			menu:AddOption(L("chatResetTabs"), function()
				for id, _ in pairs(self.tabs:GetTabs()) do
					self.tabs:RemoveTab(id)
				end

				ix.option.Set("chatTabs", "")
			end)
		menu:Open()
		menu:MakePopup()

		return
	end

	if (key != MOUSE_LEFT) then
		return
	end

	if (self:SizingInBounds()) then
		self.bSizing = true
		self:MouseCapture(true)
	elseif (self:DraggingInBounds()) then
		local mouseX, mouseY = self:ScreenToLocal(gui.MousePos())

		self.DragOffset = {mouseX, mouseY}
		self:MouseCapture(true)
	end
end

function PANEL:OnMouseReleased()
	self:MouseCapture(false)
	self:SetCursor("arrow")

	if (self.bSizing or self.DragOffset) then
		PLUGIN:SavePosition()

		self.bSizing = nil
		self.DragOffset = nil

		self:InvalidateChildren(true)

		local x, y = self:GetPos()
		local width, height = self:GetSize()

		hook.Run("ChatboxPositionChanged", x, y, width, height)
	end
end

function PANEL:Think()
	if (!self.bActive) then
		return
	end

	if (gui.IsGameUIVisible()) then
		self:SetActive(false)
		gui.HideGameUI()

		return
	end

	local mouseX = math.Clamp(gui.MouseX(), 0, ScrW())
	local mouseY = math.Clamp(gui.MouseY(), 0, ScrH())

	if (self.bSizing) then
		local x, y = self:GetPos()
		local width = math.Clamp(mouseX - x, chatBorder, ScrW() - chatBorder * 2)
		local height = math.Clamp(mouseY - y, chatBorder, ScrH() - chatBorder * 2)

		self:SetSize(width, height)
		self:SetCursor("sizenwse")
	elseif (self.DragOffset) then
		local x = math.Clamp(mouseX - self.DragOffset[1], 0, ScrW() - self:GetWide())
		local y = math.Clamp(mouseY - self.DragOffset[2], 0, ScrH() - self:GetTall())

		self:SetPos(x, y)
	elseif (self:SizingInBounds()) then
		self:SetCursor("sizenwse")
	elseif (self:DraggingInBounds()) then
		self.tabs.buttons:SetCursor("sizeall")
	else
		self:SetCursor("arrow")
	end
end

function PANEL:Paint(width, height)
	local tab = self.tabs:GetActiveTab()
	local alpha = self:GetAlpha()
	local GC = ix.gratua

	if (alpha > 2) then
		if (GC) then
			ix.util.DrawBlur(self, 2)

			local inputTop = (IsValid(self.entryPanel) and self.entryPanel:GetY()) or height
			local logH = math.max(GC.Scale(40), inputTop - GC.Scale(8))
			self.logH = logH

			local n = GC.Notch(GC.Scale(26), "tr")
			GC.DrawNotchedRect(0, 0, width, logH, GC.WithAlpha(GC.colors.bg2, math.min(alpha, 235)), n)
			GC.DrawNotchedBorder(0, 0, width, logH, GC.WithAlpha(GC.colors.redLine, alpha), GC.Scale(2), n)

			GC.DrawBracket(GC.Scale(2), logH - GC.Scale(2), GC.Scale(34), GC.Scale(3), GC.WithAlpha(GC.colors.red, alpha), "bl")

			DrawChatHead(self, width, alpha)

			DrawCommStat(self, width, logH, alpha)
		else
			surface.SetDrawColor(22, 22, 22, math.min(alpha, 235))
			surface.DrawRect(0, 0, width, height)

			surface.SetDrawColor(223, 62, 50, alpha)
			surface.DrawOutlinedRect(0, 0, width, height, 1)
		end
	end

	if (tab) then
		surface.SetAlphaMultiplier(1)
		tab:PaintManual()
		surface.SetAlphaMultiplier(alpha / 255)
	end

	if (GC and alpha > 4 and self.logH and GC.DrawNotchedScanlinesOpts) then
		GC.DrawNotchedScanlinesOpts(0, 0, width, self.logH, GC.Notch(GC.Scale(26), "tr"), {
			color = Color(18, 17, 17, 70),
			gap = GC.Scale(4),
			sweepColor = GC.WithAlpha(GC.colors.red, 30),
			sweepPeriod = 5
		})
	end

	if (GC and alpha > 4) then
		self:PaintGrip(width, height, alpha)
	end

	if (alpha > 0) then
		hook.Run("PostChatboxDraw", width, height, self:GetAlpha())
	end
end

function PANEL:PaintGrip(width, height, alpha)
	local GC = ix.gratua
	local grab = GrabSize()
	local hot = self.bSizing or self:SizingInBounds()
	local color = GC.WithAlpha(hot and GC.colors.red or GC.colors.redLine, alpha)
	local pad = GC.Scale(5)
	local step = GC.Scale(5)
	local len = GC.Scale(4)
	local t = math.max(1, GC.Scale(2))

	for i = 1, 3 do
		local off = pad + (i - 1) * step
		local x = width - off - len
		local y = height - pad - t

		surface.SetDrawColor(color)
		surface.DrawRect(x, y - (i - 1) * step, len, t)
	end

	if (hot) then
		GC.DrawBracket(
			width - grab,
			height - grab,
			grab - GC.Scale(2),
			math.max(1, GC.Scale(2)),
			GC.WithAlpha(GC.colors.red, alpha * 0.5),
			"br"
		)
	end
end

function PANEL:GetTextEntryChatClass(text)
	text = text or self.entry:GetText()

	local chatType = ix.chat.Parse(LocalPlayer(), text, true)

	if (chatType and chatType != "ic") then
		if (chatType == "ooc") then
			return "ooc"
		end

		local class = ix.chat.classes[chatType]

		if (istable(class.prefix)) then
			for _, v in ipairs(class.prefix) do
				if (v:utf8sub(1, 1) == "/") then
					return v:utf8sub(2):utf8lower()
				end
			end
		elseif (class.prefix:utf8sub(1, 1) == "/") then
			return class.prefix:utf8sub(2):utf8lower()
		end
	end
end

function PANEL:GetChannelLabel(text)
	text = text or self.entry:GetText()
	local chatType = ix.chat.Parse(LocalPlayer(), text, true) or "ic"

	return InputChannelLabel(chatType), chatType
end

function PANEL:ApplyChannel(text)
	local label, chatType = self:GetChannelLabel(text)

	self.prefix:SetText(label)
	self.prefix:SetChannel(chatType)
end

function PANEL:OnTextChanged(text)
	hook.Run("ChatTextChanged", text)

	local preview = self.preview
	local autocomplete = self.autocomplete
	local chatClassCommand = self:GetTextEntryChatClass(text)

	self:ApplyChannel(text)

	if (chatClassCommand) then
		preview:SetCommand(chatClassCommand)
		preview:SetVisible(true)
		preview:UpdateArguments(text)

		autocomplete:SetVisible(false)
		return
	end

	local start, _, command = text:find("(/(%w+)%s)")
	command = ix.command.list[tostring(command):utf8sub(2, tostring(command):utf8len() - 1):utf8lower()]

	if (start == 1 and command) then
		preview:SetCommand(command.uniqueID)
		preview:SetVisible(true)
		preview:UpdateArguments(text)

		autocomplete:SetVisible(false)
		return
	elseif (text:utf8sub(1, 1) == "/") then
		command = text:match("(/(%w+))") or "/"

		preview:SetVisible(false)
		autocomplete:Update(command:utf8sub(2))
		autocomplete:SetVisible(true)

		return
	end

	if (preview:GetCommand() != "") then
		preview:SetCommand("")
		preview:SetVisible(false)
	end

	if (autocomplete:IsVisible()) then
		autocomplete:SetVisible(false)
	end
end

DEFINE_BASECLASS("DTextEntry")
function PANEL:OnKeyCodeTyped(key)
	if (key == KEY_TAB) then
		if (self.autocomplete:IsOpen() and #self.autocomplete:GetCommands() > 0) then
			local newText = self.autocomplete:SelectNext()

			self.entry:SetText(newText)
			self.entry:SetCaretPos(newText:utf8len())
		end

		return true
	end

	return BaseClass.OnKeyCodeTyped(self.entry, key)
end

function PANEL:OnMessageSent()
	local text = self.entry:GetText()

	if (text:find("%S")) then
		local lastEntry = ix.chat.history[#ix.chat.history]

		if (lastEntry != text) then
			if (#ix.chat.history >= 20) then
				table.remove(ix.chat.history, 1)
			end

			ix.chat.history[#ix.chat.history + 1] = text
		end

		net.Start("ixChatMessage")
			net.WriteString(text)
		net.SendToServer()
	end

	self:SetActive(false)
end

function PANEL:OnTabChanged(panel)
	panel:InvalidateLayout(true)
	panel:ScrollToBottom()
end

function PANEL:OnTabCreated(id, filter)
	self.tabs:AddTab(id, filter)
	self:UpdateTabBar()
	PLUGIN:SaveTabs()
end

function PANEL:OnTabUpdated(id, filter, newID)
	local tab = self.tabs:GetTabs()[id]

	if (!tab) then
		return
	end

	tab:SetFilter(filter)
	self.tabs:RenameTab(id, newID)

	PLUGIN:SaveTabs()
end

function PANEL:OnTabRightClick(button, tab, id)
	local menu = DermaMenu()
		menu:AddOption(L("chatCustomize"), function()
			if (IsValid(ix.gui.chatTabCustomize)) then
				ix.gui.chatTabCustomize:Remove()
			end

			local panel = vgui.Create("ixChatboxTabCustomize")
			panel:PopulateFromTab(id, tab:GetFilter())
			panel.OnTabUpdated = ix.util.Bind(self, self.OnTabUpdated)
		end)

		menu:AddSpacer()

		menu:AddOption(L("chatCloseTab"), function()
			self.tabs:RemoveTab(id)
			self:UpdateTabBar()
			PLUGIN:SaveTabs()
		end)
	menu:Open()
	menu:MakePopup()
end

function PANEL:AddMessage(...)
	local class = CHAT_CLASS and CHAT_CLASS.uniqueID or "notice"
	local activeTab = self.tabs:GetActiveTab()

	local bShown = false

	if (activeTab and !activeTab:GetFilter()[class]) then
		activeTab:AddLine({...}, true)
		bShown = true
	end

	for _, v in pairs(self.tabs:GetTabs()) do
		if (v:GetID() == activeTab:GetID()) then
			continue
		end

		if (!v:GetFilter()[class]) then
			v:AddLine({...}, true)

			if (!bShown) then
				v:GetButton():SetUnread(true)
			end
		end
	end

	if (bShown) then
		chat.PlaySound()
	end
end

function PANEL:OnRemove()
	if (self.bActive) then
		hook.Run("FinishChat")
	end
end

function PANEL:RestyleHistory()
	for _, tab in pairs(self.tabs:GetTabs()) do
		if (IsValid(tab) and tab.RestyleAll) then
			tab:RestyleAll()
		end
	end
end

function PANEL:RestyleTips()
	if (IsValid(self.autocomplete)) then
		local canvas = self.autocomplete.GetCanvas and self.autocomplete:GetCanvas() or self.autocomplete

		for _, entry in ipairs(canvas:GetChildren()) do
			if (IsValid(entry) and entry.ApplyTipFonts) then
				entry:ApplyTipFonts()
				entry:InvalidateLayout(true)
			end
		end

		self.autocomplete:InvalidateLayout(true)
	end

	if (IsValid(self.preview)) then
		self.preview:SetTargetHeight(TipChipHeight())

		if (self.preview:IsOpen()) then
			self.preview:SetTall(math.ceil(self.preview.targetHeight))
			self.preview.height = self.preview.targetHeight
		end

		self.preview:InvalidateLayout(true)
	end
end

vgui.Register("ixChatbox", PANEL, "EditablePanel")
