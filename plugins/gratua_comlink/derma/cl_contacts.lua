local GC = ix.gratua

local function Loc(s)
	s = tostring(s or "")
	if (string.sub(s, 1, 1) == "@") then
		return L(string.sub(s, 2))
	end

	return s
end

local PANEL = {}

function PANEL:Init()
	if (IsValid(ix.gui.comlinkContacts)) then
		ix.gui.comlinkContacts:Remove()
	end

	ix.gui.comlinkContacts = self

	self.w = GC.Scale(500)
	self.h = GC.Scale(640)
	self:SetSize(self.w, self.h)
	self:Center()
	self:MakePopup()

	self.list = self:Add("DScrollPanel")
	self.list:Dock(FILL)
	GC.DockMargin(self.list, 16, 74, 16, 16)

	local bar = self.list:GetVBar()
	bar:SetWide(GC.Scale(6))
	bar.Paint = function() end
	bar.btnUp.Paint = function() end
	bar.btnDown.Paint = function() end
	bar.btnGrip.Paint = function(_, w, h)
		surface.SetDrawColor(GC.colors.red)
		surface.DrawRect(0, 0, w, h)
	end
end

function PANEL:AddHeader(text)
	local head = self.list:Add("Panel")
	head:Dock(TOP)
	head:SetTall(GC.Scale(34))
	GC.DockMargin(head, 0, 10, 0, 4)
	head.Paint = function(_, w, h)
		surface.SetDrawColor(GC.colors.red.r, GC.colors.red.g, GC.colors.red.b, 30)
		surface.DrawRect(0, 0, w, h)

		surface.SetDrawColor(GC.colors.red)
		surface.DrawRect(0, 0, GC.Scale(4), h)

		GC.DrawText(
			text,
			GC.GetFont("cond", 16),
			GC.Scale(14),
			h * 0.5,
			GC.colors.tx,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end
end

function PANEL:AddEmpty(text)
	local row = self.list:Add("Panel")
	row:Dock(TOP)
	row:SetTall(GC.Scale(40))
	GC.DockMargin(row, 0, 2, 0, 2)
	row.Paint = function(_, w, h)
		GC.DrawText(
			text,
			GC.GetFont("cond", 14),
			w * 0.5,
			h * 0.5,
			GC.colors.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end
end

function PANEL:AddRow(name, role, freq, fn)
	local row = self.list:Add("DButton")
	row:Dock(TOP)
	row:SetTall(GC.Scale(58))
	GC.DockMargin(row, 0, 3, 0, 3)
	row:SetText("")
	row.hover = 0
	row.DoClick = function()
		surface.PlaySound("hfg/player/talk.mp3")
		fn()
	end
	row.Paint = function(s, w, h)
		s.hover = Lerp(FrameTime() * 12, s.hover, s:IsHovered() and 1 or 0)

		surface.SetDrawColor(12, 11, 12, 220)
		surface.DrawRect(0, 0, w, h)

		surface.SetDrawColor(GC.colors.red.r, GC.colors.red.g, GC.colors.red.b, 30 + s.hover * 70)
		surface.DrawRect(0, 0, GC.Scale(4) + s.hover * GC.Scale(4), h)

		surface.SetDrawColor(GC.colors.red.r, GC.colors.red.g, GC.colors.red.b, 90 + s.hover * 120)
		surface.DrawOutlinedRect(0, 0, w, h, 1)

		GC.DrawText(
			Loc(name):utf8upper(),
			GC.GetFont("disp", 20),
			GC.Scale(16),
			GC.Scale(10),
			GC.colors.tx,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)

		if (role and role != "") then
			GC.DrawText(
				Loc(role):utf8upper(),
				GC.GetFont("cond", 13),
				GC.Scale(16),
				GC.Scale(36),
				GC.colors.red,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)
		end

		if (freq and freq != "") then
			GC.DrawText(
				tostring(freq),
				GC.GetFont("aur", 12),
				w - GC.Scale(16),
				GC.Scale(14),
				GC.colors.cyan,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_TOP
			)
		end

		GC.DrawText(
			L("comlinkCallAction"),
			GC.GetFont("cond", 13),
			w - GC.Scale(16),
			GC.Scale(36),
			GC.WithAlpha(GC.colors.green, 120 + s.hover * 135),
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_TOP
		)
	end
end

function PANEL:Setup(data)
	local npc = istable(data.npc) and data.npc or {}
	local players = istable(data.players) and data.players or {}

	self:AddHeader(L("comlinkContactsNPC"))
	if (#npc == 0) then
		self:AddEmpty(L("comlinkNoContacts"))
	end

	for _, c in ipairs(npc) do
		self:AddRow(c.name, c.role, c.freq, function()
			netstream.Start("ixComlinkPlaceContact", c.uniqueID)
			self:Remove()
		end)
	end

	self:AddHeader(L("comlinkContactsPlayers"))
	if (#players == 0) then
		self:AddEmpty(L("comlinkNoPlayers"))
	end

	for _, p in ipairs(players) do
		self:AddRow(p.name, p.role, p.freq, function()
			netstream.Start("ixComlinkPlacePlayer", p.entIndex)
			self:Remove()
		end)
	end
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(6, 6, 7, 246)
	surface.DrawRect(0, 0, w, h)

	surface.SetDrawColor(GC.colors.red)
	surface.DrawOutlinedRect(0, 0, w, h, math.max(1, GC.Scale(2)))

	surface.SetDrawColor(GC.colors.red)
	surface.DrawRect(0, 0, w, GC.Scale(52))

	GC.DrawText(
		L("comlinkTitle"),
		GC.GetFont("disp", 24),
		GC.Scale(18),
		GC.Scale(26),
		GC.colors.ink,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	GC.DrawText(
		"COMM-LINK",
		GC.GetFont("aur", 13),
		w - GC.Scale(18),
		GC.Scale(26),
		GC.WithAlpha(GC.colors.ink, 200),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)
end

function PANEL:OnKeyCodePressed(key)
	if (key == KEY_ESCAPE) then
		self:Remove()
	end
end

function PANEL:OnRemove()
	if (ix.gui.comlinkContacts == self) then
		ix.gui.comlinkContacts = nil
	end
end

vgui.Register("ixComlinkContacts", PANEL, "EditablePanel")
