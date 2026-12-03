ix.identity = ix.identity or {}

ix.identity.MIN_LENGTH = 4
ix.identity.MAX_LENGTH = 32
ix.identity.DATA_KEY = "rgnNames"

ix.char.RegisterVar("fakeName", {
	field = "fakeName",
	fieldType = ix.type.string,
	default = "",
	isLocal = true,
	bNoDisplay = true,
	OnValidate = function(self, value, data, client)
		return ""
	end
})

if (SERVER and ix.db and ix.db.AddToSchema) then
	ix.db.AddToSchema("ix_characters", "fakeName", ix.type.string)
end

function ix.identity.ValidateAlias(value)
	if (!isstring(value)) then
		return false, "invalid", "name"
	end

	value = string.Trim((value:gsub("\r\n", ""):gsub("\n", "")))

	if (value == "") then
		return ""
	end

	if (value:utf8len() < ix.identity.MIN_LENGTH) then
		return false, "nameMinLen", ix.identity.MIN_LENGTH
	end

	if (value:gsub("%s", ""):utf8len() > ix.identity.MAX_LENGTH) then
		return false, "nameMaxLen", ix.identity.MAX_LENGTH
	end

	return value:utf8sub(1, 70)
end

function ix.identity.GetKnownNames(character)
	local names = character:GetData(ix.identity.DATA_KEY)

	return istable(names) and names or {}
end

function ix.identity.GetKnownName(character, id)
	if (!character or !id) then return end

	local stored = ix.identity.GetKnownNames(character)[tostring(id)]
	if (isstring(stored) and stored != "") then
		return stored
	end
end

if (SERVER) then
	function ix.identity.RememberName(character, id, name)
		if (!character or !id) then return end

		local names = ix.identity.GetKnownNames(character)
		names[tostring(id)] = isstring(name) and name or ""
		character:SetData(ix.identity.DATA_KEY, names)
	end

	function Schema:CharacterRecognized(client, id, targets)
		if (!IsValid(client) or !id or !istable(targets)) then return end

		local character = client:GetCharacter()
		if (!character) then return end

		local alias = character.GetFakeName and character:GetFakeName() or ""

		for _, target in ipairs(targets) do
			if (IsValid(target) and target.GetCharacter) then
				local observer = target:GetCharacter()
				if (observer) then
					ix.identity.RememberName(observer, id, alias)
				end
			end
		end
	end
else
	function Schema:GetCharacterName(client, chatType)
		if (!IsValid(client) or client == LocalPlayer()) then return end

		local viewer = LocalPlayer():GetCharacter()
		local character = client.GetCharacter and client:GetCharacter()

		if (!viewer or !character or viewer == character) then return end
		if (!viewer:DoesRecognize(character)) then return end

		return ix.identity.GetKnownName(viewer, character:GetID())
	end
end
