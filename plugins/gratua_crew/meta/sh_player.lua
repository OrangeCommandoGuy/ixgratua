local client = FindMetaTable("Player")

function client:HasCrew(bReturnTbl)
	local character = self:GetCharacter()

	if (!character) then
		return false
	end

	return character:HasCrew(bReturnTbl)
end
