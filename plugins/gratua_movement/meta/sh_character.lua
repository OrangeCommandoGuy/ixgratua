local CHARACTER = ix.meta.character

function CHARACTER:GetMaxStamina()
	local client = self.GetPlayer and self:GetPlayer()

	if (!IsValid(client)) then
		return ix.config.Get(ix.stamina.CONFIG_MAX, 100)
	end

	return ix.stamina.GetMax(client)
end

function CHARACTER:GetStamina()
	local client = self.GetPlayer and self:GetPlayer()

	return IsValid(client) and ix.stamina.Get(client) or 0
end
