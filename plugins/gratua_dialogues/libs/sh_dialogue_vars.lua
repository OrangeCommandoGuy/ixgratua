ix.char.RegisterVar("dialogueFlags", {
	field = "dialogue_flags",
	fieldType = ix.type.text,
	default = {},
	bNoDisplay = true,
	isLocal = true
})

local CHARACTER = ix.meta.character

function CHARACTER:GetDialogueFlag(key)
	local flags = self:GetDialogueFlags()

	return istable(flags) and flags[key] or nil
end

function CHARACTER:SetDialogueFlag(key, value)
	if (value == nil) then
		value = true
	end

	local flags = table.Copy(self:GetDialogueFlags() or {})
	flags[key] = value
	self:SetDialogueFlags(flags)
end
