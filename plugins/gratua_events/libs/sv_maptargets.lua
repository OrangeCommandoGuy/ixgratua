ix.event = ix.event or {}

function ix.event.FindTargets(target)
	if (target == nil or target == "") then return {} end

	local mapID
	if (isnumber(target)) then
		mapID = target
	elseif (isstring(target) and string.sub(target, 1, 1) == "#") then
		mapID = tonumber(string.sub(target, 2))
	elseif (isstring(target) and string.match(target, "^%d+$")) then
		mapID = tonumber(target)
	end

	if (mapID) then
		local ent = ents.GetMapCreatedEntity(mapID)
		return IsValid(ent) and {ent} or {}
	end

	return ents.FindByName(tostring(target))
end
