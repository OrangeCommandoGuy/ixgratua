ix.magcomp = ix.magcomp or {}

function ix.magcomp.New(capacity)
	return {cap = math.max(1, math.floor(capacity or 1)), segs = {}}
end

function ix.magcomp.IsValid(comp)
	if (type(comp) != "table" or type(comp.cap) != "number" or type(comp.segs) != "table") then
		return false
	end

	for i = 1, #comp.segs do
		local seg = comp.segs[i]

		if (type(seg) != "table" or type(seg.kind) != "string" or type(seg.count) != "number"
			or seg.count < 1) then
			return false
		end
	end

	return true
end

function ix.magcomp.Count(comp)
	local total = 0

	for i = 1, #comp.segs do
		total = total + comp.segs[i].count
	end

	return total
end

function ix.magcomp.Space(comp)
	return math.max(0, comp.cap - ix.magcomp.Count(comp))
end

function ix.magcomp.Fill(comp, kind, amount)
	local added = math.min(math.max(0, math.floor(amount or 0)), ix.magcomp.Space(comp))

	if (added < 1) then return 0 end

	local back = comp.segs[#comp.segs]

	if (back and back.kind == kind) then
		back.count = back.count + added
	else
		comp.segs[#comp.segs + 1] = {kind = kind, count = added}
	end

	return added
end

function ix.magcomp.Peek(comp)
	local front = comp.segs[1]

	return front and front.kind or nil
end

function ix.magcomp.Pop(comp)
	local front = comp.segs[1]

	if (!front) then return nil end

	front.count = front.count - 1

	if (front.count < 1) then
		table.remove(comp.segs, 1)
	end

	return front.kind
end

function ix.magcomp.Drain(comp, amount)
	local drained = 0

	while (drained < amount) do
		if (!ix.magcomp.Pop(comp)) then break end

		drained = drained + 1
	end

	return drained
end

function ix.magcomp.Resize(comp, capacity)
	local previous = comp.cap

	comp.cap = math.max(1, math.floor(capacity or 1))

	local byKind = {}
	local excess = ix.magcomp.Count(comp) - comp.cap

	while (excess > 0) do
		local back = comp.segs[#comp.segs]

		if (!back) then break end

		local taken = math.min(back.count, excess)

		back.count = back.count - taken
		byKind[back.kind] = (byKind[back.kind] or 0) + taken
		excess = excess - taken

		if (back.count < 1) then
			table.remove(comp.segs, #comp.segs)
		end
	end

	return byKind, previous
end

function ix.magcomp.Unload(comp)
	local byKind = {}

	for i = 1, #comp.segs do
		local seg = comp.segs[i]
		byKind[seg.kind] = (byKind[seg.kind] or 0) + seg.count
	end

	comp.segs = {}

	return byKind
end

function ix.magcomp.Copy(comp)
	local segs = {}

	for i = 1, #comp.segs do
		segs[i] = {kind = comp.segs[i].kind, count = comp.segs[i].count}
	end

	return {cap = comp.cap, segs = segs}
end

function ix.magcomp.Segments(comp)
	return ix.magcomp.Copy(comp).segs
end
