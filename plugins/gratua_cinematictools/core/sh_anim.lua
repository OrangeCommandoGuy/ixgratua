ix.cinematic = ix.cinematic or {}

ix.cinematic.anim = ix.cinematic.anim or {}

ix.cinematic.anim.MALE = "male"
ix.cinematic.anim.FEMALE = "female"
ix.cinematic.anim.UNKNOWN = "unknown"

ix.cinematic.anim.GENDER_HINTS = {
	{match = "female", gender = ix.cinematic.anim.FEMALE},
	{match = "/fem",   gender = ix.cinematic.anim.FEMALE},
	{match = "_fem",   gender = ix.cinematic.anim.FEMALE},
	{match = "male",   gender = ix.cinematic.anim.MALE},
	{match = "_m_",    gender = ix.cinematic.anim.MALE},
	{match = "_f_",    gender = ix.cinematic.anim.FEMALE}
}

ix.cinematic.anim.genders = ix.cinematic.anim.genders or {}

function ix.cinematic.anim.Key(model)
	return string.lower(string.Trim(tostring(model or "")))
end

function ix.cinematic.anim.SuggestGender(model)
	if (!isstring(model) or model == "") then return ix.cinematic.anim.UNKNOWN end

	local lower = string.lower(model)
	for _, hint in ipairs(ix.cinematic.anim.GENDER_HINTS) do
		if (string.find(lower, hint.match, 1, true)) then return hint.gender end
	end

	return ix.cinematic.anim.UNKNOWN
end

function ix.cinematic.anim.AssignedGender(model)
	local key = ix.cinematic.anim.Key(model)

	return (key != "") and ix.cinematic.anim.genders[key] or nil
end

function ix.cinematic.anim.GenderOf(model)
	return ix.cinematic.anim.AssignedGender(model) or ix.cinematic.anim.SuggestGender(model)
end

function ix.cinematic.anim.SetGender(model, gender)
	local key = ix.cinematic.anim.Key(model)
	if (key == "") then return false end

	if (gender != ix.cinematic.anim.MALE and gender != ix.cinematic.anim.FEMALE) then
		ix.cinematic.anim.genders[key] = nil
		return true
	end

	ix.cinematic.anim.genders[key] = gender
	return true
end

ix.cinematic.anim.CANDIDATES = {
	idle = {
		male = {"idle_subtle", "idle_all_01", "idle_unarmed"},
		female = {"idle_subtle", "idle_all_01", "idle_unarmed"},
		any = {"idle", "idle_all_01", "reference"}
	},
	sit = {
		male = {"sit_zen", "sit", "sit_chair"},
		female = {"sit_zen", "sit", "sit_chair"},
		any = {"sit", "sit_chair"}
	},
	walk = {
		male = {"walk_all", "walk_all_moderate"},
		female = {"walk_all", "walk_all_moderate"},
		any = {"walk", "walk_all"}
	},
	run = {
		male = {"run_all", "run_all_01"},
		female = {"run_all", "run_all_01"},
		any = {"run", "run_all"}
	}
}

function ix.cinematic.anim.HasSequence(ent, name)
	if (!IsValid(ent) or !isstring(name) or name == "" or !ent.LookupSequence) then return false end

	local seq = ent:LookupSequence(name)
	return seq != nil and seq >= 0
end

function ix.cinematic.anim.Candidates(name, model)
	local out, seen = {}, {}

	local function Add(entry)
		if (isstring(entry) and entry != "" and !seen[entry]) then
			seen[entry] = true
			out[#out + 1] = entry
		end
	end

	Add(name)

	local set = ix.cinematic.anim.CANDIDATES[string.lower(tostring(name or ""))]
	if (set) then
		local gender = ix.cinematic.anim.GenderOf(model)

		for _, entry in ipairs(set[gender] or {}) do
			Add(entry)
		end

		for _, key in ipairs({ix.cinematic.anim.MALE, ix.cinematic.anim.FEMALE}) do
			if (key != gender) then
				for _, entry in ipairs(set[key] or {}) do
					Add(entry)
				end
			end
		end

		for _, entry in ipairs(set.any or {}) do
			Add(entry)
		end
	end

	return out
end

function ix.cinematic.anim.Resolve(ent, name, model)
	if (!IsValid(ent) or !isstring(name) or name == "") then return nil end

	model = model or (ent.GetModel and ent:GetModel()) or ""
	local list = ix.cinematic.anim.Candidates(name, model)

	for index, candidate in ipairs(list) do
		if (ix.cinematic.anim.HasSequence(ent, candidate)) then
			return ent:LookupSequence(candidate), candidate, index == 1
		end
	end

	return nil, nil, false
end

function ix.cinematic.anim.Describe(ent, name, model)
	local seq, resolved, exact = ix.cinematic.anim.Resolve(ent, name, model)
	if (!seq) then return "no sequence '"..tostring(name).."' on this model" end
	if (exact) then return resolved end

	return resolved.."  (substituted for '"..tostring(name).."')"
end

ix.cinematic.anim.POSE_DURATION = (1 / 30) + 0.0001

local STUDIO_LOOPING = 0x0001
local STUDIO_CYCLEPOSE = 0x0080
local STUDIO_REALTIME = 0x0100
local CRC_RANGE = 2 ^ 32

function ix.cinematic.anim.Timing(ent, index)
	local duration = ent:SequenceDuration(index) or 0
	local info = ent:GetSequenceInfo(index)
	local flags = info and info.flags or 0
	local driven = bit.band(flags, STUDIO_CYCLEPOSE + STUDIO_REALTIME) != 0

	return duration, !driven and bit.band(flags, STUDIO_LOOPING) != 0, driven
end

local function StartingCycle(sceneID, objectID)
	local checksum = util.CRC(tostring(sceneID or "").."|"..tostring(objectID))
	return tonumber(checksum) / CRC_RANGE
end

function ix.cinematic.anim.ResolveAmbientIdle(ent, sceneID, objectID)
	local fallback
	for _, name in ipairs(ix.cinematic.anim.Candidates("idle", ent:GetModel())) do
		local index = ent:LookupSequence(name)
		if (!index or index < 0) then continue end

		fallback = fallback or index
		local duration, loops = ix.cinematic.anim.Timing(ent, index)
		if (loops and duration > ix.cinematic.anim.POSE_DURATION) then
			return index, StartingCycle(sceneID, objectID), duration
		end
	end

	return fallback
end

function ix.cinematic.anim.DefaultSequence(ent, sceneID, obj)
	local model = ent:GetModel()
	local cached = ent.ixCineDefaultSequence
	if (cached and cached.model == model and cached.sceneID == sceneID and cached.id == obj.id
		and cached.kind == obj.kind and cached.name == obj.sequence) then
		return cached
	end

	local index = ix.cinematic.anim.Resolve(ent, obj.sequence, model)
	local phase, duration, loops, driven
	if (index) then
		duration, loops, driven = ix.cinematic.anim.Timing(ent, index)
		if (loops and duration > ix.cinematic.anim.POSE_DURATION) then
			phase = StartingCycle(sceneID, obj.id)
		end
	elseif (obj.kind == "actor") then
		index, phase, duration = ix.cinematic.anim.ResolveAmbientIdle(ent, sceneID, obj.id)
		index = index or 0
		loops = phase != nil
	else
		index = ix.cinematic.anim.Resolve(ent, "idle", model)
	end

	cached = {
		model = model,
		sceneID = sceneID,
		id = obj.id,
		kind = obj.kind,
		name = obj.sequence,
		index = index,
		phase = phase,
		duration = duration,
		loops = loops,
		driven = driven
	}
	ent.ixCineDefaultSequence = cached
	return cached
end

function ix.cinematic.anim.CycleAt(duration, elapsed, speed, loops, phase)
	if (!duration or duration <= ix.cinematic.anim.POSE_DURATION) then return 0 end

	local cycle = (phase or 0) + math.max(0, elapsed or 0) * (speed or 1) / duration
	return loops != false and cycle % 1 or math.Clamp(cycle, 0, 1)
end
