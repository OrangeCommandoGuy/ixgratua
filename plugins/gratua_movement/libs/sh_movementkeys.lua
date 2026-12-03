ix.movement = ix.movement or {}

local KEYS = {
	{option = "movementDodgeKey", accessor = "DodgeKey", default = KEY_Z},
	{option = "movementGrappleKey", accessor = "GrappleKey", default = KEY_J}
}

for _, entry in ipairs(KEYS) do
	ix.option.Add(entry.option, ix.type.number, entry.default, {
		category = "movement",
		min = 0,
		max = 200
	})

	local stored = ix.option.stored[entry.option]

	if (stored) then
		stored.bKeybind = true
	end
end

for _, entry in ipairs(KEYS) do
	local option, default = entry.option, entry.default

	ix.movement[entry.accessor] = function()
		if (!CLIENT) then return default end

		return ix.option.Get(option, default)
	end
end
