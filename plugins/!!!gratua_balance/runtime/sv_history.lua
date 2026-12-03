local PLUGIN = PLUGIN
local BAL = ix.balance

function PLUGIN:HistoryDays()
	return math.max(0, tonumber(ix.config.Get("balanceHistoryDays", 14)) or 0)
end

function PLUGIN:HistoryCutoff(now)
	return math.floor((now or os.time()) / 3600) - self:HistoryDays() * 24
end

function PLUGIN:PruneHistory()
	local cutoff = self:HistoryCutoff()

	for hour in pairs(BAL.dbHours) do
		if (hour < cutoff) then
			BAL.dbHours[hour] = nil

			local query = mysql:Delete(BAL.HISTORY_TABLE)
				query:Where("hour", hour)
			query:Execute()
		end
	end
end

function PLUGIN:SaveHour(row)
	if (self:HistoryDays() <= 0) then
		return
	end

	local hour = math.floor(tonumber(row and row.h) or 0)

	if (hour <= 0) then
		return
	end

	local json = util.TableToJSON({v = row.v or {}, top = row.top or {}})

	if (BAL.dbHours[hour]) then
		local query = mysql:Update(BAL.HISTORY_TABLE)
			query:Update("map", game.GetMap())
			query:Update("data", json)
			query:Where("hour", hour)
		query:Execute()
	else
		BAL.dbHours[hour] = true

		local query = mysql:Insert(BAL.HISTORY_TABLE)
			query:Insert("hour", hour)
			query:Insert("map", game.GetMap())
			query:Insert("data", json)
		query:Execute()
	end

	self:PruneHistory()
end

function PLUGIN:LoadHistory()
	local query = mysql:Select(BAL.HISTORY_TABLE)
		query:Callback(function(result)
			local rows = {}

			for _, row in ipairs(result or {}) do
				local hour = tonumber(row.hour)
				local data = row.data and util.JSONToTable(row.data)

				if (hour and istable(data)) then
					rows[#rows + 1] = {h = hour, v = istable(data.v) and data.v or {}, top = istable(data.top) and data.top or {}}
				end
			end

			table.sort(rows, function(a, b) return a.h < b.h end)

			local state = BAL.state
			local last = self:RingLast(state.hours)

			for _, row in ipairs(rows) do
				BAL.dbHours[row.h] = true

				if (!last or row.h > last.h) then
					self:RingPush(state.hours, row)
					last = row
				end
			end

			self:PruneHistory()
		end)
	query:Execute()
end

function PLUGIN:CreateHistoryTable()
	local query = mysql:Create(BAL.HISTORY_TABLE)
		query:Create("hour", "INT(11) NOT NULL")
		query:Create("map", "VARCHAR(64)")
		query:Create("data", "LONGTEXT")
		query:PrimaryKey("hour")
		query:Callback(function()
			self:LoadHistory()
		end)
	query:Execute()
end

function PLUGIN:FlushOpenHour()
	local state = BAL.state

	if (next(state.hourOpen) != nil and state.hourKey > 0) then
		self:SaveHour(self:HourRow(state))
	end
end
