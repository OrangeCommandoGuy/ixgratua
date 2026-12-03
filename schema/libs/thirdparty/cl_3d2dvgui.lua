--[[
	
3D2D VGUI Wrapper
Copyright (c) 2015-2017 Alexander Overvoorde, Matt Stevens

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
the Software, and to permit persons to whom the Software is furnished to do so,
subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

]]--

local origin = Vector(0, 0, 0)
local angle = Angle(0, 0, 0)
local normal = Vector(0, 0, 0)
local scale = 0
local maxrange = 0
local halfscreen = ScrW() / 2, ScrH() / 2
local halfW = ScrW() / 2
local halfH = ScrH() / 2
-- Helper functions

local function getCursorPos()
	local view = render.GetViewSetup() or {origin = LocalPlayer():EyePos(), angles = LocalPlayer():EyeAngles()}

	local cursorX, cursorY = input.GetCursorPos()
	if (cursorX == 0 and cursorY == 0) then
		cursorX, cursorY = halfscreen
	end

	if (cursorX == nil or cursorY == nil) then
		cursorX, cursorY = halfscreen
	end

	-- cursor ray direction. When the cursor is visible (a panel/screen-clicker is up), use
	-- gui.ScreenToVector: it reads the LIVE view projection, so it stays accurate under a
	-- custom CalcView camera (non-default fov/aspect) where the manual util.AimVector path
	-- drifts off-target toward the screen edges. This matches cl_imgui's visible-cursor path.
	-- The hidden-cursor case (ambient HUD hover, cursor centred) keeps the AimVector trace.
	local dir
	if (vgui.CursorVisible()) then
		dir = gui.ScreenToVector(cursorX or halfW, cursorY or halfH)
	else
		local tr = util.QuickTrace(view.origin, util.AimVector(view.angles, view.fov, cursorX or halfW, cursorY or halfH, ScrW(), ScrH()), LocalPlayer())
		dir = tr.Normal
	end

	local p = util.IntersectRayWithPlane(view.origin, dir, origin, normal)
	--debugoverlay.Line(view.origin, p, 0.1, Color( 255, 255, 255 ), false)

	-- if there wasn't an intersection, don't calculate anything.
	if not p then return end
	if WorldToLocal(view.origin, Angle(0,0,0), origin, angle).z < 0 then return end

	if maxrange > 0 then
		if p:Distance(LocalPlayer():EyePos()) > maxrange then
			return
		end
	end

	local pos = WorldToLocal(p, Angle(0,0,0), origin, angle)

	return pos.x, -pos.y
end

local function getParents(pnl)
	local parents = {}
	local parent = pnl:GetParent()
	while parent do
		table.insert(parents, parent)
		parent = parent:GetParent()
	end
	return parents
end

local function absolutePanelPos(pnl)
	local x, y = pnl:GetPos()
	local parents = getParents(pnl)
	
	for _, parent in ipairs(parents) do
		local px, py = parent:GetPos()
		x = x + px
		y = y + py
	end
	
	return x, y
end

local function pointInsidePanel(pnl, x, y)
	local px, py = absolutePanelPos(pnl)
	local sx, sy = pnl:GetSize()

	if not x or not y then return end

	x = x / scale
	y = y / scale

	return pnl:IsVisible() and x >= px and y >= py and x <= px + sx and y <= py + sy
end

-- Input

local inputWindows = {}
local usedpanel = {}

local internalFocus = false

local function clearLegacyInput(panel, cleared)
	if (!IsValid(panel) or cleared[panel]) then return end
	cleared[panel] = true
	local hovered = panel.Hovered
	panel.Hovered = false

	if (hovered and panel.OnCursorExited) then
		local success, err = pcall(panel.OnCursorExited, panel)

		if (!success) then ErrorNoHalt(tostring(err).."\n") end
	end

	for _, child in ipairs(panel:GetChildren()) do
		clearLegacyInput(child, cleared)
	end
end

local function legacyNotHovered()
	return false
end

local function clearLegacyCapture(panel, cleared)
	if (!IsValid(panel) or cleared[panel]) then return end
	cleared[panel] = true
	panel:MouseCapture(false)

	for _, child in ipairs(panel:GetChildren()) do
		clearLegacyCapture(child, cleared)
	end
end

local function releaseLegacyInput(pending, cancelled)
	for panel, buttons in pairs(pending) do
		local target = IsValid(buttons.capture) and buttons.capture or panel

		if (IsValid(target)) then
			local originalHover = target.IsHovered
			if (cancelled) then
				target.Hovered = false
				target.IsHovered = legacyNotHovered
			end

			if (target.OnMouseReleased) then
				local success, err = pcall(target.OnMouseReleased, target, buttons[1])

				if (!success) then ErrorNoHalt(tostring(err).."\n") end
			end

			if (IsValid(target)) then
				target.IsHovered = originalHover
				target:MouseCapture(false)
				if (cancelled) then target.Hovered = false end
			end
		end

		if (IsValid(panel) and panel != target) then panel:MouseCapture(false) end
	end
end

local function cancelLegacyPending(pending, windows)
	local cleared = {}

	for panel in pairs(windows) do clearLegacyInput(panel, cleared) end
	for panel, buttons in pairs(pending) do
		clearLegacyInput(panel, cleared)
		clearLegacyInput(buttons.capture, cleared)
	end

	releaseLegacyInput(pending, true)
	cleared = {}

	for panel in pairs(windows) do clearLegacyCapture(panel, cleared) end
	for panel, buttons in pairs(pending) do
		clearLegacyCapture(panel, cleared)
		clearLegacyCapture(buttons.capture, cleared)
	end
end

local function trackLegacyCapture(original, pending)
	return function(panel, value)
		if (value) then
			pending.capture = panel
		elseif (pending.capture == panel) then
			pending.capture = nil
		end

		return original(panel, value)
	end
end

local function dispatchLegacyInput(panel, window, event, ...)
	local pending = {...}
	usedpanel[panel] = pending
	local methods = {}
	local ancestor = panel

	while (IsValid(ancestor)) do
		local original = ancestor.MouseCapture
		methods[#methods + 1] = {panel = ancestor, original = original}
		ancestor.MouseCapture = trackLegacyCapture(original, pending)
		if (ancestor == window) then break end
		ancestor = ancestor:GetParent()
	end

	local success, err = pcall(panel[event], panel, ...)

	for _, method in ipairs(methods) do
		if (IsValid(method.panel)) then method.panel.MouseCapture = method.original end
	end

	if (!success) then
		usedpanel[panel] = nil
		cancelLegacyPending({[panel] = pending}, {})
		ErrorNoHalt(tostring(err).."\n")
	end
end

local function cancelLegacyInput()
	local pending, windows = usedpanel, inputWindows
	usedpanel, inputWindows = {}, {}

	cancelLegacyPending(pending, windows)
end

local function internalCursorActive()
	local active = ix.worldPanel and ix.worldPanel.GetFocused and ix.worldPanel.GetFocused() != nil
	local previous = internalFocus
	internalFocus = active

	if (active and !previous) then cancelLegacyInput() end

	return active
end

local INPUT_FRAME_GRACE = 1

local function refreshLegacyInput()
	local frame = FrameNumber()

	for panel, paintedFrame in pairs(inputWindows) do
		if (!IsValid(panel)) then
			inputWindows[panel] = nil
		elseif (paintedFrame < frame - INPUT_FRAME_GRACE or !panel:ShouldPaint3D2D()) then
			panel:Clear3D2DInput()
		end
	end
end

hook.Add("PreRender", "VGUI3D2DInternalCursor", function()
	internalCursorActive()
	refreshLegacyInput()
end)

local function isMouseOver(pnl)
	return pointInsidePanel(pnl, getCursorPos())
end

local PANEL = FindMetaTable("Panel")

local cachedHover = PANEL.IsHovered or cachedHover
function PANEL:IsHovered()
	if (self.Hovered) then return true end

	return cachedHover(self)
end

local function postPanelEvent(pnl, window, event, ...)
	if not IsValid(pnl) or not pnl:IsVisible() then return false end

	local handled = false

	-- Recurse into every child regardless of whether the cursor is inside THIS panel's
	-- bounds. checkHover() already works this way, so a child that overflows its parent
	-- (3D2D has no scissor clipping, so it is still drawn) gets marked hovered; gating
	-- recursion on parent containment here is what left such children hoverable but
	-- unclickable. For well-formed layouts this is identical to the old behaviour, since
	-- a panel containing the cursor always has ancestors that contain it too.
	for i, child in pairs(table.Reverse(pnl:GetChildren())) do
		if not child:IsMouseInputEnabled() then continue end

		if (postPanelEvent(child, window, event, ...)) then
			handled = true
			break
		end
	end

	if not handled and pnl[event] and pointInsidePanel(pnl, getCursorPos()) then
		dispatchLegacyInput(pnl, window, event, ...)
		return true
	end

	return false
end

-- Always have issue, but less
local function checkHover(pnl, x, y, found)
	if not (x and y) then
		x, y = getCursorPos()
	end

	local validchild = false
	for c, child in pairs(table.Reverse(pnl:GetChildren())) do
		if not child:IsMouseInputEnabled() then continue end
		
		local check = checkHover(child, x, y, found or validchild)

		if check then
			validchild = true
		end
	end

	if found then
		if pnl.Hovered then
			pnl.Hovered = false
			if pnl.OnCursorExited then pnl:OnCursorExited() end
		end
	else
		if not validchild and pointInsidePanel(pnl, x, y) then
			if pnl.OnCursorEntered and not pnl.Hovered then pnl:OnCursorEntered() end

			pnl.Hovered = true
			return true
		else
			if pnl.OnCursorExited and pnl.Hovered then pnl:OnCursorExited() end

			pnl.Hovered = false
		end
	end

	return false
end

-- Mouse input

hook.Add("PlayerButtonDown", "VGUI3D2DMousePress", function(client, button)
	if (button ~= MOUSE_LEFT and button ~= MOUSE_RIGHT) then return end
	if not IsFirstTimePredicted() then return end
	if (client.ixDisable3D2DMouseEvents) then return end
	if (internalCursorActive()) then return end

	refreshLegacyInput()

	for pnl in pairs(inputWindows) do
		if IsValid(pnl) then
			origin = pnl.Origin
			scale = pnl.Scale
			angle = pnl.Angle
			normal = pnl.Normal

			postPanelEvent(pnl, pnl, "OnMousePressed", button)
		end
	end
end)

hook.Add("PlayerButtonUp", "VGUI3D2DMouseRelease", function(client, button)
	if (button ~= MOUSE_LEFT and button ~= MOUSE_RIGHT) then return end
	if not IsFirstTimePredicted() then return end
	if (client.ixDisable3D2DMouseEvents) then return end
	if (internalCursorActive()) then return end

	refreshLegacyInput()

	local pending = {}

	for panel, buttons in pairs(usedpanel) do
		if (!IsValid(panel) or buttons[1] == button) then
			pending[panel] = buttons
			usedpanel[panel] = nil
		end
	end

	releaseLegacyInput(pending)
end)

function vgui.Start3D2D(pos, ang, res)
	origin = pos
	scale = res
	angle = ang
	normal = ang:Up()
	maxrange = 0
	
	cam.Start3D2D(pos, ang, res)
end

function vgui.MaxRange3D2D(range)
	maxrange = isnumber(range) and range or 0
end

function vgui.IsPointingPanel(pnl)
	origin = pnl.Origin
	scale = pnl.Scale
	angle = pnl.Angle
	normal = pnl.Normal

	return pointInsidePanel(pnl, getCursorPos())
end

local Panel = FindMetaTable("Panel")

function Panel:Clear3D2DInput()
	if (!inputWindows[self]) then return end
	inputWindows[self] = nil
	local pending = {}

	for panel, buttons in pairs(usedpanel) do
		local ancestor = panel

		while (IsValid(ancestor)) do
			if (ancestor == self) then
				pending[panel] = buttons
				usedpanel[panel] = nil

				break
			end

			ancestor = ancestor:GetParent()
		end
	end

	cancelLegacyPending(pending, {[self] = true})
end

function Panel:ShouldPaint3D2D(pos, ang, res, drawDistance)
	if (!self:IsVisible()) then return false end
	if (!ix.worldPanel or !ix.worldPanel.IsPlaneVisible) then return true end

	local client = LocalPlayer()
	local interaction = IsValid(client) and client:Get3D2DInteraction()
	if (IsValid(interaction) and self.GetAnchorEntity and self:GetAnchorEntity() == interaction) then return true end

	local maximum = ix.worldPanel.ClampNumber(drawDistance or self.DrawDistance3D2D,
		ix.worldPanel.DEFAULT_DRAW_DISTANCE, 1, ix.worldPanel.MAX_DRAW_DISTANCE)
	local view = ix.worldPanel.GetCullView(true)
	local position, angles, resolution = pos or self.Origin, ang or self.Angle, res or self.Scale
	local x, y = absolutePanelPos(self)

	if (view and view.forward and (x != 0 or y != 0)) then
		local forward, right = angles:Forward(), angles:Right()
		position = Vector(position.x + (forward.x * x + right.x * y) * resolution,
			position.y + (forward.y * x + right.y * y) * resolution,
			position.z + (forward.z * x + right.z * y) * resolution)
	end

	return ix.worldPanel.IsPlaneVisible(view, position, angles, resolution,
		self:GetWide(), self:GetTall(), maximum)
end

-- Hoisted out of Paint3D2D: building these two closures per panel per frame was pure
-- garbage on the render path. They read the same upvalues the inline versions captured.
local mouseCX, mouseCY = 0, 0

local function mouseXOverride()
	return (mouseCX or 0) / scale
end

local function mouseYOverride()
	return (mouseCY or 0) / scale
end

local function recordShaderMask(pnl)
	if (pnl.bNoShaderMask or !pnl:IsVisible()) then return end

	local alpha = pnl:GetAlpha()

	if (pnl.PaintShaderMask) then
		if (pnl.ShouldDrawShaderMask and !pnl:ShouldDrawShaderMask()) then return end

		local x, y, width, height = 0, 0, pnl:GetWide(), pnl:GetTall()

		if (pnl.GetShaderMaskBounds) then
			x, y, width, height = pnl:GetShaderMaskBounds()
		end

		ix.shadermask.RecordPaint(pnl.Origin, pnl.Angle, pnl.Scale, x, y, width, height,
			pnl.bShaderMaskIgnoreZ, alpha, pnl.PaintShaderMask, pnl)

		return
	end

	ix.shadermask.Record(pnl.Origin, pnl.Angle, pnl.Scale, 0, 0,
		pnl:GetWide(), pnl:GetTall(), pnl.bShaderMaskIgnoreZ, alpha)
end

function Panel:Paint3D2D(drawDistance)
	if not self:IsValid() then return end
	if (!self:ShouldPaint3D2D(origin, angle, scale, drawDistance)) then
		self:Clear3D2DInput()

		return
	end

	self.DrawDistance3D2D = drawDistance

	-- Store the orientation of the window to calculate the position outside the render loop
	self.Origin = origin
	self.Scale = scale
	self.Angle = angle
	self.Normal = normal

	-- Display-only and custom-pointer panels do not use the legacy hover/input path.
	if (self.bSkip3D2DInput) then
		self:SetPaintedManually(true)
		self:PaintManual(true)
		recordShaderMask(self)
		return true
	end

	if (internalCursorActive()) then
		self:SetPaintedManually(false)
			self:PaintManual(true)
		self:SetPaintedManually(true)
		recordShaderMask(self)

		return
	end

	-- Add it to the list of windows to receive input
	inputWindows[self] = FrameNumber()

	-- Override gui.MouseX and gui.MouseY for certain stuff
	local oldMouseX = gui.MouseX
	local oldMouseY = gui.MouseY
	mouseCX, mouseCY = getCursorPos()

	gui.MouseX = mouseXOverride
	gui.MouseY = mouseYOverride

	-- Override think of DFrame's to correct the mouse pos by changing the active orientation
	if self.Think then
		if not self.OThink then
			self.OThink = self.Think
			
			self.Think = function()
				origin = self.Origin
				scale = self.Scale
				angle = self.Angle
				normal = self.Normal
				
				self:OThink()
			end
		end
	end
	

	if (not LocalPlayer().ixDisable3D2DMouseEvents) then
		-- Update the hover state of controls
		checkHover(self)
	end

	-- Draw it manually
	self:SetPaintedManually(false)
		self:PaintManual(true)
	self:SetPaintedManually(true)

	gui.MouseX = oldMouseX
	gui.MouseY = oldMouseY

	recordShaderMask(self)
end

function vgui.End3D2D()
	cam.End3D2D()
end