ix.comlink = ix.comlink or {}
ix.comlink.presence = ix.comlink.presence or {}

function ix.comlink:SetPresence(client, data)
	if (!IsValid(client)) then return end

	self.presence[client] = data
	netstream.Start(player.GetAll(), "ixComlinkPresence", client:EntIndex(), data)
end

function ix.comlink:ClearPresence(client)
	if (!IsValid(client) or self.presence[client] == nil) then return end

	self.presence[client] = nil
	netstream.Start(player.GetAll(), "ixComlinkPresence", client:EntIndex(), false)
end

function ix.comlink:PresenceContact(def)
	if (istable(def) and istable(def.contact)) then return def.contact end

	if (istable(def) and istable(def.nodes)) then
		local startNode = def.nodes[def.start]
		if (istable(startNode)) then
			return {name = startNode.speaker, model = startNode.speakerModel}
		end
	end

	return {}
end

function ix.comlink:UpdateScriptedPresence(session)
	if (!session or !session.ixComlinkPresence or !IsValid(session.initiator)) then return end

	local node = session:GetCurrentNode()
	self:SetPresence(session.initiator, {
		mode = "scripted",
		contact = session.ixComlinkContact,
		line = node and node.text or nil,
		speaker = node and node.speaker or nil
	})
end

hook.Add("DialogueNodeEntered", "ixComlinkPresence", function(session)
	if (istable(session) and session.ixComlinkPresence) then
		ix.comlink:UpdateScriptedPresence(session)
	end
end)

hook.Add("DialogueEnded", "ixComlinkPresence", function(session)
	if (istable(session) and session.ixComlinkPresence and IsValid(session.initiator)) then
		ix.comlink:ClearPresence(session.initiator)
	end
end)
