ix.progression = ix.progression or {}

local TIER_GAP = 280
local ROW_GAP = 200
local MARGIN = 160

ix.char.RegisterVar("traitPoints", {
	default = 0,
	field = "traitPoints",
	fieldType = ix.type.number,
	isLocal = true,
	bNoDisplay = true,
	OnValidate = function(self, value, data, client)
		return 0
	end
})

if (SERVER and ix.db and ix.db.AddToSchema) then
	ix.db.AddToSchema("ix_characters", "traitPoints", ix.type.number)
end

local function SortedKeys(tbl)
	local keys = {}

	for key in pairs(tbl) do
		keys[#keys + 1] = key
	end

	table.sort(keys)

	return keys
end

function ix.progression.Tiers(classID)
	local pool = ix.trait.GetByCategory(classID)
	local tiers, resolving = {}, {}

	local function TierOf(traitID)
		if (tiers[traitID]) then return tiers[traitID] end
		if (resolving[traitID]) then return 0 end

		local trait = pool[traitID]

		if (!trait) then return 0 end

		resolving[traitID] = true

		local depth = 0

		for _, requiredID in ipairs(trait.requirements.traits or {}) do
			if (pool[requiredID]) then
				depth = math.max(depth, TierOf(requiredID) + 1)
			end
		end

		resolving[traitID] = nil
		tiers[traitID] = depth

		return depth
	end

	for _, traitID in ipairs(SortedKeys(pool)) do
		TierOf(traitID)
	end

	return tiers, pool
end

function ix.progression.CanSpend(character, traitID)
	local pool = ix.trait.GetByCategory(character:GetCharClass())

	if (!pool[traitID]) then
		return false, "progNotInTree"
	end

	if ((character:GetTraitPoints() or 0) < 1) then
		return false, "progNoPoints"
	end

	return ix.trait.CanGrant(character, traitID)
end

function ix.progression.BuildTree(classID, character)
	local tiers, pool = ix.progression.Tiers(classID)
	local byTier, maxTier = {}, 0

	for _, traitID in ipairs(SortedKeys(pool)) do
		local tier = tiers[traitID]

		byTier[tier] = byTier[tier] or {}
		byTier[tier][#byTier[tier] + 1] = traitID
		maxTier = math.max(maxTier, tier)
	end

	local widest = 1

	for tier = 0, maxTier do
		widest = math.max(widest, #(byTier[tier] or {}))
	end

	local nodes, links = {}, {}
	local owned = character and character:GetTraits() or {}
	local viewH = MARGIN * 2 + (widest - 1) * ROW_GAP

	for tier = 0, maxTier do
		local column = byTier[tier] or {}
		local span = (#column - 1) * ROW_GAP

		for index, traitID in ipairs(column) do
			local trait = pool[traitID]
			local state = "locked"

			if (owned[traitID]) then
				state = "owned"
			elseif (character and ix.trait.CanGrant(character, traitID)) then
				state = "avail"
			end

			nodes[#nodes + 1] = {
				id = traitID,
				nameKey = trait.nameKey,
				name = trait.name,
				descKey = trait.descriptionKey,
				desc = trait.description,
				glyph = traitID:sub(1, 1):upper(),
				tier = tier,
				state = state,
				src = owned[traitID] and owned[traitID].src or nil,
				x = MARGIN + tier * TIER_GAP,
				y = viewH * 0.5 - span * 0.5 + (index - 1) * ROW_GAP
			}

			for _, requiredID in ipairs(trait.requirements.traits or {}) do
				if (pool[requiredID]) then
					links[#links + 1] = {from = requiredID, to = traitID}
				end
			end
		end
	end

	return {
		nodes = nodes,
		links = links,
		viewW = MARGIN * 2 + maxTier * TIER_GAP,
		viewH = viewH
	}
end

ix.command.Add("TraitPointGive", {
	description = "@cmdTraitPointGive",
	adminOnly = true,
	arguments = {ix.type.player, ix.type.number},
	OnRun = function(self, client, target, amount)
		local character = target:GetCharacter()

		if (!character) then
			return "@progNoCharacter"
		end

		amount = math.Clamp(math.Round(amount), -100, 100)

		local total = math.max(0, (character:GetTraitPoints() or 0) + amount)

		character:SetTraitPoints(total)
		ix.log.Add(client, "progressionAward", target:Name(), amount)
		ix.progression.Sync(target)

		target:NotifyLocalized("progPointsAwarded", amount)

		return "@progPointsGiven", amount, target:Name()
	end
})
