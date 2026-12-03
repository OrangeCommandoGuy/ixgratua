ix.meta = ix.meta or {}

local RECIPE = ix.meta.crewRecipe or {}
RECIPE.__index = RECIPE
ix.meta.crewRecipe = RECIPE

function RECIPE:GetFabricatorSeal()
	local fields = {
		string.format("%q:%q:%s", self.id or "", self.name or "", tostring(self.enabled)),
		string.format("%.17g:%.17g:%.17g", self.minLevel or 1, self.craftTime or 0, self.xpReward or 0)
	}

	for _, side in ipairs({"cost", "output"}) do
		fields[#fields + 1] = side
		for _, part in ipairs(ix.crew:GetFabricatorParts(self[side])) do
			fields[#fields + 1] = string.format("%q:%.17g", part.key, part.amount)
		end
	end

	return util.SHA256(table.concat(fields, "\n"))
end
