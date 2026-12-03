local IsValid = IsValid
local gui_MousePos = gui.MousePos
local vgui_Create = vgui.Create
local ipairs = ipairs
local surface_SetFont = surface.SetFont
local math_max = math.max
local surface_GetTextSize = surface.GetTextSize
local math_Clamp = math.Clamp
local gui_MouseX = gui.MouseX
local ScrW = ScrW
local gui_MouseY = gui.MouseY
local ScrH = ScrH
local input_IsMouseDown = input.IsMouseDown
local Color = Color
local surface_SetDrawColor = surface.SetDrawColor
local surface_DrawRect = surface.DrawRect
local math_floor = math.floor
local vgui_Register = vgui.Register

local function GC() return ix.gratua end

local function CursorIn(panel)
	if (!IsValid(panel)) then return false end

	local x, y = panel:LocalToScreen(0, 0)
	local mx, my = gui_MousePos()

	return mx >= x and my >= y and mx <= x + panel:GetWide() and my <= y + panel:GetTall()
end

local PANEL = {}

function PANEL:Init()
	self.items = {}
	self:SetMouseInputEnabled(true)
end

function PANEL:AddOption(text, fn)
	local item = {kind = "option", text = text, fn = fn}
	self.items[#self.items + 1] = item

	return {
		SetEnabled = function(_, b)
			item.disabled = (b == false)
		end
	}
end

function PANEL:AddSubMenu(text)
	local sub = vgui_Create("ixCineMenu")
	sub.parent = self
	sub.root = self.root or self
	sub:SetVisible(false)
	self.items[#self.items + 1] = {kind = "submenu", text = text, sub = sub}

	return sub, {SetEnabled = function() end}
end

function PANEL:AddSpacer()
	self.items[#self.items + 1] = {kind = "spacer"}
end

function PANEL:ItemH(item)
	return (item.kind == "spacer") and GC().Scale(7) or GC().Scale(24)
end

function PANEL:ItemAt(my)
	local y = GC().Scale(8)

	for i, item in ipairs(self.items) do
		local ih = self:ItemH(item)
		if (item.kind != "spacer" and my >= y and my < y + ih) then return i, y, ih end
		y = y + ih
	end
end

function PANEL:Open(x, y)
	local gc = GC()
	self.root = self.root or self
	self.armed = false

	surface_SetFont(gc.GetFont("cond", 15))

	local w, h = gc.Scale(130), gc.Scale(8)

	for _, item in ipairs(self.items) do
		if (item.text) then
			w = math_max(w, surface_GetTextSize(item.text) + gc.Scale(50))
		end

		h = h + self:ItemH(item)
	end

	self:SetSize(w, h + gc.Scale(8))

	x = math_Clamp((x or gui_MouseX()), 0, ScrW() - self:GetWide())
	y = math_Clamp((y or gui_MouseY()), 0, ScrH() - self:GetTall())
	self:SetPos(x, y)
	self:SetVisible(true)
	self:MakePopup()
	self:MoveToFront()
	self:SetDrawOnTop(true)
end

function PANEL:OpenSub(i)
	self:HideSub()

	local item = self.items[i]
	if (!item or !IsValid(item.sub)) then return end

	self.openItem = i
	self.openSub = item.sub

	local gc = GC()
	local y = gc.Scale(8)

	for k = 1, i - 1 do
		y = y + self:ItemH(self.items[k])
	end

	local sx, sy = self:LocalToScreen(self:GetWide() - gc.Scale(2), y - gc.Scale(8))
	item.sub:Open(sx, sy)
end

function PANEL:HideSub()
	if (IsValid(self.openSub)) then
		self.openSub:HideSub()
		self.openSub:SetVisible(false)
	end

	self.openSub = nil
	self.openItem = nil
end

function PANEL:CloseChain()
	for _, item in ipairs(self.items) do
		if (item.sub and IsValid(item.sub)) then
			item.sub:CloseChain()
		end
	end

	self:Remove()
end

function PANEL:ChainContainsCursor()
	if (CursorIn(self)) then return true end
	if (IsValid(self.openSub)) then return self.openSub:ChainContainsCursor() end

	return false
end

function PANEL:OnMousePressed(code)
	if (code != MOUSE_LEFT) then return end

	local _, my = self:CursorPos()
	local i = self:ItemAt(my)
	if (!i) then return end

	local item = self.items[i]
	if (item.disabled) then return end

	if (item.kind == "submenu") then
		if (self.openItem != i) then
			self:OpenSub(i)
		end
	else
		local fn = item.fn
		local root = self.root or self
		root:CloseChain()

		if (fn) then
			fn()
		end
	end
end

function PANEL:Think()
	if (self:IsHovered()) then
		local _, my = self:CursorPos()
		local i = self:ItemAt(my)
		if (i and self.items[i].kind == "submenu") then
			if (self.openItem != i) then
				self:OpenSub(i)
			end
		elseif (self.openItem) then
			self:HideSub()
		end
	end

	if ((self.root or self) == self) then
		local down = input_IsMouseDown(MOUSE_LEFT) or input_IsMouseDown(MOUSE_RIGHT)

		if (!down) then
			self.armed = true
		end

		if (self.armed and down and !self.wasDown and !self:ChainContainsCursor()) then
			self:CloseChain()

			return
		end

		self.wasDown = down
	end
end

function PANEL:Paint(w, h)
	local gc = GC()
	if (!gc or !gc.colors) then return end

	local c = gc.colors

	gc.DrawNotchedRect(0, 0, w, h, Color(12, 10, 9, 252))
	gc.DrawNotchedBorder(0, 0, w, h, c.redLine, gc.Scale(2))

	local _, my = self:CursorPos()
	local hover = self:IsHovered() and self:ItemAt(my)
	local y = gc.Scale(8)

	for i, item in ipairs(self.items) do
		local ih = self:ItemH(item)

		if (item.kind == "spacer") then
			surface_SetDrawColor(c.redLine)
			surface_DrawRect(gc.Scale(10), math_floor(y + ih * 0.5), w - gc.Scale(20), 1)
		else
			local on = (i == hover) or (item.kind == "submenu" and self.openItem == i)
			if (on and !item.disabled) then
				surface_SetDrawColor(c.redGhost)
				surface_DrawRect(0, y, w, ih)

				surface_SetDrawColor(c.red)
				surface_DrawRect(0, y, gc.Scale(3), ih)
			end

			local col = item.disabled and c.txFaint or (on and c.redHot or c.tx)
			gc.DrawText(
				item.text or "",
				gc.GetFont("cond", 15),
				gc.Scale(12),
				y + ih * 0.5,
				col,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)

			if (item.kind == "submenu") then
				gc.DrawText(
					">",
					gc.GetFont("cond", 15),
					w - gc.Scale(12),
					y + ih * 0.5,
					col,
					TEXT_ALIGN_RIGHT,
					TEXT_ALIGN_CENTER
				)
			end
		end

		y = y + ih
	end
end

vgui_Register("ixCineMenu", PANEL, "EditablePanel")

ix.cinematic = ix.cinematic or {}

function ix.cinematic.Menu()
	return vgui_Create("ixCineMenu")
end
