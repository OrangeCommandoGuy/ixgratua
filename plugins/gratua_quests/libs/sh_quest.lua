ix.quest = ix.quest or {}
ix.quest.definitions = ix.quest.definitions or {}

ix.quest.list = ix.quest.definitions

ix.quest.NODE_TYPES = {"objective", "dialogue", "branch", "complete", "fail"}

function ix.quest:Register(id, data)
	if (!isstring(id) or id == "") then
		ErrorNoHalt("Attempted to register quest with an invalid ID.\n")

		return
	end

	if (!istable(data)) then
		ErrorNoHalt("Attempted to register quest '"..id.."' with invalid data.\n")

		return
	end

	data.id = id
	data.nodes = data.nodes or {}
	self:ExpandSteps(data)
	self:NormalizeNodes(data)
	self.definitions[id] = data

	if (self.clientDefCache) then
		self.clientDefCache[id] = nil
	end

	return data
end

function ix.quest:Get(id)
	return self.definitions[id]
end

function ix.quest:Has(id)
	return self.definitions[id] != nil
end

function ix.quest:GetName(id)
	local def = self:Get(id)

	return def and (def.name or id) or id
end

function ix.quest:GetNode(questID, nodeID)
	local def = self:Get(questID)
	if (!def or !istable(def.nodes)) then
		return
	end

	return def.nodes[nodeID]
end

function ix.quest:GetStartNode(questID)
	local def = self:Get(questID)

	return def and def.start
end

function ix.quest:IsTerminalNode(node)
	return istable(node) and (node.type == "complete" or node.type == "fail")
end

ix.quest.VARIABLE_TYPES = {"bool", "number", "string"}

function ix.quest:CoerceVariableValue(varType, value)
	if (varType == "number") then
		return tonumber(value) or 0
	elseif (varType == "bool") then
		if (isbool(value)) then return value end
		return value == "true" or value == 1 or value == "1"
	elseif (varType == "string") then
		return value == nil and "" or tostring(value)
	end

	if (isnumber(value) or isbool(value)) then return value end
	local n = tonumber(value)
	if (n != nil) then return n end
	if (value == "true") then return true end
	if (value == "false") then return false end

	return value
end

function ix.quest:GetVariableSpec(def, key)
	if (!istable(def) or !istable(def.variables)) then
		return nil
	end

	for _, spec in ipairs(def.variables) do
		if (spec.key == key) then
			return spec
		end
	end
end

function ix.quest:SeedVariables(def)
	local vars = {}

	if (istable(def) and istable(def.variables)) then
		for _, spec in ipairs(def.variables) do
			if (isstring(spec.key) and spec.key != "") then
				vars[spec.key] = self:CoerceVariableValue(spec.type, spec.default)
			end
		end
	end

	return vars
end

function ix.quest:CompareValues(current, op, target)
	op = op or "=="
	local cn, tn = tonumber(current), tonumber(target)

	if (op == "==" or op == "=") then
		if (cn and tn) then return cn == tn end
		return tostring(current) == tostring(target)
	elseif (op == "!=" or op == "~=") then
		if (cn and tn) then return cn != tn end
		return tostring(current) != tostring(target)
	elseif (op == ">=") then
		return (cn or 0) >= (tn or 0)
	elseif (op == "<=") then
		return (cn or 0) <= (tn or 0)
	elseif (op == ">") then
		return (cn or 0) > (tn or 0)
	elseif (op == "<") then
		return (cn or 0) < (tn or 0)
	end

	return false
end

function ix.quest:ApplyVarOp(def, vars, key, op, value)
	if (!istable(vars) or !isstring(key) or key == "") then
		return
	end

	if (op == "toggle") then
		vars[key] = !(vars[key] == true or vars[key] == "true")
	elseif (op == "add" or op == "sub") then
		local cur, delta = tonumber(vars[key]) or 0, tonumber(value) or 0
		vars[key] = (op == "sub") and (cur - delta) or (cur + delta)
	else
		local spec = self:GetVariableSpec(def, key)
		vars[key] = self:CoerceVariableValue(spec and spec.type, value)
	end
end

function ix.quest:DescribeState(character)
	if (!character) then
		return "—"
	end

	local function Fields(tbl, prefix)
		if (!istable(tbl) or next(tbl) == nil) then return nil end
		local parts = {}

		for k, v in pairs(tbl) do
			parts[#parts + 1] = tostring(k).."="..tostring(v)
		end

		table.sort(parts)

		return prefix.."{"..table.concat(parts, ",").."}"
	end

	local out = {}

	for questID, rt in pairs(character:GetActiveQuests()) do
		local parts = {tostring(questID).." @ "..tostring(rt.node)}
		parts[#parts + 1] = Fields(rt.obj, "obj")
		parts[#parts + 1] = Fields(rt.vars, "vars")
		parts[#parts + 1] = Fields(rt.timerEnd, "timers")
		parts[#parts + 1] = Fields(rt.objFailed, "failed")
		out[#out + 1] = table.concat(parts, "  ")
	end

	table.sort(out)

	local flags = Fields(character:GetQuestFlags(), "flags")
	if (flags) then
		out[#out + 1] = flags
	end

	return #out > 0 and table.concat(out, "\n") or L("questNoActive")
end

function ix.quest:RecordTimerDeadline(rt, subIndex, duration)
	if (!istable(rt)) then
		return
	end

	rt.timerEnd = istable(rt.timerEnd) and rt.timerEnd or {}
	rt.timerEnd[subIndex] = CurTime() + duration
	rt.timerReal = istable(rt.timerReal) and rt.timerReal or {}
	rt.timerReal[subIndex] = os.time() + duration
end

function ix.quest:ResumeTimerDeadline(rt, subIndex)
	if (!istable(rt)) then
		return nil
	end

	local remaining
	if (istable(rt.timerReal) and rt.timerReal[subIndex]) then
		remaining = math.max(0, rt.timerReal[subIndex] - os.time())
	elseif (istable(rt.timerEnd) and rt.timerEnd[subIndex]) then
		remaining = math.max(0, rt.timerEnd[subIndex] - CurTime())
	else
		return nil
	end

	rt.timerEnd = istable(rt.timerEnd) and rt.timerEnd or {}
	rt.timerEnd[subIndex] = CurTime() + remaining

	return remaining
end

function ix.quest:GetObjectiveList(node)
	if (!istable(node)) then
		return {}
	end

	if (istable(node.objectives) and #node.objectives > 0) then
		return node.objectives
	end

	if (node.objective) then
		return {{objective = node.objective, args = node.args, description = node.description}}
	end

	return {}
end

function ix.quest:ExpandSteps(def)
	if (!istable(def) or !istable(def.steps) or #def.steps == 0) then
		return
	end

	def.nodes = def.nodes or {}

	local ids = {}

	for i, step in ipairs(def.steps) do
		ids[i] = (isstring(step.id) and step.id != "") and step.id or ("step"..i)
	end

	for i, step in ipairs(def.steps) do
		local node = table.Copy(step)
		node.id = nil

		if (!node.type) then
			if (node.objectives or node.objective) then
				node.type = "objective"
			elseif (node.dialogue) then
				node.type = "dialogue"
			elseif (node.branches) then
				node.type = "branch"
			else
				node.type = "objective"
			end
		end

		if (node.next == nil and node.type != "complete" and node.type != "fail" and node.type != "branch") then
			node.next = ids[i + 1]
		end

		def.nodes[ ids[i] ] = node
	end

	local last = def.nodes[ ids[#def.steps] ]
	if (last and last.next == nil and last.type != "complete" and last.type != "fail" and last.type != "branch") then
		local doneID = "finish"

		while (def.nodes[doneID]) do
			doneID = doneID.."_"
		end

		def.nodes[doneID] = {type = "complete"}
		last.next = doneID
	end

	def.start = def.start or ids[1]
	def.steps = nil
end

function ix.quest:NormalizeNodes(def)
	if (!istable(def) or !istable(def.nodes)) then
		return
	end

	for _, node in pairs(def.nodes) do
		if ((node.type or "objective") == "objective" and !istable(node.objectives) and node.objective) then
			node.objectives = {{objective = node.objective, args = node.args, description = node.description}}
			node.objective, node.args, node.description = nil, nil, nil
		end
	end
end

ix.quest.DESCRIPTION_TOKENS = {cur = true, max = true, remain = true, name = true}

local ISSUE_WARNING_KEYS = {
	questSNoDefaultBranchA = true,
	questSUndeclaredVariableS = true,
	questSUnreachableFromStart = true,
	questNoReachableFinishFailThe = true,
	questSTimeLimitWithNo = true,
	questSUnknownArgumentS = true,
	questUnknownTokenS = true
}
local issueSeverity = {}

local function Issue(issues, key, ...)
	local text = L(key, ...)
	local severity = ISSUE_WARNING_KEYS[key] and "warn" or "error"
	local count = select("#", ...)
	local last = count > 0 and select(count, ...) or nil

	if (type(last) == "string" and issueSeverity[last]) then
		severity = issueSeverity[last]
	end

	issueSeverity[text] = severity
	issues[#issues + 1] = text
end

function ix.quest:DescriptionIssues(text)
	local issues = {}

	for token in tostring(text or ""):gmatch("%%([%w_]+)%%") do
		if (!ix.quest.DESCRIPTION_TOKENS[token]) then
			Issue(issues, "questUnknownTokenS", token)
		end
	end

	return issues
end

function ix.quest:FormatDescription(text, current, max, questName)
	local curValue = tonumber(current) or 0
	local maxValue = tonumber(max) or 0

	text = tostring(text or "")
	text = text:gsub("%%cur%%", tostring(current or 0))
	text = text:gsub("%%max%%", tostring(max or 0))
	text = text:gsub("%%remain%%", tostring(math.max(0, maxValue - curValue)))
	text = text:gsub("%%name%%", tostring(questName or ""))

	return text
end

function ix.quest:GetIssues(def, objectiveSchema, schemas)
	local issues = {}
	schemas = istable(schemas) and schemas or {}

	if (!istable(def) or !istable(def.nodes)) then
		Issue(issues, "dlgxNoNodes")

		return issues
	end

	if (!def.start or !def.nodes[def.start]) then
		Issue(issues, "questStartNodeSDoesNot", tostring(def.start))
	end

	local function CheckNext(node, label)
		if (node.next and !def.nodes[node.next]) then
			Issue(issues, "questSNextSNotFound", label, tostring(node.next))
		end
	end

	local declaredVars = {}
	if (istable(def.variables)) then
		for _, spec in ipairs(def.variables) do
			if (isstring(spec.key) and spec.key != "") then
				declaredVars[spec.key] = true
			end
		end
	end

	local function CheckConditions(list, label)
		if (!istable(list)) then return end

		for _, cond in ipairs(list) do
			if (istable(cond) and cond.type) then
				if (schemas.conditions and !schemas.conditions[cond.type]) then
					Issue(issues, "questSUnknownConditionS", label, tostring(cond.type))
				elseif (cond.type == "hasItem" and schemas.items and cond.item and !schemas.items[cond.item]) then
					Issue(issues, "questSUnknownItemS", label, tostring(cond.item))
				elseif (cond.type == "var" and cond.var and !declaredVars[cond.var]) then
					Issue(issues, "questSUndeclaredVariableS", label, tostring(cond.var))
				end
			end
		end
	end

	local function CheckActions(list, label)
		if (!istable(list)) then return end

		for _, action in ipairs(list) do
			if (istable(action) and action.type) then
				if (schemas.actions and !schemas.actions[action.type]) then
					Issue(issues, "questSUnknownActionS", label, tostring(action.type))
				elseif (action.type == "giveItem" and schemas.items and action.item and !schemas.items[action.item]) then
					Issue(issues, "questSUnknownItemS", label, tostring(action.item))
				elseif (action.type == "setVar" and action.var and !declaredVars[action.var]) then
					Issue(issues, "questSUndeclaredVariableS", label, tostring(action.var))
				end
			end
		end
	end

	local function CheckRewardItems(rewards, label)
		if (schemas.items and istable(rewards) and istable(rewards.items)) then
			for itemID in pairs(rewards.items) do
				if (!schemas.items[itemID]) then
					Issue(issues, "questSRewardUnknownItemS", label, tostring(itemID))
				end
			end
		end
	end

	local function CheckArgs(sub, label)
		local oschema = objectiveSchema and objectiveSchema[sub.objective]
		if (!istable(oschema) or !istable(oschema.arguments) or !istable(sub.args)) then
			return
		end

		local known = {}

		for _, a in ipairs(oschema.arguments) do
			known[a.key] = true
		end

		for k in pairs(sub.args) do
			if (isstring(k) and !known[k]) then
				Issue(issues, "questSUnknownArgumentS", label, tostring(k))
			end
		end
	end

	CheckConditions(def.requires, L("questRequirement"))
	CheckRewardItems(def.rewards, L("storyOpsTagQuest"))

	for id, node in pairs(def.nodes) do
		local nodeType = node.type or "objective"
		CheckRewardItems(node.rewards, id)
		CheckActions(node.actions, id)

		if (nodeType == "objective") then
			local subs = self:GetObjectiveList(node)
			if (#subs == 0) then
				Issue(issues, "questSNoObjectiveSelected", id)
			end

			local hasFailTimer, hasGate = false, false

			for si, sub in ipairs(subs) do
				if (!sub.objective or sub.objective == "") then
					Issue(issues, "questSObjectiveSNotSelected", id, si)
				elseif (objectiveSchema and !objectiveSchema[sub.objective]) then
					Issue(issues, "questSObjectiveSUnknownS", id, si, tostring(sub.objective))
				else
					CheckArgs(sub, L("questSObjectiveS", id, si))
				end

				if (sub.objective == "timer" and istable(sub.args) and (sub.args.fail == true or sub.args.fail == "true")) then
					hasFailTimer = true
				elseif (!sub.optional) then
					hasGate = true
				end
			end

			if (hasFailTimer and !hasGate) then
				Issue(issues, "questSTimeLimitWithNo", id)
			end

			CheckNext(node, id)
		elseif (nodeType == "dialogue") then
			if (!node.dialogue or node.dialogue == "") then
				Issue(issues, "questSNoDialogueSelected", id)
			elseif (schemas.dialogues and !schemas.dialogues[node.dialogue]) then
				Issue(issues, "questSDialogueSIsNot", id, tostring(node.dialogue))
			end

			CheckNext(node, id)
		elseif (nodeType == "branch") then
			if (!istable(node.branches) or #node.branches == 0) then
				Issue(issues, "questSBranchingWithNoOptions", id)
			else
				local hasDefault = false

				for i, branch in ipairs(node.branches) do
					if (branch.next and !def.nodes[branch.next]) then
						Issue(issues, "questSBranchSNextS", id, i, tostring(branch.next))
					end

					local declarative = istable(branch.conditions) and #branch.conditions > 0
					local rawLua = isstring(branch.condition) and branch.condition != ""

					if (!declarative and !rawLua) then
						hasDefault = true
					end

					CheckConditions(branch.conditions, L("questSBranchS", id, i))
				end

				if (!hasDefault) then
					Issue(issues, "questSNoDefaultBranchA", id)
				end
			end
		elseif (nodeType != "complete" and nodeType != "fail") then
			Issue(issues, "questSUnknownNodeTypeS", id, tostring(nodeType))
		end
	end

	local reachable = {}

	local function Visit(nodeID)
		if (!nodeID or reachable[nodeID] or !def.nodes[nodeID]) then
			return
		end

		reachable[nodeID] = true

		local node = def.nodes[nodeID]
		local nodeType = node.type or "objective"

		if (nodeType == "branch") then
			for _, branch in ipairs(node.branches or {}) do
				Visit(branch.next)
			end
		elseif (nodeType != "complete" and nodeType != "fail") then
			Visit(node.next)
		end
	end

	Visit(def.start)

	local anyTerminal = false

	for nodeID, node in pairs(def.nodes) do
		local nodeType = node.type or "objective"

		if (!reachable[nodeID]) then
			Issue(issues, "questSUnreachableFromStart", nodeID)
		elseif (nodeType == "complete" or nodeType == "fail") then
			anyTerminal = true
		elseif ((nodeType == "objective" or nodeType == "dialogue") and !node.next) then
			anyTerminal = true
		end

		if (nodeType == "objective") then
			for i, sub in ipairs(self:GetObjectiveList(node)) do
				for _, m in ipairs(self:DescriptionIssues(sub.description)) do
					Issue(issues, "questSObjectiveSDescriptionS", nodeID, i, m)
				end
			end
		end
	end

	if (next(def.nodes) and !anyTerminal) then
		Issue(issues, "questNoReachableFinishFailThe")
	end

	return issues
end

function ix.quest:IssueSeverity(text)
	text = tostring(text or "")

	return issueSeverity[text] or (ISSUE_WARNING_KEYS[text] and "warn") or "error"
end

function ix.quest:VariableUsage(def)
	local usage = {}

	local function Slot(key)
		if (!isstring(key) or key == "") then return nil end
		usage[key] = usage[key] or {writes = {}, reads = {}}

		return usage[key]
	end

	local function ScanReads(node, nodeID)
		for _, branch in ipairs(istable(node.branches) and node.branches or {}) do
			for _, cond in ipairs(istable(branch.conditions) and branch.conditions or {}) do
				local u = cond.type == "var" and Slot(cond.var)
				if (u) then
					u.reads[#u.reads + 1] = nodeID
				end
			end
		end
	end

	if (istable(def) and istable(def.variables)) then
		for _, spec in ipairs(def.variables) do
			Slot(spec.key)
		end
	end

	for nodeID, node in pairs((istable(def) and def.nodes) or {}) do
		for _, action in ipairs(istable(node.actions) and node.actions or {}) do
			local u = action.type == "setVar" and Slot(action.var)
			if (u) then
				u.writes[#u.writes + 1] = nodeID
			end
		end

		if ((node.type or "objective") == "branch") then
			ScanReads(node, nodeID)
		end
	end

	for _, u in pairs(usage) do
		table.sort(u.writes)
		table.sort(u.reads)
	end

	return usage
end

function ix.quest:ValidateAll()
	local schemas = isfunction(self.GetServerSchemas) and self:GetServerSchemas() or {conditions = self.conditions}
	local total = 0

	for id, def in SortedPairs(self.definitions) do
		local issues = self:GetIssues(def, self.objectives, schemas)
		if (#issues > 0) then
			total = total + #issues
			ErrorNoHalt("[ixQuest] quest '"..id.."' has "..#issues.." issue(s):\n")

			for _, issue in ipairs(issues) do
				ErrorNoHalt("  - "..issue.."\n")
			end
		end
	end

	return total
end
