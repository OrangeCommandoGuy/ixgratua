local playHover, playPress = ix.gratua.PlayHover, ix.gratua.PlayPress

local function DrawDiamond(cx, cy, size, color)
	ix.gratua.DrawPoly({
		{x = cx, y = cy - size, u = 0, v = 0},
		{x = cx + size, y = cy, u = 0, v = 0},
		{x = cx, y = cy + size, u = 0, v = 0},
		{x = cx - size, y = cy, u = 0, v = 0}
	}, color)
end

local PANEL = {}

function PANEL:Init()
	self:SetMouseInputEnabled(false)
	self.heading, self.aur, self.right = "", "", ""
end

function PANEL:SetData(heading, aur, right)
	self.heading = heading or ""
	self.aur = aur or ""
	self.right = right or ""
	return self
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors
	local baseline = h - GC.Scale(16)

	surface.SetDrawColor(c.red)
	surface.DrawRect(0, h - math.max(1, GC.Scale(2)), w, math.max(1, GC.Scale(2)))

	local hFont = GC.GetFont("disp", 42)
	GC.DrawText(self.heading:utf8upper(), hFont, 0, baseline, c.red, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)

	surface.SetFont(hFont)
	local hw = surface.GetTextSize(self.heading:utf8upper())
	if (self.aur != "") then
		GC.DrawAurText(self.aur, GC.GetFont("aur", 14), hw + GC.Scale(18), baseline, c.redMid, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)
	end

	if (self.right != "") then
		GC.DrawText(self.right:utf8upper(), GC.GetFont("sub", 15), w, baseline, c.txDim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
	end
end

vgui.Register("ixGratuaSectionHead", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	self:SetCursor("hand")
	self.data = {}
	self.hoverFrac = 0
end

function PANEL:SetData(data)
	self.data = data or {}

	return self
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors
	local d = self.data
	local me = d.me
	local hovered = self:IsHovered()
	self.hoverFrac = GC.Approach(self.hoverFrac, hovered and 1 or 0)
	local hf = self.hoverFrac

	GC.DrawSurfacePanel(0, 0, w, h, {
		alpha = 200,
		ghost = (hf > 0.01) and GC.WithAlpha(c.red, 26 * hf) or nil,
		border = me and c.red or nil,
		hot = hf
	})

	if (me) then
		surface.SetDrawColor(c.red)
		surface.DrawRect(0, 0, GC.Scale(6), h)
	end

	local pad = GC.Scale(20)
	local av = h - pad
	local ay = (h - av) * 0.5
	surface.SetDrawColor(c.bg2)
	surface.DrawRect(pad, ay, av, av)
	GC.DrawNotchedBorder(pad, ay, av, av, c.lineRest, math.max(1, GC.Scale(2)))

	local tx = pad + av + GC.Scale(20)
	local rx = w - pad
	local clusterMin = math.min(rx, tx + GC.Scale(56))
	if (d.level and rx - GC.Scale(72) >= clusterMin) then
		GC.DrawText(tostring(d.level), GC.GetFont("disp", 34), rx, h * 0.5 - GC.Scale(8), c.red, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

		GC.DrawText(
			d.levelLabel or L("gcLevelShort"),
			GC.GetFont("cond", 11),
			rx,
			h * 0.5 + GC.Scale(16),
			c.txFaint,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
		rx = rx - GC.Scale(72)
	end

	local ping = d.ping or 0
	local pingFont = GC.GetFont("cond", 15)
	local pingText = GC.editor.Ellipsize(ping.."ms", pingFont, rx - clusterMin - GC.Scale(20))
	if (pingText != "") then
		GC.DrawText(pingText, pingFont, rx, h * 0.5, c.txDim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

		surface.SetFont(pingFont)
		local pw = surface.GetTextSize(pingText)
		rx = rx - pw - GC.Scale(20)
	end

	local clusterLeft = rx
	if (d.tag) then
		local tagColor = d.tagColor or c.red
		local font = GC.GetFont("cond", 13)
		local tagText = GC.editor.Ellipsize(d.tag:utf8upper(), font, rx - clusterMin)
		if (tagText != "") then
			surface.SetFont(font)
			local tw = surface.GetTextSize(tagText)

			GC.DrawText(tagText, font, rx, h * 0.5, tagColor, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			clusterLeft = rx - tw
		end
	end

	local nameMax = math.max(0, clusterLeft - tx - GC.Scale(16))
	local nameFont, descFont = GC.GetFont("disp", 28), GC.GetFont("cond", 17)
	GC.DrawText(ix.gratua.editor.Ellipsize((d.name or ""):utf8upper(), nameFont, nameMax), nameFont, tx, h * 0.5 - GC.Scale(11),
		me and c.redHot or c.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	GC.DrawText(
		ix.gratua.editor.Ellipsize(d.desc or "", descFont, nameMax),
		descFont,
		tx,
		h * 0.5 + GC.Scale(14),
		c.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
end

function PANEL:SetPlayer(client)
	local GC = ix.gratua
	self.player = client

	local char = client.GetCharacter and client:GetCharacter()
	local faction = ix.faction and ix.faction.indices and ix.faction.indices[client:Team()]
	local desc = ""

	if (char and char.GetClass and ix.class and ix.class.list) then
		local class = char:GetClass() and ix.class.list[char:GetClass()]
		if (class) then
			desc = class.name
		end
	end

	if (desc == "" and faction) then
		desc = L(faction.name)
	end

	self:SetData({
		name = (char and char.GetName and char:GetName()) or client:Nick(),
		desc = desc,
		tag = faction and L(faction.name) or "",
		tagColor = (faction and faction.color) or GC.colors.red,
		ping = client:Ping(),
		me = (client == LocalPlayer())
	})

	if (!IsValid(self.avatar)) then
		self.avatar = self:Add("AvatarImage")
		self.avatar:SetMouseInputEnabled(false)
	end
	self.avatar:SetPlayer(client, 64)
	self:InvalidateLayout()
	return self
end

function PANEL:PerformLayout(w, h)
	if (IsValid(self.avatar)) then
		local pad = ix.gratua.Scale(20)
		local av = h - pad
		local inset = math.max(1, ix.gratua.Scale(2))
		self.avatar:SetPos(pad + inset, (h - av) * 0.5 + inset)
		self.avatar:SetSize(av - inset * 2, av - inset * 2)
	end
end

function PANEL:OnCursorEntered() playHover(self) end
function PANEL:OnCursorExited() self.armed = nil end

function PANEL:OnMousePressed(code)
	playPress(self)
	self.armed = code
end

function PANEL:OnMouseReleased(code)
	local armed = self.armed
	self.armed = nil
	if (armed != code) then return end

	if (code == MOUSE_RIGHT and IsValid(self.player)) then
		local client = self.player
		local menu = DermaMenu()

		menu:AddOption(L("viewProfile"), function()
			if (IsValid(client)) then
				client:ShowProfile()
			end
		end)
		menu:AddOption(L("copySteamID"), function()
			if (IsValid(client)) then
				SetClipboardText(client:IsBot() and tostring(client:EntIndex()) or client:SteamID())
			end
		end)

		hook.Run("PopulateScoreboardPlayerMenu", client, menu)
		menu:Open()
		return
	end

	if (code == MOUSE_LEFT and self.DoClick) then
		self:DoClick(self)
	end
end

vgui.Register("ixGratuaPlayerRow", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	self:SetMouseInputEnabled(false)
	self.key, self.desc, self.accent = "", "", nil
	self.lines = {}
	self.chipW = ix.gratua.Scale(120)
	self:SetTall(ix.gratua.Scale(50))
end

function PANEL:SetData(key, desc, accent)
	self.key = key or ""
	self.desc = desc or ""
	self.accent = accent
	self:InvalidateLayout(true)
	return self
end

function PANEL:PerformLayout(w, h)
	local GC = ix.gratua

	surface.SetFont(GC.GetFont("label", 18))
	self.chipW = math.max(GC.Scale(120), surface.GetTextSize(self.key:utf8upper()) + GC.Scale(28))

	local font = GC.GetFont("val", 22)
	local availW = w - self.chipW - GC.Scale(18)

	if (self.desc != "" and availW > GC.Scale(40) and GC.WrapText) then
		self.lines = GC.WrapText(self.desc, font, availW)
	else
		self.lines = (self.desc != "") and {self.desc} or {}
	end

	surface.SetFont(font)
	self.lineH = select(2, surface.GetTextSize("Ag"))
	local tall = math.max(GC.Scale(34), math.max(1, #self.lines) * self.lineH) + GC.Scale(18)

	if (tall != self:GetTall()) then
		self:SetTall(tall)
	end
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors
	local accent = self.accent or c.red

	surface.SetDrawColor(c.redGhost)
	surface.DrawRect(0, h - 1, w, 1)

	local chipW, chipH = self.chipW or GC.Scale(120), GC.Scale(34)
	GC.DrawNotchedBorder(0, h * 0.5 - chipH * 0.5, chipW, chipH, c.lineRest, math.max(1, GC.Scale(1)))

	GC.DrawText(self.key:utf8upper(), GC.GetFont("label", 18), chipW * 0.5, h * 0.5, accent, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	local lineH = self.lineH or GC.Scale(26)
	local ty = h * 0.5 - (#self.lines * lineH) * 0.5
	for i = 1, #self.lines do
		GC.DrawText(self.lines[i], GC.GetFont("val", 22), chipW + GC.Scale(18), ty, c.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		ty = ty + lineH
	end
end

vgui.Register("ixGratuaHelpRow", PANEL, "EditablePanel")

PANEL = {}

AccessorFunc(PANEL, "state", "State", FORCE_BOOL)

function PANEL:Init()
	self:SetCursor("hand")
	self:SetState(false)
	self.hoverFrac = 0
	self.stateFrac = 0
	self:SetMouseInputEnabled(true)
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors
	local on = self:GetState()
	local notch = nil

	self.hoverFrac = GC.Approach(self.hoverFrac, self:IsHovered() and 1 or 0)
	self.stateFrac = GC.Approach(self.stateFrac, on and 1 or 0, 14)
	local sf = self.stateFrac

	local accent = GC.LerpColor(sf, c.red, c.green)
	local line = GC.LerpColor(sf, c.redLine, c.greenDim)

	GC.DrawStateGlow(0, 0, w, h, GC.WithAlpha(accent, 70), self.hoverFrac, {outer = 11, notch = notch})

	GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(accent, 4 + 10 * self.hoverFrac + 16 * sf), notch)
	GC.DrawNotchedBorder(0, 0, w, h, line, GC.Scale(2), notch)

	local prox = math.abs(sf - 0.5) * 2
	GC.DrawText((sf >= 0.5) and L("gcYes") or L("gcNo"), GC.GetFont("label", 18),
		w * 0.5, h * 0.5 - (1 - prox) * GC.Scale(3), GC.WithAlpha(accent, Lerp(prox, 110, 255)), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

function PANEL:OnCursorEntered() playHover(self) end
function PANEL:OnCursorExited() self.armed = nil end

function PANEL:OnMousePressed(code)
	if (code != MOUSE_LEFT) then return end
	playPress(self)
	self.armed = true
end

function PANEL:OnMouseReleased(code)
	local armed = self.armed
	self.armed = nil
	if (code != MOUSE_LEFT or !armed) then return end
	self:SetState(!self:GetState())

	if (self.OnChanged) then
		self:OnChanged(self:GetState())
	end
end

ix.gratua.Focusable(PANEL)
vgui.Register("ixGratuaToggle", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	self:SetMouseInputEnabled(true)
	self.frac = 0
	self.displayFrac = 0
	self.valueText = ""
	self.editable = false
	self.dragging = false
	self.hot = 0
end

function PANEL:SetFraction(f)
	self.frac = math.Clamp(f or 0, 0, 1)

	return self
end

function PANEL:SetValueText(t)
	self.valueText = t or ""

	return self
end

function PANEL:SetEditable(b)
	self.editable = b != false
	self:SetCursor(self.editable and "hand" or "arrow")
	return self
end

function PANEL:TrackW()
	if (self:GetTall() <= ix.gratua.Scale(13)) then return 0 end

	return math.max(0, self:GetWide() - ix.gratua.Scale(56))
end

function PANEL:DragTo(x)
	local trackW = self:TrackW()
	if (trackW <= 0) then return end

	self:SetFraction(math.Clamp(x / trackW, 0, 1))

	if (self.OnUser) then
		self:OnUser(self.frac)
	end
end

function PANEL:OnMousePressed(code)
	if (code != MOUSE_LEFT or !self.editable or self:TrackW() <= 0) then return end
	self.dragging = true
	self:MouseCapture(true)
	self:DragTo(self:CursorPos())
end

function PANEL:OnMouseReleased()
	if (!self.dragging) then return end
	self.dragging = false
	self:MouseCapture(false)

	if (self.OnUserFinal) then
		self:OnUserFinal(self.frac)
	end
end

function PANEL:Think()
	if (!self.dragging) then return end
	if (!input.IsMouseDown(MOUSE_LEFT)) then
		self:OnMouseReleased()

		return
	end
	self:DragTo((self:CursorPos()))
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors
	local trackW = self:TrackW()

	self.displayFrac = GC.Approach(self.displayFrac, self.frac, 14)
	self.hot = GC.Approach(self.hot,
		(self.dragging and 1) or (self.editable and self:IsHovered() and 0.5) or 0)

	local growth = GC.Scale(5) + GC.Scale(8) * self.hot
	local th = math.max(0, math.min(h - growth, GC.Scale(14)))
	if (trackW > 0 and th > 0) then
		GC.DrawSliderTrack(0, h * 0.5 - th * 0.5, trackW, th, self.displayFrac, c.green, self.hot)
	end

	GC.DrawText(self.valueText, GC.GetFont("cond", 18), w, h * 0.5, c.tx, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
end

vgui.Register("ixGratuaSlider", PANEL, "EditablePanel")

local SUBTAB = {}

function SUBTAB:Init()
	self:SetCursor("hand")
	self.label = ""
	self.active = false
	self.disabled = false
	self.hoverFrac = 0
end

function SUBTAB:SetDisabled(bDisabled)
	self.disabled = bDisabled and true or false
	self:SetCursor(self.disabled and "no" or "hand")
	return self
end

function SUBTAB:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors
	local active = self.active and !self.disabled
	local hovered = self:IsHovered() and !self.disabled

	if (active) then
		surface.SetDrawColor(c.redGhost)
		surface.DrawRect(0, 0, w, h)

		surface.SetDrawColor(c.red)
		surface.DrawRect(0, h - math.max(1, GC.Scale(3)), w, math.max(1, GC.Scale(3)))
	end

	surface.SetDrawColor(c.redGhost)
	surface.DrawRect(w - math.max(1, GC.Scale(1)), h * 0.2, math.max(1, GC.Scale(1)), h * 0.6)

	local col = active and c.redHot or (hovered and c.red or c.txDim)
	if (self.disabled) then
		col = GC.WithAlpha(c.txDim, 90)
	end

	GC.DrawText(self.label:utf8upper(), GC.GetFont("cond", 21), w * 0.5, h * 0.5, col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

function SUBTAB:OnCursorEntered()
	if (!self.disabled) then
		playHover(self)
	end
end
function SUBTAB:OnCursorExited() self.armed = nil end

function SUBTAB:OnMousePressed(code)
	if (code != MOUSE_LEFT or self.disabled) then return end
	playPress(self)
	self.armed = true
end

function SUBTAB:OnMouseReleased(code)
	local armed = self.armed
	self.armed = nil
	if (code != MOUSE_LEFT or !armed or self.disabled) then return end
	self:GetParent():Select(self.index)
end

ix.gratua.Focusable(SUBTAB)
vgui.Register("ixGratuaSubTab", SUBTAB, "EditablePanel")

PANEL = {}

function PANEL:Init()
	self.tabs = {}
	self.selected = 1
end

function PANEL:AddTab(label)
	local tab = self:Add("ixGratuaSubTab")
	tab.label = label
	tab.index = #self.tabs + 1
	tab:Dock(LEFT)
	surface.SetFont(ix.gratua.GetFont("cond", 21))
	local tw = surface.GetTextSize(label:utf8upper())
	tab:SetWide(tw + ix.gratua.Scale(60))
	self.tabs[#self.tabs + 1] = tab
	return tab
end

function PANEL:Select(index)
	local tab = self.tabs[index]
	if (!tab or tab.disabled) then return end

	self.selected = index
	for i, tab in ipairs(self.tabs) do
		tab.active = (i == index)
	end

	if (self.OnChanged) then
		self:OnChanged(index, self.tabs[index].label)
	end
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	surface.SetDrawColor(GC.colors.redLine)
	surface.DrawRect(0, h - math.max(1, GC.Scale(2)), w, math.max(1, GC.Scale(2)))
end

vgui.Register("ixGratuaSubTabs", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	self:SetMouseInputEnabled(false)
	self.frac = 0
	self.text = ""
	self.total = nil
	self.filled = 0
end

function PANEL:SetFraction(f)
	self.frac = math.Clamp(f or 0, 0, 1)
	self.total = nil

	return self
end

function PANEL:SetSegments(total, filled)
	self.total = total
	self.filled = filled

	return self
end

function PANEL:SetText(t)
	self.text = t or ""

	return self
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors

	surface.SetDrawColor(GC.WithAlpha(c.red, 10))
	surface.DrawRect(0, 0, w, h)
	GC.DrawNotchedBorder(0, 0, w, h, c.redLine, GC.Scale(2))

	if (self.total) then
		local pad = GC.Scale(4)
		GC.DrawMeter(pad, pad, w - pad * 2, h - pad * 2, self.total, self.filled, c.red, GC.WithAlpha(c.redDim, 110))
	else
		local fillW = w * self.frac
		GC.DrawGradient(0, 0, fillW, h, GC.WithAlpha(c.redMid, 140))
		surface.SetDrawColor(GC.WithAlpha(c.red, 140))
		surface.DrawRect(0, 0, fillW, h)
	end

	if (self.text != "") then
		GC.DrawText(self.text:utf8upper(), GC.GetFont("cond", 20), w * 0.5, h * 0.5, c.tx, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
end

vgui.Register("ixGratuaBigBar", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	self:SetMouseInputEnabled(false)
	self.label, self.value, self.accentKey = "", "", "red"
end

function PANEL:SetData(label, value, accentKey)
	self.label = label or ""
	self.value = value or ""
	self.accentKey = accentKey or "red"
	return self
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local accent = GC.Accent(self.accentKey).main

	GC.DrawSurfacePanel(0, 0, w, h, {alpha = 220})

	local pad = GC.Scale(16)
	GC.DrawText(self.label:utf8upper(), GC.GetFont("sub", 12), pad, GC.Scale(14), accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	GC.DrawText(self.value:utf8upper(), GC.GetFont("disp", 30), pad, GC.Scale(34), accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
end

vgui.Register("ixGratuaStatCard", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	self.data = {}
	self.qty = 0
	self.hoverFrac = 0
	self:SetMouseInputEnabled(true)
end

function PANEL:SetData(data)
	self.data = data or {}
	self.qty = self.data.qty or 0
	return self
end

function PANEL:StepperRect()
	local GC = ix.gratua
	local btn = GC.Scale(36)
	local sw = btn * 3
	local x = self:GetWide() - GC.Scale(18) - GC.Scale(92) - GC.Scale(34) - GC.Scale(18) - sw
	return x, (self:GetTall() - btn) * 0.5, btn, sw
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors
	local d = self.data

	self.hoverFrac = GC.Approach(self.hoverFrac, self:IsHovered() and 1 or 0)
	local hf = self.hoverFrac

	GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(c.red, Lerp(hf, 10, c.redGhost.a)))
	GC.DrawNotchedBorder(0, 0, w, h, GC.LerpColor(hf, c.lineRest, c.red), GC.Scale(2))

	local pad = GC.Scale(18)
	local ic = GC.Scale(48)
	local iy = (h - ic) * 0.5
	surface.SetDrawColor(c.bg2)
	surface.DrawRect(pad, iy, ic, ic)
	GC.DrawNotchedBorder(pad, iy, ic, ic, c.lineRest, math.max(1, GC.Scale(1)))

	DrawDiamond(pad + ic * 0.5, h * 0.5, ic * 0.24, c.red)

	local tx = pad + ic + GC.Scale(18)
	GC.DrawText((d.name or ""):utf8upper(), GC.GetFont("cond", 22), tx, h * 0.5 - GC.Scale(9), c.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	if (d.code) then
		GC.DrawAurText(d.code, GC.GetFont("aur", 11), tx, h * 0.5 + GC.Scale(12), c.redMid, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	local sx, sy, btn, sw = self:StepperRect()
	GC.DrawNotchedBorder(sx, sy, sw, btn, c.redLine, math.max(1, GC.Scale(1)))
	surface.SetDrawColor(GC.WithAlpha(c.red, 16))
	surface.DrawRect(sx, sy, btn, btn)
	surface.DrawRect(sx + btn * 2, sy, btn, btn)

	GC.DrawText("−", GC.GetFont("disp", 22), sx + btn * 0.5, sy + btn * 0.5, c.red, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	GC.DrawText("+", GC.GetFont("disp", 22), sx + btn * 2.5, sy + btn * 0.5, c.red, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	GC.DrawText(tostring(self.qty), GC.GetFont("cond", 22), sx + btn * 1.5, sy + btn * 0.5, c.tx, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	local rx = w - pad
	GC.DrawText((self.qty > 0 and ("+"..self.qty) or "—"), GC.GetFont("disp", 24), rx, h * 0.5,
		self.qty > 0 and c.amber or c.txFaint, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	rx = rx - GC.Scale(70)
	GC.DrawText(tostring(d.stock or 0), GC.GetFont("cond", 18), rx, h * 0.5 - GC.Scale(8), c.txDim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	GC.DrawAurText("STOCK", GC.GetFont("aur", 10), rx, h * 0.5 + GC.Scale(11), c.redMid, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
end

function PANEL:OnMousePressed()
	local GC = ix.gratua
	local mx = self:CursorPos()
	local sx, sy, btn = self:StepperRect()
	playPress(self)
	if (mx >= sx and mx < sx + btn) then
		self.qty = math.max(0, self.qty - 1)
	elseif (mx >= sx + btn * 2 and mx < sx + btn * 3) then
		self.qty = math.min(self.data.stock or 99, self.qty + 1)
	end

	if (self.OnQty) then
		self:OnQty(self.qty)
	end
end

vgui.Register("ixGratuaCartRow", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	self:SetMouseInputEnabled(false)
	self.num, self.title, self.aur, self.rows, self.accentKey = "I", "", "", {}, "red"
end

function PANEL:SetTier(num, title, aur, rows, accentKey)
	self.num = num or "I"
	self.title = title or ""
	self.aur = aur or ""
	self.rows = rows or {}
	self.accentKey = accentKey or "red"
	return self
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors
	local acc = GC.Accent(self.accentKey)
	local accent = acc.main
	local accentDim = acc.dim

	GC.DrawSurfacePanel(0, 0, w, h, {alpha = 150, border = accentDim})

	local hd = GC.Scale(56)
	GC.DrawHeaderBand(0, 0, w, hd, acc)
	local pad = GC.Scale(18)
	GC.DrawText(self.num, GC.GetFont("disp", 30), pad, hd * 0.5, accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	GC.DrawText(
		self.title:utf8upper(),
		GC.GetFont("cond", 18),
		pad + GC.Scale(40),
		hd * 0.5 - GC.Scale(8),
		c.tx,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
	GC.DrawAurText(
		self.aur,
		GC.GetFont("aur", 10),
		pad + GC.Scale(40),
		hd * 0.5 + GC.Scale(11),
		c.redMid,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	local y = hd + GC.Scale(16)
	for i = 1, #self.rows do
		local r = self.rows[i]
		GC.DrawText((r[1] or ""):utf8upper(), GC.GetFont("cond", 17), pad, y, c.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

		GC.DrawText(tostring(r[2] or ""), GC.GetFont("disp", 22), w - pad, y - GC.Scale(2), c.tx, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

		local by = y + GC.Scale(26)
		surface.SetDrawColor(GC.WithAlpha(c.red, 30))
		surface.DrawRect(pad, by, w - pad * 2, GC.Scale(6))

		surface.SetDrawColor(accent)
		surface.DrawRect(pad, by, (w - pad * 2) * math.Clamp((r[3] or 0) / 100, 0, 1), GC.Scale(6))
		y = by + GC.Scale(22)
	end
end

vgui.Register("ixGratuaResTier", PANEL, "EditablePanel")

local function DrawAbilGlyph(kind, cx, cy, s, color, bg)
	if (kind == "drop") then
		ix.gratua.DrawPoly({
			{x = cx - s, y = cy - s * 0.6, u = 0, v = 0},
			{x = cx + s, y = cy - s * 0.6, u = 0, v = 0},
			{x = cx, y = cy + s, u = 0, v = 0}
		}, color)
	elseif (kind == "evac") then
		ix.gratua.DrawPoly({
			{x = cx, y = cy - s, u = 0, v = 0},
			{x = cx + s, y = cy + s * 0.6, u = 0, v = 0},
			{x = cx - s, y = cy + s * 0.6, u = 0, v = 0}
		}, color)
	elseif (kind == "turret") then
		surface.SetDrawColor(color)
		surface.DrawOutlinedRect(cx - s, cy - s, s * 2, s * 2, math.max(2, s * 0.2))
		surface.DrawRect(cx - s * 0.32, cy - s * 0.32, s * 0.64, s * 0.64)
	elseif (kind == "reinforce") then
		surface.SetDrawColor(color)
		local t = s * 0.36
		surface.DrawRect(cx - s, cy - t * 0.5, s * 2, t)
		surface.DrawRect(cx - t * 0.5, cy - s, t, s * 2)
	elseif (kind == "strike") then
		DrawDiamond(cx, cy, s, color)

		if (bg) then
			DrawDiamond(cx, cy, s * 0.58, bg)
		end

		DrawDiamond(cx, cy, s * 0.24, color)
	else
		DrawDiamond(cx, cy, s, color)
	end
end

PANEL = {}

function PANEL:Init()
	self.def = nil
	self.accentKey = "red"
	self.state = {
		kind = "ready",
		text = "",
		cta = "",
		enabled = false,
		readyTime = 0,
		cooldownTotal = 1
	}
	self.hoverFrac = 0
	self:SetCursor("hand")
	self:SetMouseInputEnabled(true)
end

function PANEL:SetAbility(def, accentKey)
	self.def = def
	self.accentKey = accentKey or (def and def.accent) or "red"
	return self
end

function PANEL:SetState(state)
	if (state) then
		self.state = state
	end

	return self
end

function PANEL:CTARect()
	local GC = ix.gratua
	local pad = GC.Scale(20)
	local bh = GC.Scale(34)
	return pad, self:GetTall() - GC.Scale(16) - bh, self:GetWide() - pad * 2, bh
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors
	local def = self.def
	if (!def) then return end

	local acc = GC.Accent(self.accentKey)
	local accent = acc.main
	local st = self.state
	local locked = st.kind == "lock"
	local hovered = self:IsHovered()
	self.hoverFrac = GC.Approach(self.hoverFrac, hovered and 1 or 0)
	local bg = GC.WithAlpha(c.surface, locked and 120 or 184)
	local alpha = locked and 130 or 255
	local notch = GC.Notch(GC.Scale(20), "tr")

	GC.DrawSurfacePanel(0, 0, w, h, {
		notch = notch,
		alpha = locked and 120 or 184,
		hot = self.hoverFrac,
		selColor = accent
	})

	local pad = GC.Scale(20)

	local gsz = GC.Scale(19)
	DrawAbilGlyph(def.glyph, pad + gsz, GC.Scale(20) + gsz, gsz, GC.WithAlpha(accent, alpha), bg)

	local badgeCol = (st.kind == "ready") and c.green or (st.kind == "cool") and c.cyan or c.redDim
	GC.DrawText(
		st.text or "",
		GC.GetFont("cond", 12),
		w - pad,
		GC.Scale(24),
		badgeCol,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)

	local ny = GC.Scale(20) + gsz * 2 + GC.Scale(12)
	local nameFont = GC.GetFont("disp", 24)
	GC.DrawText(
		ix.gratua.editor.Ellipsize(L(def.name:sub(2)):utf8upper(), nameFont, w - pad * 2),
		nameFont, pad, ny, GC.WithAlpha(c.tx, alpha), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP
	)

	GC.DrawAurText(def.aur or "", GC.GetFont("aur", 10), pad, ny + GC.Scale(28), c.redMid, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	local cx, cy, cw, ch = self:CTARect()
	local metaY = cy - GC.Scale(22)

	local df = GC.GetFont("cond", 15)
	local dy = ny + GC.Scale(48)
	local dlh = GC.Scale(19)
	for _, line in ipairs(GC.WrapText(L(def.desc:sub(2)), df, w - pad * 2)) do
		if (dy + dlh > metaY) then break end
		GC.DrawText(line, df, pad, dy, c.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		dy = dy + dlh
	end

	local mf = GC.GetFont("cond", 13)
	GC.DrawText(L("gcAbilCost"), mf, pad, metaY, c.txFaint, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	surface.SetFont(mf)
	local lblW = surface.GetTextSize(L("gcAbilCost"))
	GC.DrawText(tostring(def.cost or 0), mf, pad + lblW, metaY, c.amber, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	GC.DrawText(L("gcAbilCooldown", def.cooldown or 0), mf, w - pad, metaY, c.txFaint, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

	if (st.enabled) then
		GC.DrawNotchedRect(cx, cy, cw, ch, GC.WithAlpha(accent, 232 + 23 * self.hoverFrac))

		GC.DrawText(st.cta or "", GC.GetFont("label", 15), cx + cw * 0.5, cy + ch * 0.5, c.ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	else
		GC.DrawNotchedBorder(cx, cy, cw, ch, c.redGhost, math.max(1, GC.Scale(1)))

		GC.DrawText(st.cta or "", GC.GetFont("label", 15), cx + cw * 0.5, cy + ch * 0.5, c.txFaint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	if (st.readyTime and st.readyTime > CurTime() and (st.cooldownTotal or 0) > 0) then
		local frac = math.Clamp((st.readyTime - CurTime()) / st.cooldownTotal, 0, 1)
		surface.SetDrawColor(GC.WithAlpha(c.cyan, 217))
		surface.DrawRect(0, h - GC.Scale(4), w * frac, GC.Scale(4))
	end
end

function PANEL:OnCursorExited()
	self.armed = nil
end

function PANEL:InCTA()
	local mx, my = self:CursorPos()
	local cx, cy, cw, ch = self:CTARect()
	return mx >= cx and mx <= cx + cw and my >= cy and my <= cy + ch
end

function PANEL:OnMousePressed(code)
	if (code != MOUSE_LEFT or !self.state.enabled) then return end

	if (self:InCTA()) then
		playPress(self)
		self.armed = true
	end
end

function PANEL:OnMouseReleased(code)
	local armed = self.armed
	self.armed = nil
	if (code != MOUSE_LEFT or !armed or !self.state.enabled) then return end

	if (self:InCTA() and self.OnCall) then
		self:OnCall()
	end
end

vgui.Register("ixGratuaAbilCard", PANEL, "EditablePanel")
