local editTarget = nil
local editCorner = nil

netstream.Hook("ixTrZones", function(zones)
	ix.transfer.zones = {}
	for locationID, zone in pairs(zones or {}) do
		ix.transfer.zones[locationID] = {min = Vector(zone.min), max = Vector(zone.max)}
	end
end)

netstream.Hook("ixTrZoneEdit", function(locationID)
	editTarget = locationID
	editCorner = nil
	LocalPlayer():NotifyLocalized("trZoneEditStart", locationID)
end)

hook.Add("PlayerBindPress", "ixTransferZoneEdit", function(client, bind, pressed)
	if (!editTarget or !pressed) then return end

	if (bind:find("+attack2") or bind:find("+reload")) then
		if (editCorner) then
			editCorner = nil
		else
			editTarget = nil
			client:NotifyLocalized("trZoneEditCancel")
		end
		return true
	end

	if (bind:find("+attack")) then
		local hitPos = client:GetEyeTraceNoCursor().HitPos

		if (!editCorner) then
			editCorner = hitPos
			client:NotifyLocalized("trZoneEditCorner")
		else
			netstream.Start("ixTrZoneAdd", editTarget, editCorner, hitPos)
			editTarget = nil
			editCorner = nil
		end
		return true
	end
end)

hook.Add("PostDrawTranslucentRenderables", "ixTransferZoneDraw", function(bDepth, bSkybox)
	if (bSkybox or !editTarget) then return end

	local pulse = 30 + 25 * math.abs(math.sin(SysTime() * 4))
	local accent = ix.gratua and ix.gratua.colors.red or Color(232, 54, 42)

	for locationID, zone in pairs(ix.transfer.zones) do
		local center = (zone.min + zone.max) * 0.5
		render.DrawWireframeBox(center, angle_zero, zone.min - center, zone.max - center,
			ColorAlpha(accent, 180), true)

		cam.Start2D()
		local scr = center:ToScreen()
		if (scr.visible) then
			draw.SimpleText(locationID, "DermaDefaultBold", scr.x, scr.y,
				ColorAlpha(accent, 230), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
		cam.End2D()
	end

	if (editCorner) then
		local hitPos = LocalPlayer():GetEyeTraceNoCursor().HitPos
		local min, max = ix.transfer.SortedBox(editCorner, hitPos)
		local center = (min + max) * 0.5
		render.DrawWireframeBox(center, angle_zero, min - center, max - center,
			ColorAlpha(color_white, 120 + pulse), true)
	end
end)

hook.Add("HUDPaint", "ixTransferZoneHint", function()
	local client = LocalPlayer()
	if (!IsValid(client) or IsValid(ix.gui.transfer) or editTarget) then return end

	local zone, locationID = ix.transfer.GetZoneAt(client:GetPos())
	if (!zone) then return end

	local GC = ix.gratua
	if (!GC) then return end

	local location = ix.transfer.ZoneDestination(locationID)

	if (!location and ix.transfer.IsMainZone(locationID)) then
		GC.DrawText(L("trHintNoTarget"), GC.GetFont("label", 18), ScrW() * 0.5, ScrH() * 0.72,
			GC.colors.txFaint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		return
	end

	local text = L("trHintUse", location and location:GetName() or locationID)
	GC.DrawText(text, GC.GetFont("label", 18), ScrW() * 0.5, ScrH() * 0.72,
		GC.colors.tx, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end)
