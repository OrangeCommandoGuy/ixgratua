ix.placement = ix.placement or {}

local ghost
local session
local state

local ROTATION_MODES = {"yaw", "pitch", "roll"}
local lastTrace = 0

function ix.placement.GetSession()
	return session, state, ghost
end

function ix.placement.IsPlacing()
	return session != nil and IsValid(ghost)
end

local function Capable(key)
	return session != nil and session.def:IsCapable(key)
end

local function Stop(bNotify)
	if (session and bNotify) then
		netstream.Start("ixPlacementAbort")
	end

	if (IsValid(ghost)) then
		ghost:Remove()
	end

	ghost, session, state = nil, nil, nil
end

function ix.placement.CancelLocal(bNotify)
	Stop(bNotify == true)
end

local EDGE_KEYS = {KEY_Q, KEY_R, KEY_E, KEY_C, KEY_EQUAL, KEY_MINUS, KEY_0, KEY_T, KEY_9}
local EDGE_MOUSE = {MOUSE_LEFT, MOUSE_RIGHT, MOUSE_MIDDLE}

local downLast = {}

local function SeedEdges()
	local down = {}

	for i = 1, #EDGE_KEYS do
		down[ EDGE_KEYS[i] ] = input.IsKeyDown(EDGE_KEYS[i])
	end

	for i = 1, #EDGE_MOUSE do
		down["m"..tostring(EDGE_MOUSE[i])] = input.IsMouseDown(EDGE_MOUSE[i])
	end

	ix.placement.SeedEdges(downLast, down)
end

local function Start(id, context)
	local def = ix.placement.Get(id)
	if (!def) then
		return
	end

	Stop()

	local model = def:ResolveModel(context)

	if (!isstring(model) or model == "") then
		return ErrorNoHalt("[gratua] placement '"..id.."' has no model\n")
	end

	ghost = ClientsideModel(model, RENDERGROUP_TRANSLUCENT)
	if (!IsValid(ghost)) then
		return ErrorNoHalt("[gratua] placement '"..id.."' could not create a ghost for "..model.."\n")
	end

	ghost:SetRenderMode(RENDERMODE_TRANSALPHA)
	ghost:SetColor(Color(255, 255, 255, 150))
	ghost:SetMoveType(MOVETYPE_NONE)
	ghost:SetNoDraw(false)
	ix.placement.DressGhost(ghost)

	session = {id = id, def = def, context = context}
	state = def:NewState()

	SeedEdges()

	if (isfunction(def.OnGhostCreated)) then
		def.OnGhostCreated(ghost, context)
	end
end

netstream.Hook("ixPlacementBegin", function(id, context)
	Start(id, context)
end)

netstream.Hook("ixPlacementCancel", function()
	Stop()
end)

local CORNER_PAD = 2

local function IsBlocked()
	if (!IsValid(ghost)) then
		return false
	end

	local mins, maxs = ghost:OBBMins(), ghost:OBBMaxs()
	mins = mins + Vector(CORNER_PAD, CORNER_PAD, CORNER_PAD)
	maxs = maxs - Vector(CORNER_PAD, CORNER_PAD, CORNER_PAD)

	local centre = ghost:LocalToWorld(ghost:OBBCenter())
	local client = LocalPlayer()

	for i = 0, 7 do
		local corner = Vector(
			(bit.band(i, 1) == 0) and mins.x or maxs.x,
			(bit.band(i, 2) == 0) and mins.y or maxs.y,
			(bit.band(i, 4) == 0) and mins.z or maxs.z
		)

		local trace = util.TraceLine({
			start = centre,
			endpos = ghost:LocalToWorld(corner),
			filter = {client, ghost},
			mask = MASK_SOLID
		})

		if (trace.Hit) then
			return true
		end
	end

	return false
end

local function BuildAngle(normal)
	local ang

	if (state.bSnap and Capable("snap")) then
		ang = normal:Angle()
		ang:RotateAroundAxis(ang:Right(), -90)
	else
		ang = Angle(0, LocalPlayer():EyeAngles().y, 0)
	end

	if (state.yaw != 0) then
		ang:RotateAroundAxis(ang:Up(), state.yaw)
	end

	if (state.pitch != 0) then
		ang:RotateAroundAxis(ang:Right(), state.pitch)
	end

	if (state.roll != 0) then
		ang:RotateAroundAxis(ang:Forward(), state.roll)
	end

	return ang
end

hook.Add("Think", "ixPlacementGhost", function()
	if (!session or !IsValid(ghost)) then
		return
	end

	local client = LocalPlayer()
	local trace = client:GetEyeTrace()

	local bSurfaceAllowed, surfaceReason = session.def:ValidateSurface(trace)
	if (surfaceReason == "placementNoSurface" or !isvector(trace.HitPos)) then
		state.bValid = false
		state.bTooFar = false
		state.bBlocked = false
		state.hitPos = nil
		state.invalidReason = "placementNoSurface"
		ghost:SetColor(Color(255, 60, 50, 150))

		return
	end

	local ang = BuildAngle(trace.HitNormal:GetNormalized())
	ghost:SetAngles(ang)

	if (Capable("scale") and ghost:GetModelScale() != state.scale) then
		ghost:SetModelScale(state.scale)
	end

	local mins = ghost:OBBMins()
	if (session.def.requireGround) then
		mins = ghost:GetModelBounds() * state.scale
	end

	local pos = trace.HitPos + ang:Up() * -mins.z
		+ ix.placement.OffsetVector(state.offsets, ang:Forward(), ang:Right(), ang:Up())

	ghost:SetPos(pos)
	state.hitPos = trace.HitPos

	state.bTooFar = !session.def:WithinRange(client:GetShootPos(), pos)

	if (state.bCollision and Capable("collision") and CurTime() - lastTrace >= 0.05) then
		lastTrace = CurTime()
		state.bBlocked = IsBlocked()
	end

	local bGrounded, groundReason = session.def:ValidateGround(
		pos,
		ang,
		state.scale,
		session.context,
		{client, ghost}
	)

	state.bValid = bSurfaceAllowed and bGrounded and !state.bTooFar
		and !(state.bBlocked and state.bCollision and Capable("collision"))
	state.invalidReason = surfaceReason or groundReason
	local bBaseValid = state.bValid

	if (isfunction(session.def.OnGhostThink)) then
		session.def.OnGhostThink(ghost, state, trace, session.context)
	end

	state.bValid = bBaseValid and state.bValid

	if (!bSurfaceAllowed or !bGrounded) then
		state.invalidReason = surfaceReason or groundReason
	end

	ghost:SetColor(state.bValid and Color(255, 255, 255, 150) or Color(255, 60, 50, 150))
end)

local function Pressed(key)
	return ix.placement.Edge(downLast, key, input.IsKeyDown(key))
end

local function Held(key)
	return input.IsKeyDown(key)
end

local function MousePressed(key)
	return ix.placement.Edge(downLast, "m"..tostring(key), input.IsMouseDown(key))
end

local function Commit()
	if (!state.bValid) then
		return surface.PlaySound("buttons/button10.wav")
	end

	netstream.Start("ixPlacementCommit", ghost:GetPos(), ghost:GetAngles(), {
		yaw = state.yaw,
		pitch = state.pitch,
		roll = state.roll,
		scale = state.scale,
		offsets = state.offsets
	})

	if (!Capable("continuous") or !input.IsKeyDown(KEY_LSHIFT)) then
		Stop(true)
	end
end

hook.Add("Think", "ixPlacementInput", function()
	if (!session or !IsValid(ghost)) then
		return
	end

	if (ix.gratua and ix.gratua.IsInputBlocked and ix.gratua.IsInputBlocked()) then
		SeedEdges()

		return
	end

	if (MousePressed(MOUSE_LEFT)) then
		Commit()
		return
	end

	if (MousePressed(MOUSE_RIGHT) or Pressed(KEY_Q)) then
		Stop(true)
		return
	end

	if (session.def.inputProfile != "builder" and Capable("rotate") and Pressed(KEY_R)) then
		if (Held(KEY_LALT)) then
			state.yaw, state.pitch, state.roll = 0, 0, 0
		elseif (Held(KEY_LSHIFT)) then
			state.stepIndex = ix.placement.CycleIndex(state.stepIndex, 1, #ix.placement.ROTATION_STEPS)
		else
			state.modeIndex = ix.placement.CycleIndex(state.modeIndex or 1, 1, #ROTATION_MODES)
		end
	end

	if (Capable("axis")) then
		local step = tonumber(session.def.axisStep) or 2

		if (Pressed(KEY_E)) then
			if (Held(KEY_LSHIFT)) then
				state.axisIndex = ix.placement.CycleIndex(state.axisIndex, 1, #ix.placement.AXIS_ORDER)
			elseif (Held(KEY_LALT)) then
				state.offsets[ix.placement.AXIS_ORDER[state.axisIndex] or "z"] = 0
			else
				local axis = ix.placement.AXIS_ORDER[state.axisIndex] or "z"
				state.offsets[axis] = session.def:ClampAxis(state.offsets[axis] + step)
			end
		end

		if (Pressed(KEY_C)) then
			if (Held(KEY_LALT)) then
				state.offsets = {x = 0, y = 0, z = 0}
			else
				local axis = ix.placement.AXIS_ORDER[state.axisIndex] or "z"
				state.offsets[axis] = session.def:ClampAxis(state.offsets[axis] - step)
			end
		end
	end

	if (Capable("scale")) then
		if (Pressed(KEY_EQUAL)) then
			state.scale = session.def:ClampScale(state.scale + 0.1)
		elseif (Pressed(KEY_MINUS)) then
			state.scale = session.def:ClampScale(state.scale - 0.1)
		elseif (Pressed(KEY_0)) then
			state.scale = 1
		end
	end

	if (Capable("snap") and Pressed(KEY_T)) then
		state.bSnap = !state.bSnap
	end

	if (Capable("collision") and MousePressed(MOUSE_MIDDLE)) then
		state.bCollision = !state.bCollision
	end

	if (Pressed(KEY_9)) then
		state.bHideHUD = !state.bHideHUD
	end
end)

hook.Add("CreateMove", "ixPlacementRotate", function(cmd)
	if (!session or !IsValid(ghost)) then
		return
	end

	local delta = cmd:GetMouseWheel()

	cmd:SetMouseWheel(0)

	if (delta == 0 or !Capable("rotate")) then
		return
	end

	local step = ix.placement.ROTATION_STEPS[state.stepIndex] or 45
	local mode = ROTATION_MODES[state.modeIndex or 1]

	if (mode == "pitch" and !Capable("pitch")) then
		mode = "yaw"
	end

	if (mode == "roll" and !Capable("roll")) then
		mode = "yaw"
	end

	state[mode] = ix.placement.NormalizeAngle(state[mode] + step * math.Clamp(delta, -1, 1))
end)

hook.Add("StartCommand", "ixPlacementLockInput", function(client, cmd)
	if (!session or !IsValid(ghost) or client != LocalPlayer()) then
		return
	end

	ix.placement.LockCommand(cmd)
end)

hook.Add("PlayerSwitchWeapon", "ixPlacementLockWeapon", function()
	if (session and IsValid(ghost)) then
		return true
	end
end)

function ix.placement.GetRotationMode()
	return ROTATION_MODES[(state and state.modeIndex) or 1]
end

local ALLOWED_BINDS = {
	["+forward"] = true,
	["+back"] = true,
	["+moveleft"] = true,
	["+moveright"] = true,
	["+jump"] = true,
	["+duck"] = true,
	["+speed"] = true,
	["+walk"] = true,
	["noclip"] = true
}

hook.Add("PlayerBindPress", "ixPlacementBinds", function(_, bind, bPressed)
	if (!session or !IsValid(ghost) or !bPressed) then
		return
	end

	if (!ALLOWED_BINDS[bind]) then
		return true
	end
end)

hook.Add("OnSpawnMenuOpen", "ixPlacementClose", function()
	Stop(true)
end)
