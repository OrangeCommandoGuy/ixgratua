local PLUGIN = PLUGIN

local ScrW, ScrH, CurTime, next = ScrW, ScrH, CurTime, next

ix.trip = ix.trip or {}
ix.trip.active = ix.trip.active or {}

local function StopTripClient(id)
	local info = ix.trip.active[id]
	if (!info) then return end

	ix.trip.active[id] = nil

	local def = info.def or ix.trip.Get(id)

	if (def) then
		def:OnEnd(LocalPlayer(), info)
	end

	if (info.cameraShot and ix.capture and ix.capture.Stop) then
		ix.capture:Stop(info.cameraShot)
	end

	if (IsValid(info.panel)) then
		info.panel:Remove()
	end

	if (def and def.endSound and def.endSound != "") then
		surface.PlaySound(def.endSound)
	end
end

local function StartTripClient(id, duration)
	local def = ix.trip.Get(id)

	if (!def) then
		ErrorNoHalt("[trips] Received unknown trip '"..tostring(id).."'\n")
		return
	end

	if (ix.trip.active[id]) then
		StopTripClient(id)
	end

	local info = {
		id = id,
		def = def,
		startTime = CurTime(),
		endTime = (isnumber(duration) and duration > 0) and (CurTime() + duration) or false,
		panel = false,
		data = {}
	}

	if (def.panel and def.panel != "") then
		local pnl = vgui.Create(def.panel)

		if (IsValid(pnl)) then
			info.panel = pnl

			if (pnl.SetTrip) then
				pnl:SetTrip(def, info)
			end
		end
	end

	ix.trip.active[id] = info

	if (def.camera and ix.capture and ix.capture.Play) then
		local spec = table.Copy(def.camera)
		spec.id = "ixTrip."..id

		local target = spec.target
		if (target == nil or target == "self") then
			target = LocalPlayer()
		elseif (isfunction(target)) then
			target = target()
		end

		spec.target = IsValid(target) and target or nil
		ix.capture:Play(spec)
		info.cameraShot = spec.id
	end

	if (def.startSound and def.startSound != "") then
		surface.PlaySound(def.startSound)
	end

	def:OnStart(LocalPlayer(), info)
end

function ix.trip.IsActive(id)
	return ix.trip.active[id] != nil
end

function ix.trip.GetActive()
	return ix.trip.active
end

function ix.trip.Preview(id, duration)
	local def = ix.trip.Get(id)
	if (!def) then return end

	StartTripClient(id, duration or def.duration)
end

function ix.trip.StopPreview(id)
	if (id) then
		StopTripClient(id)
		return
	end

	for tripID in pairs(ix.trip.active) do
		StopTripClient(tripID)
	end
end

netstream.Hook("ixTripStart", function(id, duration)
	StartTripClient(id, duration)
end)

netstream.Hook("ixTripStop", function(id)
	StopTripClient(id)
end)

function PLUGIN:HUDPaint()
	if (!next(ix.trip.active)) then return end

	local w, h = ScrW(), ScrH()

	for _, info in pairs(ix.trip.active) do
		info.def:Paint(w, h, info)
	end
end

function PLUGIN:RenderScreenspaceEffects()
	if (!next(ix.trip.active)) then return end

	for _, info in pairs(ix.trip.active) do
		info.def:RenderScreenspaceEffects(info)
	end
end

function PLUGIN:PostDrawOpaqueRenderables(bDrawingDepth, bDrawingSkybox, bDraw3DSkybox)
	if (bDrawingDepth or bDrawingSkybox) then return end
	if (!next(ix.trip.active)) then return end

	for _, info in pairs(ix.trip.active) do
		info.def:PostDrawOpaque(info, bDrawingDepth, bDrawingSkybox, bDraw3DSkybox)
	end
end

function PLUGIN:Think()
	if (!next(ix.trip.active)) then return end

	local now = CurTime()

	for id, info in pairs(ix.trip.active) do
		info.def:Think(info)

		if (info.endTime and now > info.endTime) then
			StopTripClient(id)
		end
	end
end

concommand.Add("ix_trip_preview", function(client, command, arguments)
	local id = arguments[1]

	if (!id or !ix.trip.Get(id)) then
		print("[trips] Unknown trip. Registered trips:")

		for tripID in SortedPairs(ix.trip.list) do
			print("  "..tripID)
		end

		return
	end

	ix.trip.Preview(id, tonumber(arguments[2]))
end)

concommand.Add("ix_trip_stop", function(client, command, arguments)
	ix.trip.StopPreview(arguments[1])
end)
