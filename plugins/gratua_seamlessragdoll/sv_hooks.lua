local PLUGIN = PLUGIN

ix.ragdoll = ix.ragdoll or {}

function PLUGIN:OnCharacterFallover(client, entity, bFallenOver)
	if (!bFallenOver or !IsValid(client) or !IsValid(entity)) then
		return
	end

	local weaponClass = entity.ixActiveWeapon
	local character = client:GetCharacter()

	ix.ragdoll.BroadcastStart(client, entity)

	entity:CallOnRemove("ixSeamlessRagdollGetup", function()
		if (!IsValid(client)) then return end

		if (!client:Alive()) then
			ix.ragdoll.BroadcastGetup(client, 0)

			return
		end

		ix.ragdoll.BroadcastGetup(client, ix.config.Get("ragdollTransitionTime", 0.65))

		if (!weaponClass or entity.ixIgnoreDelete) then return end

		timer.Simple(0, function()
			if (!IsValid(client) or !client:Alive() or client.ixDownDisarmed) then return end
			if (client:GetCharacter() != character or client.ixRagdoll != entity) then return end
			if (!client:HasWeapon(weaponClass)) then return end

			client:SelectWeapon(weaponClass)
		end)
	end)
end

function PLUGIN:OnPlayerCorpseCreated(client, entity)
	if (IsValid(entity)) then
		entity:RemoveCallOnRemove("ixSeamlessRagdollGetup")
	end

	if (IsValid(client)) then
		ix.ragdoll.BroadcastGetup(client, 0)
	end
end
