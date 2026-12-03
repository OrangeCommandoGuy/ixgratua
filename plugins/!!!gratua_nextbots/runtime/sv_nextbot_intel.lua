ix.nbIntel = ix.nbIntel or {}
ix.nbIntel.contacts = ix.nbIntel.contacts or {}
ix.nbIntel.ttl = ix.nbIntel.ttl or 20

local function BoardFor(faction)
	local board = ix.nbIntel.contacts[faction]

	if (!board) then
		board = {}
		ix.nbIntel.contacts[faction] = board
	end

	return board
end

local SOURCES = {visual = true, intel = true, hearing = true, damage = true}

local function Finite(value)
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

function ix.nbIntel.Report(faction, enemy, pos, observation, reporter)
	if (!faction or !IsValid(enemy) or !isvector(pos) or type(observation) != "table") then return false end
	if (ix.nbLab and ix.nbLab.CanInteract and !ix.nbLab.CanInteract(reporter, enemy)) then return false end

	local stamp, source = observation.observedAt, observation.source
	if (!Finite(stamp) or stamp < 0 or stamp > CurTime() or !SOURCES[source]) then return false end
	if (!Finite(pos.x) or !Finite(pos.y) or !Finite(pos.z)) then return false end
	if (ix.config and !ix.config.Get("nbShareIntel", true)) then return end

	local board = BoardFor(faction)
	local rec = board[enemy]

	if (rec and stamp <= rec.time) then return false end

	board[enemy] = {
		pos = Vector(pos.x, pos.y, pos.z),
		time = stamp,
		source = source,
		reporter = reporter,
		runID = enemy.nbLabRunID,
		generation = enemy.nbLabGeneration
	}

	return true
end

function ix.nbIntel.Query(faction, origin, radius, receiver)
	local board = ix.nbIntel.contacts[faction]
	if (!board or !origin) then return end

	local now = CurTime()
	local ttl = ix.nbIntel.ttl
	local r2 = radius * radius
	local bestEnemy, bestRecord, bestDist = nil, nil, math.huge

	for enemy, rec in pairs(board) do
		if (!IsValid(enemy) or (now - rec.time) > ttl
			or rec.runID != enemy.nbLabRunID or rec.generation != enemy.nbLabGeneration) then
			board[enemy] = nil
		else
			if (ix.nbLab and ix.nbLab.CanInteract) then
				if (!ix.nbLab.CanInteract(receiver, enemy)) then continue end
				if (rec.reporter and !ix.nbLab.CanInteract(receiver, rec.reporter)) then continue end
			end

			local d = origin:DistToSqr(rec.pos)

			if (d <= r2 and d < bestDist) then
				bestEnemy, bestRecord, bestDist = enemy, rec, d
			end
		end
	end

	if (!bestRecord) then return end

	return bestEnemy, Vector(bestRecord.pos.x, bestRecord.pos.y, bestRecord.pos.z), {
		observedAt = bestRecord.time,
		source = bestRecord.source
	}
end

function ix.nbIntel.Prune()
	local now = CurTime()
	local ttl = ix.nbIntel.ttl

	for faction, board in pairs(ix.nbIntel.contacts) do
		for enemy, rec in pairs(board) do
			if (!IsValid(enemy) or (now - rec.time) > ttl) then
				board[enemy] = nil
			end
		end

		if (next(board) == nil) then
			ix.nbIntel.contacts[faction] = nil
		end
	end
end

if (timer and timer.Create) then
	timer.Create("ixNbIntelPrune", 10, 0, ix.nbIntel.Prune)
end
