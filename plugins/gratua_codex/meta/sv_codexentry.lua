local ENTRY = ix.meta.codexEntry

function ENTRY:UnlockFor(client)
	if (self:IsDraft() or !IsValid(client) or !client:IsPlayer()) then return false end

	local character = client:GetCharacter()
	if (!character) then return false end

	character:SetCodexOverrideSynced(self:GetID(), true)
	character:Save()

	return true
end

function ENTRY:UnlockInRadius(origin, radius)
	local count = 0

	for _, entity in ipairs(ents.FindInSphere(origin, radius)) do
		if (IsValid(entity) and entity:IsPlayer() and self:UnlockFor(entity)) then
			count = count + 1
		end
	end

	return count
end
