ix.movement = ix.movement or {}

function ix.movement.VarCount()
	local ordered = ix.movement and ix.movement.ordered or {}
	local count = 0

	for i = 1, #ordered do
		local vars = ordered[i].predictedVars

		if (vars) then
			count = count + #vars
		end
	end

	return count
end

function ix.movement.RefreshVars(client)
	if (!IsValid(client) or !client:IsPlayer()) then return end
	if (client.ixMoveVars == ix.movement.VarCount()) then return end

	client:InstallDataTable()
	client:SetupDataTables()
end

function ix.movement.RefreshAllVars()
	for _, client in ipairs(player.GetAll()) do
		ix.movement.RefreshVars(client)
	end
end
