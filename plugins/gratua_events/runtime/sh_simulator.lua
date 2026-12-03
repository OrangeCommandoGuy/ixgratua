ix.event = ix.event or {}

function ix.event.Simulate(def, opts)
	opts = opts or {}
	def = def or {}

	local graph = def.graph or {}
	local nodes = graph.nodes or {}
	local maxHops = opts.maxHops or 512

	local vars = {}
	for _, v in ipairs(def.variables or {}) do
		vars[v.key] = v.default
	end
	for k, val in pairs(opts.vars or {}) do
		vars[k] = val
	end

	local trace = {}
	local visits = {}
	local cur = graph.start
	local hops = 0
	local hitGuard = false
	local waiting

	if (opts.onStop) then
		cur = ix.event.FindStopNode(graph)
	end

	while (cur != nil) do
		hops = hops + 1

		if (hops > maxHops) then
			hitGuard = true
			break
		end

		local node = nodes[cur]
		if (!node) then
			trace[#trace + 1] = {node = cur, missing = true}
			break
		end

		local kind = ix.event.NodeKind(node)

		if (kind == "onStop" and (!opts.onStop or hops != 1)) then break end
		if (opts.onStop and ix.event.GetStopActionError(node)) then break end

		visits[cur] = (visits[cur] or 0) + 1
		trace[#trace + 1] = {node = cur, kind = kind, visit = visits[cur]}

		if (kind == "escort") then
			waiting = cur
			break
		elseif (node.endNode or kind == "end") then
			break
		elseif (kind == "branch") then
			local branch = node.branch or {}
			if (ix.event.EvalConditions(node.conditions, cur, vars, opts)) then
				cur = branch.t
			else
				cur = branch.f
			end
		elseif (kind == "setVar") then
			ix.event.ApplyVarOp(vars, node.var, node.op, node.value)
			cur = node.next
		else
			cur = node.next
		end
	end

	return {
		trace = trace,
		vars = vars,
		hops = hops,
		hitGuard = hitGuard,
		waiting = waiting,
		visits = visits
	}
end
