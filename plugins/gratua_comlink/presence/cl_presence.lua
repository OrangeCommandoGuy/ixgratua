ix.comlink = ix.comlink or {}
ix.comlink.remote = ix.comlink.remote or {}

local DRAW_SCALE = 0.01
local OBS_RANGE = 900
local OBS_CAM_BACK = 60

local function OwnerFacingAngles(client, object, fromPos)
	local behind = client:EyePos() - client:GetForward() * OBS_CAM_BACK
	local ang = (fromPos - behind):Angle()
	ang.p = 0

	return ang + object:GetLocalAngles()
end

local function RemoveRemote(entIndex)
	local entry = ix.comlink.remote[entIndex]
	if (entry and IsValid(entry.pnl)) then
		entry.pnl:Remove()
	end
	ix.comlink.remote[entIndex] = nil
end

netstream.Hook("ixComlinkPresence", function(entIndex, data)
	if (!isnumber(entIndex)) then return end

	if (!istable(data)) then
		RemoveRemote(entIndex)
		return
	end

	if (Entity(entIndex) == LocalPlayer()) then return end

	local entry = ix.comlink.remote[entIndex]
	if (!entry or !IsValid(entry.pnl)) then
		ix.comlink.spawningObserver = true
		local pnl = vgui.Create("ixComlink")
		ix.comlink.spawningObserver = false

		pnl:SetLocalPos(ix.comlink.LOCAL_POS)
		pnl:SetLocalAngles(ix.comlink.LOCAL_ANGLES)
		pnl:SetAllowLean(false)

		entry = {pnl = pnl}
		ix.comlink.remote[entIndex] = entry
	end

	local pnl = entry.pnl
	pnl:SetMode(data.mode or "scripted")
	pnl:SetPeerState("active")
	pnl:SetContact(data.contact, data.mode == "scripted")

	if (data.mode == "p2p") then
		pnl:SetLine(L("comlinkSecure"))
	else
		pnl:SetLine(data.line, data.speaker)
	end

	entry.data = data
end)

hook.Add("PostDrawTranslucentRenderables", "ixComlinkObservers", function(bDepth, bSky)
	if (bDepth or bSky) then return end

	local viewer = LocalPlayer()
	if (!IsValid(viewer)) then return end

	local eyePos = EyePos()
	local dt = FrameTime()

	for entIndex, entry in pairs(ix.comlink.remote) do
		local pnl = entry.pnl
		local client = Entity(entIndex)

		if (!IsValid(pnl)) then
			ix.comlink.remote[entIndex] = nil
			continue
		end

		if (!IsValid(client) or client == viewer or !client:Alive()) then continue end
		if (eyePos:DistToSqr(client:GetPos()) > OBS_RANGE * OBS_RANGE) then continue end

		local targetPos = ix.hudManager:CalculateOrigin(client, pnl, false, eyePos)
		local targetAng = OwnerFacingAngles(client, pnl, targetPos)

		if (!entry.initialized) then
			entry.lastPos, entry.lastAng, entry.initialized = targetPos, targetAng, true
		else
			entry.lastPos = LerpVector(1 - math.exp(-7 * dt), entry.lastPos, targetPos)
			entry.lastAng = LerpAngle(1 - math.exp(-16 * dt), entry.lastAng, targetAng)
		end

		vgui.Start3D2D(entry.lastPos, entry.lastAng, DRAW_SCALE)
		render.PushFilterMag(TEXFILTER.ANISOTROPIC)
		render.PushFilterMin(TEXFILTER.ANISOTROPIC)
		render.SuppressEngineLighting(true)
		pnl:Paint3D2D()
		render.SuppressEngineLighting(false)
		render.PopFilterMag()
		render.PopFilterMin()
		vgui.End3D2D()
	end
end)
