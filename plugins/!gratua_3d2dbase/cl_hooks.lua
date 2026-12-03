local PLUGIN = PLUGIN

function PLUGIN:OnInteractionStart(pnl, ent)
	if (pnl) then
		if (pnl.OnOpened) then
			pnl:OnOpened()
		end

		return
	end

	local interactable = ent or LocalPlayer():Get3D2DInteraction()
	if (!IsValid(interactable)) then return end

	local panels = interactable:GetActivePanels()

	for i = 1, #panels do
		local panel = panels[i].panel

		if (IsValid(panel) and panel.OnOpened) then
			panel:OnOpened()
		end
	end
end

function PLUGIN:OnInteractionEnd(pnl, ent)
	if (pnl) then
		if (pnl.OnClosed) then
			pnl:OnClosed()
		end

		return
	end

	local interactable = ent or LocalPlayer():Get3D2DInteraction()
	if (!IsValid(interactable)) then return end

	local panels = interactable:GetActivePanels()

	for i = 1, #panels do
		local panel = panels[i].panel

		if (IsValid(panel) and panel.OnClosed) then
			panel:OnClosed()
		end
	end

	interactable:SetCurrentShot(interactable.startingShot)
end

netstream.Hook("ix3D2DInteractionStart", function(ent)
	PLUGIN:OnInteractionStart(nil, ent)
end)

netstream.Hook("ix3D2DInteractionEnd", function(ent)
	PLUGIN:OnInteractionEnd(nil, ent)
end)

function PLUGIN:GetHookCallPriority(hookName)
	if (hookName == "CalcView") then
		return 2998
	end

	if (hookName == "InputMouseApply") then
		return 2999
	end
end

local ENTER_SETTLE = 0.18
local EXIT_TIME = 0.35
local MOUSE_SETTLE = 0.16
local POS_STRENGTH = 2.75
local ANG_STRENGTH = -1.25

local LN001 = math.log(0.01)

local function DampFrac(settle, dt)
	if (settle <= 0 or dt <= 0) then return 1 end

	return 1 - math.exp(LN001 * dt / settle)
end

local state = {
	phase = nil,
	pos = nil,
	ang = nil,
	fov = nil,
	mousePos = nil,
	mouseAng = nil,
	exitView = nil,
	exitT = 0
}
local removedGUIClicker = false

local function ResetState()
	state.phase = nil
	state.pos, state.ang, state.fov = nil, nil, nil
	state.mousePos, state.mouseAng = nil, nil
	state.exitView, state.exitT = nil, 0
end

local function GetMouseParallax()
	local client = LocalPlayer()

	if (client.ixDisableParallax or ix.worldPanel.GetFocused()) then
		return 0, 0
	end

	local mx, my = gui.MousePos()
	if (mx == 0 and my == 0) then
		return 0, 0
	end

	local cx, cy = ScrW() * 0.5, ScrH() * 0.5
	local x = math.Clamp((mx - cx) / cx, -1, 1)
	local y = math.Clamp((my - cy) / cy, -1, 1)

	return x, y
end

function PLUGIN:BlendExitView(client, pos, angles, fov)
	if (!state.exitView) then return end

	local camPlugin = ix.plugin.Get("gratua_camera")
	local gameView = camPlugin and camPlugin:ThirdPerson(client)

	if (!gameView) then
		gameView = {origin = pos, angles = angles, fov = fov, drawviewer = true}
	end

	state.exitT = math.min(1, state.exitT + FrameTime() / EXIT_TIME)

	local f = state.exitT
	if (ix.camera and ix.camera.Ease) then
		f = ix.camera.Ease(f)
	end

	local ev = state.exitView
	local view = {
		origin = LerpVector(f, ev.origin, gameView.origin),
		angles = LerpAngle(f, ev.angles, gameView.angles),
		fov = Lerp(f, ev.fov, gameView.fov or fov),
		drawviewer = (f >= 0.5) and (gameView.drawviewer != false) or false
	}

	if (state.exitT >= 1) then
		ResetState()
	end

	return view
end

function PLUGIN:CalcView(client, pos, angles, fov)
	local activeEntity = client:Get3D2DInteraction()

	if (!IsValid(activeEntity)) then
		if (!removedGUIClicker) then
			gui.EnableScreenClicker(false)
			removedGUIClicker = true
		end

		if (state.phase == "active") then
			state.exitView = {
				origin = state.pos and (state.pos + (state.mousePos or vector_origin)) or pos,
				angles = state.mouseAng or state.ang or angles,
				fov = state.fov or fov
			}
			state.exitT = 0
			state.phase = "exit"
		end

		if (state.phase == "exit") then
			local view = self:BlendExitView(client, pos, angles, fov)
			if (view) then return view end
		end

		ResetState()

		return
	end

	removedGUIClicker = false
	gui.EnableScreenClicker(!ix.worldPanel.GetFocused())

	if (!state.pos) then
		state.pos = self:CatchCamPos() or pos
		state.ang = self:CatchCamAng() or angles
		state.fov = self:CatchCamFOV() or fov
		state.mousePos = nil
		state.mouseAng = nil
	end

	state.phase = "active"
	state.exitView = nil
	state.exitT = 0

	local ft = FrameTime()
	local currentShot = activeEntity:GetShot()
	local targetPos = activeEntity:LocalToWorld(currentShot.pos)
	local targetAng = activeEntity:LocalToWorldAngles(currentShot.ang)
	local targetFOV = currentShot.fov
	local settle = currentShot.settle or ENTER_SETTLE

	state.pos = LerpVector(DampFrac(settle, ft), state.pos, targetPos)
	state.ang = LerpAngle(DampFrac(settle, ft), state.ang, targetAng)
	state.fov = Lerp(DampFrac(settle, ft), state.fov, targetFOV)

	local mx, my = GetMouseParallax()
	local right = state.ang:Right()
	local up = state.ang:Up()

	local wishMousePos = (right * (mx * POS_STRENGTH)) + (up * (-my * POS_STRENGTH))
	local wishMouseAng = Angle(state.ang.p, state.ang.y, state.ang.r)
	wishMouseAng:RotateAroundAxis(state.ang:Up(), mx * ANG_STRENGTH)
	wishMouseAng:RotateAroundAxis(state.ang:Right(), -my * ANG_STRENGTH)

	state.mousePos = state.mousePos
		and LerpVector(DampFrac(MOUSE_SETTLE, ft), state.mousePos, wishMousePos)
		or wishMousePos
	state.mouseAng = state.mouseAng
		and LerpAngle(DampFrac(MOUSE_SETTLE, ft), state.mouseAng, wishMouseAng)
		or wishMouseAng

	local view = {
		origin = state.pos + state.mousePos,
		angles = state.mouseAng,
		fov = state.fov,
		drawviewer = false
	}

	self:SetCamPos(view.origin)
	self:SetCamAng(view.angles)

	return view
end
