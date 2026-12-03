ix.nextbotManager = ix.nextbotManager or {}
ix.nextbotManager.bots = ix.nextbotManager.bots or {}

ix.nextbotManager.budgetTiers = {
	{
		bots = 0,
		behaveMs = 6,
		computeMs = 1.5,
		scan = 16,
		maxSlide = 6
	},
	{
		bots = 120,
		behaveMs = 3,
		computeMs = 0.6,
		scan = 10,
		maxSlide = 12
	},
	{
		bots = 350,
		behaveMs = 2,
		computeMs = 0.4,
		scan = 8,
		maxSlide = 28
	}
}

local budgetTick, eff = -1, nil

local function Lerp(a, b, t)
	return a + (b - a) * t
end

function ix.nextbotManager.GetBudgets()
	local tick = engine.TickCount()

	if (tick == budgetTick and eff) then return eff end

	budgetTick = tick

	if (!ix.config.Get("nbPerfDynamic", true)) then
		eff = {
			behaveMs = ix.config.Get("nbBehaveBudgetMs", 2),
			computeMs = ix.config.Get("nbComputeBudgetMs", 0.4),
			scan = math.floor(ix.config.Get("nbScanBudget", 8)),
			maxSlide = math.floor(ix.config.Get("nbComputeMaxSlide", 10))
		}
	else
		local n = table.Count(ix.nextbotManager.bots)
		local tiers = ix.nextbotManager.budgetTiers

		local lo, hi = tiers[1], tiers[#tiers]

		for i = 1, #tiers do
			if (tiers[i].bots <= n) then
				lo = tiers[i]
			end
		end

		for i = #tiers, 1, -1 do
			if (tiers[i].bots >= n) then
				hi = tiers[i]
			end
		end

		local span = hi.bots - lo.bots
		local t = (span > 0) and (n - lo.bots) / span or 0

		eff = {
			behaveMs = Lerp(lo.behaveMs, hi.behaveMs, t),
			computeMs = Lerp(lo.computeMs, hi.computeMs, t),
			scan = math.floor(Lerp(lo.scan, hi.scan, t) + 0.5),
			maxSlide = math.floor(Lerp(lo.maxSlide, hi.maxSlide, t) + 0.5)
		}
	end

	local governor = ix.nextbotGovernor

	if (governor and governor.GetBudgetScale) then
		local scale = governor.GetBudgetScale()

		if (scale != 1) then
			eff.behaveMs = eff.behaveMs * scale
			eff.computeMs = eff.computeMs * scale
			eff.scan = math.max(1, math.floor(eff.scan * scale + 0.5))
		end
	end

	return eff
end

local function HasReflex(bot)
	return bot.nbReflexUntil != nil and bot.nbReflexUntil > CurTime()
end

ix.nextbotManager.profiling = ix.config.Get("nbDebugPerf", false)

function ix.nextbotManager.Register(bot)
	ix.nextbotManager.bots[bot] = true
end

function ix.nextbotManager.Unregister(bot)
	ix.nextbotManager.bots[bot] = nil
end

function ix.nextbotManager.GetBots()
	return ix.nextbotManager.bots
end

local GRID_CELL = 256
local gridTick, grid = -1, {}

local function CellOf(coord)
	return math.floor(coord / GRID_CELL)
end

local function RebuildGrid()
	local tick = engine.TickCount()

	if (tick == gridTick) then return end

	gridTick = tick
	grid = {}

	for bot in pairs(ix.nextbotManager.bots) do
		if (IsValid(bot)) then
			local pos = bot:GetPos()
			local cx, cy = CellOf(pos.x), CellOf(pos.y)

			local col = grid[cx]
			if (!col) then
				col = {}
				grid[cx] = col
			end

			local bucket = col[cy]
			if (bucket) then
				bucket[#bucket + 1] = bot
			else
				col[cy] = {bot}
			end
		end
	end
end

local distanceScratch = {}

local function CollectCell(out, count, cx, cy, origin, r2, maxCount)
	local col = grid[cx]
	if (!col) then return count end

	local bucket = col[cy]
	if (!bucket) then return count end

	for i = 1, #bucket do
		local bot = bucket[i]
		if (!IsValid(bot)) then continue end

		local distance = origin:DistToSqr(bot:GetPos())
		if (!(distance <= r2)) then continue end

		if (!maxCount) then
			count = count + 1
			out[count] = bot
			continue
		end

		if (!(count < maxCount or distance < distanceScratch[count])) then continue end

		local insert = math.min(count + 1, maxCount)
		while (insert > 1 and distance < distanceScratch[insert - 1]) do
			out[insert] = out[insert - 1]
			distanceScratch[insert] = distanceScratch[insert - 1]
			insert = insert - 1
		end

		out[insert] = bot
		distanceScratch[insert] = distance
		count = math.min(count + 1, maxCount)
	end

	return count
end

function ix.nextbotManager.GetBotsInRadius(origin, radius, maxCount, out)
	RebuildGrid()

	out = out or {}
	local stale = #out
	local count = 0
	local r2 = radius * radius
	local ocx, ocy = CellOf(origin.x), CellOf(origin.y)
	local maxRing = math.ceil(radius / GRID_CELL)

	if (maxCount and maxCount <= 0) then
		for i = 1, stale do
			out[i] = nil
		end
		return out
	end

	if (maxRing <= 4) then
		for ring = 0, maxRing do
			if (ring == 0) then
				count = CollectCell(out, count, ocx, ocy, origin, r2, maxCount)
			else
				for dx = -ring, ring do
					count = CollectCell(out, count, ocx + dx, ocy - ring, origin, r2, maxCount)
					count = CollectCell(out, count, ocx + dx, ocy + ring, origin, r2, maxCount)
				end

				for dy = -ring + 1, ring - 1 do
					count = CollectCell(out, count, ocx - ring, ocy + dy, origin, r2, maxCount)
					count = CollectCell(out, count, ocx + ring, ocy + dy, origin, r2, maxCount)
				end
			end
		end
	else
		local minX, maxX = CellOf(origin.x - radius), CellOf(origin.x + radius)
		local minY, maxY = CellOf(origin.y - radius), CellOf(origin.y + radius)

		for cx, col in pairs(grid) do
			if (cx >= minX and cx <= maxX) then
				for cy in pairs(col) do
					if (cy >= minY and cy <= maxY) then
						count = CollectCell(out, count, cx, cy, origin, r2, maxCount)
					end
				end
			end
		end
	end

	for i = count + 1, stale do
		out[i] = nil
	end

	return out
end

local stats = {
	compute = {granted = 0, denied = 0, forced = 0, ms = 0},
	scan = {granted = 0, denied = 0, forced = 0},
	behave = {granted = 0, denied = 0, forced = 0},
	phase = {behave = 0, body = 0, vision = 0},
	phaseCalls = {}
}

local computeTick, computeSpent = -1, 0
local cs = stats.compute

function ix.nextbotManager.CanCompute(bot)
	local tick = engine.TickCount()

	if (tick != computeTick) then
		computeTick = tick
		computeSpent = 0
	end

	if (HasReflex(bot)) then
		cs.granted = cs.granted + 1

		return true
	end

	local budgets = ix.nextbotManager.GetBudgets()
	if (computeSpent < budgets.computeMs * 0.001) then
		bot.nbmComputeDenials = 0
		cs.granted = cs.granted + 1

		return true
	end

	bot.nbmComputeDenials = (bot.nbmComputeDenials or 0) + 1

	if (bot.nbmComputeDenials >= budgets.maxSlide) then
		bot.nbmComputeDenials = 0
		cs.forced = cs.forced + 1

		return true
	end

	cs.denied = cs.denied + 1

	return false
end

function ix.nextbotManager.ReportCompute(seconds)
	computeSpent = computeSpent + seconds
	cs.ms = cs.ms + seconds
	ix.nextbotManager.PhaseAdd("path.compute", seconds)
end

local scanTick, scanBudget = -1, 0
local ss = stats.scan

local SCAN_MAX_SLIDE = 2

function ix.nextbotManager.CanScan(bot)
	local budgets = ix.nextbotManager.GetBudgets()
	local tick = engine.TickCount()

	if (tick != scanTick) then
		scanTick = tick
		scanBudget = math.max(1, budgets.scan)
	end

	if (scanBudget > 0) then
		scanBudget = scanBudget - 1
		bot.nbmScanDenials = 0
		ss.granted = ss.granted + 1

		return true
	end

	bot.nbmScanDenials = (bot.nbmScanDenials or 0) + 1

	if (bot.nbmScanDenials >= SCAN_MAX_SLIDE) then
		bot.nbmScanDenials = 0
		ss.forced = ss.forced + 1

		return true
	end

	ss.denied = ss.denied + 1

	return false
end

function ix.nextbotManager.ReportScan(seconds)
	ix.nextbotManager.PhaseAdd("vision", seconds)
end

local behaveTick, behaveSpent = -1, 0
local bs = stats.behave

function ix.nextbotManager.CanBehave(bot)
	local tick = engine.TickCount()

	if (tick != behaveTick) then
		behaveTick = tick
		behaveSpent = 0
	end

	if (HasReflex(bot)) then
		bs.granted = bs.granted + 1

		return true
	end

	local budgets = ix.nextbotManager.GetBudgets()
	local budget = budgets.behaveMs
	if (budget <= 0 or behaveSpent < budget * 0.001) then
		bot.nbmBehaveDenials = 0
		bs.granted = bs.granted + 1

		return true
	end

	bot.nbmBehaveDenials = (bot.nbmBehaveDenials or 0) + 1

	if (bot.nbmBehaveDenials >= budgets.maxSlide) then
		bot.nbmBehaveDenials = 0
		bs.forced = bs.forced + 1

		return true
	end

	bs.denied = bs.denied + 1

	return false
end

function ix.nextbotManager.ReportBehave(seconds)
	behaveSpent = behaveSpent + seconds
end

local ps = stats.phase
local pc = stats.phaseCalls

function ix.nextbotManager.PhaseStart()
	return ix.nextbotManager.profiling and SysTime() or nil
end

function ix.nextbotManager.PhaseEnd(phase, t)
	if (t) then
		ps[phase] = (ps[phase] or 0) + (SysTime() - t)
		pc[phase] = (pc[phase] or 0) + 1
	end
end

function ix.nextbotManager.PhaseAdd(phase, seconds)
	if (ix.nextbotManager.profiling) then
		ps[phase] = (ps[phase] or 0) + seconds
		pc[phase] = (pc[phase] or 0) + 1
	end
end

function ix.nextbotManager.GetPhaseStats()
	return ps, pc
end

local nextReport = 0

function ix.nextbotManager.DebugThink()
	if (!ix.config.Get("nbDebugPerf", false) or CurTime() < nextReport) then return end

	nextReport = CurTime() + 1

	local b = ix.nextbotManager.GetBudgets()

	MsgN(string.format("[nbm] bots=%d | compute %.2f ms/s (g=%d d=%d f=%d) | scan g=%d d=%d f=%d | behave-slice g=%d d=%d f=%d",
		table.Count(ix.nextbotManager.bots),
		cs.ms * 1000, cs.granted, cs.denied, cs.forced,
		ss.granted, ss.denied, ss.forced,
		bs.granted, bs.denied, bs.forced))

	MsgN(string.format("[nbm] budgets %s: behave %.1f ms | compute %.2f ms | scan %d | slide %d",
		ix.config.Get("nbPerfDynamic", true) and "(dynamic)" or "(static)", b.behaveMs, b.computeMs, b.scan, b.maxSlide))

	local rows = {}

	for phase, secs in pairs(ps) do
		rows[#rows + 1] = {phase, secs, pc[phase] or 0}
	end

	table.sort(rows, function(a, b) return a[2] > b[2] end)

	for _, r in ipairs(rows) do
		local secs, calls = r[2], r[3]
		MsgN(string.format("  %-16s %8.2f ms/s  %9d /s  %8.2f us/call",
			r[1], secs * 1000, calls, calls > 0 and (secs / calls * 1e6) or 0))
	end

	for k in pairs(ps) do
		ps[k] = nil
	end

	for k in pairs(pc) do
		pc[k] = nil
	end
	cs.granted, cs.denied, cs.forced, cs.ms = 0, 0, 0, 0
	ss.granted, ss.denied, ss.forced = 0, 0, 0
	bs.granted, bs.denied, bs.forced = 0, 0, 0
end

if (timer and timer.Create) then
	timer.Create("ixNbDebugOverlay", 0.1, 0, function()
		if (!ix.config.Get("nbDebug", false)) then return end

		for bot in pairs(ix.nextbotManager.bots) do
			if (IsValid(bot) and bot.DrawDebugOverlay) then
				bot:DrawDebugOverlay()
			end
		end
	end)
end
