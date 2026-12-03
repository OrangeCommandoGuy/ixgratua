ix.nbSquad = ix.nbSquad or {}
ix.nbSquad.list = ix.nbSquad.list or {}
ix.nbSquad.nextId = ix.nbSquad.nextId or 0
ix.nbSquad.focusTime = ix.nbSquad.focusTime or 5

function ix.nbSquad.Create(maxSize)
	ix.nbSquad.nextId = ix.nbSquad.nextId + 1

	local sq = ix.meta.nbSquad:New(ix.nbSquad.nextId, maxSize)

	ix.nbSquad.list[sq.id] = sq

	return sq
end

function ix.nbSquad.Get(id)
	return ix.nbSquad.list[id]
end

function ix.nbSquad.Add(sq, bot)
	if (!sq) then return end

	return sq:AddMember(bot)
end

function ix.nbSquad.Remove(bot)
	local sq = bot and bot.nbSquad
	if (!sq) then return end

	sq:RemoveMember(bot)
end

function ix.nbSquad.Members(sq)
	if (!sq) then return {} end

	return sq:GetMembers()
end

function ix.nbSquad.SetFocus(sq, target)
	if (!sq) then return end

	sq:SetFocus(target)
end

function ix.nbSquad.GetFocus(sq)
	if (!sq) then return end

	return sq:GetFocus()
end
