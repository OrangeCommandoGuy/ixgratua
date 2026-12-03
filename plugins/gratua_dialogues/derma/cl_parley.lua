local GC = ix.gratua
local PANEL = {}

local function Loc(t) return ix.dialogues.ParleyLoc(t) end

local SND_MESSAGE = "gratua/bank/elysium/skillchoice-marker-01.wav"
local SND_SKILL   = "gratua/bank/elysium/interface-tutorial-notice-01.wav"
local SND_FACT    = "gratua/bank/elysium/breakthrough-imminent-01.wav"

local INTRO_PAUSE = 1

local function DrawRadioLine(x, y, lineW, color, amp)
	local steps = math.max(12, math.floor(lineW / GC.Scale(5)))
	local t = CurTime() * 3.2
	surface.SetDrawColor(color.r, color.g, color.b, color.a or 255)
	local lastX, lastY

	for i = 0, steps do
		local f = i / steps
		local taper = math.sin(f * math.pi)
		local yy = y + (math.sin(f * 19 + t) * 0.6 + math.sin(f * 8 - t * 1.7) * 0.4) * amp * taper
		local xx = x + f * lineW
		if (lastX) then
			surface.DrawLine(lastX, lastY, xx, yy)
		end

		lastX, lastY = xx, yy
	end
end

local COMPASS_TICKS = {
	{50, 2, 50, 10},
	{50, 90, 50, 98},
	{2, 50, 10, 50},
	{90, 50, 98, 50},
	{16, 16, 22, 22},
	{78, 78, 84, 84},
	{84, 16, 78, 22},
	{22, 78, 16, 84}
}

local function DrawCompass(cx, cy, size, color)
	local s = size / 100
	surface.SetDrawColor(color.r, color.g, color.b, color.a or 255)

	for _, r in ipairs({46, 34, 20}) do
		local lastX, lastY

		for i = 0, 48 do
			local a = i / 48 * math.pi * 2
			local x, y = cx + math.cos(a) * r * s, cy + math.sin(a) * r * s
			if (lastX) then
				surface.DrawLine(lastX, lastY, x, y)
			end

			lastX, lastY = x, y
		end
	end

	local ang = CurTime() * (math.pi * 2 / 90)
	local ca, sa = math.cos(ang), math.sin(ang)

	local function R(ux, uy)
		local dx, dy = ux - 50, uy - 50

		return cx + (dx * ca - dy * sa) * s, cy + (dx * sa + dy * ca) * s
	end

	for _, t in ipairs(COMPASS_TICKS) do
		local x1, y1 = R(t[1], t[2])
		local x2, y2 = R(t[3], t[4])
		surface.DrawLine(x1, y1, x2, y2)
	end

	surface.DrawLine(cx, cy - 38 * s, cx, cy + 38 * s)
	surface.DrawLine(cx - 38 * s, cy, cx + 38 * s, cy)
	GC.DrawFilledCircle(cx, cy, 3 * s, color, 10)
	GC.DrawPoly({
		{x = cx, y = cy - 32 * s},
		{x = cx + 4 * s, y = cy},
		{x = cx, y = cy - 4 * s},
		{x = cx - 4 * s, y = cy}
	}, color)
end

function PANEL:Init()
	if (IsValid(ix.gui.dialogueWindow)) then
		ix.gui.dialogueWindow:Remove()
	end

	ix.gui.dialogueWindow = self

	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)

	self.portrait = vgui.Create("ixParleyPortrait", self)

	self.world = vgui.Create("ixParleyWorld", self)

	self.regard = vgui.Create("ixParleyRegard", self)
	self.roster = vgui.Create("ixParleyRoster", self)
	self.roster.onTransfer = function(steamID)
		local dialogue = self:GetDialogue()
		if (dialogue) then
			netstream.Start("ixDialogueFloor", dialogue.uid, steamID)
		end
	end

	self.panel = vgui.Create("Panel", self)
	self.panel.Paint = function(_, w, h) self:PaintPanel(w, h) end
	self.panel.PaintOver = function(_, w, h) self:PaintPanelOver(w, h) end

	self.log = vgui.Create("ixGratuaScroll", self.panel)
	self.log:Dock(FILL)
	self.deck = vgui.Create("ixParleyDeck", self.panel)
	self.roll = vgui.Create("ixParleyRoll", self.panel)
	self.roll:SetVisible(false)

	self.panel:SetMouseInputEnabled(true)
	self.panel.OnMousePressed = function() self:TrySkip() end
	self.log.OnMousePressed = function() self:TrySkip() end

	local canvas = self.log:GetCanvas()
	if (IsValid(canvas)) then
		canvas:SetMouseInputEnabled(true)
		canvas.OnMousePressed = function() self:TrySkip() end
	end

	self.logPad = self.log:Add("Panel")
	self.logPad:Dock(TOP)
	self.logPad:SetTall(GC.Scale(50))
	self.logPad:SetZPos(32767)
	self.logPad.Paint = function() end

	self.shownNodeID = nil
	self.deckNode = nil
	self.rollKey = nil
	self.phase = nil
	self.bReadySent = false
	self.bFinished = false
	self.lineSounds = {}

	self.revealQueue = {}
	self.activeEntry = nil
	self.entryCount = 0
	self.revealBusyUntil = CurTime() + INTRO_PAUSE

	self.accentKey = "purple"
	self.accentColor = GC.colors.purple

	self:MakePopup()
	self:SetAlpha(0)
	self:AlphaTo(255, 0.5)

	surface.PlaySound("gratua/bank/cyberpunk/ui_menu_enter.wav")
end

function PANEL:SetDialogue(uid)
	self.currentDialogue = uid
	self:RefreshFromDialogue()
end

function PANEL:GetDialogue()
	return ix.dialogues:GetClient(self.currentDialogue) or false
end

function PANEL:PerformLayout(w, h)
	local dw, dh = GC.Scale(1920), GC.Scale(1080)
	local ox = math.max(0, (w - dw) * 0.5)
	local oy = math.max(0, (h - dh) * 0.5)
	self.ox, self.oy = ox, oy

	local function Place(p, x, y, pw, ph)
		if (IsValid(p)) then
			p:SetPos(ox + GC.Scale(x), oy + GC.Scale(y))
			p:SetSize(GC.Scale(pw), GC.Scale(ph))
		end
	end

	Place(self.portrait, 64, 64, 540, 779)
	Place(self.world, 636, 64, 452, 300)
	Place(self.regard, 660, 466, 404, 60)
	Place(self.roster, 636, 578, 452, 326)
	Place(self.panel, 1112, 60, 744, 960)

	if (IsValid(self.panel)) then
		GC.DockPadding(self.panel, 30, 150, 50, 296)

		local pw, ph = self.panel:GetWide(), self.panel:GetTall()
		if (IsValid(self.logPad)) then
			self.logPad:SetTall(GC.Scale(52))
		end

		if (IsValid(self.roll)) then
			self.roll:SetPos(0, 0)
			self.roll:SetSize(pw, ph)
		end

		self:LayoutDeck()
	end
end

function PANEL:LayoutDeck()
	if (!IsValid(self.deck) or !IsValid(self.panel)) then return end

	local pw, ph = self.panel:GetWide(), self.panel:GetTall()
	local w = pw - GC.Scale(60)
	self.deck:SetWide(w)
	self.deck:InvalidateLayout(true)
	self.deck:InvalidateLayout(true)

	local dh = self.deck:GetContentHeight()
	self.deck:SetSize(w, dh)
	self.deck:SetPos(GC.Scale(30), ph - GC.Scale(24) - dh)
end

function PANEL:RefreshFromDialogue()
	local dialogue = self:GetDialogue()
	if (!dialogue) then return end

	local node = dialogue:GetCurrentNode()
	if (!node) then return end

	self.phase = dialogue.phase
	local nodeChanged = dialogue.nodeID != self.shownNodeID

	self.accentKey = dialogue.accent or "purple"
	self.accentColor = ix.dialogues.ParleyColor(self.accentKey, GC.colors.purple)
	if (IsValid(self.portrait)) then
		self.portrait:SetAccent(self.accentColor)
	end

	if (IsValid(self.regard)) then
		self.regard:SetAccent(self.accentColor)
	end

	if (nodeChanged) then
		self.shownNodeID = dialogue.nodeID
		self.bReadySent = false
		self.lineAdvanceAt = nil
		self.rollKey = nil

		if (IsValid(self.roll)) then
			self.roll:SetVisible(false)
		end

		self.portrait:SetSpeaker(
			Loc(node.speaker or L("dlgpYou")),
			node.speakerPortrait,
			node.portrait,
			isstring(node.sound) and node.sound or nil,
			CurTime()
		)

		self.portrait:SetRevealSource(function()
			local entry = self.activeEntry
			if (!IsValid(entry) or !entry.RevealFraction) then return nil end

			return entry:RevealFraction()
		end)
		dialogue.currentSpeaker = dialogue.rootEntity

		self:StopLineSounds()
		if (node.sound and isstring(node.sound) and node.sound != "") then
			self:PlayLine(node.sound)
		end

		self:FlushReveal()
		self:AppendNode(dialogue, node)

		if (self.phase == "line") then
			self.lineAdvanceAt = CurTime() + self:LineHoldTime(node)
		end
	end

	self.regard:SetValue(dialogue.regard or 50)
	self:RefreshRoster(dialogue)

	if (self.phase == "decision") then
		if (IsValid(self.roll)) then
			self.roll:SetVisible(false)
		end

		self.rollKey = nil
		self:ShowDeck(dialogue, nodeChanged)
	elseif (self.phase == "check") then
		self:HideDeck()
		self:ShowRoll(dialogue)
	else
		self.rollKey = nil
		self:HideDeck()
	end
end

function PANEL:RefreshRoster(dialogue)
	local sig = tostring(dialogue.floorHolder).."|"

	for _, p in ipairs(dialogue.participants or {}) do
		sig = sig..p.steamID..(p.voted and "v" or "")..(p.floor and "f" or "")..","
	end

	if (sig != self.rosterSig) then
		self.rosterSig = sig
		self.roster:SetData(dialogue)
	end
end

function PANEL:ShowDeck(dialogue, nodeChanged)
	if (!IsValid(self.deck)) then return end

	if (nodeChanged or self.deckNode != dialogue.nodeID) then
		self.deckNode = dialogue.nodeID
		self.deck:Build(dialogue, function(i) self:PickOption(i) end)
	else
		self.deck:Refresh(dialogue)
	end

	self.deck:SetVisible(!self:IsRevealing())
	self:LayoutDeck()
end

function PANEL:HideDeck()
	if (IsValid(self.deck)) then
		self.deck:SetVisible(false)
	end

	self.deckNode = nil
end

function PANEL:ShowRoll(dialogue)
	local check = dialogue.check
	if (!istable(check) or !IsValid(self.roll)) then return end

	self.roll:SetVisible(true)

	local key = tostring(dialogue.nodeID)..":"..tostring(check.optionIndex)..":"..
		tostring(check.roller and check.roller.steamID)
	if (self.rollKey != key) then
		self.rollKey = key
		self.roll:SetCheck(dialogue)
	end
end

local REVEAL_GAP = 0.12

function PANEL:AddEntry(kind, data, sound)
	self.revealQueue = self.revealQueue or {}
	self.revealQueue[#self.revealQueue + 1] = {kind = kind, data = data, sound = sound}
	self:PumpReveal()
end

function PANEL:SpawnEntry(kind, data)
	if (!IsValid(self.log)) then return end

	if (self.log:GetWide() <= 0) then
		self:InvalidateLayout(true)
		if (IsValid(self.panel)) then
			self.panel:InvalidateLayout(true)
		end
	end

	local e = self.log:Add("ixParleyEntry")
	e:Setup(kind, data)
	self.log:InvalidateLayout(true)

	local cw = IsValid(self.log:GetCanvas()) and self.log:GetCanvas():GetWide() or 0
	if (cw > 0) then
		e:SetWide(cw)
	end

	e:InvalidateLayout(true)

	self.entryCount = (self.entryCount or 0) + 1
	if (self.entryCount > 1) then
		self.scrollFollow = true
	end

	return e
end

function PANEL:FollowScroll()
	if (!self.scrollFollow or !IsValid(self.log)) then return end

	local bar = self.log:GetVBar()
	local canvas = self.log:GetCanvas()
	if (!IsValid(bar) or !IsValid(canvas)) then return end

	local maxScroll = math.max(0, canvas:GetTall() - self.log:GetTall())
	local cur = bar:GetScroll()

	if (cur >= maxScroll - 1) then
		bar:SetScroll(maxScroll)
		self.scrollFollow = nil
	else
		bar:SetScroll(Lerp(FrameTime() * 9, cur, maxScroll))
	end
end

function PANEL:PumpReveal()
	if (CurTime() < (self.revealBusyUntil or 0)) then return end
	if (IsValid(self.activeEntry) and self.activeEntry:IsRevealing()) then return end
	if (!self.revealQueue or #self.revealQueue == 0) then return end

	local item = table.remove(self.revealQueue, 1)
	local e = self:SpawnEntry(item.kind, item.data)
	if (item.sound) then
		surface.PlaySound(item.sound)
	end

	self.activeEntry = IsValid(e) and e or nil
	self.revealBusyUntil = CurTime() + REVEAL_GAP
end

function PANEL:IsRevealing()
	return (self.revealQueue and #self.revealQueue > 0)
		or (IsValid(self.activeEntry) and self.activeEntry:IsRevealing())
end

function PANEL:FlushReveal()
	if (!self:IsRevealing()) then return end

	if (IsValid(self.activeEntry) and self.activeEntry:IsRevealing()) then
		self.activeEntry:FinishReveal()
	end

	while (self.revealQueue and #self.revealQueue > 0) do
		local item = table.remove(self.revealQueue, 1)
		local e = self:SpawnEntry(item.kind, item.data)
		if (IsValid(e) and e.FinishReveal) then
			e:FinishReveal()
		end
	end

	self.activeEntry = nil
	self.revealBusyUntil = 0
end

function PANEL:AppendNode(dialogue, node)
	self:AddEntry("speaker", {
		name = Loc(node.speaker or L("dlgpYou")),
		color = node.speakerColor or self.accentKey,
		text = Loc(node.text or ""),
		typeSound = node.typeSound,
		instant = node.instant == true
	}, SND_MESSAGE)

	for _, v in ipairs(istable(node.voices) and node.voices or {}) do
		self:AddEntry("voice", v, SND_SKILL)
	end

	if (istable(node.fact)) then
		self:AddEntry("fact", node.fact, SND_FACT)
	end
end

function PANEL:OnResolve(data)
	if (!istable(data)) then return end
	self:HideDeck()

	self:AddEntry("you", {
		name = data.winner and data.winner.name or nil,
		text = Loc(data.chosenText or "")
	})

	local dialogue = self:GetDialogue()
	if (dialogue and data.winner and data.winner.entIndex) then
		dialogue.currentSpeaker = Entity(data.winner.entIndex)
	end
end

function PANEL:OnRollResult(data)
	if (!istable(data)) then return end

	if (IsValid(self.roll)) then
		self.roll:PlayResult(data)
	end

	local label, col
	if (data.crit) then
		label, col = L("dlgpCrit"), GC.colors.amber
	elseif (data.botch) then
		label, col = L("dlgpBotch"), GC.colors.redHot
	elseif (data.ok) then
		label, col = L("dlgpSuccess"), GC.colors.green
	else
		label, col = L("dlgpFailure"), GC.colors.red
	end

	self:AddEntry("sys", {
		text = (data.sk or "").." · "..label,
		aur = "2D6+"..(data.mod or 0).." = "..(data.total or 0).." / "..(data.target or 0),
		color = col
	})

	if (IsValid(self.regard) and isnumber(data.regard)) then
		self.regard:SetValue(data.regard)
	end
end

function PANEL:PickOption(index)
	local dialogue = self:GetDialogue()
	if (!dialogue or !index) then return end

	netstream.Start("ixDialogueChoose", dialogue.uid, index)
end

function PANEL:SendReady()
	local dialogue = self:GetDialogue()
	if (!dialogue or self.bReadySent) then return end

	self.bReadySent = true
	netstream.Start("ixDialogueReady", dialogue.uid)
end

function PANEL:FinishTypewriter()
	local consumed = false

	if (IsValid(self.activeEntry) and self.activeEntry:IsRevealing()) then
		self.activeEntry:FinishReveal()
		self.revealBusyUntil = CurTime() + REVEAL_GAP
		consumed = true
	end

	if (self.revealQueue and #self.revealQueue > 0) then
		consumed = true
	end

	return consumed
end

function PANEL:TrySkip()
	if (self.bFinished) then
		self:Leave()

		return
	end

	if (self:FinishTypewriter()) then return end

	local dialogue = self:GetDialogue()
	if (!dialogue or self.phase != "line" or self.bReadySent) then return end

	local node = dialogue:GetCurrentNode()
	if (!node or node.skippable == false) then return end

	self.bReadySent = true
	netstream.Start("ixDialogueSkip", dialogue.uid, dialogue.nodeID)
end

function PANEL:OnMousePressed()
	self:TrySkip()
end

function PANEL:OnKeyCodePressed(key)
	if (self.phase == "decision" and IsValid(self.deck) and self.deck:IsVisible()) then
		self.deck:OnKeyCodePressed(key)
	end
end

PANEL.voTailTime = 0.75

function PANEL:LineHoldTime(node)
	return ix.dialogues:NodeHoldTime(node)
end

function PANEL:PlayLine(path)
	self.lineSounds = self.lineSounds or {}

	local patch = CreateSound(game.GetWorld(), path)
	self.lineSounds[#self.lineSounds + 1] = patch

	if (patch) then
		patch:SetSoundLevel(0)
		patch:PlayEx(0.85, 100)
	end
end

function PANEL:StopLineSounds()
	for _, patch in ipairs(self.lineSounds or {}) do
		if (patch) then
			patch:Stop()
		end
	end

	self.lineSounds = {}
end

function PANEL:Think()
	self:PumpReveal()
	self:FollowScroll()

	if (self.phase == "line" and self.lineAdvanceAt and !self.bReadySent
		and !self:IsRevealing() and CurTime() >= self.lineAdvanceAt) then
		self:SendReady()
	end

	if (self.phase == "decision" and self.deckNode and IsValid(self.deck)
		and !self.deck:IsVisible() and !self:IsRevealing()) then
		self.deck:SetVisible(true)
		self:LayoutDeck()
	end

	if (self.bFinished and !self.leaving) then
		self.finishAt = self.finishAt or (CurTime() + 1.6)
		if (CurTime() >= self.finishAt) then
			self:Leave()
		end
	end
end

function PANEL:Leave()
	if (self.leaving) then return end
	self.leaving = true

	surface.PlaySound("gratua/bank/cyberpunk/ui_menu_exit.wav")
	self:AlphaTo(0, 0.55, 0, function()
		if (IsValid(self)) then
			self:Remove()
		end
	end)
end

function PANEL:OnRemove()
	self:StopLineSounds()

	local dialogue = self:GetDialogue()
	if (dialogue) then
		dialogue:OnRemove()
	end
end

function PANEL:PaintPanel(w, h)
	local notch = {tl = 0, tr = GC.Scale(26), br = 0, bl = GC.Scale(46)}
	GC.DrawGlow(0, 0, w, h, GC.WithAlpha(GC.colors.red, 20), GC.Scale(16), notch)

	if (GC.MGFXBegin(self.panel, w, h)) then
		local afac = self:GetAlpha() / 255
		GC.WornChamfer(0, 0, w, h, nil, nil, {
			cuts = notch,
			fill = GC.WithAlpha(GC.colors.bg, 255 * afac),
			stroke = GC.colors.red,
			strokeWidth = GC.Scale(3),
			worn = {
				color = GC.WithAlpha(self.accentColor or GC.colors.red, 155 * afac),
				edgeColor = GC.WithAlpha(self.accentColor or GC.colors.red, 155 * afac),
				fractal = 0.1,
				grain = 0.1,
				scratches = 0.3,
				edge = 0.6,
				scale = GC.Scale(12),
				grainScale = GC.Scale(0.6),
				scratchScale = GC.Scale(0.1),
				scratchWidth = GC.Scale(0.0005),
				edgeWidth = GC.Scale(16),
				angle = -14,
				warp = 5
			}
		})
		GC.MGFXEnd()
	else
		GC.DrawSurfacePanel(
			0,
			0,
			w,
			h,
			{notch = notch, alpha = 250, border = GC.colors.red, borderT = GC.Scale(3)}
		)
	end

	surface.SetDrawColor(GC.colors.redHot.r, GC.colors.redHot.g, GC.colors.redHot.b, 120)
	surface.DrawRect(0, 0, w - GC.Scale(26), GC.Scale(3))

	local fIn = GC.Scale(7)
	GC.DrawNotchedBorder(
		fIn,
		fIn,
		w - fIn * 2,
		h - fIn * 2,
		GC.colors.redLine,
		math.max(1, GC.Scale(2)),
		{tl = 0, tr = GC.Scale(24), br = 0, bl = GC.Scale(42)}
	)

	DrawCompass(w - GC.Scale(116), GC.Scale(190), GC.Scale(188), GC.WithAlpha(GC.colors.red, 75))

	local hx = GC.Scale(34)
	GC.DrawGlowText(
		L("dlgpTitle"),
		GC.GetFont("disp", 30),
		GC.GetFont("disp", 30, 4),
		hx,
		GC.Scale(22),
		GC.colors.red,
		GC.WithAlpha(GC.colors.red, 45),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		"LOG 0x1F · DECRYPTED",
		GC.GetFont("aur", 12),
		w - GC.Scale(30),
		GC.Scale(28),
		GC.WithAlpha(GC.colors.redMid, 200),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		L("dlgpTitleSub"),
		GC.GetFont("cond", 13),
		hx,
		GC.Scale(60),
		GC.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	GC.DrawTitleRule(hx, GC.Scale(86), w - hx - GC.Scale(30), GC.colors.red)
end

function PANEL:PaintPanelOver(w, h)
	if (IsValid(self.roll) and self.roll:IsVisible()) then return end
	if (!IsValid(self.log)) then return end

	local lx, lt = self.log:GetPos()
	local lw = self.log:GetWide()
	local lb = lt + self.log:GetTall()
	local fade = GC.Scale(40)
	local fill = GC.WithAlpha(GC.colors.bg, 255)

end

function PANEL:Paint(w, h)
	surface.SetDrawColor(GC.colors.ink)
	surface.DrawRect(0, 0, w, h)

	if (GC.MGFXBegin(self, w, h)) then
		local afac = self:GetAlpha() / 255
		GC.WornChamfer(0, 0, w, h, 0, "all", {
			fill = GC.WithAlpha(GC.colors.ink, 255 * afac),
			worn =
			{
				color =  GC.WithAlpha(GC.colors.ink, 255 * afac),
				edgeColor = GC.WithAlpha(self.accentColor or GC.colors.red, 75 * afac),
				fractal = 0.4,
				grain = 0.64,
				scratches = 0.30,
				edge = 1,
				scale = GC.Scale(6),
				grainScale = GC.Scale(0.6),
				scratchScale = GC.Scale(2),
				scratchWidth = GC.Scale(0.00009),
				edgeWidth = GC.Scale(72),
				angle = -42,
				warp = 5
			}
		})
		GC.MGFXEnd()
	end

	GC.DrawDiagonalHatch(0, 0, w, h, Color(150, 152, 165, 2), GC.Scale(22))

	GC.DrawGlow(
		w * 0.62,
		h * 0.02,
		w * 0.32,
		h * 0.30,
		GC.WithAlpha(GC.colors.red, 12),
		GC.Scale(160),
		GC.Scale(160)
	)

	local ox, oy = self.ox or 0, self.oy or 0

	GC.DrawGlow(
		ox + GC.Scale(64),
		oy + GC.Scale(64),
		GC.Scale(540),
		GC.Scale(779 + 15),
		GC.WithAlpha(self.accentColor or GC.colors.purple, 25),
		GC.Scale(95),
		GC.Scale(30)
	)

	local vio = self.accentColor or GC.colors.purple
	local railX = ox + GC.Scale(620)
	surface.SetDrawColor(vio.r, vio.g, vio.b, 120)
	local railW = math.max(1, GC.Scale(7))
	local railPeriod = GC.Scale(9)
	local railY, railEnd = oy + GC.Scale(72), oy + GC.Scale(835)

	while (railY < railEnd) do
		surface.DrawRect(railX, railY, railW, math.max(1, GC.Scale(2)))
		railY = railY + railPeriod
	end

	local stripX, stripY = ox + GC.Scale(64), oy + GC.Scale(862)
	DrawRadioLine(stripX, stripY + GC.Scale(9), GC.Scale(540), GC.WithAlpha(GC.colors.red, 150), GC.Scale(9))
	GC.DrawText(
		"ENCRYPTED · ANTI-FORCE CONTACT LOG",
		GC.GetFont("aur", 12),
		stripX,
		stripY + GC.Scale(28),
		GC.WithAlpha(GC.colors.redMid, 150),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local rx = ox + GC.Scale(636)
	GC.DrawGlowText(
		L("dlgpWarParty"),
		GC.GetFont("disp", 40),
		GC.GetFont("disp", 40, 4),
		rx,
		oy + GC.Scale(396),
		GC.colors.red,
		GC.WithAlpha(GC.colors.red, 45),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		"WAR PARTY · DET. ORDO",
		GC.GetFont("aur", 13),
		rx,
		oy + GC.Scale(444),
		GC.WithAlpha(GC.colors.redMid, 190),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local sy = oy + GC.Scale(548)
	GC.DrawText(
		L("dlgpRoster"),
		GC.GetFont("cond", 14),
		rx,
		sy,
		GC.colors.red,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	surface.SetDrawColor(GC.colors.redLine.r, GC.colors.redLine.g, GC.colors.redLine.b, 120)
	surface.DrawRect(rx, sy + GC.Scale(22), GC.Scale(452), GC.Scale(1))
end

PANEL.curMul = 0
PANEL.wishMul = 3
PANEL.nextVarChange = 0

PANEL.vhsX = 0.001
PANEL.vhsY = 0.001
PANEL.videoGlitch = 0.005

function PANEL:PaintOver(w, h)
	local GC = ix.gratua
	local factor = (self:GetAlpha() / 255)

	render.DrawMercFisheye(0.01 * factor)
	render.DrawMercChromaticAberration(0.02 * factor, true)
	render.DrawMercVHS1(self.vhsX * factor, self.vhsY * factor)

	if (GC.DrawNotchedScanlinesOpts) then
		GC.DrawNotchedScanlinesOpts(0, 0, w, h, false, {
			color = Color(22, 21, 21, 100),
			gap = GC.Scale(4),
			sweepColor = GC.WithAlpha(GC.Accent("red").main, 2)
		})
	end

	if (self.nextVarChange < CurTime()) then
		self.wishMul = math.random(1, 4)
		self.nextVarChange = CurTime() + 0.2
	end

	self.curMul = Lerp(FrameTime() * 3, self.curMul, self.wishMul)

	DrawBloom(
		0.65,
		self.curMul * factor,
		self.curMul * factor,
		self.curMul * factor,
		self.curMul * factor,
		1,
		1,
		1,
		1
	)

	render.DrawMercFilmGrain(3, 2, 0.175 * factor, 0.1, 0.7)
end

vgui.Register("ixParley", PANEL, "EditablePanel")
