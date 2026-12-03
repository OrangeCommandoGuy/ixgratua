ix.crew = ix.crew or {}

local EMPTY = {}

local function BuildPile(stack, partsByWire, limit)
	local visible = {}
	local remaining = limit

	for index = #stack, 1, -1 do
		local layer = stack[index]
		local part = partsByWire[layer.key]
		if (!part) then continue end

		local count = math.min(remaining, layer.count)
		for _ = 1, count do
			visible[remaining] = part
			remaining = remaining - 1
		end

		if (remaining == 0) then break end
	end

	local pile = {}

	for index = remaining + 1, limit do
		pile[#pile + 1] = visible[index]
	end

	return pile
end

function ix.crew.BuildFabricatorPiles(slots, partsByWire, outputs)
	local piles = {}

	if (outputs) then
		for slot, part in ipairs(outputs) do
			piles[slot] = {part}
		end

		return piles
	end

	for slot, stack in ipairs(slots or EMPTY) do
		piles[slot] = BuildPile(stack, partsByWire, ix.crew.FABRICATOR_VISIBLE_LAYERS)
	end

	return piles
end

function ix.crew.GetFabricatorQuickDropSlot(counts)
	local slot, count = 1, math.huge

	for index = 1, ix.crew.FABRICATOR_SLOTS do
		local portions = counts[index] or 0
		if (portions < count) then
			slot, count = index, portions
		end
	end

	return slot
end

function ix.crew.ResolveFabricatorPartDrop(source, code, fromSlot, dropSlot, inTray, sameTarget)
	if (source == "supply") then
		if (code == MOUSE_LEFT and (dropSlot or sameTarget)) then return "add", dropSlot end
		return
	end

	if (code == MOUSE_RIGHT and sameTarget) then return "remove", fromSlot end
	if (code != MOUSE_LEFT) then return end
	if (inTray) then return "remove", fromSlot end
	if (dropSlot and dropSlot != fromSlot) then return "move", fromSlot, dropSlot end
end
