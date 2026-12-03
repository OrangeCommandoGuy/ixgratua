ix.comlink = ix.comlink or {}
ix.comlink.contacts = ix.comlink.contacts or {}
ix.comlink.callList = ix.comlink.callList or {}

ix.comlink.RING_TIME = 30
ix.comlink.BOT_ANSWER_DELAY = 1.2
ix.comlink.MESSAGE_MAX = 220
ix.comlink.LOCAL_POS = Vector(0, 15, 35)
ix.comlink.LOCAL_ANGLES = Angle(0, -110, 90)

ix.comlink.sounds = {
	open = "everfall/republiccommando/int_gen_sniprchargd_01.wav",
	charged = "everfall/republiccommando/int_gen_hudhlthchrgng_02.wav",
	ring = "everfall/republiccommando/int_gen_sniprchargd_01.wav",
	accept = "hfg/player/talk.mp3",
	message = "buttons/blip1.wav",
	close = "everfall/republiccommando/int_gen_snipchrging_01.wav",
	deny = "everfall/republiccommando/int_gen_snipchrging_01.wav",
	type = "gratua/bank/katanazero/sound_npc_dialogue_generic_01.wav"
}

function ix.comlink:RegisterContact(uniqueID, data)
	if (!isstring(uniqueID) or uniqueID == "") then
		ErrorNoHalt("[IX: Comlink] Attempted to register a contact with an invalid ID.\n")
		return
	end

	if (!istable(data)) then
		ErrorNoHalt("[IX: Comlink] Attempted to register contact \""..uniqueID.."\" with invalid data.\n")
		return
	end

	data.uniqueID = uniqueID
	data.name = data.name or uniqueID
	data.order = data.order or 0

	self.contacts[uniqueID] = data

	return data
end

function ix.comlink:GetContact(uniqueID)
	return self.contacts[uniqueID]
end

function ix.comlink:GetContacts()
	local out = {}

	for _, contact in pairs(self.contacts) do
		out[#out + 1] = contact
	end

	table.sort(out, function(a, b)
		if (a.order != b.order) then return a.order < b.order end
		return a.name < b.name
	end)

	return out
end

function ix.comlink:IsContactUnlocked(character, contact)
	if (!istable(contact)) then return false end
	if (!contact.grantFlag or contact.grantFlag == "") then return true end
	if (!character or !isfunction(character.GetDialogueFlag)) then return false end

	return character:GetDialogueFlag(contact.grantFlag) and true or false
end

function ix.comlink:RegisterCall(uniqueID, name, model, lines)
	self.callList[uniqueID] = {
		name = name,
		model = model,
		lines = lines
	}
end

function ix.comlink:GetCall(uniqueID)
	return self.callList[uniqueID]
end

function ix.comlink:RegisterExamples()
	if (self.examplesLoaded) then return end
	self.examplesLoaded = true

	self:RegisterCall("test", L("comlinkSpotter"), "models/breen.mdl", {
		{text = L("comlinkChannelOpenListenCarefully"), soundPath = ""},
		{text = L("comlinkTheJobIsDoneCome"), soundPath = ""}
	})
end
