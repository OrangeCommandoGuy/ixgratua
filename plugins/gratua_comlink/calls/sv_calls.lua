ix.comlink = ix.comlink or {}
ix.comlink.calls = ix.comlink.calls or {}
ix.comlink.byPlayer = ix.comlink.byPlayer or {}
ix.comlink.nextCallID = ix.comlink.nextCallID or 0

local function CharOf(client)
	return IsValid(client) and client:GetCharacter() or nil
end

function ix.comlink:AllocateCallID()
	self.nextCallID = (self.nextCallID or 0) + 1
	return self.nextCallID
end

function ix.comlink:IsBusy(client)
	if (!IsValid(client)) then return true end
	if (self.byPlayer[client]) then return true end
	if (client.ixCurrentDialogue) then return true end

	return false
end

function ix.comlink:PlayerFreq(client)
	local id = "0"
	if (IsValid(client)) then
		id = client:IsBot() and ("b"..client:EntIndex()) or client:SteamID64()
	end
	local hash = tonumber(util.CRC(id)) or 0

	return string.format("%03d.%02d", 100 + hash % 80, hash % 100)
end

function ix.comlink:DescribePlayer(client)
	local character = CharOf(client)
	local role = ""

	if (character and ix.faction and ix.faction.indices) then
		local fac = ix.faction.indices[character:GetFaction()]
		role = (fac and "@"..fac.name) or ""
	end

	return {
		name = character and character:GetName() or (IsValid(client) and client:Name()) or "???",
		role = role,
		aur = "",
		model = IsValid(client) and client:GetModel() or nil,
		freq = self:PlayerFreq(client),
		channel = "@comlinkChannelDirect"
	}
end

function ix.comlink:HasCharOrBot(client)
	return IsValid(client) and (client:IsBot() or client:GetCharacter() != nil)
end

function ix.comlink:PlaceCall(caller, calleeIndex)
	if (!IsValid(caller)) then return end

	local callee = isnumber(calleeIndex) and Entity(calleeIndex) or NULL
	if (!IsValid(callee) or !callee:IsPlayer() or callee == caller or !self:HasCharOrBot(callee)) then
		caller:NotifyLocalized("comlinkUnavailable")
		return
	end

	if (self:IsBusy(caller)) then
		caller:NotifyLocalized("comlinkBusySelf")
		return
	end

	if (self:IsBusy(callee)) then
		caller:NotifyLocalized("comlinkBusyTarget")
		return
	end

	local callID = self:AllocateCallID()
	local call = {
		id = callID,
		caller = caller,
		callee = callee,
		state = "ringing",
		startTime = CurTime()
	}

	self.calls[callID] = call
	self.byPlayer[caller] = callID
	self.byPlayer[callee] = callID

	netstream.Start(caller, "ixComlinkRinging", {callID = callID, peer = self:DescribePlayer(callee)})

	if (callee:IsBot()) then
		timer.Simple(ix.comlink.BOT_ANSWER_DELAY, function()
			local active = ix.comlink.calls[callID]
			if (!active or active.state != "ringing") then return end

			local accept = hook.Run("ComlinkBotAnswer", callee, caller)
			ix.comlink:AnswerCall(callee, callID, accept != false)
		end)
	else
		netstream.Start(callee, "ixComlinkIncoming", {callID = callID, peer = self:DescribePlayer(caller)})
	end

	timer.Create("ixComlinkRing"..callID, ix.comlink.RING_TIME, 1, function()
		local active = ix.comlink.calls[callID]
		if (active and active.state == "ringing") then
			ix.comlink:EndCall(callID, "timeout")
		end
	end)
end

function ix.comlink:AnswerCall(callee, callID, bAccept)
	local call = self.calls[callID]
	if (!call or call.callee != callee or call.state != "ringing") then return end

	timer.Remove("ixComlinkRing"..callID)

	if (!bAccept) then
		self:EndCall(callID, "declined")
		return
	end

	if (!self:HasCharOrBot(call.caller)) then
		self:EndCall(callID, "error")
		return
	end

	call.state = "active"
	call.connectedTime = CurTime()

	netstream.Start(call.caller, "ixComlinkConnect", {callID = callID, peer = self:DescribePlayer(call.callee)})
	netstream.Start(call.callee, "ixComlinkConnect", {callID = callID, peer = self:DescribePlayer(call.caller)})

	self:SetPresence(call.caller, {mode = "p2p", contact = self:DescribePlayer(call.callee)})
	self:SetPresence(call.callee, {mode = "p2p", contact = self:DescribePlayer(call.caller)})
end

function ix.comlink:RelayMessage(client, callID, text)
	local call = self.calls[callID]
	if (!call or call.state != "active") then return end
	if (client != call.caller and client != call.callee) then return end

	text = string.Trim(tostring(text or ""))
	if (text == "") then return end
	text = string.sub(text, 1, ix.comlink.MESSAGE_MAX)

	local character = CharOf(client)
	local payload = {
		callID = callID,
		entIndex = client:EntIndex(),
		name = character and character:GetName() or client:Name(),
		text = text
	}

	netstream.Start(call.caller, "ixComlinkMessage", payload)
	netstream.Start(call.callee, "ixComlinkMessage", payload)
end

function ix.comlink:EndCall(callID, reason)
	local call = self.calls[callID]
	if (!call) then return end

	timer.Remove("ixComlinkRing"..callID)
	self.calls[callID] = nil

	for _, key in ipairs({"caller", "callee"}) do
		local client = call[key]
		if (IsValid(client)) then
			self:ClearPresence(client)

			if (self.byPlayer[client] == callID) then
				self.byPlayer[client] = nil
				netstream.Start(client, "ixComlinkEnd", {callID = callID, reason = reason or "hangup"})
			end
		end
	end
end

function ix.comlink:HangupBy(client, callID)
	local call = self.calls[callID]
	if (!call or (client != call.caller and client != call.callee)) then return end

	self:EndCall(callID, "hangup")
end

function ix.comlink:StartCall(uniqueID, client)
	if (!self.callList[uniqueID]) then return end

	netstream.Start(client, "ixStartComlinkCall", uniqueID)
end

netstream.Hook("ixComlinkPlacePlayer", function(client, calleeIndex)
	if (!isnumber(calleeIndex)) then return end
	ix.comlink:PlaceCall(client, calleeIndex)
end)

netstream.Hook("ixComlinkAnswer", function(client, callID, bAccept)
	if (!isnumber(callID)) then return end
	ix.comlink:AnswerCall(client, callID, bAccept == true)
end)

netstream.Hook("ixComlinkSay", function(client, callID, text)
	if (!isnumber(callID)) then return end
	ix.comlink:RelayMessage(client, callID, text)
end)

netstream.Hook("ixComlinkHangup", function(client, callID)
	if (!isnumber(callID)) then return end
	ix.comlink:HangupBy(client, callID)
end)

hook.Add("PlayerDisconnected", "ixComlinkCleanup", function(client)
	local callID = ix.comlink.byPlayer[client]
	if (callID) then
		ix.comlink:EndCall(callID, "error")
	end

	ix.comlink:ClearPresence(client)
end)
