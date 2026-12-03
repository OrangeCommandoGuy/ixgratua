ix.quest = ix.quest or {}

local SIM_GUARD = 500

ix.quest.SIM_SCALARS = {
	healthPct = {default = 100, label = "questHealth", min = 0, max = 100}
}

local function AssumeKey(cond)
	return tostring(cond.type)..":"..tostring(cond.quest or cond.faction or cond.item or cond.flag or cond.min or "")
end

function ix.quest:SimLog(state, msg)
	state.log = istable(state.log) and state.log or {}
	state.log[#state.log + 1] = tostring(msg)
end

function ix.quest:SimAssume(state, key)
	state.assume = istable(state.assume) and state.assume or {}
	if (state.assume[key] == nil) then
		return true
	end

	return state.assume[key] and true or false
end

function ix.quest:SimEvalCondition(state, cond)
	if (!istable(cond) or !cond.type) then
		return true
	end

	if (cond.type == "var") then
		return self:CompareValues(state.vars[cond.var], cond.op, cond.value)
	elseif (cond.type == "flag") then
		local v = state.vars[cond.flag]
		if (v == nil) then
			v = state.flags[cond.flag]
		end

		return (v and true or false) == (cond.value != false)
	elseif (self.SIM_SCALARS[cond.type]) then
		local world = istable(state.world) and state.world or {}

		return self:CompareValues(world[cond.type], cond.op, cond.value)
	end

	return self:SimAssume(state, AssumeKey(cond))
end

function ix.quest:SimBranchMatches(state, branch)
	local hasDecl = istable(branch.conditions) and #branch.conditions > 0
	local hasLua = isstring(branch.condition) and branch.condition != ""
	if (!hasDecl and !hasLua) then
		return true
	end

	if (hasLua and !self:SimAssume(state, "lua:"..branch.condition)) then
		return false
	end

	if (hasDecl) then
		for _, cond in ipairs(branch.conditions) do
			if (!self:SimEvalCondition(state, cond)) then
				return false
			end
		end
	end

	return true
end

function ix.quest:SimResolveBranch(def, state, node)
	for i, branch in ipairs(node.branches or {}) do
		if (self:SimBranchMatches(state, branch)) then
			self:SimLog(state, L("questBranchSS2", i, tostring(branch.next or "—")))

			return branch.next
		end
	end
end

function ix.quest:SimApplyActions(def, state, actions)
	if (!istable(actions)) then
		return
	end

	for _, action in ipairs(actions) do
		local t = action.type

		if (t == "setVar" and isstring(action.var) and action.var != "") then
			self:ApplyVarOp(def, state.vars, action.var, action.op, action.value)
			self:SimLog(state, "  • "..action.var.." = "..tostring(state.vars[action.var]))
		elseif (t == "setFlag" and isstring(action.flag) and action.flag != "") then
			local v = action.value
			if (v == nil) then
				v = true
			end

			state.flags[action.flag] = (v == true or v == "true")
			self:SimLog(state, L("questFlagSS", action.flag, tostring(state.flags[action.flag])))
		elseif (t == "giveItem") then
			self:SimLog(state, L("questGiveSS", tostring(action.item), tostring(action.count or 1)))
		elseif (t == "giveMoney") then
			self:SimLog(state, L("questGiveSCr", tostring(action.amount or 0)))
		elseif (t == "notify") then
			self:SimLog(state, L("questNotificationS", tostring(action.text or "")))
		end
	end
end

function ix.quest:SimComplete(state, result)
	state.done = true
	state.result = result or "complete"
	self:SimLog(state, state.result == "fail" and L("questQuestFailed") or L("questQuestComplete2"))
end

function ix.quest:SimEnter(def, state, nodeID)
	local guard = 0

	while (nodeID and istable(def.nodes) and def.nodes[nodeID]) do
		guard = guard + 1

		if (guard > SIM_GUARD) then
			self:SimLog(state, L("questLoopSimulationStopped"))
			state.done, state.result = true, "error"

			return
		end

		local node = def.nodes[nodeID]
		state.node = nodeID
		local t = node.type or "objective"
		self:SimLog(state, "→ ["..t.."] "..tostring(node.title or nodeID))

		self:SimApplyActions(def, state, node.actions)

		if (t == "branch") then
			local chosen = self:SimResolveBranch(def, state, node)
			if (chosen and def.nodes[chosen]) then
				nodeID = chosen
			else
				self:SimLog(state, L("questNoMatchTheQuestWill"))

				return self:SimComplete(state)
			end
		elseif (t == "complete") then
			return self:SimComplete(state, "complete")
		elseif (t == "fail") then
			return self:SimComplete(state, "fail")
		else
			return
		end
	end

	self:SimComplete(state)
end

function ix.quest:SimAdvance(def, state)
	if (state.done) then
		return
	end

	local node = istable(def.nodes) and def.nodes[state.node]
	if (!node) then
		return self:SimComplete(state)
	end

	if (node.next and def.nodes[node.next]) then
		self:SimEnter(def, state, node.next)
	else
		self:SimComplete(state)
	end
end

function ix.quest:SimNodeHasTimer(def, nodeID)
	local node = istable(def) and istable(def.nodes) and def.nodes[nodeID]
	if (!node or (node.type or "objective") != "objective") then
		return false
	end

	for _, sub in ipairs(self:GetObjectiveList(node)) do
		if (sub.objective == "timer" or sub.objective == "survive") then
			return true
		end
	end

	return false
end

function ix.quest:SimTimeout(def, state)
	if (state.done) then
		return
	end

	local node = istable(def.nodes) and def.nodes[state.node]
	if (!node or (node.type or "objective") != "objective") then
		return
	end

	local hasLimit, hasWait = false, false

	for _, sub in ipairs(self:GetObjectiveList(node)) do
		if (sub.objective == "timer") then
			if (sub.args and (sub.args.fail == true or sub.args.fail == "true")) then
				if (sub.optional) then
					self:SimLog(state, L("questOptionalTimerFailed"))
				else
					hasLimit = true
				end
			else
				hasWait = true
			end
		elseif (sub.objective == "survive") then
			hasWait = true
		end
	end

	if (hasLimit) then
		self:SimLog(state, L("questTimeIsUpFail"))
		self:SimComplete(state, "fail")
	elseif (hasWait) then
		self:SimLog(state, L("questTimeIsUpStageComplete"))
		self:SimAdvance(def, state)
	else
		self:SimLog(state, L("questThisNodeHasNoTimer"))
	end
end

function ix.quest:SimCoverage(def)
	local reachable, complete, fail = {}, 0, 0

	local function Visit(nodeID)
		if (!nodeID or !def.nodes[nodeID] or reachable[nodeID]) then
			return
		end
		reachable[nodeID] = true

		local node = def.nodes[nodeID]
		local t = node.type or "objective"

		if (t == "branch") then
			for _, branch in ipairs(node.branches or {}) do
				Visit(branch.next)
			end
		elseif (t == "complete") then
			complete = complete + 1
		elseif (t == "fail") then
			fail = fail + 1
		else
			Visit(node.next)
		end
	end

	if (istable(def) and istable(def.nodes)) then
		Visit(def.start)
	end

	local total, reached, unreachable = 0, 0, {}

	for id in pairs((istable(def) and def.nodes) or {}) do
		total = total + 1

		if (reachable[id]) then
			reached = reached + 1
		else
			unreachable[#unreachable + 1] = id
		end
	end

	table.sort(unreachable)

	return {
		total = total,
		reachable = reached,
		complete = complete,
		fail = fail,
		unreachable = unreachable
	}
end

function ix.quest:SimCollectAssumptions(def)
	local seen, out = {}, {}

	local function Add(key, label)
		if (!seen[key]) then
			seen[key] = true
			out[#out + 1] = {key = key, label = label}
		end
	end

	local function ScanBranch(branch)
		if (isstring(branch.condition) and branch.condition != "") then
			Add("lua:"..branch.condition, "Lua: "..string.sub(branch.condition, 1, 40))
		end

		for _, cond in ipairs(istable(branch.conditions) and branch.conditions or {}) do
			if (istable(cond) and cond.type and cond.type != "var" and cond.type != "flag" and !ix.quest.SIM_SCALARS[cond.type]) then
				Add(AssumeKey(cond), cond.type.." "..tostring(cond.quest or cond.faction or cond.item or ""))
			end
		end
	end

	for _, node in pairs((istable(def) and def.nodes) or {}) do
		if ((node.type or "objective") == "branch" and istable(node.branches)) then
			for _, branch in ipairs(node.branches) do
				ScanBranch(branch)
			end
		end
	end

	return out
end

function ix.quest:SimCollectScalars(def)
	local seen, out = {}, {}

	for _, node in pairs((istable(def) and def.nodes) or {}) do
		if ((node.type or "objective") == "branch" and istable(node.branches)) then
			for _, branch in ipairs(node.branches) do
				for _, cond in ipairs(istable(branch.conditions) and branch.conditions or {}) do
					if (istable(cond) and cond.type and self.SIM_SCALARS[cond.type] and !seen[cond.type]) then
						seen[cond.type] = true
						out[#out + 1] = {key = cond.type, label = self.SIM_SCALARS[cond.type].label or cond.type}
					end
				end
			end
		end
	end

	return out
end

function ix.quest:SimStart(def)
	local world = {}

	for key, spec in pairs(self.SIM_SCALARS) do
		world[key] = spec.default
	end

	local state = {
		vars = self:SeedVariables(def),
		flags = {},
		assume = {},
		world = world,
		log = {}
	}

	for _, a in ipairs(self:SimCollectAssumptions(def)) do
		state.assume[a.key] = true
	end

	if (!istable(def) or !def.start or !istable(def.nodes) or !def.nodes[def.start]) then
		self:SimLog(state, L("dlgNoStartNode"))
		state.done, state.result = true, "error"

		return state
	end

	self:SimEnter(def, state, def.start)

	return state
end
