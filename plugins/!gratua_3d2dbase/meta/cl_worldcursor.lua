local CURSOR = ix.meta.worldPanelCursor or {}
CURSOR.__index = CURSOR
CURSOR.size = 12

local context
local METHOD_NAMES = {"CursorPos", "IsHovered", "MouseCapture", "Think"}
local CURSOR_COLOR = Color(255, 255, 255)
local CURSOR_SHADOW = Color(0, 0, 0)

local function MouseX()
	local x = context.root:LocalToScreen(0, 0)

	return x + context.x
end

local function MouseY()
	local _, y = context.root:LocalToScreen(0, 0)

	return y + context.y
end

local function MousePosition()
	return MouseX(), MouseY()
end

local function MouseDown(code)
	return context.buttons[code] == true
end

local function CursorPosition(panel)
	return panel.ixWorldPanelCursor:LocalPosition(panel)
end

local function CursorHovered(panel)
	local cursor = panel.ixWorldPanelCursor

	return cursor.active and cursor.hovered == panel
end

local function CursorCapture(panel, enabled)
	local cursor = panel.ixWorldPanelCursor
	cursor.captured = enabled and panel or nil
end

local function CursorThink(panel)
	local cursor = panel.ixWorldPanelCursor
	local original = cursor.bound[panel].think

	if (original) then
		cursor:Call(original, panel)
	end
end

local function PanelAbove(a, b)
	if (a:GetZPos() == b:GetZPos()) then
		return a.ixWorldPanelOrder > b.ixWorldPanelOrder
	end

	return a:GetZPos() > b:GetZPos()
end

function CURSOR:New(root, width, height)
	local instance = setmetatable({
		root = root,
		width = width,
		height = height,
		x = width * 0.5,
		y = height * 0.5,
		bound = {},
		buttons = {},
		pressed = {},
		active = false
	}, self)

	return instance
end

local function CollectTree(panel, current, order)
	if (!IsValid(panel)) then return end

	current[panel] = order or 0
	local children = panel:GetChildren()

	for index = 1, #children do
		local child = children[index]

		if (IsValid(child) and child:GetParent() == panel) then
			CollectTree(child, current, index)
		end
	end
end

function CURSOR:Unbind(panel)
	local previous = self.bound[panel]
	if (!previous) then return end

	if (IsValid(panel) and panel.ixWorldPanelCursor == self) then
		for index = 1, #METHOD_NAMES do
			local name = METHOD_NAMES[index]
			panel[name] = previous[name]
		end

		panel.ixWorldPanelCursor = nil
		panel.ixWorldPanelOrder = nil
		panel.Hovered = false
	end

	self.bound[panel] = nil
end

function CURSOR:CanBindTree(panel, current)
	if (!current) then
		current = {}
		CollectTree(panel, current)
	end

	for node in pairs(current) do
		if (node.ixWorldPanelCursor and node.ixWorldPanelCursor != self) then
			return false, "panel tree already belongs to another cursor"
		end
	end

	return true
end

function CURSOR:BindTree(panel)
	local current = {}
	CollectTree(panel, current)

	local hovered = self.hovered

	if (hovered and !current[hovered]) then
		self.hovered = nil

		if (IsValid(hovered)) then
			hovered.Hovered = false

			if (hovered.OnCursorExited) then
				self:Call(hovered.OnCursorExited, hovered)
			end
		end
	end

	local captured = self.captured

	for code, pressed in pairs(self.pressed) do
		if (!current[pressed] or (captured and !current[captured])) then
			local target = IsValid(captured) and captured or pressed
			local active = self.active
			self.active = false

			if (IsValid(target)) then
				target.Hovered = false
			end

			self:Release(code)
			self.active = active

			if (IsValid(target) and self.hovered == target) then
				target.Hovered = active
			end
		end
	end

	if (captured and !current[captured]) then
		self.captured = nil
	end

	for bound in pairs(self.bound) do
		if (!current[bound]) then
			self:Unbind(bound)
		end
	end

	local success, err = self:CanBindTree(panel, current)
	if (!success) then return false, err end

	for node, order in pairs(current) do
		if (!self.bound[node]) then
			local fields = node:GetTable()
			local previous = {think = node.Think}

			for index = 1, #METHOD_NAMES do
				local name = METHOD_NAMES[index]
				previous[name] = rawget(fields, name)
			end

			self.bound[node] = previous
			node.ixWorldPanelCursor = self
			node.CursorPos = CursorPosition
			node.IsHovered = CursorHovered
			node.MouseCapture = CursorCapture
			node.Think = CursorThink
		end

		node.ixWorldPanelOrder = order
	end

	return true
end

function CURSOR:LocalPosition(panel)
	local rootX, rootY = self.root:LocalToScreen(0, 0)
	local panelX, panelY = panel:LocalToScreen(0, 0)

	return self.x + rootX - panelX, self.y + rootY - panelY
end

function CURSOR:HitTest(panel)
	if (!IsValid(panel) or !panel:IsVisible() or panel.ixWorldPanelCursor != self) then return end
	if (panel.IsEnabled and !panel:IsEnabled()) then return end

	local x, y = self:LocalPosition(panel)
	if (x < 0 or y < 0 or x >= panel:GetWide() or y >= panel:GetTall()) then return end

	local children = panel:GetChildren()
	table.sort(children, PanelAbove)

	for index = 1, #children do
		local found = self:HitTest(children[index])
		if (found) then return found end
	end

	if (panel == self.root or panel:IsMouseInputEnabled()) then
		return panel
	end
end

function CURSOR:Call(callback, receiver, ...)
	local previousContext = context
	local oldX, oldY, oldPosition = gui.MouseX, gui.MouseY, gui.MousePos
	local oldDown = input.IsMouseDown

	context = self
	gui.MouseX, gui.MouseY, gui.MousePos = MouseX, MouseY, MousePosition
	input.IsMouseDown = MouseDown

	local success, result = pcall(callback, receiver, ...)

	gui.MouseX, gui.MouseY, gui.MousePos = oldX, oldY, oldPosition
	input.IsMouseDown = oldDown
	context = previousContext

	if (!success and self.lastError != result) then
		ErrorNoHalt("[gratua] world panel callback: "..tostring(result).."\n")
	end

	self.lastError = !success and result or nil

	return success, result
end

function CURSOR:UpdateHover()
	local bound = self:BindTree(self.root)
	local hovered = bound and self.active and self:HitTest(self.root) or nil
	local previous = self.hovered

	if (previous == hovered) then return end

	self.hovered = hovered

	if (IsValid(previous)) then
		previous.Hovered = false

		if (previous.OnCursorExited) then
			self:Call(previous.OnCursorExited, previous)
		end
	end

	if (IsValid(hovered)) then
		hovered.Hovered = true

		if (hovered.OnCursorEntered) then
			self:Call(hovered.OnCursorEntered, hovered)
		end
	end
end

function CURSOR:SetPosition(x, y)
	self.x = math.Clamp(x, 0, self.width - 1)
	self.y = math.Clamp(y, 0, self.height - 1)
	self:UpdateHover()

	local target = IsValid(self.captured) and self.captured or self.hovered
	if (IsValid(target) and target.OnCursorMoved) then
		local localX, localY = self:LocalPosition(target)
		self:Call(target.OnCursorMoved, target, localX, localY)
	end
end

function CURSOR:Press(code)
	if (!self.active or self.buttons[code]) then return false end
	self:UpdateHover()
	local target = IsValid(self.captured) and self.captured or self.hovered
	if (!IsValid(target) or !target.OnMousePressed) then return false end

	self.buttons[code] = true
	self.pressed[code] = target
	self:Call(target.OnMousePressed, target, code)

	return true
end

function CURSOR:Release(code)
	local pressed = self.pressed[code]
	local target = pressed and (IsValid(self.captured) and self.captured or pressed)
	self.buttons[code] = nil
	self.pressed[code] = nil

	if (IsValid(target) and target.OnMouseReleased) then
		self:Call(target.OnMouseReleased, target, code)
	end

	if (!next(self.pressed)) then
		self.captured = nil
	end

	return IsValid(target)
end

function CURSOR:SetActive(active)
	if (self.active == active) then
		self:UpdateHover()

		return
	end

	self.active = active
	self:UpdateHover()

	if (!active) then
		for code in pairs(self.pressed) do
			self:Release(code)
		end

		self.captured = nil
	end
end

function CURSOR:Paint()
	if (!self.active) then return end

	surface.SetDrawColor(CURSOR_SHADOW)
	surface.DrawRect(self.x, self.y, self.size, self.size)
	surface.SetDrawColor(CURSOR_COLOR)
	surface.DrawOutlinedRect(self.x, self.y, self.size, self.size)
end

function CURSOR:Remove()
	self:SetActive(false)

	for panel in pairs(self.bound) do
		self:Unbind(panel)
	end
end

ix.meta.worldPanelCursor = CURSOR
