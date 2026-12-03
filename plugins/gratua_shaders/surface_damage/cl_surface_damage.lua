ix.surfaceDamage.marks = ix.surfaceDamage.marks or {}
ix.surfaceDamage.nextID = ix.surfaceDamage.nextID or 0
ix.surfaceDamage.trails = ix.surfaceDamage.trails or {}

function ix.surfaceDamage.UnregisterTrail(trail)
	for index = #ix.surfaceDamage.trails, 1, -1 do
		if (ix.surfaceDamage.trails[index] == trail) then
			table.remove(ix.surfaceDamage.trails, index)

			return
		end
	end
end

function ix.surfaceDamage.UnregisterMark(mark)
	for index = #ix.surfaceDamage.marks, 1, -1 do
		if (ix.surfaceDamage.marks[index] == mark) then
			table.remove(ix.surfaceDamage.marks, index)

			return
		end
	end
end

function ix.surfaceDamage.Clear()
	for index = #ix.surfaceDamage.trails, 1, -1 do
		ix.surfaceDamage.trails[index]:End()
	end

	for index = #ix.surfaceDamage.marks, 1, -1 do
		ix.surfaceDamage.marks[index]:Remove()
	end

	ix.surfaceDamage.lastTime = nil
end

function ix.surfaceDamage.CheckClock(now)
	if (!ix.surfaceDamage.IsFinite(now)) then return false end

	if (ix.surfaceDamage.lastTime and now < ix.surfaceDamage.lastTime) then
		ix.surfaceDamage.Clear()
	end

	ix.surfaceDamage.lastTime = now

	return true
end

function ix.surfaceDamage.Sweep(now)
	now = now or CurTime()
	if (!ix.surfaceDamage.CheckClock(now)) then return end

	for index = #ix.surfaceDamage.marks, 1, -1 do
		local mark = ix.surfaceDamage.marks[index]

		if (!mark:IsValid(now)) then
			mark:Remove()
		end
	end

	for index = #ix.surfaceDamage.trails, 1, -1 do
		ix.surfaceDamage.trails[index]:Tick(now)
	end
end

function ix.surfaceDamage.Tick(now)
	ix.surfaceDamage.Sweep(now)
end

function ix.surfaceDamage.NewMark(kind, position, normal, attachment, options, now)
	ix.surfaceDamage.nextID = ix.surfaceDamage.nextID + 1
	local mark = ix.meta.surfaceDamage:New(
		ix.surfaceDamage.nextID,
		kind,
		position,
		normal,
		attachment,
		options,
		now
	)
	ix.surfaceDamage.marks[#ix.surfaceDamage.marks + 1] = mark

	while (#ix.surfaceDamage.marks > ix.surfaceDamage.MAX_MARKS) do
		ix.surfaceDamage.marks[1]:Remove()
	end

	return mark
end

function ix.surfaceDamage.IsSupportedAttachment(attachment)
	if (attachment == nil) then return true end
	if (!isentity(attachment)) then return false end
	if (attachment:IsWorld()) then return true end

	return IsValid(attachment) and !attachment:IsPlayer() and !attachment:IsNPC()
		and !attachment:IsNextBot() and !attachment:IsRagdoll()
		and attachment:GetClass() != "prop_ragdoll" and attachment:GetModelScale() == 1
end

function ix.surfaceDamage.SanitizeContact(position, normal, attachment)
	if (!ix.surfaceDamage.IsFiniteVector(position) or !ix.surfaceDamage.IsSupportedAttachment(attachment)) then
		return
	end

	local normalized = ix.surfaceDamage.NormalizeNormal(normal)
	if (!normalized) then return end

	if (attachment and attachment:IsWorld()) then
		attachment = nil
	end

	return Vector(position.x, position.y, position.z), normalized, attachment
end

function ix.surfaceDamage.BeginTrail(position, normal, attachment, options)
	position, normal, attachment = ix.surfaceDamage.SanitizeContact(position, normal, attachment)
	if (!position) then return end

	local now = CurTime()
	if (!ix.surfaceDamage.IsFinite(now)) then return end

	ix.surfaceDamage.Sweep(now)
	local trail = ix.meta.surfaceDamageTrail:New(
		position,
		normal,
		attachment,
		ix.surfaceDamage.SanitizeOptions(options, ix.surfaceDamage.nextID + 1),
		now
	)
	ix.surfaceDamage.trails[#ix.surfaceDamage.trails + 1] = trail

	while (#ix.surfaceDamage.trails > ix.surfaceDamage.MAX_ACTIVE_TRAILS) do
		ix.surfaceDamage.trails[1]:End()
	end

	return trail
end

function ix.surfaceDamage.Impact(position, normal, attachment, options)
	position, normal, attachment = ix.surfaceDamage.SanitizeContact(position, normal, attachment)
	if (!position) then return end

	local now = CurTime()
	if (!ix.surfaceDamage.IsFinite(now)) then return end

	ix.surfaceDamage.Sweep(now)
	local mark = ix.surfaceDamage.NewMark(
		"impact",
		position,
		normal,
		attachment,
		ix.surfaceDamage.SanitizeOptions(options, ix.surfaceDamage.nextID + 1),
		now
	)
	mark:QueueSegment(0, 0, 0, 0, now, now)

	return mark
end
