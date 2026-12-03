ix.dialogues = ix.dialogues or {}

local SIM_GUARD = 1000

function ix.dialogues:SimLog(state, msg)
	state.log = istable(state.log) and state.log or {}
	state.log[#state.log + 1] = tostring(msg)
end

function ix.dialogues:SimEnter(def, state, nodeID)
	local node = istable(def.nodes) and def.nodes[nodeID]
	if (!node) then
		self:SimLog(state, L("dlgNodeNotFoundS", tostring(nodeID)))
		state.done = true

		return
	end

	state.node = nodeID
	local speaker = self:LocValue(node.speaker)
	self:SimLog(state, (speaker != "" and (speaker..": ") or "")..self:LocValue(node.text))
	if (isfunction(node.onEnter) or isstring(node.onEnter)) then
		self:SimLog(state, "  · (onEnter)")
	end

	if (node.endNode or (!node.next and !istable(node.options))) then
		state.done = true
		self:SimLog(state, L("dlgEnd"))
	end
end

function ix.dialogues:SimOptions(def, state)
	local node = istable(def.nodes) and def.nodes[state.node]

	return (node and istable(node.options) and #node.options > 0) and node.options or nil
end

function ix.dialogues:SimAdvance(def, state)
	if (state.done) then return end

	local node = istable(def.nodes) and def.nodes[state.node]
	if (!node or istable(node.options)) then
		return
	end

	if (node.next) then
		self:SimEnter(def, state, node.next)
	else
		state.done = true
		self:SimLog(state, L("dlgEnd"))
	end
end

function ix.dialogues:SimChoose(def, state, index, branch)
	if (state.done) then return end

	local node = istable(def.nodes) and def.nodes[state.node]
	local opt = node and istable(node.options) and node.options[index]
	if (!opt) then return end

	self:SimLog(state, "> "..self:LocValue(opt.text))
	if (isfunction(opt.condition) or isstring(opt.condition)) then
		self:SimLog(state, L("dlgConditionNotSimulated"))
	end

	if (isfunction(opt.effect) or isstring(opt.effect)) then
		self:SimLog(state, "  · (effect)")
	end

	local target = opt.next
	if (istable(opt.check)) then
		local to = istable(opt.check.to) and opt.check.to or {}
		branch = (branch == "fail") and "fail" or "ok"
		target = to[branch]
		self:SimLog(
			state,
			L(
				"dlgCheckSBranchS",
				tostring(opt.check.sk or opt.check.skill or "?"),
				(branch == "fail" and L("dlgpFailure") or L("dlgpSuccess"))
			)
		)
	end

	if (target) then
		self:SimEnter(def, state, target)
	else
		state.done = true
		self:SimLog(state, L("dlgEnd"))
	end
end

function ix.dialogues:SimStart(def)
	local state = {log = {}}

	if (!istable(def) or !def.start or !istable(def.nodes) or !def.nodes[def.start]) then
		self:SimLog(state, L("dlgNoStartNode"))
		state.done = true

		return state
	end

	self:SimEnter(def, state, def.start)

	return state
end

function ix.dialogues:SimCoverage(def)
	local nodes = (istable(def) and istable(def.nodes)) and def.nodes or {}
	local reachable, dangling = {}, {}

	local function TargetsOf(node)
		local out = {}
		if (istable(node.options)) then
			for _, opt in ipairs(node.options) do
				if (istable(opt.check) and istable(opt.check.to)) then
					out[#out + 1] = opt.check.to.ok
					out[#out + 1] = opt.check.to.fail
				else
					out[#out + 1] = opt.next
				end
			end
		elseif (node.next) then
			out[#out + 1] = node.next
		end

		return out
	end

	local stack, guard = {istable(def) and def.start or nil}, 0

	while (#stack > 0 and guard < SIM_GUARD) do
		guard = guard + 1
		local id = table.remove(stack)
		if (id and nodes[id] and !reachable[id]) then
			reachable[id] = true

			for _, target in ipairs(TargetsOf(nodes[id])) do
				if (target and !nodes[target]) then
					dangling[#dangling + 1] = id.." → "..tostring(target)
				elseif (target) then
					stack[#stack + 1] = target
				end
			end
		end
	end

	local total, reached, unreachable = 0, 0, {}

	for id in pairs(nodes) do
		total = total + 1
		if (reachable[id]) then
			reached = reached + 1
		else
			unreachable[#unreachable + 1] = id
		end
	end

	table.sort(unreachable)
	table.sort(dangling)

	return {
		total = total,
		reachable = reached,
		unreachable = unreachable,
		dangling = dangling
	}
end
