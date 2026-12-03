ix.meta = ix.meta or {}
ix.ambient = ix.ambient or {}
ix.ambient.presets = ix.ambient.presets or {}

local math = math
local string = string
local table = table
local ipairs = ipairs
local pairs = pairs

ix.ambient.SOUND_CLASS = "ix_ambient_sound"
ix.ambient.PARTICLE_CLASS = "ix_ambient_particle"

ix.ambient.MAX_NAME = 64
ix.ambient.MAX_PATH = 260
ix.ambient.MAX_SYSTEM = 128
ix.ambient.MAX_BEDS = 4
ix.ambient.MAX_QUEUE = 64
ix.ambient.MAX_SCATTER = 12
ix.ambient.MAX_PLAYLIST = 32
ix.ambient.MAX_TAGS = 8
ix.ambient.MAX_CONTROL_POINTS = 8

ix.ambient.ROLES = {ambient = true, music = true}
ix.ambient.ORDER = {strict = true, random = true}
ix.ambient.SPATIAL = {["3d"] = true, ["2d"] = true}
ix.ambient.ATTACH = {world = true, entity = true, bone = true}

ix.ambient.PRIVILEGE = "Helix - Manage World FX"

ix.ambient.GROUP_GHOST = COLLISION_GROUP_IN_VEHICLE
ix.ambient.GROUP_SOLID = COLLISION_GROUP_WEAPON

local EMITTER_CLASSES = {
	[ix.ambient.SOUND_CLASS] = true,
	[ix.ambient.PARTICLE_CLASS] = true
}

function ix.ambient.IsEmitter(entity, includeMounted)
	if (!IsValid(entity) or !EMITTER_CLASSES[entity:GetClass()]) then return false end

	local mountID = entity.ixAmbientMountID or (entity.GetAmbientMountID and entity:GetAmbientMountID())
	return includeMounted == true or (mountID or 0) == 0
end

function ix.ambient.CanManage(client)
	return IsValid(client) and CAMI.PlayerHasAccess(client, ix.ambient.PRIVILEGE)
end

function ix.ambient.SanitiseName(name)
	if (!isstring(name) or #name > ix.ambient.MAX_NAME) then return "" end

	name = string.Trim(name)
	if (name == "" or #name > ix.ambient.MAX_NAME) then return "" end
	if (string.find(name, "[^%w_%-]")) then return "" end

	return name
end

function ix.ambient.SanitisePath(path)
	if (!isstring(path) or #path > ix.ambient.MAX_PATH or path:find('[%c:"*?<>|]')) then return nil end

	path = string.Trim(path)
	if (path == "" or #path > ix.ambient.MAX_PATH) then return nil end
	if (string.find(path, "..", 1, true)) then return nil end

	path = string.gsub(path, "\\", "/")
	path = string.gsub(path, "^/+", "")
	if (path == "") then return nil end

	return path
end

function ix.ambient.SanitiseSystem(name)
	if (!isstring(name) or #name > ix.ambient.MAX_SYSTEM or name:find("[%c]")) then return nil end

	name = string.Trim(name)
	if (name == "" or #name > ix.ambient.MAX_SYSTEM) then return nil end
	if (string.find(name, "[%c/\\\"']")) then return nil end
	if (string.find(name, "..", 1, true)) then return nil end

	return name
end

function ix.ambient.SanitiseTags(tags)
	local out = {}

	if (!istable(tags)) then return out end

	local seen = {}

	for index = 1, ix.ambient.MAX_TAGS do
		local tag = rawget(tags, index)
		local clean = ix.ambient.SanitiseName(tag)

		if (clean != "" and !seen[clean]) then
			seen[clean] = true
			out[#out + 1] = clean

			if (#out >= ix.ambient.MAX_TAGS) then break end
		end
	end

	return out
end

local function Finite(value)
	if (isstring(value) and #value > 32) then return end

	local num = tonumber(value)
	if (num and num > -math.huge and num < math.huge) then return num end
end

local function Range(value, lo, hi, fallbackLo, fallbackHi)
	local a, b

	if (istable(value)) then
		a = Finite(value[1]) or fallbackLo
		b = Finite(value[2]) or fallbackHi
	else
		a = Finite(value) or fallbackLo
		b = a
	end

	a = math.Clamp(a, lo, hi)
	b = math.Clamp(b, lo, hi)

	if (b < a) then
		a, b = b, a
	end

	return {a, b}
end

local function Number(value, lo, hi, fallback)
	return math.Clamp(Finite(value) or fallback, lo, hi)
end

function ix.ambient.SanitiseFalloff(falloff)
	falloff = istable(falloff) and falloff or {}

	local inner = Number(falloff.inner, 0, 32767, ix.ambient.DEFAULT_INNER)
	local outer = Number(falloff.outer, 1, 32768, ix.ambient.DEFAULT_OUTER)

	if (outer <= inner) then
		outer = inner + 1
	end

	return {inner = inner, outer = outer}
end

function ix.ambient.SanitiseDuck(duck)
	duck = istable(duck) and duck or {}

	return {
		enabled = duck.enabled == true,
		amount = Number(duck.amount, 0, 1, ix.ambient.DEFAULT_DUCK),
		stream = ix.ambient.SanitiseName(duck.stream)
	}
end

function ix.ambient.SanitiseOcclude(occlude)
	occlude = istable(occlude) and occlude or {}

	return {
		enabled = occlude.enabled == true,
		factor = Number(occlude.factor, 0, 1, ix.ambient.DEFAULT_OCCLUSION),
		smooth = Number(occlude.smooth, 0, 5, ix.ambient.DEFAULT_SMOOTH)
	}
end

local function SanitiseEntries(list, max)
	local out = {}

	if (!istable(list)) then return out end

	for index = 1, max do
		local entry = rawget(list, index)
		if (!istable(entry)) then continue end

		local path = ix.ambient.SanitisePath(entry.path)
		if (!path) then continue end

		out[#out + 1] = {
			path = path,
			volume = Number(entry.volume, 0, 1, 1),
			pitch = Number(entry.pitch, 1, 255, 100),
			fadeIn = Number(entry.fadeIn, 0, 60, 0)
		}

		if (#out >= max) then break end
	end

	return out
end

local function SanitiseScatter(list)
	local out = {}

	if (!istable(list)) then return out end

	for index = 1, ix.ambient.MAX_SCATTER do
		local entry = rawget(list, index)
		if (!istable(entry)) then continue end

		local path = ix.ambient.SanitisePath(entry.path)
		if (!path) then continue end

		out[#out + 1] = {
			path = path,
			every = Range(entry.every, 0.05, 3600, 8, 25),
			volume = Range(entry.volume, 0, 1, 0.4, 0.8),
			pitch = Range(entry.pitch, 1, 255, 95, 105),
			spread = Number(entry.spread, 0, 8192, 0),
			chance = Number(entry.chance, 0, 1, 1)
		}

		if (#out >= ix.ambient.MAX_SCATTER) then break end
	end

	return out
end

local function SanitisePlaylist(list)
	local out = {}

	if (!istable(list)) then return out end

	for index = 1, ix.ambient.MAX_PLAYLIST do
		local path = rawget(list, index)
		local clean = ix.ambient.SanitisePath(path)

		if (clean) then
			out[#out + 1] = clean

			if (#out >= ix.ambient.MAX_PLAYLIST) then break end
		end
	end

	return out
end

function ix.ambient.ToVector(value, fallback)
	local x, y, z

	if (isvector(value)) then
		x, y, z = Finite(value.x), Finite(value.y), Finite(value.z)
	elseif (istable(value)) then
		x, y, z = Finite(value.x or value[1]), Finite(value.y or value[2]), Finite(value.z or value[3])
	end

	if (x and y and z and math.abs(x) <= 32768 and math.abs(y) <= 32768 and math.abs(z) <= 32768) then
		return Vector(x, y, z)
	end

	return fallback and Vector(fallback) or nil
end

function ix.ambient.ToAngle(value, fallback)
	local p, y, r

	if (isangle(value)) then
		p, y, r = Finite(value.p), Finite(value.y), Finite(value.r)
	elseif (istable(value)) then
		p, y, r = Finite(value.p or value.pitch or value[1]),
			Finite(value.y or value.yaw or value[2]), Finite(value.r or value.roll or value[3])
	end

	if (p and y and r) then return Angle(p % 360, y % 360, r % 360) end

	return fallback and Angle(fallback.p, fallback.y, fallback.r) or nil
end

local function NormaliseAngle(ang)
	return Angle(math.NormalizeAngle(ang.p), math.NormalizeAngle(ang.y), math.NormalizeAngle(ang.r))
end

ix.ambient.CP_MODES = {pos = true, offset = true, ref = true}

local function SanitiseControlPoints(points)
	local out = {}

	if (!istable(points)) then return out end

	for index = 1, ix.ambient.MAX_CONTROL_POINTS do
		local entry = rawget(points, index) or rawget(points, tostring(index))
		if (!istable(entry)) then continue end

		local mode = ix.ambient.CP_MODES[entry.mode] and entry.mode or "offset"
		local clean

		if (mode == "ref") then
			local ref = ix.ambient.SanitiseName(entry.ref)
			if (ref == "") then continue end

			clean = {mode = "ref", ref = ref}
		else
			local pos = ix.ambient.ToVector(entry.pos)
			if (!pos) then continue end

			clean = {mode = mode, pos = pos}
		end

		local ang = ix.ambient.ToAngle(entry.ang)
		if (ang) then
			clean.ang = NormaliseAngle(ang)
		end

		out[index] = clean
	end

	return out
end

local function SanitiseShared(cfg, out)
	out.name = ix.ambient.SanitiseName(cfg.name)
	out.tags = ix.ambient.SanitiseTags(cfg.tags)
	out.preset = ix.ambient.SanitiseName(cfg.preset)
	out.enabled = cfg.enabled != false
	out.falloff = ix.ambient.SanitiseFalloff(cfg.falloff)
	out.occlude = ix.ambient.SanitiseOcclude(cfg.occlude)
	out.region = ix.ambient.SanitiseName(cfg.region)

	return out
end

function ix.ambient.SanitiseSound(cfg)
	cfg = istable(cfg) and cfg or {}

	local out = SanitiseShared(cfg, {})

	out.role = ix.ambient.ROLES[cfg.role] and cfg.role or "ambient"
	out.spatial = ix.ambient.SPATIAL[cfg.spatial] and cfg.spatial or "3d"
	out.volume = Number(cfg.volume, 0, 1, 1)
	out.duck = ix.ambient.SanitiseDuck(cfg.duck)
	out.beds = SanitiseEntries(cfg.beds, ix.ambient.MAX_BEDS)
	out.queue = SanitiseEntries(cfg.queue, ix.ambient.MAX_QUEUE)
	out.scatter = SanitiseScatter(cfg.scatter)
	out.playlist = SanitisePlaylist(cfg.playlist)
	out.order = ix.ambient.ORDER[cfg.order] and cfg.order or "strict"
	out.loop = cfg.loop != false
	out.crossfade = Number(cfg.crossfade, 0, 30, 2)

	return setmetatable(out, ix.meta.ambient)
end

function ix.ambient.SanitiseParticle(cfg)
	cfg = istable(cfg) and cfg or {}

	local out = SanitiseShared(cfg, {})

	out.effect = ix.ambient.SanitiseSystem(cfg.effect) or ""
	out.attach = ix.ambient.ATTACH[cfg.attach] and cfg.attach or "world"
	out.target = ix.ambient.SanitiseName(cfg.target)
	out.bone = isstring(cfg.bone) and string.Trim(string.sub(cfg.bone, 1, ix.ambient.MAX_NAME)) or ""

	if (out.bone:find("[%c]")) then
		out.bone = ""
	end

	out.loop = cfg.loop != false
	out.restartInterval = Number(cfg.restartInterval, 0, 3600, 0)
	out.maxDistance = Number(cfg.maxDistance, 64, 32768, 3000)
	out.angles = NormaliseAngle(ix.ambient.ToAngle(cfg.angles, angle_zero))
	out.scale = Number(cfg.scale, 0.01, 100, 1)
	out.scaleCP = math.floor(Number(cfg.scaleCP, 0, ix.ambient.MAX_CONTROL_POINTS, 0))
	out.controlPoints = SanitiseControlPoints(cfg.controlPoints)

	if (out.attach != "world" and out.target == "") then
		out.attach = "world"
	end

	return setmetatable(out, ix.meta.ambient)
end

function ix.ambient.Sanitise(kind, cfg)
	if (kind == "particle") then return ix.ambient.SanitiseParticle(cfg) end

	return ix.ambient.SanitiseSound(cfg)
end

function ix.ambient.RegisterPreset(id, data)
	id = ix.ambient.SanitiseName(id)
	if (id == "" or !istable(data)) then return end

	data.id = id
	data.kind = data.kind == "particle" and "particle" or "sound"
	data.name = nil
	data.tags = nil
	data.title = isstring(data.title) and string.Trim(data.title) or ""

	if (data.title == "") then
		data.title = id
	end

	setmetatable(data, ix.meta.ambient)
	ix.ambient.presets[id] = data

	return data
end

function ix.ambient.GetPreset(id)
	return ix.ambient.presets[ix.ambient.SanitiseName(id)]
end

function ix.ambient.GetPresetIDs(kind)
	local out = {}

	for id, preset in pairs(ix.ambient.presets) do
		if (!kind or preset.kind == kind) then
			out[#out + 1] = id
		end
	end

	table.sort(out)

	return out
end

local LIST_KEYS = {
	beds = true,
	queue = true,
	scatter = true,
	playlist = true,
	tags = true,
	controlPoints = true
}

function ix.ambient.Merge(preset, overrides)
	local out = {}

	for key, value in pairs(preset or {}) do
		out[key] = value
	end

	for key, value in pairs(overrides or {}) do
		if (value == nil) then continue end
		if (LIST_KEYS[key] and istable(value) and #value == 0) then continue end

		out[key] = value
	end

	return out
end

function ix.ambient.Resolve(kind, cfg)
	cfg = istable(cfg) and cfg or {}

	local merged = ix.ambient.Merge(ix.ambient.GetPreset(cfg.preset), cfg)

	merged.id = nil
	merged.kind = nil

	return ix.ambient.Sanitise(kind, merged)
end
