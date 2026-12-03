local GC = ix.gratua

local PANEL = {}

local sin, pi = math.sin, math.pi
local clamp = math.Clamp

local function DiamondVerts(cx, cy, size)
	local half = size * 0.71
	return {
		{x = cx, y = cy - half, u = 0, v = 0},
		{x = cx + half, y = cy, u = 0, v = 0},
		{x = cx, y = cy + half, u = 0, v = 0},
		{x = cx - half, y = cy, u = 0, v = 0}
	}
end

local function DrawDiamond(cx, cy, size, color)
	GC.DrawPoly(DiamondVerts(cx, cy, size), color)
end

local function DrawDiamondOutline(cx, cy, size, color)
	surface.SetDrawColor(color.r, color.g, color.b, color.a or 255)
	local verts = DiamondVerts(cx, cy, size)
	for i = 1, 4 do
		local a, b = verts[i], verts[i % 4 + 1]
		surface.DrawLine(a.x, a.y, b.x, b.y)
	end
end

local function MatSize(mat)
	local w, h = mat:GetInt("$realwidth"), mat:GetInt("$realheight")
	if (!w or w <= 0 or !h or h <= 0) then
		w, h = mat:Width(), mat:Height()
	end
	return w, h
end

local function IsURL(s)
	return isstring(s) and s:match("^https?://") != nil
end

local function PushNotchStencil(x, y, w, h, n)
	ix.gratua._stencilGuard = true

	render.ClearStencil()
	render.SetStencilEnable(true)
	render.SetStencilWriteMask(0xFF)
	render.SetStencilTestMask(0xFF)
	render.SetStencilReferenceValue(1)
	render.SetStencilCompareFunction(STENCIL_ALWAYS)
	render.SetStencilPassOperation(STENCIL_REPLACE)
	render.SetStencilFailOperation(STENCIL_KEEP)
	render.SetStencilZFailOperation(STENCIL_KEEP)

	render.OverrideColorWriteEnable(true, false)
		ix.gratua.DrawNotchedRect(x, y, w, h, color_white, n)
	render.OverrideColorWriteEnable(false, false)

	render.SetStencilCompareFunction(STENCIL_EQUAL)
	render.SetStencilPassOperation(STENCIL_KEEP)
end

local function PopStencil()
	ix.gratua._stencilGuard = nil
	render.SetStencilEnable(false)
end

function PANEL:Init()
	if (ix.gui.transfer) then
		ix.gui.transfer:Remove()
	end

	ix.gui.transfer = self

	self:SetSize(ScrW(), ScrH())
	self:SetAlpha(0)
	self:AlphaTo(255, 0.4)
	self:MakePopup()

	self.state = nil
	self.spoolEndAt = nil
	self.flashAt = nil
	self.abortNote = nil
	self.introAt = CurTime()
	self.animZone = 0
	self.animAgree = 0
	self.pips = {}
	self.armedAt = nil

	self.agreeBtn = self:Add("EditablePanel")
	self.agreeBtn:SetCursor("hand")
	self.agreeBtn.Paint = function(btn, w, h) self:PaintAgreeBtn(btn, w, h) end
	self.agreeBtn.OnMousePressed = function()
		if (self.closing) then return end
		ix.gratua.PlayPress()
		netstream.Start("ixTrAgree")
	end

	self.engageBtn = self:Add("EditablePanel")
	self.engageBtn.Paint = function(btn, w, h) self:PaintEngageBtn(btn, w, h) end
	self.engageBtn.OnMousePressed = function()
		if (self.closing) then return end
		ix.gratua.PlayPress()
		netstream.Start("ixTrEngage")
	end

	self.cancelBtn = self:Add("EditablePanel")
	self.cancelBtn.Paint = function(btn, w, h) self:PaintCancelBtn(btn, w, h) end
	self.cancelBtn.OnMousePressed = function()
		if (self.closing) then return end
		ix.gratua.PlayPress()
		netstream.Start("ixTrCancel")
	end

	self.renderFrame = self:Add("EditablePanel")
	self.renderFrame.Paint = function(p, w, h) self:PaintRenderBase(p, w, h) end
	self.renderFrame.PaintOver = function(p, w, h) self:PaintRenderOver(p, w, h) end
end

function PANEL:Setup(payload)
	self.dest = payload

	local art = payload.render
	if (art and art.image != "") then
		if (IsURL(art.image)) then
			local html = self.renderFrame:Add("DHTML")
			html:Dock(FILL)
			ix.gratua.DockMargin(html, 3, 3, 3, 3)
			html:SetMouseInputEnabled(false)
			html:SetKeyboardInputEnabled(false)

			local artHTML = ix.codex and ix.codex.ArtHTML
			if (artHTML) then
				html:SetHTML(artHTML(art.image, art.scale, art.offX, art.offY))
			else
				html:SetHTML("<body style='margin:0;background:#0a0807'><img src=\""..
					art.image:gsub("[\"'<>]", "").."\" style='width:100%;height:100%;object-fit:cover'></body>")
			end
		else
			self.artMat = Material(art.image)
		end
	end

	self:InvalidateLayout(true)
end

function PANEL:SetState(state)
	if (state.armed and !(self.state and self.state.armed)) then
		self.armedAt = CurTime()
	end

	self.state = state
	self.spoolEndAt = state.spool >= 0 and (CurTime() + state.spool) or nil

	local uid = LocalPlayer():UserID()
	self.me = nil
	for _, row in ipairs(state.roster) do
		if (row.uid == uid) then
			self.me = row

			break
		end
	end
end

function PANEL:OnAbort(reason)
	self.spoolEndAt = nil
	self.abortNote = {text = L(reason != "" and reason or "trAborted"), at = CurTime()}
end

function PANEL:Flash()
	self.flashAt = CurTime()
end

function PANEL:Close()
	if (self.closing) then return end

	self.closing = true
	self.outroAt = CurTime()
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)
	self:AlphaTo(0, 0.3, 0.3, function() self:Remove() end)
end

function PANEL:OnKeyCodePressed(key)
	if (key == KEY_ESCAPE) then
		self:Close()
	end
end

function PANEL:OnRemove()
	if (ix.gui.transfer == self) then
		ix.gui.transfer = nil
	end
end

function PANEL:RefMap()
	local w, h = self:GetSize()
	local sc = math.min(w / 1920, h / 1080)
	return sc, (w - 1920 * sc) * 0.5, (h - 1080 * sc) * 0.5
end

function PANEL:PerformLayout()
	local sc, ox, oy = self:RefMap()
	local function X(rx) return ox + rx * sc end
	local function Y(ry) return oy + ry * sc end
	local function S(rp) return rp * sc end

	self.renderFrame:SetPos(X(56), Y(352))
	self.renderFrame:SetSize(S(706), S(514))

	self.cancelBtn:SetPos(X(832), Y(870))
	self.cancelBtn:SetSize(S(190), S(62))

	self.agreeBtn:SetPos(X(1038), Y(870))
	self.agreeBtn:SetSize(S(300), S(62))

	self.engageBtn:SetPos(X(1354), Y(870))
	self.engageBtn:SetSize(S(480), S(62))
end

function PANEL:Counts()
	local state = self.state
	if (!state) then return 0, 0, 0, 1 end

	local total, zone, agree = #state.roster, 0, 0
	for _, row in ipairs(state.roster) do
		if (row.zone) then
			zone = zone + 1
		end

		if (row.agreed) then
			agree = agree + 1
		end
	end

	return total, zone, agree, ix.transfer.Majority(total)
end

function PANEL:IsSpooling()
	return self.spoolEndAt != nil and CurTime() < self.spoolEndAt
end

function PANEL:IntroF(delay, dur)
	local f = clamp(((CurTime() - (self.introAt or 0)) - delay) / (dur or 0.4), 0, 1)
	f = 1 - (1 - f) ^ 2

	if (self.outroAt) then
		local o = clamp((CurTime() - self.outroAt - math.max(0, 0.38 - delay) * 0.5) / 0.25, 0, 1)
		f = f * (1 - o * o)
	end

	return f
end

function PANEL:Think()
	if (!self.closing and gui.IsGameUIVisible()) then
		gui.HideGameUI()
		self:Close()
	end

	if (IsValid(self.renderFrame)) then
		self.renderFrame:SetAlpha(255 * self:IntroF(0.14))
	end

	if (IsValid(self.cancelBtn)) then
		self.cancelBtn:SetAlpha(255 * self:IntroF(0.3))
	end

	if (IsValid(self.agreeBtn)) then
		self.agreeBtn:SetAlpha(255 * self:IntroF(0.34))
	end

	if (IsValid(self.engageBtn)) then
		self.engageBtn:SetAlpha(255 * self:IntroF(0.38))
	end
end

function PANEL:Paint(w, h)
	local c = GC.colors

	surface.SetDrawColor(c.bg)
	surface.DrawRect(0, 0, w, h)

	if (!self.dest) then return end

	local sc, ox, oy = self:RefMap()
	local function X(rx) return ox + rx * sc end
	local function Y(ry) return oy + ry * sc end
	local function S(rp) return rp * sc end
	local t = CurTime()

	GC.DrawTickRail(X(0), Y(6), S(1920), S(26), GC.WithAlpha(c.red, 90))

	local function Section(delay, slide, fn)
		local f = self:IntroF(delay)
		if (f <= 0.01) then return end

		local Ys = function(ry) return Y(ry + (1 - f) * slide) end
		surface.SetAlphaMultiplier(f)
		fn(Ys, f)
		surface.SetAlphaMultiplier(1)
	end

	Section(0, -10, function(Ys) self:PaintHeader(c, X, Ys, S, t) end)
	Section(0.08, 14, function(Ys) self:PaintDest(c, X, Ys, S, t) end)
	Section(0.16, 18, function(Ys, f) self:PaintMuster(c, X, Ys, S, t, f) end)
	Section(0.3, 8, function(Ys) self:PaintChrome(c, X, Ys, S, t) end)

	GC.DrawScanlines(0, 0, w, h, 14)

	if (self.flashAt) then
		local f = clamp((t - self.flashAt) / 0.7, 0, 1)
		local a = f < 0.1 and f / 0.1 or 1 - (f - 0.1) / 0.9
		surface.SetDrawColor(c.redHot.r, c.redHot.g, c.redHot.b, 218 * a)
		surface.DrawRect(0, 0, w, h)
	end
end

function PANEL:PaintHeader(c, X, Y, S, t)
	local pulse = 0.45 + 0.55 * math.abs(sin(t * 2))

	DrawDiamond(X(63), Y(58), S(15), GC.WithAlpha(c.red, 255 * pulse))

	GC.DrawGlowText(L("trTitle"), GC.GetFont("disp", 34), GC.GetFont("disp", 34, 6),
		X(91), Y(44), c.red, GC.WithAlpha(c.redGlow, 120), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	GC.DrawAurText("GROUP TRANSFER · MUSTER TO JUMP", GC.GetFont("aur", 14), X(91), Y(84),
		GC.WithAlpha(c.red, 165), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	local total = self:Counts()
	local font = GC.GetFont("cond", 18)
	local value = total.." "..L("trFighters")
	surface.SetFont(font)
	local vw = surface.GetTextSize(value)

	GC.DrawText(value, font, X(1864), Y(50), c.red, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

	local label = L("trSquad").." · "
	local lw = surface.GetTextSize(label)
	GC.DrawText(label, font, X(1864) - vw, Y(50), c.txDim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
	DrawDiamond(X(1864) - vw - lw - S(15), Y(60), S(9), c.red)

	GC.DrawAurText(
		"ORDO NODE · BUILD "..(Schema and Schema.version or "3.2.0"),
		GC.GetFont("aur", 12),
		X(1864),
		Y(80),
		GC.WithAlpha(c.red, 150),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)
end

function PANEL:PaintDest(c, X, Y, S, t)
	local d = self.dest

	local labFont = ix.gratua.GetFont("cond", 16)
	ix.gratua.DrawText(L("trDest"), labFont, X(56), Y(150), c.red, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	surface.SetFont(labFont)
	local lw = surface.GetTextSize(L("trDest"))
	local aurFont = ix.gratua.GetFont("aur", 12)
	local caption = ix.gratua.AurText("DESTINATION")
	ix.gratua.DrawAurText(caption, aurFont, X(56) + lw + S(14), Y(154),
		ix.gratua.WithAlpha(c.red, 150), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, true)
	surface.SetFont(aurFont)
	local aw = surface.GetTextSize(caption)
	surface.SetDrawColor(c.redLine)
	surface.DrawRect(X(56) + lw + aw + S(28), Y(158), S(706) - lw - aw - S(28), math.max(1, S(2)))

	local routeY = Y(206)
	local fromFont = ix.gratua.GetFont("cond", 20)
	local nameMax = S(238)
	local origin = L(tostring(d.origin or "—")):utf8upper()
	local destNm = L(tostring(d.name or "—")):utf8upper()
	if (ix.gratua.editor and ix.gratua.editor.Ellipsize) then
		origin = ix.gratua.editor.Ellipsize(origin, fromFont, nameMax)
		destNm = ix.gratua.editor.Ellipsize(destNm, fromFont, nameMax)
	end

	DrawDiamond(X(62), routeY, S(12), c.txFaint)
	ix.gratua.DrawText(origin, fromFont, X(78), routeY, c.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	surface.SetFont(fromFont)
	local ow = surface.GetTextSize(origin)
	local dw = surface.GetTextSize(destNm)

	local laneX1 = X(78) + ow + S(16)
	local laneX2 = X(762) - dw - S(32)
	if (laneX2 > laneX1 + S(20)) then
		surface.SetDrawColor(ix.gratua.WithAlpha(c.red, 153))
		local px = laneX1 - ((t * S(22)) % S(14))
		while (px < laneX2 - S(7)) do
			if (px >= laneX1) then
				surface.DrawRect(px, routeY - math.max(1, S(1)), S(7), math.max(1, S(2)))
			end
			px = px + S(14)
		end

		local shipF = (t / 3.4) % 1
		local shipX = laneX1 + (laneX2 - laneX1) * shipF
		for k = 1, 4 do
			local tx2 = shipX - k * S(9)
			if (tx2 > laneX1) then
				DrawDiamond(tx2, routeY, S(10 - k * 1.6), ix.gratua.WithAlpha(c.red, 140 * (1 - k / 5)))
			end
		end
		DrawDiamond(shipX, routeY, S(10), ix.gratua.LerpColor(0.35, c.red, color_white))
	end

	DrawDiamond(laneX2 + S(12), routeY, S(12), c.red)
	ix.gratua.DrawText(destNm, fromFont, X(762), routeY, c.tx, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

	local fullName = L(tostring(d.name or "—")):utf8upper()
	local nameFont, nameBlur
	for _, size in ipairs({88, 72, 60, 48, 38}) do
		nameFont, nameBlur = ix.gratua.GetFont("disp", size), ix.gratua.GetFont("disp", size, 8)
		surface.SetFont(nameFont)
		if (surface.GetTextSize(fullName) <= S(700) or size == 38) then break end
	end

	if (ix.gratua.editor and ix.gratua.editor.Ellipsize) then
		fullName = ix.gratua.editor.Ellipsize(fullName, nameFont, S(700))
	end

	ix.gratua.DrawGlowText(fullName, nameFont, nameBlur, X(56), Y(232),
		c.red, ix.gratua.WithAlpha(c.redGlow, 140), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	if (d.subtitle and d.subtitle != "") then
		ix.gratua.DrawAurText(tostring(d.subtitle):utf8upper(), ix.gratua.GetFont("aur", 16), X(56), Y(322),
			ix.gratua.WithAlpha(c.red, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end

	local colW = S(333)

	for i, row in ipairs(d.stats or {}) do
		local col = (i - 1) % 2
		local rowi = math.floor((i - 1) / 2)
		local rx = X(56) + col * (colW + S(40))
		local ry = Y(886) + rowi * S(49)

		ix.gratua.DrawText(L(row.k), ix.gratua.GetFont("cond", 15),
			rx, ry + S(24), c.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		ix.gratua.DrawText(L(tostring(row.v)), ix.gratua.GetFont("disp", 26), rx + colW, ry + S(24),
			row.warn and c.amber or c.tx, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		surface.SetDrawColor(c.redGhost)
		surface.DrawRect(rx, ry + S(47), colW, math.max(1, S(1)))
	end
end

function PANEL:PaintRenderBase(p, w, h)
	local c = ix.gratua.colors
	local n = ix.gratua.Notch(ix.gratua.Scale(26), "tr bl")

	ix.gratua.DrawNotchedRect(0, 0, w, h, c.bg2, n)

	PushNotchStencil(0, 0, w, h, n)
	local r = self.dest and self.dest.render
	if (self.artMat and !self.artMat:IsError() and r) then
		local iw, ih = MatSize(self.artMat)
		if (iw > 0 and ih > 0) then
			local base = math.max(w / iw, h / ih)
			local s = base * clamp(r.scale or 1, 0.05, 12)
			local dw, dh = iw * s, ih * s
			surface.SetMaterial(self.artMat)
			surface.SetDrawColor(255, 255, 255, 225)
			surface.DrawTexturedRect((w - dw) * 0.5 + (r.offX or 0) * w, (h - dh) * 0.5 + (r.offY or 0) * h, dw, dh)
		end
	end

	ix.gratua.DrawDotField(0, 0, w, h, ix.gratua.WithAlpha(c.redMid, 31), ix.gratua.Scale(30), math.max(1, ix.gratua.Scale(1.4)))
	PopStencil()
end

function PANEL:PaintRenderOver(p, w, h)
	local c = ix.gratua.colors
	local t = CurTime()
	local n = ix.gratua.Notch(ix.gratua.Scale(26), "tr bl")

	if (self:IsSpooling()) then
		local a = 0.4 + 0.5 * math.abs(sin(t * pi))
		local cx, cy = w * 0.5, h * 0.5
		for i = 0, 13 do
			local ang = math.rad(i / 14 * 360 + t * 6)
			local len = h * 0.36
			local x2, y2 = cx + math.cos(ang) * len, cy + math.sin(ang) * len
			surface.SetDrawColor(ix.gratua.WithAlpha(ix.gratua.LerpColor(0.35, c.red, color_white), 140 * a))
			surface.DrawLine(cx + math.cos(ang) * len * 0.35, cy + math.sin(ang) * len * 0.35, x2, y2)
		end
		ix.gratua.DrawInsetGlow(0, 0, w, h, ix.gratua.WithAlpha(c.red, 56 * a), ix.gratua.Scale(60), n)
	end

	if (self:IsSpooling() or (self.spoolEndAt and CurTime() < self.spoolEndAt + 0.3)) then
		local remaining = math.max(0, (self.spoolEndAt or 0) - CurTime())
		local pct = 1 - remaining / ix.transfer.SPOOL_TIME
		local oy = h - ix.gratua.Scale(104)

		ix.gratua.DrawGradient(
			0,
			oy - ix.gratua.Scale(30),
			w,
			ix.gratua.Scale(134),
			ix.gratua.WithAlpha(c.ink, 240),
			true
		)

		ix.gratua.DrawText(L("trCharge"), ix.gratua.GetFont("cond", 16),
			ix.gratua.Scale(22), oy, c.red, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		ix.gratua.DrawAurText(
			"HYPERDRIVE SPOOL",
			ix.gratua.GetFont("aur", 12),
			ix.gratua.Scale(22),
			oy + ix.gratua.Scale(22),
			ix.gratua.WithAlpha(c.red, 150),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		local count = math.max(0, math.ceil(remaining / (ix.transfer.SPOOL_TIME / 3)))
		if (count != self.lastSpoolCount) then
			self.lastSpoolCount = count
			self.countPopAt = CurTime()
		end

		local pop = self.countPopAt and math.max(0, 1 - (CurTime() - self.countPopAt) / 0.3) or 0
		if (pop > 0) then
			ix.gratua.DrawText(
				tostring(count),
				ix.gratua.GetFont("disp", 76, 8),
				w - ix.gratua.Scale(22),
				oy + ix.gratua.Scale(20),
				ix.gratua.WithAlpha(c.redHot, 220 * pop),
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)
		end
		ix.gratua.DrawText(tostring(count), ix.gratua.GetFont("disp", 76),
			w - ix.gratua.Scale(22), oy + ix.gratua.Scale(20), c.red, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

		local bx, by, bw, bh = ix.gratua.Scale(22), oy + ix.gratua.Scale(48), w - ix.gratua.Scale(44), ix.gratua.Scale(28)
		surface.SetDrawColor(ix.gratua.WithAlpha(c.red, 18))
		surface.DrawRect(bx, by, bw, bh)
		surface.SetDrawColor(ix.gratua.WithAlpha(c.redHot, 255))
		surface.DrawRect(bx, by, bw * pct, bh)
		surface.SetDrawColor(ix.gratua.WithAlpha(c.ink, 180))
		for i = 1, 15 do
			surface.DrawRect(bx + bw * i / 16, by + ix.gratua.Scale(3), math.max(1, ix.gratua.Scale(2)), bh - ix.gratua.Scale(6))
		end
		ix.gratua.DrawNotchedBorder(bx, by, bw, bh, c.red, math.max(1, ix.gratua.Scale(2)))
	end

	local tagFont = ix.gratua.GetFont("cond", 13)
	local tag = L("trHolo")
	surface.SetFont(tagFont)
	local tw, th = surface.GetTextSize(tag)
	ix.gratua.DrawPoly({
		{x = 0, y = 0, u = 0, v = 0},
		{x = tw + ix.gratua.Scale(26), y = 0, u = 0, v = 0},
		{x = tw + ix.gratua.Scale(14), y = th + ix.gratua.Scale(10), u = 0, v = 0},
		{x = 0, y = th + ix.gratua.Scale(10), u = 0, v = 0}
	}, c.red)
	ix.gratua.DrawText(tag, tagFont, ix.gratua.Scale(12), ix.gratua.Scale(5), c.ink, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	ix.gratua.DrawNotchedBorder(0, 0, w, h, c.redLine, math.max(1, ix.gratua.Scale(2)), n)
end

function PANEL:PaintMuster(c, X, Y, S, t, sectionF)
	sectionF = sectionF or 1
	local mx, my, mw, mh = X(802), Y(150), S(1062), S(834)
	local n = ix.gratua.Notch(S(26), "tr bl")

	ix.gratua.DrawNotchedRect(mx, my, mw, mh, ix.gratua.WithAlpha(c.surfaceTop, 168), n)
	ix.gratua.DrawNotchedGradient(mx, my, mw, mh, ix.gratua.WithAlpha(c.ink, 158), n)

	local armedFlash = self.armedAt and math.max(0, 1 - (t - self.armedAt) / 0.6) or 0
	ix.gratua.DrawNotchedBorder(mx, my, mw, mh, ix.gratua.LerpColor(armedFlash, c.redLine, c.redHot),
		math.max(1, S(2)), n)

	local state = self.state
	if (!state) then return end

	local total, zone, agree, majority = self:Counts()
	local cx = X(832)

	local blend = math.min(1, FrameTime() * 9)
	self.animZone = Lerp(blend, self.animZone or 0, zone)
	self.animAgree = Lerp(blend, self.animAgree or 0, agree)

	self:PaintGauge(c, cx, Y(176), S(488), S, L("trGaugeZone"), "IN TRANSFER ZONE",
		self.animZone, total, nil, zone == total and total > 0,
		L("trAllPresent"), L("trGathering"))
	self:PaintGauge(c, cx + S(514), Y(176), S(488), S, L("trGaugeAgree"), "VOTED TO JUMP",
		self.animAgree, total, majority, agree >= majority and total > 0,
		L("trMajorityYes"), L("trMajorityNo", majority))

	surface.SetDrawColor(c.redLine)
	surface.DrawRect(cx, Y(348), S(1002), math.max(1, S(2)))

	ix.gratua.DrawText(L("trRoster"), ix.gratua.GetFont("cond", 14), cx, Y(368), c.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	surface.SetFont(ix.gratua.GetFont("cond", 14))
	local rlw = surface.GetTextSize(L("trRoster"))
	ix.gratua.DrawAurText("ROSTER", ix.gratua.GetFont("aur", 11), cx + rlw + S(14), Y(371),
		ix.gratua.WithAlpha(c.red, 150), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	ix.gratua.DrawText(
		L("trColVote"),
		ix.gratua.GetFont("cond", 12),
		X(1834) - S(23),
		Y(369),
		c.red,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_TOP
	)
	ix.gratua.DrawText(
		L("trColZone"),
		ix.gratua.GetFont("cond", 12),
		X(1834) - S(23) - S(59),
		Y(369),
		c.red,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_TOP
	)

	local rows = math.max(10, math.ceil(#state.roster / 2))
	local gridY, gridH = Y(400), S(450)
	local rowH = (gridH - (rows - 1) * S(6)) / rows
	local colW = (S(1002) - S(26)) * 0.5

	for i, row in ipairs(state.roster) do
		local col = math.floor((i - 1) / rows)
		local rowi = (i - 1) % rows
		if (col > 1) then break end

		local rowF = self:IntroF(0.24 + (i - 1) * 0.025, 0.3)
		if (rowF > 0.01) then
			surface.SetAlphaMultiplier(sectionF * rowF)
			self:PaintRosterRow(c, row, i, cx + col * (colW + S(26)) + S(10) * (1 - rowF),
				gridY + rowi * (rowH + S(6)), colW, rowH, S)
		end
	end
	surface.SetAlphaMultiplier(sectionF)

	ix.gratua.DrawText(
		L("trAgreeCap"),
		ix.gratua.GetFont("cond", 12),
		X(1038) + S(150),
		Y(942),
		c.txFaint,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_TOP
	)
	self:PaintEngageCap(c, X, Y, S, total, zone, agree, majority, t)
end

function PANEL:PaintGauge(c, gx, gy, gw, S, label, aur, count, total, mark, met, metTx, unmetTx)
	ix.gratua.DrawText(label, ix.gratua.GetFont("cond", 17), gx, gy, c.red, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	ix.gratua.DrawAurText(
		aur,
		ix.gratua.GetFont("aur", 11),
		gx,
		gy + S(22),
		ix.gratua.WithAlpha(c.red, 150),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local countFont = ix.gratua.GetFont("disp", 64)
	local subFont = ix.gratua.GetFont("disp", 30)
	surface.SetFont(subFont)
	local sw = surface.GetTextSize("/"..total)
	ix.gratua.DrawText("/"..total, subFont, gx + gw, gy + S(38), c.redDim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
	ix.gratua.DrawGlowText(tostring(math.Round(count)), countFont, ix.gratua.GetFont("disp", 64, 8), gx + gw - sw - S(6), gy + S(48),
		c.red, ix.gratua.WithAlpha(c.redGlow, 140), TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)

	local segY, segH = gy + S(62), S(22)
	local gap = S(3)
	local segW = (gw - gap * (total - 1)) / math.max(1, total)
	for i = 0, total - 1 do
		local f = clamp(count - i, 0, 1)
		local col = ix.gratua.LerpColor(f, c.redDim, c.red)
		surface.SetDrawColor(col.r, col.g, col.b, 107 + 148 * f)
		surface.DrawRect(gx + i * (segW + gap), segY, math.max(1, segW), segH)
	end

	if (mark and total > 0) then
		local markX = gx + gw * (mark / total)
		surface.SetDrawColor(ix.gratua.WithAlpha(c.tx, 217))
		surface.DrawRect(markX, segY - S(6), math.max(1, S(2)), segH + S(12))
		DrawDiamond(markX + S(1), segY - S(11), S(7), c.tx)
	end

	local condY = gy + S(97)
	if (met) then
		DrawDiamond(gx + S(6), condY + S(7), S(12), c.green)
		ix.gratua.DrawText(metTx, ix.gratua.GetFont("cond", 14), gx + S(21), condY, c.green, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	else
		DrawDiamondOutline(gx + S(6), condY + S(7), S(12), c.redDim)
		ix.gratua.DrawText(unmetTx, ix.gratua.GetFont("cond", 14), gx + S(21), condY, c.redDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end
end

function PANEL:PaintRosterRow(c, row, index, rx, ry, rw, rh, S)
	local me = self.me and row.uid == self.me.uid
	local n = GC.Notch(S(9), "tr")

	GC.DrawNotchedRect(rx, ry, rw, rh, GC.WithAlpha(c.red, me and 26 or 8), n)
	if (me) then
		surface.SetDrawColor(c.red)
		surface.DrawRect(rx, ry, math.max(1, S(4)), rh)
	end
	GC.DrawNotchedBorder(rx, ry, rw, rh, me and c.red or c.redGhost, math.max(1, S(1)), n)

	local midY = ry + rh * 0.5
	GC.DrawText(string.format("%02d", index), GC.GetFont("disp", 17), rx + S(26), midY,
		me and c.red or c.redDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	local nameFont = GC.GetFont("disp", 21)
	local nameMax = rw - S(160)
	local name = tostring(row.name):utf8upper()
	if (GC.editor and GC.editor.Ellipsize) then
		name = GC.editor.Ellipsize(name, nameFont, nameMax)
	end
	GC.DrawText(name, nameFont, rx + S(46), midY - S(10), me and GC.LerpColor(0.35, c.red, color_white) or c.tx,
		TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	local role = tostring(row.role)
	if (role:sub(1, 1) == "@") then
		role = L(role:sub(2))
	end

	GC.DrawText(role:utf8upper(), GC.GetFont("cond", 11), rx + S(46), midY + S(10),
		c.txFaint, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	if (row.lead) then
		GC.DrawText(L("trLead"), GC.GetFont("cond", 10), rx + rw - S(98), midY,
			GC.WithAlpha(c.amber, 200), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end

	local anim = self.pips[row.uid]
	if (!anim) then
		anim = {zone = row.zone and 1 or 0, agree = row.agreed and 1 or 0}
		self.pips[row.uid] = anim
	end

	local blend = math.min(1, FrameTime() * 10)
	anim.zone = Lerp(blend, anim.zone, row.zone and 1 or 0)
	anim.agree = Lerp(blend, anim.agree, row.agreed and 1 or 0)

	local function Pip(px, f, onColor)
		if (f < 0.98) then
			DrawDiamondOutline(px, midY, S(15), GC.WithAlpha(c.txFaint, 140 * (1 - f)))
		end

		if (f > 0.02) then
			DrawDiamond(px, midY, S(15 + 6 * (1 - f)), GC.WithAlpha(onColor, 255 * f))
		end
	end

	Pip(rx + rw - S(82), anim.zone, c.red)
	Pip(rx + rw - S(23), anim.agree, c.green)
end

function PANEL:PaintCancelBtn(btn, w, h)
	local c = ix.gratua.colors
	local n = ix.gratua.Notch(ix.gratua.Scale(12), "tr bl")
	btn:SetCursor("hand")
	btn._h = ix.gratua.Approach(btn._h or 0, btn:IsHovered() and 1 or 0)
	local hf = btn._h

	if (hf > 0.01) then
		ix.gratua.DrawNotchedRect(0, 0, w, h, ix.gratua.WithAlpha(c.red, 26 * hf), n)
	end
	ix.gratua.DrawNotchedBorder(0, 0, w, h, ix.gratua.LerpColor(hf, c.redLine, c.red), math.max(1, ix.gratua.Scale(2)), n)
	ix.gratua.DrawText(L("trCancel"), ix.gratua.GetFont("disp", 22), w * 0.5, h * 0.5,
		ix.gratua.LerpColor(hf * 0.35, c.red, color_white), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

function PANEL:PaintAgreeBtn(btn, w, h)
	local c = ix.gratua.colors
	local on = self.me and self.me.agreed
	local n = ix.gratua.Notch(ix.gratua.Scale(16), "tr bl")

	btn._h = ix.gratua.Approach(btn._h or 0, btn:IsHovered() and 1 or 0)
	btn._on = ix.gratua.Approach(btn._on or 0, on and 1 or 0, 6)
	local hf, onf = btn._h, btn._on

	ix.gratua.DrawNotchedRect(0, 0, w, h, ix.gratua.WithAlpha(c.red, 15 + 11 * hf + 229 * onf), n)
	ix.gratua.DrawNotchedBorder(
		0,
		0,
		w,
		h,
		ix.gratua.LerpColor(math.max(hf, onf), c.redLine, c.red),
		math.max(1, ix.gratua.Scale(2)),
		n
	)

	local label = on and L("trAgreeCast") or L("trAgree")
	local font = ix.gratua.GetFont("disp", 26)
	surface.SetFont(font)
	local tw = surface.GetTextSize(label)
	local tx = (w - tw - ix.gratua.Scale(29)) * 0.5

	if (onf > 0.5) then
		DrawDiamond(tx + ix.gratua.Scale(7), h * 0.5, ix.gratua.Scale(15), ix.gratua.WithAlpha(c.green, 255 * onf))
	else
		DrawDiamondOutline(tx + ix.gratua.Scale(7), h * 0.5, ix.gratua.Scale(15), ix.gratua.LerpColor(hf, c.tx, c.redHot))
	end
	ix.gratua.DrawText(label, font, tx + ix.gratua.Scale(29), h * 0.5,
		onf > 0.5 and c.ink or ix.gratua.LerpColor(hf, c.tx, c.redHot), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

function PANEL:PaintEngageBtn(btn, w, h)
	local c = ix.gratua.colors
	local state = self.state
	local n = ix.gratua.Notch(ix.gratua.Scale(18), "tr bl")
	local t = CurTime()
	local spooling = self:IsSpooling()
	local armed = state and state.armed
	local canPress = spooling or armed

	btn:SetCursor(canPress and "hand" or "no")

	local gm = state and state.gm

	local label, chip
	if (spooling) then
		label, chip = L("trEngageAbort"), "ABORT"
		ix.gratua.DrawNotchedRect(0, 0, w, h, ix.gratua.WithAlpha(c.red, btn:IsHovered() and 26 or 15), n)
		ix.gratua.DrawNotchedBorder(0, 0, w, h, c.red, math.max(1, ix.gratua.Scale(2)), n)
	elseif (armed and gm) then
		label, chip = L("trEngageArmed"), L("trLead")
		local pulse = 0.5 + 0.5 * sin(t * pi * 2 / 1.8)
		ix.gratua.DrawNotchedRect(0, 0, w, h, btn:IsHovered() and ix.gratua.LerpColor(0.35, c.red, color_white) or c.red, n)
		ix.gratua.DrawInsetGlow(0, 0, w, h, ix.gratua.WithAlpha(c.redGlow, 60 * pulse), ix.gratua.Scale(20), n)
	elseif (armed) then
		label, chip = L("trEngageAuto"), "AUTO"
		local pulse = 0.5 + 0.5 * sin(t * pi * 2 / 1.8)
		ix.gratua.DrawNotchedRect(0, 0, w, h, ix.gratua.WithAlpha(c.red, 26), n)
		ix.gratua.DrawNotchedBorder(0, 0, w, h, ix.gratua.WithAlpha(c.red, 120 + 100 * pulse), math.max(1, ix.gratua.Scale(2)), n)
	else
		label, chip = L("trEngageLocked"), "LOCK"
		ix.gratua.DrawNotchedBorder(0, 0, w, h, c.redGhost, math.max(1, ix.gratua.Scale(2)), n)
	end

	local font = ix.gratua.GetFont("disp", 30)
	local ink = spooling and c.red or (armed and (gm and c.ink or c.red) or c.txFaint)
	ix.gratua.DrawText(label, font, w * 0.5 - ix.gratua.Scale(30), h * 0.5, ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	local chipFont = ix.gratua.GetFont("cond", 12)
	surface.SetFont(chipFont)
	local cw, chh = surface.GetTextSize(chip)
	local chipX = w - ix.gratua.Scale(24) - cw - ix.gratua.Scale(10)
	surface.SetDrawColor(ink.r, ink.g, ink.b, 200)
	surface.DrawOutlinedRect(chipX, h * 0.5 - chh * 0.5 - ix.gratua.Scale(3), cw + ix.gratua.Scale(20), chh + ix.gratua.Scale(6))
	ix.gratua.DrawText(chip, chipFont, chipX + ix.gratua.Scale(10), h * 0.5, ink, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

function PANEL:PaintEngageCap(c, X, Y, S, total, zone, agree, majority, t)
	local capX, capY = X(1354) + S(240), Y(942)
	local state = self.state
	local text, color = "", c.txFaint

	if (self.abortNote and t - self.abortNote.at < 3) then
		local age = t - self.abortNote.at
		local fade = math.min(age / 0.15, 1) * (age > 2.4 and clamp((3 - age) / 0.6, 0, 1) or 1)
		text, color = self.abortNote.text, ix.gratua.WithAlpha(c.amber, 255 * fade)
	elseif (self:IsSpooling()) then
		text = L("trCapSpool")
	elseif (state and state.armed) then
		text = state.gm and L("trCapArmed") or L("trCapArmedVote")
		color = c.green
	else
		local need = {}
		if (zone < total) then
			need[#need + 1] = L("trNeedZone", total - zone)
		end

		if (agree < majority) then
			need[#need + 1] = L("trNeedVotes", majority - agree)
		end

		text = L("trCapWaiting").." · "..table.concat(need, " · ")
	end

	ix.gratua.DrawText(text, ix.gratua.GetFont("cond", 12), capX, capY, color, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
end

function PANEL:PaintChrome(c, X, Y, S, t)
	local state = self.state
	local armed = state and state.armed

	local chevX = X(56)
	for i = 0, 5 do
		local big = i % 3 == 0
		local cw, chh = S(big and 24 or 18), S(big and 24 or 18)
		ix.gratua.DrawPoly({
			{x = chevX, y = Y(1022) - chh * 0.5, u = 0, v = 0},
			{x = chevX + cw * 0.6, y = Y(1022), u = 0, v = 0},
			{x = chevX, y = Y(1022) + chh * 0.5, u = 0, v = 0}
		}, ix.gratua.WithAlpha(c.red, big and 204 or 120))
		chevX = chevX + cw * 0.6 + S(9)
	end
	ix.gratua.DrawAurText("HAAT · MHI · TRANSFER LOCK "..(armed and "READY" or "HOLD"), ix.gratua.GetFont("aur", 14),
		chevX + S(14), Y(1014), ix.gratua.WithAlpha(c.red, 165), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	ix.gratua.DrawText(L("trEscHint"), ix.gratua.GetFont("cond", 12), X(960), Y(1046), ix.gratua.WithAlpha(c.txFaint, 160),
		TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

	local rx, rw = X(1344), S(520)
	surface.SetDrawColor(ix.gratua.WithAlpha(c.red, 217))
	surface.DrawRect(rx, Y(1022), rw, math.max(1, S(2)))
	for i = 0, 47 do
		local big = i % 8 == 0
		local th = S(big and 18 or (i % 4 == 0 and 12 or 7))
		surface.SetDrawColor(ix.gratua.WithAlpha(c.red, big and 230 or 128))
		surface.DrawRect(rx + rw * i / 47, Y(1022) - th, math.max(1, S(2)), th)
	end
end

PANEL.curMul = 0
PANEL.wishMul = 3
PANEL.nextVarChange = 0

PANEL.vhsX = 0.001
PANEL.vhsY = 0.001
PANEL.videoGlitch = 0.04

function PANEL:PaintOver(w, h)
	local GC = ix.gratua
	local factor = (self:GetAlpha() / 255)

	render.DrawMercFisheye(0.02 * factor)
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
		self.wishMul = math.random(1, 3)
		self.nextVarChange = CurTime() + 0.2
	end

	self.curMul = GC.Approach(self.curMul, self.wishMul, 3)

	DrawBloom(0.65, self.curMul * factor, self.curMul * factor, self.curMul * factor, self.curMul * factor, 1, 1, 1, 1)

	render.DrawMercFilmGrain(3, 2, 0.1 * factor, 0, 0.7)
end

vgui.Register("ixTravelTransfer", PANEL, "EditablePanel")
