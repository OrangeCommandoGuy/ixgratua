local PLUGIN = PLUGIN

ix.hud.DrawDeath = function() end

function ix.medical.GetInjuredText(client)
	local character = client:GetCharacter()

	if (!character) then
		return
	end

	local key, fraction = ix.medical.GetInjuredKey(client:Alive(), client:Health(), client:GetMaxHealth(),
		character:GetHealing(), character:GetBleedout())

	if (!key) then
		return
	end

	return L(key), ix.medical.GetInjuredColor(fraction)
end

function PLUGIN:GetInjuredText(client)
	return ix.medical.GetInjuredText(client)
end

local function RemoveScreens()
	if (IsValid(ix.medical.bleedoutPanel)) then
		ix.medical.bleedoutPanel:Remove()
	end

	if (IsValid(ix.medical.deathPanel)) then
		ix.medical.deathPanel:Remove()
	end
end

netstream.Hook("ixMedicalHealing", function(id, healing)
	local character = ix.char.loaded[id]

	if (character) then
		character.vars.healing = healing or nil
	end
end)

netstream.Hook("ixMedicalBleedout", function(time)
	RemoveScreens()

	if (!time or time <= 0) then
		return
	end

	ix.medical.bleedoutPanel = vgui.Create("ixMedicalBleedoutScreen")
	ix.medical.bleedoutPanel:SetTime(time)
end)

netstream.Hook("ixMedicalDeath", function()
	RemoveScreens()

	ix.medical.deathPanel = vgui.Create("ixMedicalDeathScreen")
end)

gameevent.Listen("player_spawn")

hook.Add("player_spawn", "ixMedicalRespawn", function(data)
	local client = LocalPlayer()

	if (!IsValid(client) or client:UserID() != data.userid) then
		return
	end

	RemoveScreens()

	ix.medical.vitalsState = ix.medical.NewVitalsState()
end)
