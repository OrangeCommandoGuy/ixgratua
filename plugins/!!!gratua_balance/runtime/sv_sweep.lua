local PLUGIN = PLUGIN

function PLUGIN:CountPlayers()
	local count = 0

	for _, client in ipairs(player.GetAll()) do
		if (client:GetCharacter()) then
			count = count + 1
		end
	end

	return count
end

function PLUGIN:OnlineMoney()
	local values, total, characters = {}, 0, 0

	for _, client in ipairs(player.GetAll()) do
		local character = client:GetCharacter()

		if (character) then
			local money = tonumber(character:GetMoney()) or 0

			values[#values + 1] = money
			total = total + money
			characters = characters + 1
		end
	end

	return values, total, characters
end

function PLUGIN:SampleBots(state)
	local bots = ix.nextbotManager and ix.nextbotManager.bots

	if (!bots) then
		return 0
	end

	local count = 0

	for bot in pairs(bots) do
		if (IsValid(bot) and bot.nbLabRunID == nil) then
			count = count + 1

			local entry = self:TouchKey(state.bots, self:BotKey(bot), ix.balance.MAX_BOT_KEYS)
			entry.n = (entry.n or 0) + 1
		end
	end

	return count
end

function PLUGIN:SampleCrews(state, minuteKey)
	local crews = {
		count = 0,
		active = 0,
		levels = {},
		toNext = {},
		depots = 0,
		deadCredits = {}
	}
	local stored, capacity = 0, 0

	for id, crew in pairs(ix.crew and ix.crew.list or {}) do
		crews.count = crews.count + 1

		local members = isfunction(crew.GetActiveMembers) and crew:GetActiveMembers() or {}

		if (#members > 0) then
			crews.active = crews.active + 1
			crews.levels[#crews.levels + 1] = tonumber(crew.level) or 1

			if (isfunction(crew.GetXPRequired)) then
				crews.toNext[#crews.toNext + 1] = math.max(0, (crew:GetXPRequired() or 0) - (tonumber(crew.xp) or 0))
			end
		end

		local depot = ix.crew.depotList and ix.crew.depotList[id]

		if (depot) then
			crews.depots = crews.depots + 1

			local previous = ix.balance.crewStock[id] or {}
			local current = {}

			for material, field in pairs(ix.balance.DEPOT_FIELDS) do
				local amount = tonumber(depot[material]) or 0

				current[material] = amount
				stored = stored + amount

				if (isfunction(depot.GetMaterialCapacity)) then
					capacity = capacity + (tonumber(depot:GetMaterialCapacity(material)) or 0)
				end

				local delta = amount - (previous[material] or amount)

				if (delta > 0) then
					self:AddCount(state, field, delta)
				end
			end

			ix.balance.crewStock[id] = current

			local credits = tonumber(depot.credits) or 0
			local tracked = ix.balance.crewCredits[id]

			if (!tracked or tracked.value != credits) then
				tracked = {value = credits, since = minuteKey}
				ix.balance.crewCredits[id] = tracked
			end

			if (credits > 0 and (minuteKey - tracked.since) >= ix.balance.DEAD_CREDIT_MINUTES) then
				crews.deadCredits[#crews.deadCredits + 1] = {
					key = tostring(crew.name or id),
					value = credits,
					n = minuteKey - tracked.since
				}
			end
		end
	end

	crews.depotFill = (capacity > 0) and math.Clamp(stored / capacity, 0, 1) or nil

	local traitPoints, characters = 0, 0

	for _, character in pairs(ix.char.loaded or {}) do
		if (IsValid(character:GetPlayer())) then
			characters = characters + 1

			if (isfunction(character.GetTraitPoints)) then
				traitPoints = traitPoints + (tonumber(character:GetTraitPoints()) or 0)
			end
		end
	end

	crews.traitPoints = traitPoints
	crews.characters = characters
	state.crews = crews

	return crews
end

function PLUGIN:BuildSample(state, minuteKey)
	local values, total, characters = self:OnlineMoney()
	local supply = state.supply

	supply.online = total
	supply.onlineCount = characters
	supply.gini = self:Gini(values)
	supply.median = self:Median(values)
	supply.p90 = self:Percentile(values, 0.9)
	supply.lorenz = self:LorenzCurve(values)

	local crews = self:SampleCrews(state, minuteKey)

	return {
		players = self:CountPlayers(),
		bots = self:SampleBots(state),
		supplyOnline = total,
		supplyTotal = supply.total or total,
		gini = supply.gini,
		median = supply.median or 0,
		depotFill = crews.depotFill or 0
	}
end

function PLUGIN:Beat()
	local state = ix.balance.state
	local now = math.floor(os.time() / 60)

	if (state.minute == 0) then
		state.minute = now

		return
	end

	if (now <= state.minute) then
		return
	end

	local started = SysTime()
	local closedKey = state.minute
	local sample = self:BuildSample(state, closedKey)
	local _, rolled = self:CloseBucket(state, closedKey, sample)

	if (now - closedKey > 1) then
		self:PushEvent(state, "gap", {at = os.time(), minutes = now - closedKey})
	end

	state.minute = now

	if (rolled) then
		self:SaveHour(rolled)
	end

	state.ops.closeMs = (SysTime() - started) * 1000
end

function PLUGIN:SweepSupply()
	local query = mysql:Select("ix_characters")
		query:Select("money")
		query:Where("schema", Schema.folder)
		query:Callback(function(result)
			local total, count, negatives = 0, 0, 0

			for _, row in ipairs(result or {}) do
				local money = tonumber(row.money) or 0

				total = total + money
				count = count + 1

				if (money < 0) then
					negatives = negatives + 1
				end
			end

			local supply = ix.balance.state.supply

			supply.total = total
			supply.count = count
			supply.negatives = negatives
			supply.at = os.time()
		end)
	query:Execute()
end

function PLUGIN:SweepItems()
	local query = mysql:Select("ix_items")
		query:Select("unique_id")
		query:Callback(function(result)
			local counts, total = {}, 0

			for _, row in ipairs(result or {}) do
				local id = tostring(row.unique_id or "")

				if (id != "") then
					counts[id] = (counts[id] or 0) + 1
					total = total + 1
				end
			end

			local rows = {}

			for id, count in pairs(counts) do
				rows[#rows + 1] = {key = id, n = count}
			end

			table.sort(rows, function(a, b)
				if (a.n == b.n) then
					return a.key < b.key
				end

				return a.n > b.n
			end)

			ix.balance.state.items = {
				rows = self:TrimRows(rows, ix.balance.MAX_ITEM_ROWS),
				total = total,
				at = os.time()
			}
		end)
	query:Execute()
end

function PLUGIN:SweepVendors()
	local vendors = {
		count = 0,
		zeroPriced = {},
		sellScaleHigh = {},
		infiniteMoney = {},
		sellGeBuy = {}
	}
	local prices = {}
	local buyMin, sellMax = {}, {}

	for entity in pairs(ix.vendor and ix.vendor.active or {}) do
		local vendor = IsValid(entity) and entity.ixVendor

		if (vendor) then
			vendors.count = vendors.count + 1

			local name = tostring(vendor:GetName() or "")
			local scale = tonumber(vendor.sellScale) or 0
			local bBuysAny = false

			if (scale > 1) then
				vendors.sellScaleHigh[#vendors.sellScaleHigh + 1] = {key = name, value = scale}
			end

			for uniqueID, entry in pairs(vendor:GetItems() or {}) do
				local mode = entry.mode

				if (mode == ix.vendor.MODE_BOTH or mode == ix.vendor.MODE_SELL) then
					local price = vendor:GetPrice(uniqueID, false)

					if (price <= 0) then
						vendors.zeroPriced[#vendors.zeroPriced + 1] = {key = name..": "..uniqueID}
					else
						prices[#prices + 1] = price
						buyMin[uniqueID] = math.min(buyMin[uniqueID] or price, price)
					end
				end

				if (mode == ix.vendor.MODE_BOTH or mode == ix.vendor.MODE_BUY) then
					bBuysAny = true

					local sell = vendor:GetPrice(uniqueID, true)

					if (sell > 0) then
						sellMax[uniqueID] = math.max(sellMax[uniqueID] or 0, sell)
					end
				end
			end

			if (vendor.money == nil and bBuysAny) then
				vendors.infiniteMoney[#vendors.infiniteMoney + 1] = {key = name}
			end
		end
	end

	for uniqueID, sell in pairs(sellMax) do
		local buy = buyMin[uniqueID]

		if (buy and sell >= buy) then
			vendors.sellGeBuy[#vendors.sellGeBuy + 1] = {key = uniqueID, sell = sell, buy = buy}
		end
	end

	for _, list in pairs({vendors.zeroPriced, vendors.sellScaleHigh, vendors.infiniteMoney, vendors.sellGeBuy}) do
		table.sort(list, function(a, b) return a.key < b.key end)
	end

	vendors.priceCount = #prices
	vendors.medianPrice = self:Median(prices)
	ix.balance.state.vendors = vendors
end

function PLUGIN:MeanParty()
	local values = self:RingList(ix.balance.state.res.partySize, nil, true)

	if (#values == 0) then
		return 1
	end

	local sum = 0

	for _, value in ipairs(values) do
		sum = sum + value
	end

	return sum / #values
end

function PLUGIN:QuestMoney(def)
	local total = tonumber(istable(def.rewards) and def.rewards.money) or 0

	for _, node in pairs(istable(def.nodes) and def.nodes or {}) do
		if (istable(node) and istable(node.rewards)) then
			total = total + (tonumber(node.rewards.money) or 0)
		end
	end

	return total
end

function PLUGIN:SweepQuests()
	local quests = {count = 0, partyMint = {}}
	local bSplit = ix.config.Get("economyQuestSplitParty", false) == true
	local party = self:MeanParty()

	for questID, def in pairs(ix.quest and ix.quest.definitions or {}) do
		quests.count = quests.count + 1

		if (!bSplit and istable(def) and def.bCrewQuest) then
			local money = self:QuestMoney(def)

			if (money > 0) then
				quests.partyMint[#quests.partyMint + 1] = {
					key = tostring(questID),
					money = money,
					party = party,
					minted = money * party
				}
			end
		end
	end

	table.sort(quests.partyMint, function(a, b)
		if (a.minted == b.minted) then
			return a.key < b.key
		end

		return a.minted > b.minted
	end)

	ix.balance.state.quests = quests
end

function PLUGIN:SweepWeapons()
	local rows, count = {}, 0
	local prefix = ix.balance.GC_WEAPON_PREFIX

	for _, swep in ipairs(weapons.GetList()) do
		local class = tostring(swep.ClassName or "")

		if (class:sub(1, #prefix) == prefix and class != "gc_base" and class != "gc_melee_base") then
			count = count + 1

			local primary = istable(swep.Primary) and swep.Primary or {}

			if (primary.Damage == ix.balance.TEMPLATE_DAMAGE and primary.RPM == ix.balance.TEMPLATE_RPM) then
				rows[#rows + 1] = {key = class, damage = primary.Damage, rpm = primary.RPM}
			end
		end
	end

	table.sort(rows, function(a, b) return a.key < b.key end)

	ix.balance.state.untunedWeapons = rows
	ix.balance.state.weaponCount = count
end

function PLUGIN:RunSweep()
	local started = SysTime()

	self:SweepVendors()
	self:SweepQuests()

	if (ix.db and mysql) then
		self:SweepSupply()
		self:SweepItems()
	end

	ix.balance.state.ops.sweepMs = (SysTime() - started) * 1000
end

timer.Create("ixBalanceBeat", ix.balance.BEAT_INTERVAL, 0, function()
	PLUGIN:Beat()
end)

timer.Create("ixBalanceSweep", ix.balance.SWEEP_INTERVAL, 0, function()
	PLUGIN:RunSweep()
end)
