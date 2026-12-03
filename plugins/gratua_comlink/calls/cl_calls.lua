ix.comlink = ix.comlink or {}
ix.comlink.activeCall = ix.comlink.activeCall or nil

function ix.comlink:OpenCodec()
	if (IsValid(ix.gui.comlink)) then
		ix.hudManager:RemoveObject("comlink")
	end

	return ix.hudManager:AddObject("comlink", "ixComlink", self.LOCAL_POS, self.LOCAL_ANGLES, false, true)
end

function ix.comlink:OpenReply(callID)
	if (IsValid(ix.gui.comlinkReply)) then
		ix.gui.comlinkReply:Remove()
		return
	end

	local frame = vgui.Create("ixComlinkReply")
	frame:Setup(callID)
end

netstream.Hook("ixComlinkRinging", function(data)
	if (!istable(data)) then return end

	local pnl = ix.comlink:OpenCodec()
	pnl:SetMode("p2p")
	pnl:SetPeerState("dialing")
	pnl:SetCallID(data.callID)
	pnl:SetContact(data.peer)
	pnl:SetStatus(L("comlinkDialing"), true)
	pnl:SetHint(L("comlinkCancelHint"))

	ix.comlink.activeCall = data.callID
end)

netstream.Hook("ixComlinkIncoming", function(data)
	if (!istable(data)) then return end

	if (IsValid(ix.gui.comlinkIncoming)) then
		ix.gui.comlinkIncoming:Remove()
	end

	local toast = vgui.Create("ixComlinkIncoming")
	toast:Setup(data)
end)

netstream.Hook("ixComlinkConnect", function(data)
	if (!istable(data)) then return end

	if (IsValid(ix.gui.comlinkIncoming)) then
		ix.gui.comlinkIncoming:Remove()
	end

	local pnl = IsValid(ix.gui.comlink) and ix.gui.comlink or ix.comlink:OpenCodec()
	pnl:SetMode("p2p")
	pnl:SetPeerState("active")
	pnl:SetCallID(data.callID)
	pnl:SetContact(data.peer)
	pnl:SetStatus(L("comlinkConnected"), true)
	pnl:SetHint(L("comlinkCallHint"))

	ix.comlink.activeCall = data.callID

	surface.PlaySound(ix.comlink.sounds.accept)
end)

netstream.Hook("ixComlinkMessage", function(data)
	if (!istable(data) or !IsValid(ix.gui.comlink)) then return end

	ix.gui.comlink:PushTranscript({
		who = data.name,
		text = data.text,
		mine = data.entIndex == LocalPlayer():EntIndex()
	})
end)

netstream.Hook("ixComlinkEnd", function(data)
	if (!istable(data)) then return end

	ix.comlink.activeCall = nil

	if (IsValid(ix.gui.comlinkIncoming)) then
		ix.gui.comlinkIncoming:Remove()
	end

	if (IsValid(ix.gui.comlinkReply)) then
		ix.gui.comlinkReply:Remove()
	end

	local pnl = ix.gui.comlink
	if (IsValid(pnl)) then
		local reason = isstring(data.reason) and data.reason or "hangup"
		pnl:SetPeerState("ended")
		pnl:ClearOptions()
		pnl:SetHint(nil)
		pnl:SetStatus(L("comlinkEnd"..reason:sub(1, 1):upper()..reason:sub(2)), false)
		pnl:Close()
	end
end)
