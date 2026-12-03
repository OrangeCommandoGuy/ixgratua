function ix.charstat.ApplyPassives(client)
	if (!IsValid(client)) then return end

	local character = client:GetCharacter()
	if (!character) then return end

	ix.charstat.Invalidate(character)

	if (ix.pcs and ix.pcs.active and ix.pcs.active[client]) then return end

	local maxHealth = math.Round(character:GetStat("maxHealth"))

	if (client:GetMaxHealth() != maxHealth) then
		client:SetMaxHealth(maxHealth)

		if (client:Health() > maxHealth) then
			client:SetHealth(maxHealth)
		end
	end

	local moveSpeed = character:GetStat("moveSpeed")
	client:SetWalkSpeed(math.Round(ix.config.Get("walkSpeed", 130) * moveSpeed))
	client:SetRunSpeed(math.Round(ix.config.Get("runSpeed", 235) * moveSpeed))
end
