ix.event = ix.event or {}
ix.event.nodeTypes = ix.event.nodeTypes or {}
ix.event.entityKinds = ix.event.entityKinds or {}
ix.event.SCHEMA_VERSION = 1

local MAX_ESCORT_TAG_LENGTH = 48

function ix.event.IsEscortTag(tag)
	return isstring(tag) and #tag <= MAX_ESCORT_TAG_LENGTH and tag:match("^[%w_%-]+$") != nil
end

function ix.event.RegisterNode(name, def)
	def = def or {}
	def.name = name
	ix.event.nodeTypes[name] = def
	return def
end

function ix.event.NodeKind(node)
	return node and (node.kind or node.type)
end

function ix.event.FindStopNode(graph)
	local stopID
	for id, node in pairs(graph and graph.nodes or {}) do
		if (istable(node) and ix.event.NodeKind(node) == "onStop") then
			if (stopID) then return nil, true end
			stopID = id
		end
	end

	return stopID
end

function ix.event.GetStopActionError(node)
	local kind = ix.event.NodeKind(node)

	if (kind == "wait" or kind == "waitForSignal" or kind == "waitForCleared"
		or kind == "escort" or kind == "wave" or kind == "spawnEntities") then
		return "eventStopImmediateOnly"
	end

	if ((kind == "particle" and node.loop) or (kind == "music" and node.track and node.track != "")) then
		return "eventStopPersistentFX"
	end
end

function ix.event.NormalizeID(id)
	return string.lower(string.gsub(id, "[^%w_]", "_"))
end

function ix.event.GetNodeSchema()
	local out = {}
	for name, def in pairs(ix.event.nodeTypes) do
		out[name] = {
			name = name,
			category = def.category,
			arguments = def.arguments,
			terminal = def.terminal,
			branching = def.branching
		}
	end
	return out
end

function ix.event.RegisterKind(name, def)
	def = def or {}
	def.name = name
	ix.event.entityKinds[name] = def
	return def
end

function ix.event.IsClassAllowed(kind, class)
	local k = ix.event.entityKinds[kind]
	if (!k) then return false end
	if (k.Whitelist) then return k.Whitelist(class) and true or false end
	return true
end

local function Coerce(v)
	if (v == "true") then return true end
	if (v == "false") then return false end
	if (isstring(v)) then
		local n = tonumber(v)
		if (n != nil) then return n end
	end
	return v
end

function ix.event.ApplyVarOp(vars, key, op, value)
	if (!key) then return end

	if (op == "add") then
		vars[key] = (tonumber(vars[key]) or 0) + (tonumber(value) or 0)
	elseif (op == "sub") then
		vars[key] = (tonumber(vars[key]) or 0) - (tonumber(value) or 0)
	elseif (op == "toggle") then
		vars[key] = !vars[key]
	else
		vars[key] = Coerce(value)
	end
end

function ix.event.CmpVar(a, op, b)
	if (op == "==") then return Coerce(a) == Coerce(b) end
	if (op == "~=") then return Coerce(a) != Coerce(b) end

	local na = tonumber(a) or 0
	local nb = tonumber(b) or 0
	if (op == ">") then return na > nb end
	if (op == "<") then return na < nb end
	if (op == ">=") then return na >= nb end
	if (op == "<=") then return na <= nb end

	return false
end

function ix.event.EvalConditions(conditions, nodeId, vars, opts)
	opts = opts or {}

	if (opts.assume and nodeId != nil and opts.assume[nodeId] != nil) then
		return opts.assume[nodeId] and true or false
	end

	if (!conditions or #conditions == 0) then
		return opts.assumeDefault != false
	end

	for i = 1, #conditions do
		local c = conditions[i]
		if (c.type == "var") then
			if (!ix.event.CmpVar(vars[c.var], c.op, c.value)) then return false end
		elseif (c.type == "flag") then
			if (!vars["flag_"..tostring(c.flag)]) then return false end
		end
	end

	return true
end
