ix.placement = ix.placement or {}

local function Rows(def, state)
	local builder = def.inputProfile == "builder"
	local rows = {
		{L("placeHudPlace"), nil},
		{L(builder and "crewBuilderPlacementCancel" or "placeHudCancel"), nil}
	}

	if (builder) then
		rows[#rows + 1] = {L("crewBuilderPlacementMode"), nil}
	end

	if (def:IsCapable("continuous")) then
		rows[#rows + 1] = {L("placeHudContinuous"), nil}
	end

	if (def:IsCapable("rotate")) then
		local step = ix.placement.ROTATION_STEPS[state.stepIndex] or 45

		rows[#rows + 1] = {L("placeHudRotate"), nil}
		rows[#rows + 1] = {L(builder and "crewBuilderRotationStep" or "placeHudStep"), step.."°"}

		if (def:IsCapable("pitch") or def:IsCapable("roll")) then
			rows[#rows + 1] = {L("placeHudMode"), string.upper(ix.placement.GetRotationMode() or "yaw")}
		end
	end

	if (def:IsCapable("axis")) then
		local axis = ix.placement.AXIS_ORDER[state.axisIndex] or "z"

		rows[#rows + 1] = {L("placeHudAxis"), string.upper(axis)}
		rows[#rows + 1] = {L("placeHudAxisReset"), nil}
	end

	if (def:IsCapable("scale")) then
		rows[#rows + 1] = {L("placeHudScale"), string.format("%.1fx", state.scale)}
	end

	if (def:IsCapable("snap")) then
		rows[#rows + 1] = {L("placeHudSnap"), L(state.bSnap and "placeOn" or "placeOff")}
	end

	if (def:IsCapable("collision")) then
		rows[#rows + 1] = {L("placeHudCollision"), L(state.bCollision and "placeOn" or "placeOff")}
	end

	rows[#rows + 1] = {L("placeHudHide"), nil}

	return rows
end

hook.Add("HUDPaint", "ixPlacementHUD", function()
	local session, state = ix.placement.GetSession()
	if (!session or !state) then
		return
	end

	local GC = ix.gratua
	if (!GC or !GC.DrawText) then
		return
	end

	local c = GC.colors
	local x, y = GC.Scale(40), ScrH() * 0.28

	if (state.bHideHUD) then
		GC.DrawText(L("placeHudShow"), GC.GetFont("cond", 15), x, y, c.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		return
	end

	local title = session.def.name and L(session.def.name) or L("placeHudTitle")
	GC.DrawText(string.utf8upper(title), GC.GetFont("disp", 22), x, y, c.red, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	y = y + GC.Scale(34)

	local labelFont = GC.GetFont("cond", 15)
	local rows = Rows(session.def, state)

	for i = 1, #rows do
		local text, value = rows[i][1], rows[i][2]

		GC.DrawText(text, labelFont, x, y, c.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

		if (value) then
			surface.SetFont(labelFont)
			local tw = surface.GetTextSize(text)
			GC.DrawText(value, labelFont, x + tw + GC.Scale(8), y, c.amber, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		end

		y = y + GC.Scale(22)
	end

	local reason = state.bTooFar and "placementTooFar"
		or state.bBlocked and "placementBlocked"
		or state.invalidReason

	if (reason) then
		GC.DrawText(
			L(reason),
			GC.GetFont("disp", 24),
			ScrW() * 0.5,
			ScrH() * 0.56,
			c.red,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end
end)
