CAMI.RegisterPrivilege({
	Name = "Helix - Character Creation Bypass",
	MinAccess = "admin"
})

ix.config.Add("CharCreationDisabled", false, "Whether or not char creation is enabled.", nil, {
	category = "Characters"
})

ix.char.RegisterVar("background", {
	field = "background",
	fieldType = ix.type.string,
	default = "",
	isLocal = true,
	bNoDisplay = true
})

ix.char.RegisterVar("age", {
	field = "age",
	fieldType = ix.type.string,
	default = "НЕТ",
	bNoDisplay = true
})

ix.char.RegisterVar("height", {
	field = "height",
	fieldType = ix.type.string,
	default = "НЕТ",
	bNoDisplay = true
})

ix.char.RegisterVar("eyeColor", {
	field = "eyeColor",
	fieldType = ix.type.string,
	default = "НЕТ",
	bNoDisplay = true
})

ix.char.RegisterVar("hairColor", {
	field = "hairColor",
	fieldType = ix.type.string,
	default = "НЕТ",
	bNoDisplay = true
})

if (SERVER and ix.db and ix.db.AddToSchema) then
	ix.db.AddToSchema("ix_characters", "background", ix.type.string)
	ix.db.AddToSchema("ix_characters", "age", ix.type.string)
	ix.db.AddToSchema("ix_characters", "height", ix.type.string)
	ix.db.AddToSchema("ix_characters", "eyeColor", ix.type.string)
	ix.db.AddToSchema("ix_characters", "hairColor", ix.type.string)
end

function Schema:AdjustCreationPayload(client, payload, newPayload)
	local GEN = Schema.genetics

	if (newPayload.data.background) then
		newPayload.background = newPayload.data.background
		newPayload.data.background = nil
	end

	if (newPayload.data.age) then
		newPayload.age = tostring(GEN.ClampRange("age", newPayload.data.age) or GEN.NONE)
		newPayload.data.age = nil
	end

	if (newPayload.data.height) then
		newPayload.height = tostring(GEN.ClampRange("height", newPayload.data.height) or GEN.NONE)
		newPayload.data.height = nil
	end

	if (newPayload.data["eye color"]) then
		local def = GEN.Resolve(GEN.eyeColors, newPayload.data["eye color"])

		newPayload.eyeColor = def and def.key or GEN.NONE
		newPayload.data["eye color"] = nil
	end

	if (newPayload.data["hair color"]) then
		local def = GEN.Resolve(GEN.hairColors, newPayload.data["hair color"])

		newPayload.hairColor = def and def.key or GEN.NONE
		newPayload.data["hair color"] = nil
	end
end

if (SERVER) then
	function Schema:CanPlayerCreateCharacter(client)
		if (ix.config.Get("CharCreationDisabled") and !CAMI.PlayerHasAccess(client, "Helix - Character Creation Bypass")) then
			return false
		end
	end
else
	local genDescColor = Color(255, 255, 255)

	function Schema:PopulateCharacterInfo(client, character, tooltip)
		if (!character) then return end

		local faction = ix.faction.Get(client:Team())

		local accent = faction.color or genDescColor
		tooltip.accentColor = accent

		if (faction.noGenDesc) then return end

		local parts = Schema.genetics.Describe(character, faction, client:GetNetVar("ixMaskEquipped"))

		if (#parts > 0) then
			local genDesc = tooltip:AddRow("geneticDesc")
			genDesc:SetBackgroundColor(accent)
			genDesc:SetText(string.utf8upper(table.concat(parts, " · ")))
			genDesc:SizeToContents()
		end
	end
end
