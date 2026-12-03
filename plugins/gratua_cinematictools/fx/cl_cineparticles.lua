ix.cinematic = ix.cinematic or {}
ix.cinematic.particles = ix.cinematic.particles or {}
ix.cinematic.particles.active = ix.cinematic.particles.active or {}

if (!ix.cinematic.particles._manifests) then
	ix.cinematic.particles._manifests = true
	local stack, n = {"particles/"}, 0
	while (#stack > 0 and n < 6000) do
		local dir = table.remove(stack)
		local files, folders = file.Find(dir.."*", "GAME")
		for _, f in ipairs(files or {}) do
			if (string.EndsWith(string.lower(f), ".pcf")) then
				pcall(game.AddParticles, dir..f)
			end
		end

		for _, sub in ipairs(folders or {}) do
			stack[#stack + 1] = dir..sub.."/"
		end

		n = n + 1
	end
end

ix.cinematic.particles._precached = ix.cinematic.particles._precached or {}
local function Precache(effect)
	if (!ix.cinematic.particles._precached[effect]) then
		ix.cinematic.particles._precached[effect] = true
		PrecacheParticleSystem(effect)
	end
end

local function StopEntry(a, bImmediate)
	if (a.sys and a.sys:IsValid()) then
		if (bImmediate) then
			a.sys:StopEmissionAndDestroyImmediately()
		else
			a.sys:StopEmission(false, false)
		end
	end

	if (IsValid(a.anchor)) then
		if (bImmediate) then
			a.anchor:Remove()
		else
			local anchor = a.anchor
			timer.Simple(5, function()
				if (IsValid(anchor)) then
					anchor:Remove()
				end
			end)
		end
	end
end

function ix.cinematic.particles.StopAll(bImmediate)
	for _, a in pairs(ix.cinematic.particles.active) do
		StopEntry(a, bImmediate)
	end

	ix.cinematic.particles.active = {}
end

local function WindowKey(e)
	return e.effect.."|"..tostring(e.from or 0).."|"..tostring(e.entityRef or "")
end

function ix.cinematic.particles.Sync(list, now, resolveEnt)
	local want
	for _, e in ipairs(list or {}) do
		if (e.effect and e.effect != "" and now >= (e.from or 0) - 0.01 and now <= (e.to or 0) + 0.05) then
			want = want or {}
			want[WindowKey(e)] = e
		end
	end

	for key, a in pairs(ix.cinematic.particles.active) do
		if (!want or !want[key]) then
			StopEntry(a)
			ix.cinematic.particles.active[key] = nil
		end
	end

	if (!want) then return end

	for key, e in pairs(want) do
		local a = ix.cinematic.particles.active[key]
		local ent = (e.entityRef and e.entityRef != "" and resolveEnt) and resolveEnt(e.entityRef) or nil

		if (a and IsValid(ent) and a.ent != ent) then
			StopEntry(a, true)
			ix.cinematic.particles.active[key] = nil
			a = nil
		end

		if (!a) then
			local target
			if (e.entityRef and e.entityRef != "") then
				if (!IsValid(ent)) then continue end
				target = ent
			else
				local anchor = ClientsideModel("models/error.mdl")
				if (!IsValid(anchor)) then continue end
				anchor:SetNoDraw(true)
				anchor:DrawShadow(false)
				anchor:SetPos(ix.cinematic.util.ToVector(e.pos))
				a = {anchor = anchor}
				target = anchor
			end

			a = a or {}
			a.ent = ent
			Precache(e.effect)
			a.sys = CreateParticleSystem(target, e.effect, PATTACH_ABSORIGIN_FOLLOW)
			if (a.sys and a.sys:IsValid()) then
				ix.cinematic.particles.active[key] = a
			elseif (IsValid(a.anchor)) then
				a.anchor:Remove()
			end
		end
	end
end
