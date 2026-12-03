local GC = ix.gratua

local RGT = TEXT_ALIGN_RIGHT

local PANEL = {}

function PANEL:Init()
	if (IsValid(ix.gui.comlinkIncoming)) then
		ix.gui.comlinkIncoming:Remove()
	end
	ix.gui.comlinkIncoming = self

	self.w = GC.Scale(430)
	self.h = GC.Scale(158)
	self:SetSize(self.w, self.h)
	self:SetPos(ScrW() - self.w - GC.Scale(44), ScrH() * 0.5 - self.h * 0.5)
	self:ParentToHUD()

	self.start = CurTime()
	self.keyDown = {}
	self.nextRing = 0
	self.peer = {}
end

function PANEL:Setup(data)
	self.callID = data.callID
	self.peer = istable(data.peer) and data.peer or {}
end

function PANEL:Accept()
	if (self.answered) then return end
	self.answered = true

	netstream.Start("ixComlinkAnswer", self.callID, true)
	self:Remove()
end

function PANEL:Decline()
	if (self.answered) then return end
	self.answered = true

	netstream.Start("ixComlinkAnswer", self.callID, false)
	surface.PlaySound(ix.comlink.sounds.deny)
	self:Remove()
end

function PANEL:Think()
	if (CurTime() >= self.nextRing) then
		self.nextRing = CurTime() + 2.6
		surface.PlaySound(ix.comlink.sounds.ring)
	end

	if (IsValid(ix.gui.comlinkReply)) then return end

	local y = input.IsKeyDown(ix.comlink.AcceptKey())
	if (y and !self.keyDown.y) then
		self:Accept()
	end
	self.keyDown.y = y

	local n = input.IsKeyDown(ix.comlink.DeclineKey())
	if (n and !self.keyDown.n) then
		self:Decline()
	end
	self.keyDown.n = n
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(8, 8, 9, 242)
	surface.DrawRect(0, 0, w, h)

	local pulse = 0.5 + 0.5 * math.abs(math.sin(CurTime() * 4))
	surface.SetDrawColor(GC.colors.red)
	surface.DrawRect(0, 0, GC.Scale(5), h)

	GC.DrawBrackets(
		GC.Scale(4),
		GC.Scale(4),
		w - GC.Scale(8),
		h - GC.Scale(8),
		GC.Scale(18),
		math.max(1, GC.Scale(2)),
		GC.WithAlpha(GC.colors.red, 120 + pulse * 135)
	)

	GC.DrawText(L("comlinkIncomingCall"), GC.GetFont("cond", 14), GC.Scale(22), GC.Scale(16), GC.colors.cyan)

	GC.DrawText(
		tostring(self.peer.name or ""):utf8upper(),
		GC.GetFont("disp", 27),
		GC.Scale(22),
		GC.Scale(38),
		GC.colors.tx
	)

	if (self.peer.role and self.peer.role != "") then
		local role = tostring(self.peer.role)
		if (role:sub(1, 1) == "@") then
			role = L(role:sub(2))
		end

		GC.DrawText(
			role:utf8upper(),
			GC.GetFont("cond", 14),
			GC.Scale(22),
			GC.Scale(76),
			GC.colors.red
		)
	end

	GC.DrawText(
		"FREQ · "..tostring(self.peer.freq or ""),
		GC.GetFont("aur", 12),
		GC.Scale(22),
		GC.Scale(98),
		GC.colors.txDim
	)

	GC.DrawText(L("comlinkAcceptHint"), GC.GetFont("cond", 15), GC.Scale(22), h - GC.Scale(30), GC.colors.green)

	GC.DrawText(L("comlinkDeclineHint"), GC.GetFont("cond", 15), w - GC.Scale(22), h - GC.Scale(30), GC.colors.red, RGT)

	local frac = 1 - math.Clamp((CurTime() - self.start) / ix.comlink.RING_TIME, 0, 1)
	surface.SetDrawColor(GC.colors.red)
	surface.DrawRect(0, h - GC.Scale(3), w * frac, GC.Scale(3))
end

function PANEL:OnRemove()
	if (ix.gui.comlinkIncoming == self) then
		ix.gui.comlinkIncoming = nil
	end
end

vgui.Register("ixComlinkIncoming", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	if (IsValid(ix.gui.comlinkReply)) then
		ix.gui.comlinkReply:Remove()
	end
	ix.gui.comlinkReply = self

	self.w = GC.Scale(580)
	self.h = GC.Scale(54)
	self:SetSize(self.w, self.h)
	self:SetPos(ScrW() * 0.5 - self.w * 0.5, ScrH() - GC.Scale(170))
	self:ParentToHUD()
	self:MakePopup()
	self:SetKeyboardInputEnabled(true)

	self.entry = self:Add("DTextEntry")
	self.entry:Dock(FILL)
	self.entry:DockMargin(GC.Scale(16), GC.Scale(9), GC.Scale(16), GC.Scale(9))
	self.entry:SetFont(GC.GetFont("cond", 18))
	self.entry:SetUpdateOnType(true)
	self.entry:RequestFocus()

	self.entry.OnEnter = function(s)
		self:Send(s:GetValue())
	end
	self.entry.Paint = function(s, w, h)
		surface.SetDrawColor(4, 4, 5, 245)
		surface.DrawRect(0, 0, w, h)

		s:DrawTextEntryText(GC.colors.tx, GC.colors.red, GC.colors.tx)
	end
end

function PANEL:Setup(callID)
	self.callID = callID
end

function PANEL:Send(text)
	text = string.Trim(tostring(text or ""))
	if (text != "") then
		netstream.Start("ixComlinkSay", self.callID, text)
	end

	self:Remove()
end

function PANEL:OnKeyCodePressed(key)
	if (key == KEY_ESCAPE) then
		self:Remove()
	end
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(8, 8, 9, 242)
	surface.DrawRect(0, 0, w, h)

	surface.SetDrawColor(GC.colors.red)
	surface.DrawOutlinedRect(0, 0, w, h, math.max(1, GC.Scale(2)))

	GC.DrawText("TRANSMIT", GC.GetFont("aur", 11), GC.Scale(4), -GC.Scale(15), GC.colors.cyan)
end

function PANEL:OnRemove()
	if (ix.gui.comlinkReply == self) then
		ix.gui.comlinkReply = nil
	end
end

vgui.Register("ixComlinkReply", PANEL, "EditablePanel")
