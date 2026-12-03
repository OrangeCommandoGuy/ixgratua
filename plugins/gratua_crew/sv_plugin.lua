local PLUGIN = PLUGIN

function PLUGIN:DatabaseConnected()
	local dQuery = mysql:Create("ix_crew_depots")
	dQuery:Create("id", "VARCHAR(255) NOT NULL")
	dQuery:Create("credits", "INT NOT NULL")
	dQuery:Create("materials", "INT NOT NULL")
	dQuery:Create("rawMaterials", "INT NOT NULL")
	dQuery:Create("hqMaterials", "INT NOT NULL")
	dQuery:Create("items", "LONGTEXT")
	dQuery:PrimaryKey("id")
	dQuery:Callback(function()
		local query = mysql:Create("ix_crews")
		query:Create("id", "VARCHAR(255) NOT NULL")
		query:Create("level", "INT NOT NULL")
		query:Create("xp", "INT NOT NULL")
		query:Create("activeQuest", "TEXT")
		query:Create("members", "LONGTEXT")
		query:Create("finishedQuests", "LONGTEXT")
		query:PrimaryKey("id")
		query:Callback(function()
			local rQuery = mysql:Create("ix_crew_recipes")
			rQuery:Create("id", "VARCHAR(255) NOT NULL")
			rQuery:Create("name", "TEXT")
			rQuery:Create("description", "TEXT")
			rQuery:Create("category", "VARCHAR(255)")
			rQuery:Create("minLevel", "INT")
			rQuery:Create("craftTime", "INT")
			rQuery:Create("xpReward", "INT")
			rQuery:Create("sortOrder", "INT")
			rQuery:Create("enabled", "INT")
			rQuery:Create("cost", "LONGTEXT")
			rQuery:Create("output", "LONGTEXT")
			rQuery:PrimaryKey("id")
			rQuery:Callback(function()
				local sQuery = mysql:Create("ix_crew_settings")
				sQuery:Create("id", "VARCHAR(255) NOT NULL")
				sQuery:Create("name", "TEXT")
				sQuery:Create("ranks", "LONGTEXT")
				sQuery:PrimaryKey("id")
				sQuery:Callback(function()
					ix.crew:CreateMOBInventoryTable(function()
						ix.crew:CreateDepotInventoryTable(function()
							ix.crew:MigrateStructureSchema(function()
								ix.crew:LoadQuery()
								ix.crew:LoadRecipes()
								end)
						end)
					end)
				end)
				sQuery:Execute()
			end)
			rQuery:Execute()
		end)
		query:Execute()
	end)
	dQuery:Execute()
end

function PLUGIN:PreCharacterDeleted(client, character)
	if (!character or !isfunction(character.HasCrew)) then
		return
	end

	local crew = character:HasCrew(true)
	if (!crew) then
		return
	end

	crew:RemoveMember(character, client)
	ix.crew:CleanupIfEmpty(crew)
end

function PLUGIN:PlayerLoadedCharacter(client, character)
	client:CloseMOBInventory()
	ix.crew:EnsureMembership(character, client)

	ix.crew:InitialSyncCrew(client)

	ix.crew:BackfillMemberQuest(character)
end

function PLUGIN:PlayerDisconnected(client)
	client:CloseMOBInventory()
end

function PLUGIN:PlayerDeath(client)
	client:CloseMOBInventory()
end

function PLUGIN:CharacterVarChanged(character, key)
	if (key == "crew") then
		local client = character:GetPlayer()

		if (IsValid(client)) then
			client:CloseMOBInventory()
		end
	end
end

function PLUGIN:OnQuestsLoaded()
	for _, client in player.Iterator() do
		if (IsValid(client) and isfunction(client.GetCharacter)) then
			ix.crew:BackfillMemberQuest(client:GetCharacter())
		end
	end
end

function PLUGIN:ReleaseCrewQuest(character, questID)
	local crew = character and isfunction(character.HasCrew) and character:HasCrew(true)
	if (crew and isfunction(crew.ClearActiveQuest)) then
		crew:ClearActiveQuest(questID)
	end
end

function PLUGIN:OnQuestCompleted(character, questID)
	self:ReleaseCrewQuest(character, questID)
end

function PLUGIN:OnQuestFailed(character, questID)
	self:ReleaseCrewQuest(character, questID)
end

function PLUGIN:OnQuestAbandoned(character, questID)
	local def = ix.quest:Get(questID)
	local crew = def and def.bCrewQuest and isfunction(character.HasCrew) and character:HasCrew(true)

	if (crew) then
		crew:ReleaseInactiveQuest(questID)
	end
end

function PLUGIN:VerifyCart(cart, crew)
	local depot = crew:GetDepot()
	if (!depot) then return false, "recipeNoDepot" end

	return depot:ValidateDeliveryCart(cart)
end

function PLUGIN:GetMultitoolMinigame(client, target, weapon)
	if (!IsValid(target) or !target.resourceType or !isfunction(target.BuildSalvageGame)) then
		return
	end

	return target:BuildSalvageGame()
end

netstream.Hook("ixCrewItemRequest", function(client, cart)
	if (!IsValid(client) or !client:IsPlayer() or !client:Alive()) then return end
	if ((client.ixDepotDeliveryAt or 0) > CurTime()) then return end

	client.ixDepotDeliveryAt = CurTime() + 1
	local crew = client:HasCrew(true)
	if (!crew) then
		return client:NotifyLocalized("crewNotInCrew")
	end

	if (isfunction(crew.MemberHasPermission) and !crew:MemberHasPermission(client:GetCharacter():GetID(), "manageItems")) then
		return client:NotifyLocalized("crewNoPermission")
	end

	local bSuccess, message = PLUGIN:VerifyCart(cart, crew)

	if (message) then
		client:NotifyLocalized(message)
	end

	if (!bSuccess) then return end

	ix.crew:CallDropPod(client, crew:GetDepot(), client:GetEyeTrace().HitPos, -client:GetAngles(), cart)
end)
