ix.cinematic = ix.cinematic or {}
ix.cinematic.audio = ix.cinematic.audio or {}
ix.cinematic.audio.active = ix.cinematic.audio.active or {}

local function WindowKey(e)
	return tostring(e.sound).."|"..tostring(e.from or 0).."|"..tostring(e.entityRef or "")
end

local function InWindow(e, now)
	if (now < (e.from or 0) - 0.01) then return false end
	if (!e.to or e.to <= (e.from or 0)) then return true end
	return now <= e.to + 0.05
end

local function StopEntry(a)
	if (IsValid(a.ent)) then
		a.ent:StopSound(a.sound)
	end

	if (IsValid(a.anchor)) then
		a.anchor:StopSound(a.sound)
		local anchor = a.anchor
		timer.Simple(0.1, function()
			if (IsValid(anchor)) then
				anchor:Remove()
			end
		end)
	end
end

function ix.cinematic.audio.StopAll()
	for _, a in pairs(ix.cinematic.audio.active) do
		StopEntry(a)
	end

	ix.cinematic.audio.active = {}
end

function ix.cinematic.audio.Sync(list, now, resolveEnt)
	local want
	for _, e in ipairs(list or {}) do
		if (e.sound and e.sound != "" and InWindow(e, now)) then
			want = want or {}
			want[WindowKey(e)] = e
		end
	end

	for key, a in pairs(ix.cinematic.audio.active) do
		if (!want or !want[key]) then
			StopEntry(a)
			ix.cinematic.audio.active[key] = nil
		end
	end

	if (!want) then return end

	for key, e in pairs(want) do
		local a = ix.cinematic.audio.active[key]
		local ent = (e.entityRef and e.entityRef != "" and resolveEnt) and resolveEnt(e.entityRef) or nil

		if (a and IsValid(ent) and a.ent != ent) then
			StopEntry(a)
			ix.cinematic.audio.active[key] = nil
			a = nil
		end

		if (!a) then
			local vol = math.Clamp(e.volume or 1, 0, 1)
			if (e.entityRef and e.entityRef != "") then
				if (!IsValid(ent)) then continue end
				ent:EmitSound(e.sound, 80, 100, vol)
				ix.cinematic.audio.active[key] = {sound = e.sound, ent = ent}
			else
				local anchor = ClientsideModel("models/error.mdl")
				if (!IsValid(anchor)) then continue end
				anchor:SetNoDraw(true)
				anchor:DrawShadow(false)
				anchor:SetPos(ix.cinematic.util.ToVector(e.pos))
				anchor:EmitSound(e.sound, 80, 100, vol)
				ix.cinematic.audio.active[key] = {sound = e.sound, anchor = anchor}
			end
		end
	end
end
