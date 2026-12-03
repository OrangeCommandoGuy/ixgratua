local CHARACTER = ix.meta.character

function CHARACTER:HasCrew(bReturnTbl)
	local crewID = self:GetCrew()
	local crew = ix.crew.list[crewID]

	if (!crew) then
		return false
	end

	return (bReturnTbl and crew) or crewID
end
