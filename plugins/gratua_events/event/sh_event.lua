ix.event = ix.event or {}
ix.event.stored = ix.event.stored or {}

function ix.event.NormalizeZones(def)
	if (!istable(def)) then return {} end

	if (!istable(def.areas)) then
		def.areas = istable(def.area) and {def.area} or {}
	end
	def.area = nil

	for i = 1, #def.areas do
		local z = def.areas[i]
		if (istable(z)) then
			local id = isstring(z.id) and z.id != "" and z.id or ("zone_"..i)
			z.id = string.gsub(id, "[^%w_]", "_")
		end
	end

	return def.areas
end

function ix.event.NormalizeLOS(def)
	if (!istable(def)) then return end

	local lf = def.losFade
	if (istable(lf)) then
		local function Num(v, lo, hi)
			v = tonumber(v)
			if (v) then return math.Clamp(v, lo, hi) end
		end
		lf.enabled = lf.enabled and true or nil
		lf.color = isstring(lf.color) and lf.color or nil
		lf.alpha = Num(lf.alpha, 0, 255)
		lf.fadeIn = Num(lf.fadeIn, 0.05, 10)
		lf.fadeOut = Num(lf.fadeOut, 0.05, 10)
		lf.range = Num(lf.range, 128, 16384)
		lf.cone = Num(lf.cone, 0, 0.95)
	end

	return def.losFade
end

function ix.event.New(data)
	return ix.meta.event:New(data)
end

function ix.event:Register(id, def)
	def = def or {}
	def.id = id

	local ev = ix.meta.event:New(def)
	ix.event.stored[id] = ev

	return ev
end

function ix.event:Get(id)
	return ix.event.stored[id]
end

function ix.event:GetAll()
	return ix.event.stored
end

function ix.event:IsActive(id)
	local e = ix.event.stored[id]
	return e != nil and e.active
end

function ix.event:GetActive()
	local out = {}
	for id, e in pairs(ix.event.stored) do
		if (e.active) then
			out[id] = e
		end
	end
	return out
end

local function HasEntity(placed, refId)
	for i = 1, #placed do
		if (placed[i].id == refId) then return true end
	end
	return false
end

function ix.event:GetIssues(def)
	local issues = {}
	local blockingError

	local function Add(level, node, msg)
		issues[#issues + 1] = {level = level, node = node, msg = msg}
	end

	local function AddBlockingError(node, key)
		blockingError = blockingError or key
		Add("err", node, L(key))
	end

	def = def or {}
	local graph = def.graph or {}
	local nodes = graph.nodes or {}
	local placed = def.placedEntities or {}
	local stopID, duplicateStop = ix.event.FindStopNode(graph)

	if (duplicateStop) then
		AddBlockingError(nil, "eventDuplicateStop")
	end

	if (!graph.start) then
		Add("err", nil, "no start node")
	elseif (!nodes[graph.start]) then
		Add("err", graph.start, "start node missing")
	elseif (ix.event.NodeKind(nodes[graph.start]) == "onStop") then
		AddBlockingError(graph.start, "eventStopEntryOnly")
	end

	for id, node in pairs(nodes) do
		local kind = ix.event.NodeKind(node)
		if (!ix.event.nodeTypes[kind]) then
			Add("err", id, "unknown node type: "..tostring(kind))
		end

		if (kind == "waitForSignal" and (!node.signal or node.signal == "")) then
			Add("warn", id, "waitForSignal without a signal — the walk parks forever")
		end

		if (kind == "escort" and !ix.event.IsEscortTag(node.tag)) then
			AddBlockingError(id, "eventEscortInvalidTag")
		end

		if (node.next != nil and !nodes[node.next]) then
			Add("err", id, "dangling next: "..tostring(node.next))
		end

		if (node.branch) then
			if (node.branch.t and !nodes[node.branch.t]) then
				Add("err", id, "dangling branch (true)")
			end

			if (node.branch.f and !nodes[node.branch.f]) then
				Add("err", id, "dangling branch (false)")
			end
		end

		local branch = node.branch or {}
		if (stopID and (node.next == stopID or branch.t == stopID or branch.f == stopID)) then
			AddBlockingError(id, "eventStopEntryOnly")
		end

		for _, ref in ipairs(node.refs or {}) do
			if (!HasEntity(placed, ref)) then
				Add("warn", id, "unresolved entity ref: "..tostring(ref))
			end
		end
	end

	for i = 1, #placed do
		local e = placed[i]
		if (e.kind and e.class and !ix.event.IsClassAllowed(e.kind, e.class)) then
			Add("err", nil, "class not allowed for kind "..tostring(e.kind)..": "..tostring(e.class))
		end
	end

	for _, z in ipairs(ix.event.NormalizeZones(def)) do
		if (z.kickOnEnter and !z.exitPoint) then
			Add("warn", nil, "zone '"..tostring(z.id).."': kickOnEnter without exitPoint — the kick will not fire")
		end
	end

	local roleIds = {}
	for _, role in ipairs(def.roles or {}) do
		local label = tostring(role.name or role.id or "?")
		if (role.id) then
			if (roleIds[role.id]) then
				Add("err", nil, "duplicate role id: "..tostring(role.id))
			end

			roleIds[role.id] = true
		end

		if (!role.ref) then
			Add("warn", nil, "role '"..label.."': no entity assigned")
		elseif (!HasEntity(placed, role.ref)) then
			Add(role.required and "err" or "warn", nil, "role '"..label.."': unresolved entity ref: "..tostring(role.ref))
		end
	end

	local reached = {}
	local function Walk(entry, stopping)
		local visited = {}
		local stack = {entry}

		while (#stack > 0) do
			local cur = table.remove(stack)
			local node = nodes[cur]
			local kind = ix.event.NodeKind(node)

			if (node and !visited[cur] and (kind != "onStop" or stopping)) then
				visited[cur] = true
				reached[cur] = true

				local actionError = stopping and ix.event.GetStopActionError(node)
				if (actionError) then
					AddBlockingError(cur, actionError)
				elseif (!node.endNode and kind != "end") then
					local branch = kind == "branch" and node.branch
					stack[#stack + 1] = kind != "branch" and node.next or nil
					stack[#stack + 1] = branch and branch.t or nil
					stack[#stack + 1] = branch and branch.f or nil
				end
			end
		end
	end

	if (nodes[graph.start] or stopID) then
		Walk(graph.start, false)
		Walk(stopID, true)

		for id in pairs(nodes) do
			if (!reached[id]) then
				Add("warn", id, "unreachable node")
			end
		end
	end

	return issues, blockingError
end

function ix.event:Toggle(id, bOn)
	local ev = ix.event.stored[id]
	if (!ev or ev._controllingEvent) then return false end

	if (bOn == nil) then
		bOn = !ev.active
	end

	if (bOn) then
		if (!ev.active and !ev:CanActivate()) then return false end

		if (ev.Activate) then
			ev:Activate()
		end

		if (ev.active) then
			ev.fired = true
		end
	else
		if (ev.Deactivate) then
			ev:Deactivate()
		end
	end

	hook.Run("OnEventToggled", ev, bOn and true or false)
	return true
end
