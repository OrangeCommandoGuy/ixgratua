ix.storyadmin = ix.storyadmin or {}

ix.storyadmin.MAX_RECORDS = 100
ix.storyadmin.MAX_TRAIL = 40
ix.storyadmin.MAX_STEPS = 60
ix.storyadmin.MAX_TEXT = 140

ix.storyadmin.QUEST_OUTCOMES = {completed = true, failed = true, abandoned = true}
ix.storyadmin.DIALOGUE_OUTCOMES = {ended = true, aborted = true}

function ix.storyadmin.LocText(value)
	if (isstring(value)) then
		return value
	end

	if (!istable(value)) then
		return ""
	end

	if (ix.dialogues and isfunction(ix.dialogues.LocValue)) then
		return ix.dialogues:LocValue(value)
	end

	for _, key in ipairs({"ru", "en"}) do
		if (isstring(value[key]) and value[key] != "") then
			return value[key]
		end
	end

	for _, other in pairs(value) do
		if (isstring(other) and other != "") then
			return other
		end
	end

	return ""
end

function ix.storyadmin.Truncate(text, max)
	text = tostring(text or "")
	max = math.max(1, math.floor(tonumber(max) or ix.storyadmin.MAX_TEXT))

	if (text:len() <= max) then
		return text
	end

	local cut = max
	while (cut > 0) do
		local byte = text:byte(cut + 1)
		if (!byte or byte < 128 or byte >= 192) then
			break
		end

		cut = cut - 1
	end

	return text:sub(1, cut).."..."
end

function ix.storyadmin.NewRing(max)
	return {
		max = math.max(1, math.floor(tonumber(max) or ix.storyadmin.MAX_RECORDS)),
		items = {},
		head = 0,
		count = 0,
		serial = 0
	}
end

function ix.storyadmin.RingPush(ring, record)
	if (!istable(ring) or !istable(record)) then
		return
	end

	ring.serial = (ring.serial or 0) + 1
	record.serial = ring.serial

	ring.head = (ring.head % ring.max) + 1
	ring.items[ring.head] = record
	ring.count = math.min(ring.count + 1, ring.max)

	return record
end

function ix.storyadmin.RingList(ring, limit)
	if (!istable(ring) or ring.count == 0) then
		return {}
	end

	local wanted = ring.count
	if (tonumber(limit)) then
		wanted = math.Clamp(math.floor(limit), 0, ring.count)
	end

	local out = {}
	for i = 1, wanted do
		out[#out + 1] = ring.items[ ((ring.head - i) % ring.max) + 1 ]
	end

	return out
end

function ix.storyadmin.RingClear(ring)
	if (!istable(ring)) then
		return
	end

	ring.items = {}
	ring.head = 0
	ring.count = 0
end

function ix.storyadmin.MergeRings(rings, limit)
	local out = {}

	for _, ring in ipairs(istable(rings) and rings or {}) do
		for _, record in ipairs(ix.storyadmin.RingList(ring)) do
			out[#out + 1] = record
		end
	end

	table.sort(out, function(a, b)
		if (a.at == b.at) then
			return (a.serial or 0) > (b.serial or 0)
		end

		return (a.at or 0) > (b.at or 0)
	end)

	if (tonumber(limit)) then
		while (#out > limit) do
			table.remove(out)
		end
	end

	return out
end

function ix.storyadmin.PushTrail(trail, nodeID, max)
	trail = istable(trail) and trail or {}
	max = math.max(1, math.floor(tonumber(max) or ix.storyadmin.MAX_TRAIL))

	if (!isstring(nodeID) or nodeID == "" or trail[#trail] == nodeID) then
		return trail
	end

	trail[#trail + 1] = nodeID

	while (#trail > max) do
		table.remove(trail, 1)
	end

	return trail
end

function ix.storyadmin.BuildDialogueRecord(input)
	input = istable(input) and input or {}

	local def = istable(input.def) and input.def or {}
	local nodes = istable(def.nodes) and def.nodes or {}

	local names, participants = {}, {}
	for _, entry in ipairs(istable(input.participants) and input.participants or {}) do
		local steamID = tostring(entry.steamID or "")
		local name = tostring(entry.name or entry.steamID or "?")

		participants[#participants + 1] = {steamID = steamID, name = name, role = entry.role}

		if (steamID != "") then
			names[steamID] = name
		end
	end

	local steps, passed, failed = {}, 0, 0
	for _, entry in ipairs(istable(input.history) and input.history or {}) do
		if (#steps >= ix.storyadmin.MAX_STEPS) then
			break
		end

		local node = nodes[entry.node]
		local option = (node and istable(node.options)) and node.options[entry.option] or nil

		local checkOK

		if (entry.check) then
			checkOK = entry.ok == true

			if (checkOK) then
				passed = passed + 1
			else
				failed = failed + 1
			end
		end

		steps[#steps + 1] = {
			node = entry.node,
			speaker = node and ix.storyadmin.LocText(node.speaker) or nil,
			option = entry.option,
			text = option and ix.storyadmin.Truncate(ix.storyadmin.LocText(option.text)) or nil,
			align = option and option.align or nil,
			by = entry.by,
			byName = entry.by and names[entry.by] or nil,
			roll = tonumber(entry.roll),
			check = entry.check,
			ok = checkOK
		}
	end

	local outcome = input.bForced and "aborted" or "ended"

	return {
		kind = "dialogue",
		id = tostring(input.id or "?"),
		uid = input.uid,
		at = tonumber(input.at) or 0,
		duration = math.max(0, tonumber(input.duration) or 0),
		outcome = outcome,
		node = input.node,
		regard = tonumber(input.regard),
		entity = input.entity,
		presentation = input.presentation,
		participants = participants,
		steps = steps,
		checks = {passed = passed, failed = failed}
	}
end

function ix.storyadmin.BuildQuestRecord(input)
	input = istable(input) and input or {}

	local trail = {}
	for _, nodeID in ipairs(istable(input.trail) and input.trail or {}) do
		trail[#trail + 1] = nodeID
	end

	return {
		kind = "quest",
		id = tostring(input.id or "?"),
		name = tostring(input.name or input.id or "?"),
		at = tonumber(input.at) or 0,
		outcome = ix.storyadmin.QUEST_OUTCOMES[input.outcome] and input.outcome or "completed",
		node = input.node,
		crewQuest = input.crewQuest == true,
		char = {
			id = tonumber(input.charID) or 0,
			name = tostring(input.charName or "?"),
			steamID = input.steamID
		},
		crew = input.crewID and {id = input.crewID, name = tostring(input.crewName or input.crewID)} or nil,
		trail = trail,
		rewardSum = input.rewardSum
	}
end

function ix.storyadmin.BuildSpine(def)
	def = istable(def) and def or {}

	local nodes = istable(def.nodes) and def.nodes or {}
	local stages, visited, walk = {}, {}, def.start

	while (walk and nodes[walk] and !visited[walk]) do
		visited[walk] = true

		local node = nodes[walk]
		local nodeType = node.type or "objective"

		if ((nodeType == "objective" or nodeType == "dialogue") and node.title and node.title != "") then
			stages[#stages + 1] = {id = walk, title = tostring(node.title)}
		end

		walk = node.next
	end

	return stages
end

function ix.storyadmin.QuestPercent(stageCount, stageIndex, objectives)
	local total, done = 0, 0

	for _, objective in ipairs(istable(objectives) and objectives or {}) do
		if (!objective.optional and !objective.passive) then
			total = total + 1

			if ((objective.cur or 0) >= (objective.max or 1)) then
				done = done + 1
			end
		end
	end

	local base = stageIndex and (stageIndex - 1) or 0
	local frac = (total > 0) and (done / total) or 0

	return math.Clamp(math.Round((base + frac) / math.max(1, stageCount) * 100), 0, 100)
end

function ix.storyadmin.BuildQuestView(def, runtime, opts)
	def = istable(def) and def or {}
	runtime = istable(runtime) and runtime or {}
	opts = istable(opts) and opts or {}

	local nodes = istable(def.nodes) and def.nodes or {}
	local nodeID = runtime.node
	local node = nodeID and nodes[nodeID] or nil
	local nodeType = node and (node.type or "objective") or "unknown"

	local subs = (node and isfunction(opts.objectives)) and opts.objectives(node) or {}
	local objectives = {}

	for index, sub in ipairs(istable(subs) and subs or {}) do
		local max = math.max(1, math.floor(isfunction(opts.max) and (tonumber(opts.max(sub)) or 1) or 1))
		local cur = math.Clamp(math.floor(tonumber(runtime.obj and runtime.obj[index]) or 0), 0, max)
		local passive = isfunction(opts.passive) and opts.passive(sub) == true or false

		objectives[#objectives + 1] = {
			index = index,
			objective = sub.objective,
			name = isfunction(opts.name) and opts.name(sub) or sub.objective,
			description = sub.description,
			cur = cur,
			max = max,
			optional = sub.optional == true or nil,
			passive = passive or nil,
			failed = (istable(runtime.objFailed) and runtime.objFailed[index]) and true or nil,
			complete = (cur >= max) or nil
		}
	end

	local stages = ix.storyadmin.BuildSpine(def)
	local stageIndex
	for i, stage in ipairs(stages) do
		if (stage.id == nodeID) then
			stageIndex = i
			break
		end
	end

	local vars = {}
	for key, value in pairs(istable(runtime.vars) and runtime.vars or {}) do
		if (!istable(value)) then
			vars[#vars + 1] = {key = key, value = tostring(value)}
		end
	end

	table.sort(vars, function(a, b) return a.key < b.key end)

	return {
		id = tostring(def.id or runtime.questID or "?"),
		name = tostring(def.name or def.id or "?"),
		category = def.category,
		crewQuest = def.bCrewQuest == true or nil,
		node = nodeID,
		nodeType = nodeType,
		nodeTitle = node and node.title or nil,
		dialogue = (nodeType == "dialogue") and node.dialogue or nil,
		stageIndex = stageIndex,
		stageCount = #stages,
		stageTitle = (stageIndex and stages[stageIndex]) and stages[stageIndex].title or nil,
		objectives = objectives,
		vars = vars,
		percent = ix.storyadmin.QuestPercent(#stages, stageIndex, objectives),
		objMode = node and node.objMode or nil
	}
end

function ix.storyadmin.SummariseRecord(record)
	if (!istable(record)) then
		return ""
	end

	if (record.kind == "quest") then
		local who = record.char and record.char.name or "?"
		return who.." · "..record.name.." · "..record.outcome
	end

	local who = {}
	for _, entry in ipairs(record.participants or {}) do
		who[#who + 1] = entry.name
	end

	local checks = record.checks or {}
	local total = (checks.passed or 0) + (checks.failed or 0)
	local suffix = (total > 0) and (" · "..(checks.passed or 0).."/"..total) or ""
	local steps = #(record.steps or {})

	return record.id.." · "..(#who > 0 and table.concat(who, ", ") or "?").." · "..steps..suffix
end

function ix.storyadmin.RecordHeader(record)
	if (!istable(record)) then
		return nil
	end

	local who

	if (record.kind == "quest") then
		who = record.char and record.char.name or nil
	else
		local names = {}
		for _, entry in ipairs(record.participants or {}) do
			names[#names + 1] = entry.name
		end

		who = (#names > 0) and table.concat(names, ", ") or nil
	end

	return {
		serial = record.serial,
		kind = record.kind,
		id = record.id,
		name = record.name,
		at = record.at,
		outcome = record.outcome,
		who = who,
		crew = record.crew and record.crew.name or nil,
		steps = #(record.steps or {}),
		checks = record.checks,
		duration = record.duration
	}
end

function ix.storyadmin.RecordAccent(record)
	if (!istable(record)) then
		return "cyan"
	end

	if (record.outcome == "completed") then
		return "green"
	elseif (record.outcome == "failed" or record.outcome == "aborted") then
		return "red"
	elseif (record.outcome == "abandoned") then
		return "amber"
	end

	return "cyan"
end

ix.storyadmin.SEVERITY = {info = 1, warn = 2, error = 3}

local function Issue(list, id, severity, members, detail)
	list[#list + 1] = {
		id = id,
		severity = severity,
		members = (istable(members) and #members > 0) and members or nil,
		detail = detail
	}
end

function ix.storyadmin.CrewIssues(crew)
	crew = istable(crew) and crew or {}

	local members = istable(crew.members) and crew.members or {}
	local issues = {}

	if (#members == 0) then
		Issue(issues, "noMembers", ix.storyadmin.SEVERITY.info)
		return issues
	end

	if (!crew.questID or crew.questID == "") then
		Issue(issues, "noQuest", ix.storyadmin.SEVERITY.info)
		return issues
	end

	local missing, untracked, finished, nodes, nodeOrder = {}, {}, {}, {}, {}

	for _, member in ipairs(members) do
		if (member.online) then
			local who = member.name or ("#"..tostring(member.charID))

			if (member.finishedQuest) then
				finished[#finished + 1] = who
			elseif (!member.hasQuest) then
				missing[#missing + 1] = who
			else
				if (!member.tracking) then
					untracked[#untracked + 1] = who
				end

				local node = member.node or "?"
				if (!nodes[node]) then
					nodes[node] = true
					nodeOrder[#nodeOrder + 1] = node
				end
			end
		end
	end

	if (#missing > 0) then
		Issue(issues, "missingQuest", ix.storyadmin.SEVERITY.error, missing)
	end

	if (#finished > 0) then
		Issue(issues, "alreadyFinished", ix.storyadmin.SEVERITY.warn, finished)
	end

	if (#nodeOrder > 1) then
		table.sort(nodeOrder)
		Issue(issues, "nodeDesync", ix.storyadmin.SEVERITY.warn, nil, table.concat(nodeOrder, ", "))
	end

	if (#untracked > 0) then
		Issue(issues, "notTracking", ix.storyadmin.SEVERITY.info, untracked)
	end

	return issues
end

function ix.storyadmin.CharacterIssues(entry)
	entry = istable(entry) and entry or {}

	local quests = istable(entry.quests) and entry.quests or {}
	local issues = {}

	if (#quests == 0) then
		Issue(issues, "noQuests", ix.storyadmin.SEVERITY.info)
		return issues
	end

	local missing, stalled = {}, {}
	local tracked = false

	for _, view in ipairs(quests) do
		if (view.nodeType == "missing") then
			missing[#missing + 1] = view.id
		elseif (view.nodeType == "unknown") then
			stalled[#stalled + 1] = view.id
		end

		if (entry.pinned == view.id) then
			tracked = true
		end
	end

	if (#missing > 0) then
		Issue(issues, "missingDef", ix.storyadmin.SEVERITY.error, nil, table.concat(missing, ", "))
	end

	if (#stalled > 0) then
		Issue(issues, "stalledNode", ix.storyadmin.SEVERITY.error, nil, table.concat(stalled, ", "))
	end

	if (!tracked) then
		Issue(issues, "untracked", ix.storyadmin.SEVERITY.warn)
	end

	return issues
end

function ix.storyadmin.WorstSeverity(issues)
	local worst = 0

	for _, entry in ipairs(istable(issues) and issues or {}) do
		worst = math.max(worst, entry.severity or 0)
	end

	return worst
end

function ix.storyadmin.SeverityAccent(severity)
	if (severity >= ix.storyadmin.SEVERITY.error) then
		return "red"
	elseif (severity == ix.storyadmin.SEVERITY.warn) then
		return "amber"
	end

	return "cyan"
end

function ix.storyadmin.MatchesSearch(text, needle)
	if (!isstring(needle) or needle == "") then
		return true
	end

	return tostring(text or ""):lower():find(needle:lower(), 1, true) != nil
end
