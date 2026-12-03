ix.armortypes = ix.armortypes or {}
ix.armortypes.list = ix.armortypes.list or {}

function ix.armortypes:Register(id, tbl)
	if (!tbl.name or !tbl.chanceToBreakThrough) then return end
	ix.armortypes.list[id] = tbl
end

function ix.armortypes:Get(id)
	if (ix.armortypes.list[id]) then
		return ix.armortypes.list[id]
	end
end

ix.armortypes:Register("beskar", {
	name = "armorBeskarFreeAlloy",
	stun = {
		threshold = 75,
		chance = 40
	},
	fallover = {
		threshold = 150,
		chance = 40
	},
	chanceToBreakThrough = 2
})
