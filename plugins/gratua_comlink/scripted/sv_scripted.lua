ix.comlink = ix.comlink or {}

local function CharOf(client)
	return IsValid(client) and client:GetCharacter() or nil
end

function ix.comlink:DescribeContact(contact)
	return {
		name = contact.name,
		role = contact.role or "",
		aur = contact.aur or "",
		model = contact.model,
		sequence = contact.sequence,
		fov = contact.fov,
		camDist = contact.camDist,
		freq = contact.freq or "",
		channel = contact.channel or ""
	}
end

function ix.comlink:SendContactList(viewer)
	local character = CharOf(viewer)
	if (!character) then return end

	local npc = {}
	for _, contact in ipairs(self:GetContacts()) do
		if (contact.dialogue and self:IsContactUnlocked(character, contact)) then
			npc[#npc + 1] = {
				uniqueID = contact.uniqueID,
				name = contact.name,
				role = contact.role or "",
				aur = contact.aur or "",
				freq = contact.freq or "",
				channel = contact.channel or ""
			}
		end
	end

	local players = {}
	for _, client in player.Iterator() do
		if (client == viewer or !IsValid(client)) then continue end
		if (!self:HasCharOrBot(client)) then continue end
		if (self:IsBusy(client)) then continue end

		local desc = self:DescribePlayer(client)
		desc.entIndex = client:EntIndex()
		players[#players + 1] = desc
	end

	netstream.Start(viewer, "ixComlinkContacts", {npc = npc, players = players})
end

function ix.comlink:StartScripted(client, defID, data)
	if (!IsValid(client) or !isstring(defID)) then return false end

	if (self:IsBusy(client)) then
		client:NotifyLocalized("comlinkBusySelf")
		return false
	end

	if (!ix.dialogues or !ix.dialogues.Has or !ix.dialogues:Has(defID)) then return false end

	local session = ix.dialogues:Start(defID, nil, client, data)
	if (isstring(session)) then return false end

	local def = ix.dialogues:Get(defID)
	if (istable(session) and ix.dialogues:IsGroupDefinition(def)) then
		session.ixComlinkPresence = true
		session.ixComlinkContact = self:PresenceContact(def)
		self:UpdateScriptedPresence(session)
	end

	return true
end

function ix.comlink:StartContact(client, contactID)
	local contact = self:GetContact(contactID)
	if (!contact or !contact.dialogue) then return false end

	if (!self:IsContactUnlocked(CharOf(client), contact)) then
		client:NotifyLocalized("comlinkNoContact")
		return false
	end

	return self:StartScripted(client, contact.dialogue)
end

netstream.Hook("ixComlinkRequestContacts", function(client)
	ix.comlink:SendContactList(client)
end)

netstream.Hook("ixComlinkPlaceContact", function(client, contactID)
	if (!isstring(contactID)) then return end
	ix.comlink:StartContact(client, contactID)
end)
