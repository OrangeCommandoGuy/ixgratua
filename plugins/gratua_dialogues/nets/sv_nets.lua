netstream.Hook("ixDialogueChoose", function(client, uid, index)
	local session = ix.dialogues.active[uid]
	if (!session) then return end

	index = tonumber(index)
	if (!index) then return end

	if (index == 0) then
		session:MarkReady(client)

		return
	end

	session:SubmitVote(client, index)
end)

netstream.Hook("ixDialogueReady", function(client, uid)
	local session = ix.dialogues.active[uid]
	if (!session) then return end

	session:MarkReady(client)
end)

netstream.Hook("ixDialogueSkip", function(client, uid, nodeID)
	local session = ix.dialogues.active[uid]
	if (!session) then return end

	session:SkipLine(client, nodeID)
end)

netstream.Hook("ixDialogueRoll", function(client, uid, assists)
	local session = ix.dialogues.active[uid]
	if (!session) then return end

	session:SubmitRoll(client, istable(assists) and assists or {})
end)

netstream.Hook("ixDialogueCancelCheck", function(client, uid)
	local session = ix.dialogues.active[uid]
	if (!session) then return end

	session:CancelCheck(client)
end)

netstream.Hook("ixDialogueFloor", function(client, uid, targetSteamID)
	local session = ix.dialogues.active[uid]
	if (!session) then return end

	targetSteamID = tostring(targetSteamID)

	local target

	for _, c in ipairs(session:GetParticipants()) do
		if (IsValid(c) and c:SteamID64() == targetSteamID) then
			target = c
			break
		end
	end

	if (IsValid(target)) then
		session:TransferFloor(client, target)
	end
end)
