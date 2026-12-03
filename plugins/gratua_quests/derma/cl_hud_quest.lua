local PANEL = {}

local W_FULL, W_MINI, MINI_INDENT, MINI_GAP = 444, 426, 18, 9
local MAX_MINI = 3

function PANEL:Init()
	if (IsValid(ix.gui.questHUD)) then
		ix.gui.questHUD:Remove()
	end

	ix.gui.questHUD = self

	self:ParentToHUD()
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)
	self:SetAlpha(0)

	self.shown = false
	self.cacheKey = ""
	self:UpdateData(true)
end

function PANEL:GetViews()
	local client = LocalPlayer()
	if (!IsValid(client)) then return end
	local character = client:GetCharacter()
	if (!character) then return end

	local pinned = character:GetPinnedQuestID()
	if (!pinned or !ix.quest.clientDefs[pinned]) then return end

	local full = ix.quest:BuildQuestView(character, pinned, false)
	if (!full) then return end

	local minis, idx, total = {}, 1, 0

	for _, id in ipairs(ix.quest.editorUI.SortedKeys(character:GetActiveQuests())) do
		total = total + 1
		if (id == pinned) then
			idx = total
		elseif (#minis < MAX_MINI and ix.quest.clientDefs[id]) then
			local mv = ix.quest:BuildQuestView(character, id, false)
			if (mv) then
				minis[#minis + 1] = mv
			end
		end
	end

	full.idx, full.total = idx, total

	return full, minis
end

function PANEL:UpdateData(bForce)
	local full, minis = self:GetViews()

	local key = ""
	if (full) then
		key = full.id.."|"..full.currentTitle.."|"..full.idx.."/"..full.total

		for _, o in ipairs(full.objectives) do
			key = key.."|"..o.desc..":"..o.cur.."/"..o.max..":"..o.state
		end

		for _, m in ipairs(minis) do
			key = key.."#"..m.id..":"..(m.currentIdx or 0)
		end
	end

	if (!bForce and key == self.cacheKey) then return end

	if (!bForce and full) then
		self:Pulse()
	end

	self.cacheKey = key
	self.full = full
	self.minis = minis or {}
	self:Relayout()
end

local function HudObjs(view)
	local out = {}

	for _, o in ipairs(view.objectives) do
		if (!o.optional or o.timed) then
			out[#out + 1] = o
		end
	end

	return out
end

local function ViewHasMarker(view)
	return istable(view.marker) and istable(view.marker.pos)
end

function PANEL:Relayout()
	if (!ix.gratua) then return end
	local gc = ix.gratua

	local m = {
		fLbl = gc.GetFont("cond", 12),
		fTag = gc.GetFont("cond", 10),
		fIdx = gc.GetFont("disp", 15),
		fTitle = gc.GetFont("disp", 30),
		fStage = gc.GetFont("cond", 16),
		fObj = gc.GetFont("cond", 18),
		fCount = gc.GetFont("disp", 18),
		fSmall = gc.GetFont("cond", 12),
		fFoot = gc.GetFont("cond", 13),
		fAur = gc.GetFont("aur", 11)
	}
	self.metrics = m

	if (!self.full) then
		self:SetSize(gc.Scale(W_FULL), 0)

		return
	end

	local h = self:TrackerH(self.full)

	for _ = 1, #self.minis do
		h = h + gc.Scale(MINI_GAP) + self:MiniH()
	end

	self:SetSize(gc.Scale(W_FULL), h)
	self:SetPos(ScrW() - gc.Scale(48) - gc.Scale(W_FULL), gc.Scale(40))
end

function PANEL:TrackerH(view)
	local gc = ix.gratua
	local headH = gc.Scale(40)
	local body = gc.Scale(13)
	body = body + gc.Scale(36)
	body = body + gc.Scale(23)
	body = body + gc.Scale(28)
	local objs = HudObjs(view)
	body = body + #objs * gc.Scale(20) + math.max(0, #objs - 1) * gc.Scale(9)
	if (ViewHasMarker(view)) then
		body = body + gc.Scale(42)
	end

	body = body + gc.Scale(15)

	return headH + body
end

function PANEL:MiniH()
	return ix.gratua.Scale(52)
end

local REVEAL_KEY = KEY_B
local REVEAL_PULSE = 5

local function IsRevealHeld()
	if (!input.IsKeyDown(REVEAL_KEY)) then return false end
	return !ix.gratua.IsInputBlocked()
end

function PANEL:Pulse()
	self.pulseUntil = RealTime() + REVEAL_PULSE
end

function PANEL:ShouldShow()
	if (!self.full or !ix.gratua) then return false end
	if (hook.Run("ShouldHideQuestHUD") == true) then return false end
	if (IsValid(ix.gui.menu)) then return false end
	return IsRevealHeld() or RealTime() < (self.pulseUntil or 0)
end

function PANEL:Think()
	local now = RealTime()
	if (now >= (self.nextDataAt or 0)) then
		self.nextDataAt = now + 0.2
		self:UpdateData(false)
	end

	local show = self:ShouldShow()
	if (show and !self.shown) then
		self.shown = true
		self:AlphaTo(255, 0.35, 0)
	elseif (!show and self.shown) then
		self.shown = false
		self:AlphaTo(0, 0.35, 0)
	end
end

function PANEL:Paint(w, h)
	local alpha = self:GetAlpha()
	if (alpha < 2 or !ix.gratua or !self.full or !self.metrics) then return end

	local fade = alpha / 255
	local y = self:DrawTracker(0, 0, ix.gratua.Scale(W_FULL), self.full, fade)

	local gc = ix.gratua

	for _, mv in ipairs(self.minis) do
		y = y + gc.Scale(MINI_GAP)
		self:DrawMini(gc.Scale(MINI_INDENT), y, gc.Scale(W_MINI), mv, fade)
		y = y + self:MiniH()
	end
end

local function FadeCol(col, fade, mul)
	return Color(col.r, col.g, col.b, (col.a or 255) * fade * (mul or 1))
end

function PANEL:DrawTracker(x, y, w, view, fade)
	local gc = ix.gratua
	local c = gc.colors
	local m = self.metrics
	local info = view.info
	local total = self:TrackerH(view)

	local notch = gc.Notch(gc.Scale(22), "tr")
	gc.DrawNotchedRect(x, y, w, total, FadeCol(Color(14, 10, 9), fade, 0.94), notch)

	surface.SetDrawColor(FadeCol(info.color, fade))
	surface.DrawRect(x, y, gc.Scale(5), total)

	local br = gc.Scale(18)
	surface.SetDrawColor(FadeCol(info.color, fade))
	surface.DrawRect(x + gc.Scale(3), y, br, gc.Scale(2))
	surface.DrawRect(x + gc.Scale(3), y, gc.Scale(2), br)
	surface.DrawRect(x + w - br, y + total - gc.Scale(2), br, gc.Scale(2))
	surface.DrawRect(x + w - gc.Scale(2), y + total - br, gc.Scale(2), br)

	local headH = gc.Scale(40)
	local padL = x + gc.Scale(20)

	local lbl = L("questActiveQuest")
	gc.DrawText(
		lbl,
		m.fLbl,
		padL,
		y + headH * 0.5,
		FadeCol(info.color, fade),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
	surface.SetFont(m.fLbl)
	local lblW = surface.GetTextSize(lbl)
	local tagX = padL + lblW + gc.Scale(12)
	surface.SetFont(m.fTag)
	local tagW = surface.GetTextSize(L(info.tag)) + gc.Scale(14)
	gc.DrawNotchedBorder(
		tagX,
		y + headH * 0.5 - gc.Scale(9),
		tagW,
		gc.Scale(18),
		FadeCol(info.dim, fade),
		math.max(1, gc.Scale(1))
	)
	gc.DrawText(
		L(info.tag),
		m.fTag,
		tagX + tagW * 0.5,
		y + headH * 0.5,
		FadeCol(info.color, fade),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)
	gc.DrawText(
		info.ax.." · "..view.idx.."/"..view.total,
		m.fIdx,
		x + w - gc.Scale(18),
		y + headH * 0.5,
		FadeCol(info.color, fade),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)

	surface.SetDrawColor(FadeCol(info.dim, fade))
	surface.DrawRect(x + gc.Scale(5), y + headH, w - gc.Scale(5), math.max(1, gc.Scale(1)))

	local cy = y + headH + gc.Scale(13)
	gc.DrawText(view.name, m.fTitle, padL, cy, FadeCol(c.tx, fade), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	cy = cy + gc.Scale(36)

	cy = cy + gc.Scale(9)
	surface.SetDrawColor(FadeCol(info.color, fade))
	surface.DrawRect(padL, cy, (w - gc.Scale(38)) * 0.64, gc.Scale(2))
	cy = cy + gc.Scale(14)

	ix.quest.DrawDiamond(
		padL + gc.Scale(5),
		cy + gc.Scale(8),
		gc.Scale(5),
		gc.Scale(5),
		FadeCol(info.color, fade)
	)
	gc.DrawText(
		view.stageLabel,
		m.fStage,
		padL + gc.Scale(16),
		cy + gc.Scale(8),
		FadeCol(c.txDim, fade),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
	cy = cy + gc.Scale(28)

	local objs = HudObjs(view)
	local rowW = w - gc.Scale(20) - gc.Scale(18)

	for i, o in ipairs(objs) do
		self:DrawObjRow(padL, cy, rowW, o, fade)
		cy = cy + gc.Scale(20) + (i < #objs and gc.Scale(9) or 0)
	end

	if (ViewHasMarker(view)) then
		cy = cy + gc.Scale(13)
		surface.SetDrawColor(FadeCol(gc.WithAlpha(info.color, 26), fade))
		surface.DrawRect(padL, cy, w - gc.Scale(20) - gc.Scale(18), math.max(1, gc.Scale(1)))
		cy = cy + gc.Scale(11)
		local footMid = cy + gc.Scale(8)
		ix.quest.DrawDiamond(padL + gc.Scale(6), footMid, gc.Scale(5), gc.Scale(5), FadeCol(info.color, fade))
		gc.DrawText(
			L("questObjectiveMarker"),
			m.fFoot,
			padL + gc.Scale(18),
			footMid,
			FadeCol(c.txDim, fade),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
		surface.SetFont(m.fFoot)
		local mw = surface.GetTextSize(L("questObjectiveMarker"))
		gc.DrawText(
			"WAYPOINT",
			m.fAur,
			padL + gc.Scale(18) + mw + gc.Scale(10),
			footMid,
			FadeCol(info.color, fade, 0.7),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
		local dist = ix.quest:GetMarkerDistanceText(view.marker)
		if (dist) then
			gc.DrawText(
				dist,
				m.fCount,
				x + w - gc.Scale(18),
				footMid,
				FadeCol(info.color, fade),
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)
		end
	end

	if (gc.DrawNotchedScanlinesOpts) then
		gc.DrawNotchedScanlinesOpts(x, y, w, total, notch, {
			color = Color(22, 21, 21, 100 * fade),
			gap = gc.Scale(4),
			sweepColor = gc.WithAlpha(info.color, 25 * fade)
		})
	end

	gc.DrawNotchedBorder(x, y, w, total, FadeCol(info.dim, fade), gc.Scale(2), notch)

	return y + total
end

function PANEL:DrawObjRow(x, y, w, o, fade)
	local gc = ix.gratua
	local c = gc.colors
	local m = self.metrics
	local info = self.full.info
	local rowH = math.Round(gc.Scale(18))
	local boxX = math.Round(x)
	local boxY = math.Round(y + (gc.Scale(20) - rowH) * 0.5)
	local boxStroke = math.max(1, math.Round(gc.Scale(2)))

	if (o.state == "failed") then
		gc.DrawNotchedBorder(boxX, boxY, rowH, rowH, FadeCol(c.red, fade), boxStroke)
		ix.quest.DrawCross(boxX, boxY, rowH, FadeCol(c.red, fade))
	elseif (o.state == "done" and !o.timed) then
		surface.SetDrawColor(FadeCol(gc.WithAlpha(c.green, 30), fade))
		surface.DrawRect(boxX, boxY, rowH, rowH)
		gc.DrawNotchedBorder(boxX, boxY, rowH, rowH, FadeCol(c.green, fade), boxStroke)
		ix.quest.DrawCheck(boxX, boxY, rowH, FadeCol(c.green, fade))
	else
		gc.DrawNotchedBorder(boxX, boxY, rowH, rowH, FadeCol(info.dim, fade), boxStroke)
		if (o.state == "now") then
			ix.quest.DrawStateDiamond(boxX, boxY, rowH, FadeCol(info.color, fade))
		end
	end

	local rx = x + w
	local cy = y + gc.Scale(10)
	local textRight
	if (o.timed) then
		local secs = o.timerEnd and (o.timerEnd - CurTime()) or o.duration
		local dur = ix.quest.FormatDuration(secs)
		local dcol = FadeCol(o.tfail and c.red or c.amber, fade)
		surface.SetFont(m.fCount)
		local dw = surface.GetTextSize(dur)
		gc.DrawText(dur, m.fCount, rx, cy, dcol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		local clockR = gc.Scale(6)
		local clockX = rx - dw - gc.Scale(9) - clockR
		ix.quest.DrawClock(clockX, cy, clockR, dcol)
		textRight = clockX - clockR - gc.Scale(10)
	else
		local countW = gc.Scale(46)
		surface.SetFont(m.fSmall)
		local maxW = surface.GetTextSize("/"..o.max)
		gc.DrawText(
			"/"..o.max,
			m.fSmall,
			rx,
			cy,
			FadeCol(c.txFaint, fade),
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
		gc.DrawText(
			tostring(o.cur),
			m.fCount,
			rx - maxW,
			cy,
			FadeCol(o.state == "done" and c.green or c.tx, fade),
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
		textRight = rx - countW
		if (o.max > 1) then
			local my = y + gc.Scale(10) - gc.Scale(3.5)
			local meterW = gc.Scale(66)
			gc.DrawMeter(
				textRight - meterW,
				my,
				meterW,
				gc.Scale(7),
				math.min(o.max, 20),
				math.min(o.cur, 20),
				FadeCol(o.state == "done" and c.green or info.color, fade),
				FadeCol(gc.WithAlpha(info.dim, 90), fade)
			)
			textRight = textRight - meterW - gc.Scale(10)
		end
	end

	local textX = x + rowH + gc.Scale(11)
	local col = o.state == "failed" and gc.WithAlpha(c.red, 210)
		or (o.state == "done" and c.txFaint or (o.state == "now" and c.tx or c.txDim))
	gc.DrawText(
		ix.gratua.editor.Ellipsize(o.desc, m.fObj, textRight - textX),
		m.fObj,
		textX,
		y + gc.Scale(10),
		FadeCol(col, fade),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
end

function PANEL:DrawMini(x, y, w, view, fade)
	local gc = ix.gratua
	local c = gc.colors
	local m = self.metrics
	local info = view.info
	local h = self:MiniH()

	local notch = gc.Notch(gc.Scale(16), "tr")
	gc.DrawNotchedRect(x, y, w, h, FadeCol(Color(14, 10, 9), fade, 0.9), notch)
	surface.SetDrawColor(FadeCol(info.color, fade))
	surface.DrawRect(x, y, gc.Scale(5), h)

	local padL = x + gc.Scale(20)
	surface.SetFont(m.fTag)
	local tagW = surface.GetTextSize(L(info.tag)) + gc.Scale(14)
	gc.DrawNotchedBorder(
		padL,
		y + gc.Scale(10),
		tagW,
		gc.Scale(18),
		FadeCol(info.dim, fade),
		math.max(1, gc.Scale(1))
	)
	gc.DrawText(
		L(info.tag),
		m.fTag,
		padL + tagW * 0.5,
		y + gc.Scale(19),
		FadeCol(info.color, fade),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	gc.DrawText(
		L("questStageSS", (view.currentIdx or 1), math.max(1, #view.stages)),
		m.fStage,
		x + w - gc.Scale(16),
		y + gc.Scale(19),
		FadeCol(info.color, fade),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)

	gc.DrawText(
		ix.gratua.editor.Ellipsize(view.name, m.fStage, w - gc.Scale(40)),
		m.fStage,
		padL,
		y + h - gc.Scale(15),
		FadeCol(c.tx, fade),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	if (gc.DrawNotchedScanlinesOpts) then
		gc.DrawNotchedScanlinesOpts(x, y, w, h, notch, {
			color = Color(22, 21, 21, 90 * fade),
			gap = gc.Scale(4),
			sweepColor = gc.WithAlpha(info.color, 20 * fade)
		})
	end

	gc.DrawNotchedBorder(x, y, w, h, FadeCol(info.dim, fade), math.max(1, gc.Scale(1.5)), notch)
end

vgui.Register("ixGCQuestHUD", PANEL, "Panel")
