ix.actor = ix.actor or {}
ix.actor.presets = ix.actor.presets or {}

local math = math
local string = string
local table = table
local ipairs = ipairs
local pairs = pairs

ix.actor.CLASS = "gc_actor"
ix.actor.VENDOR_CLASS = "gc_vendor"
ix.actor.PRIVILEGE = "Helix - Manage Actors"

ix.actor.ACCENT = "amber"

ix.actor.MAX_NAME = 64
ix.actor.MAX_PREFIX = 32
ix.actor.MAX_LABEL = 64
ix.actor.MAX_PATH = 260
ix.actor.MAX_TEXT = 512
ix.actor.MAX_SEQUENCE = 64
ix.actor.MAX_TAGS = 8
ix.actor.MAX_SPEECHES = 24
ix.actor.MAX_SOUNDS = 12
ix.actor.MAX_IDLES = 12
ix.actor.MAX_BODYGROUPS = 32
ix.actor.MAX_SUBMATERIALS = 32
ix.actor.MAX_POSES = 32
ix.actor.MAX_BONES = 64
ix.actor.MAX_ITEMS = 8
ix.actor.MAX_HEALTH = 1000000

ix.actor.DEFAULT_MODEL = "models/humans/group01/male_02.mdl"
ix.actor.DEFAULT_COLOR = {255, 255, 255, 255}
ix.actor.DEFAULT_ITEM_BONE = "ValveBiped.Bip01_R_Hand"
ix.actor.ITEM_OFFSET_MAX = 256
ix.actor.ITEM_ANGLE_MAX = 360
ix.actor.ITEM_SCALE_MIN = 0.1
ix.actor.ITEM_SCALE_MAX = 10

ix.actor.COLLISION = {solid = true, debris = true, none = true}
ix.actor.DEATH = {ragdoll = true, anim = true, remove = true, keep = true}
ix.actor.SPEECH_MODE = {idle = true, use = true, manual = true}
ix.actor.USE_MODE = {dialogue = true, vendor = true, speech = true, none = true}

function ix.actor.IsActor(entity)
	if (!IsValid(entity)) then return false end

	local class = entity:GetClass()

	return class == ix.actor.CLASS or class == ix.actor.VENDOR_CLASS
end

function ix.actor.GetAll()
	local out = ents.FindByClass(ix.actor.CLASS)

	for _, vendor in ipairs(ents.FindByClass(ix.actor.VENDOR_CLASS)) do
		out[#out + 1] = vendor
	end

	return out
end

function ix.actor.CanManage(client)
	return IsValid(client) and CAMI.PlayerHasAccess(client, ix.actor.PRIVILEGE)
end

function ix.actor.SanitiseName(name)
	if (!isstring(name)) then return "" end

	name = string.Trim(name)
	if (name == "" or #name > ix.actor.MAX_NAME) then return "" end
	if (string.find(name, "[^%w_%-]")) then return "" end

	return name
end

function ix.actor.SanitisePrefix(prefix)
	if (!isstring(prefix)) then return "" end

	prefix = string.Trim(prefix)
	if (prefix == "" or #prefix > ix.actor.MAX_PREFIX) then return "" end
	if (string.find(prefix, "[^%w_%-]")) then return "" end

	return prefix
end

function ix.actor.MatchPrefix(cfg, prefix)
	prefix = ix.actor.SanitisePrefix(prefix)

	if (prefix == "" or !istable(cfg)) then return false end

	local stored = ix.actor.SanitisePrefix(cfg.prefix)
	if (stored != "") then return stored == prefix end

	local name = ix.actor.SanitiseName(cfg.name)
	return name != "" and string.sub(name, 1, #prefix) == prefix
end

function ix.actor.SanitiseText(text, maximum)
	if (!isstring(text)) then return "" end

	text = string.Trim(text)
	if (text == "") then return "" end

	return string.sub(text, 1, maximum or ix.actor.MAX_TEXT)
end

function ix.actor.SanitisePath(path)
	if (!isstring(path)) then return nil end

	path = string.Trim(path)
	if (path == "" or #path > ix.actor.MAX_PATH) then return nil end
	if (string.find(path, "..", 1, true)) then return nil end

	path = string.gsub(path, "\\", "/")
	path = string.gsub(path, "^/+", "")
	if (path == "") then return nil end

	return path
end

function ix.actor.SanitiseModel(path)
	path = ix.actor.SanitisePath(path)
	if (!path) then return nil end

	path = string.lower(path)
	if (!string.match(path, "^models/[%w_%-%./]+%.mdl$")) then return nil end

	return path
end

function ix.actor.SanitiseSequence(name)
	if (!isstring(name)) then return "" end

	name = string.Trim(name)
	if (name == "" or #name > ix.actor.MAX_SEQUENCE) then return "" end
	if (string.find(name, "[^%w_%-%.]")) then return "" end

	return name
end

function ix.actor.SanitiseMaterial(path)
	path = ix.actor.SanitisePath(path)
	if (!path) then return "" end

	path = string.lower(path)
	if (string.find(path, "[^%w_%-%./]")) then return "" end

	return path
end

function ix.actor.SanitiseTags(tags)
	local out = {}

	if (!istable(tags)) then return out end

	local seen = {}

	for _, tag in ipairs(tags) do
		local clean = ix.actor.SanitiseName(tag)

		if (clean != "" and !seen[clean]) then
			seen[clean] = true
			out[#out + 1] = clean

			if (#out >= ix.actor.MAX_TAGS) then break end
		end
	end

	return out
end

local function Number(value, lo, hi, fallback)
	return math.Clamp(tonumber(value) or fallback, lo, hi)
end

local function Integer(value, lo, hi, fallback)
	return math.floor(Number(value, lo, hi, fallback) + 0.5)
end

local function Range(value, lo, hi, fallbackLo, fallbackHi)
	local a, b

	if (istable(value)) then
		a = tonumber(value[1]) or fallbackLo
		b = tonumber(value[2]) or fallbackHi
	else
		a = tonumber(value) or fallbackLo
		b = a
	end

	a = math.Clamp(a, lo, hi)
	b = math.Clamp(b, lo, hi)

	if (b < a) then
		a, b = b, a
	end

	return {a, b}
end

ix.actor.Number = Number
ix.actor.Range = Range

local function SanitiseSequenceList(list, maximum)
	local out = {}

	if (!istable(list)) then return out end

	for _, entry in ipairs(list) do
		local clean = ix.actor.SanitiseSequence(entry)

		if (clean != "") then
			out[#out + 1] = clean

			if (#out >= maximum) then break end
		end
	end

	return out
end

local function SanitiseBodygroups(groups)
	local out = {}

	if (!istable(groups)) then return out end

	local count = 0

	for index, value in pairs(groups) do
		index = tonumber(index)
		value = tonumber(value)

		if (index and value and count < ix.actor.MAX_BODYGROUPS) then
			out[tostring(math.Clamp(math.floor(index), 0, 63))] = math.Clamp(math.floor(value), 0, 63)
			count = count + 1
		end
	end

	return out
end

local function SanitiseSubMaterials(subs)
	local out = {}

	if (!istable(subs)) then return out end

	local count = 0

	for index, value in pairs(subs) do
		index = tonumber(index)
		value = ix.actor.SanitiseMaterial(value)

		if (index and value != "" and count < ix.actor.MAX_SUBMATERIALS) then
			out[tostring(math.Clamp(math.floor(index), 0, 31))] = value
			count = count + 1
		end
	end

	return out
end

local function SanitiseColor(color)
	local out = {255, 255, 255, 255}

	if (!istable(color)) then return out end

	for index = 1, 4 do
		out[index] = Integer(color[index], 0, 255, out[index])
	end

	return out
end

local function SanitisePoses(poses)
	local out = {}

	if (!istable(poses)) then return out end

	local count = 0

	for name, value in pairs(poses) do
		if (count >= ix.actor.MAX_POSES) then break end

		local clean = ix.actor.SanitiseSequence(name)
		value = tonumber(value)

		if (clean != "" and value) then
			out[clean] = math.Clamp(value, -360, 360)
			count = count + 1
		end
	end

	return out
end

local function SanitiseSpeeches(list)
	local out = {}

	if (!istable(list)) then return out end

	for _, entry in ipairs(list) do
		if (!istable(entry)) then continue end

		local text = ix.actor.SanitiseText(entry.text, ix.actor.MAX_TEXT)
		local phrase = ix.actor.SanitiseName(entry.phrase)
		local sound = ix.actor.SanitisePath(entry.sound)

		if (text != "" or phrase != "" or sound) then
			out[#out + 1] = {
				text = text,
				phrase = phrase,
				sound = sound,
				gesture = ix.actor.SanitiseSequence(entry.gesture),
				bSubtitle = entry.bSubtitle != false and (text != "" or phrase != ""),
				level = Integer(entry.level, 0, 180, 75),
				pitch = Integer(entry.pitch, 1, 255, 100),
				volume = Number(entry.volume, 0, 1, 1)
			}

			if (#out >= ix.actor.MAX_SPEECHES) then break end
		end
	end

	return out
end

local function SanitiseSounds(list)
	local out = {}

	if (!istable(list)) then return out end

	for _, entry in ipairs(list) do
		if (!istable(entry)) then continue end

		local path = ix.actor.SanitisePath(entry.path)
		if (!path) then continue end

		out[#out + 1] = {
			path = path,
			every = Range(entry.every, 0.5, 3600, 20, 60),
			level = Integer(entry.level, 0, 180, 75),
			pitch = Range(entry.pitch, 1, 255, 95, 105),
			volume = Number(entry.volume, 0, 1, 1),
			chance = Number(entry.chance, 0, 1, 1)
		}

		if (#out >= ix.actor.MAX_SOUNDS) then break end
	end

	return out
end

local function Neutral(triple)
	return triple[1] == 0 and triple[2] == 0 and triple[3] == 0
end

function ix.actor.SanitiseBone(entry)
	if (!istable(entry)) then return nil end

	local angles = istable(entry.a) and entry.a or nil
	local pos = istable(entry.p) and entry.p or nil
	local bone = {}

	if (angles) then
		bone.a = {
			Number(angles[1], -360, 360, 0),
			Number(angles[2], -360, 360, 0),
			Number(angles[3], -360, 360, 0)
		}
	end

	if (pos) then
		bone.p = {
			Number(pos[1], -256, 256, 0),
			Number(pos[2], -256, 256, 0),
			Number(pos[3], -256, 256, 0)
		}
	end

	if (bone.a and Neutral(bone.a)) then
		bone.a = nil
	end

	if (bone.p and Neutral(bone.p)) then
		bone.p = nil
	end

	if (!bone.a and !bone.p) then return nil end

	return bone
end

local function SanitiseBones(bones)
	local out = {}

	if (!istable(bones)) then return out end

	local count = 0

	for name, entry in pairs(bones) do
		if (count >= ix.actor.MAX_BONES) then break end
		if (!isstring(name)) then continue end

		local clean = ix.actor.SanitiseText(name, ix.actor.MAX_NAME)
		if (clean == "") then continue end

		local bone = ix.actor.SanitiseBone(entry)

		if (bone) then
			out[clean] = bone
			count = count + 1
		end
	end

	return out
end

local function ItemNumber(value, minimum, maximum, fallback)
	value = tonumber(value)
	if (!value or value != value or math.abs(value) == math.huge) then return fallback end

	return math.Clamp(value, minimum, maximum)
end

local function ItemTriple(value, limit)
	if (!istable(value)) then return {0, 0, 0} end

	return {
		ItemNumber(value[1], -limit, limit, 0),
		ItemNumber(value[2], -limit, limit, 0),
		ItemNumber(value[3], -limit, limit, 0)
	}
end

local function ItemBone(value)
	if (value == nil) then return ix.actor.DEFAULT_ITEM_BONE end
	if (!isstring(value)) then return nil end

	value = string.Trim(value)
	if (value == "") then return ix.actor.DEFAULT_ITEM_BONE end
	if (#value > ix.actor.MAX_NAME or string.find(value, "%c")) then return nil end

	return value
end

function ix.actor.SanitiseItems(items, isValidModel)
	local out = {}
	if (items == nil) then return out, false end
	if (!istable(items)) then return out, true end

	local bRejected = false
	local count = 0

	for index = 1, ix.actor.MAX_ITEMS do
		local entry = items[index]
		if (entry == nil) then break end

		count = index
		if (!istable(entry)) then
			bRejected = true
			continue
		end

		local model = ix.actor.SanitiseModel(entry.model)
		local bone = ItemBone(entry.bone)
		if (!model or !bone) then
			bRejected = true
			continue
		end

		model = string.gsub(model, "/+", "/")
		if (string.find(model, "/./", 1, true) or (isValidModel and !isValidModel(model))) then
			bRejected = true
			continue
		end

		out[#out + 1] = {
			model = model,
			bone = bone,
			pos = ItemTriple(entry.pos, ix.actor.ITEM_OFFSET_MAX),
			ang = ItemTriple(entry.ang, ix.actor.ITEM_ANGLE_MAX),
			scale = ItemNumber(entry.scale, ix.actor.ITEM_SCALE_MIN, ix.actor.ITEM_SCALE_MAX, 1)
		}
	end

	if (isValidModel and !bRejected) then
		for key in pairs(items) do
			if (!isnumber(key) or key < 1 or key > count or key % 1 != 0) then
				return out, true
			end
		end
	end

	return out, bRejected
end

function ix.actor.SameItems(previous, items)
	if (#previous != #items) then return false end

	for index, item in ipairs(items) do
		local old = previous[index]
		if (old.model != item.model or old.bone != item.bone or old.scale != item.scale) then return false end

		for axis = 1, 3 do
			if (old.pos[axis] != item.pos[axis] or old.ang[axis] != item.ang[axis]) then return false end
		end
	end

	return true
end

function ix.actor.Sanitise(cfg)
	cfg = istable(cfg) and cfg or {}

	local out = {}

	out.name = ix.actor.SanitiseName(cfg.name)
	out.prefix = ix.actor.SanitisePrefix(cfg.prefix)
	out.label = ix.actor.SanitiseText(cfg.label, ix.actor.MAX_LABEL)
	out.tags = ix.actor.SanitiseTags(cfg.tags)
	out.preset = ix.actor.SanitiseName(cfg.preset)
	out.enabled = cfg.enabled != false

	out.model = ix.actor.SanitiseModel(cfg.model) or ix.actor.DEFAULT_MODEL
	out.skin = Integer(cfg.skin, 0, 31, 0)
	out.bodygroups = SanitiseBodygroups(cfg.bodygroups)
	out.subMaterials = SanitiseSubMaterials(cfg.subMaterials)
	out.material = ix.actor.SanitiseMaterial(cfg.material)
	out.color = SanitiseColor(cfg.color)
	out.bones = SanitiseBones(cfg.bones)
	out.poses = SanitisePoses(cfg.poses)
	out.scale = Number(cfg.scale, 0.1, 10, 1)
	out.items = ix.actor.SanitiseItems(cfg.items)

	out.sequence = ix.actor.SanitiseSequence(cfg.sequence)
	out.idleGestures = SanitiseSequenceList(cfg.idleGestures, ix.actor.MAX_IDLES)
	out.idleEvery = Range(cfg.idleEvery, 1, 3600, 8, 16)
	out.lookAtPlayers = cfg.lookAtPlayers == true
	out.lookRadius = Number(cfg.lookRadius, 64, 8192, 400)
	out.lookYaw = Number(cfg.lookYaw, -180, 180, 0)
	out.lookPitch = Number(cfg.lookPitch, -90, 90, 0)
	out.lookYawLimit = Number(cfg.lookYawLimit, 0, 180, 90)
	out.lookPitchLimit = Number(cfg.lookPitchLimit, 0, 90, 45)
	out.lookRate = Number(cfg.lookRate, 5, 720, 180)
	out.lookDeadband = Number(cfg.lookDeadband, 0, 30, 2)
	out.lookInterval = Number(cfg.lookInterval, 0.05, 5, 0.25)
	out.lookSpine = Number(cfg.lookSpine, 0, 1, 0)
	out.lookAim = Number(cfg.lookAim, 0, 1, 0)
	out.lookEyes = cfg.lookEyes != false

	out.speeches = SanitiseSpeeches(cfg.speeches)
	out.speechMode = ix.actor.SPEECH_MODE[cfg.speechMode] and cfg.speechMode or "idle"
	out.speechEvery = Range(cfg.speechEvery, 1, 3600, 25, 60)
	out.speechRange = Number(cfg.speechRange, 64, 8192, 512)
	out.speechChance = Number(cfg.speechChance, 0, 1, 1)

	out.sounds = SanitiseSounds(cfg.sounds)

	out.health = Integer(cfg.health, 1, ix.actor.MAX_HEALTH, 100)
	out.mortal = cfg.mortal == true
	out.deathMode = ix.actor.DEATH[cfg.deathMode] and cfg.deathMode or "ragdoll"
	out.deathSequence = ix.actor.SanitiseSequence(cfg.deathSequence)
	out.ragdollLife = Number(cfg.ragdollLife, 0, 3600, 60)
	out.respawn = cfg.respawn == true
	out.respawnDelay = Number(cfg.respawnDelay, 1, 86400, 60)

	out.collision = ix.actor.COLLISION[cfg.collision] and cfg.collision or "solid"
	out.hullWide = Number(cfg.hullWide, 0, 512, 0)
	out.hullTall = Number(cfg.hullTall, 0, 1024, 0)

	out.useMode = ix.actor.USE_MODE[cfg.useMode] and cfg.useMode or "none"
	out.dialogueID = ix.actor.SanitiseText(cfg.dialogueID, ix.actor.MAX_NAME)
	out.bNameplate = cfg.bNameplate != false

	if (out.useMode == "dialogue" and out.dialogueID == "") then
		out.useMode = "none"
	end

	if (out.useMode == "speech" and #out.speeches == 0) then
		out.useMode = "none"
	end

	return out
end

function ix.actor.Merge(preset, overrides)
	local out = {}

	for key, value in pairs(preset or {}) do
		out[key] = value
	end

	for key, value in pairs(overrides or {}) do
		if (value != nil) then
			out[key] = value
		end
	end

	return out
end

function ix.actor.ResolveConfig(cfg)
	cfg = istable(cfg) and cfg or {}

	local merged = ix.actor.Merge(ix.actor.GetPreset(cfg.preset), cfg)

	merged.id = nil
	merged.title = nil
	merged.bStored = nil

	return ix.actor.Sanitise(merged)
end

ix.actor.PREVIEW_TIME = 6
ix.actor.PREVIEW_FADE = 1
ix.actor.PREFIX_RADIUS = 512
ix.actor.MAX_PREFIX_RADIUS = 8192
ix.actor.LOS_RANGE = 4096
ix.actor.LOS_FOV = 100
ix.actor.CLEAR_TOKEN = "-"

function ix.actor.WithinCone(origin, forward, pos, range, fov)
	local delta = pos - origin
	local distance = delta:Length()

	if (distance > range) then return false end
	if (distance < 1) then return true end

	return forward:Dot(delta / distance) >= math.cos(math.rad(math.Clamp(fov, 1, 360) * 0.5))
end

function ix.actor.ReadPrefix(text)
	if (text == ix.actor.CLEAR_TOKEN) then return "" end

	return ix.actor.SanitisePrefix(text)
end

ix.actor.GROUP_STATE = {on = true, off = true, toggle = true, kill = true, revive = true}

ix.actor.SCOPE = {name = true, tag = true, prefix = true}

function ix.actor.SanitiseScope(scope)
	return ix.actor.SCOPE[scope] and scope or "name"
end

ix.actor.IDENTITY = {
	name = true,
	label = true,
	tags = true,
	preset = true,
	enabled = true,
	useMode = true,
	dialogueID = true
}

function ix.actor.Reseed(cfg)
	local out = {}

	for key in pairs(ix.actor.IDENTITY) do
		out[key] = cfg[key]
	end

	return out
end

function ix.actor.RegisterPreset(id, data)
	id = ix.actor.SanitiseName(id)
	if (id == "" or !istable(data)) then return end

	data.id = id
	data.title = ix.actor.SanitiseText(data.title, ix.actor.MAX_LABEL)

	if (data.title == "") then
		data.title = id
	end

	ix.actor.presets[id] = data

	return data
end

function ix.actor.GetPreset(id)
	return ix.actor.presets[ix.actor.SanitiseName(id)]
end

function ix.actor.GetPresetIDs()
	local out = {}

	for id in pairs(ix.actor.presets) do
		out[#out + 1] = id
	end

	table.sort(out)

	return out
end

function ix.actor.ResolveHull(modelMins, modelMaxs, wide, tall, scale)
	scale = Number(scale, 0.1, 10, 1)

	local minX, minY = modelMins.x * scale, modelMins.y * scale
	local maxX, maxY = modelMaxs.x * scale, modelMaxs.y * scale
	local floor = math.min(modelMins.z * scale, 0)
	local ceiling = modelMaxs.z * scale

	local halfWide = Number(wide, 0, 512, 0) * 0.5
	local height = Number(tall, 0, 1024, 0)

	if (halfWide > 0) then
		minX, minY, maxX, maxY = -halfWide, -halfWide, halfWide, halfWide
	end

	if (height > 0) then
		ceiling = floor + height
	end

	if (ceiling - floor < 1) then
		ceiling = floor + 1
	end

	if (maxX - minX < 1) then
		minX, maxX = -8, 8
	end

	if (maxY - minY < 1) then
		minY, maxY = -8, 8
	end

	return Vector(minX, minY, floor), Vector(maxX, maxY, ceiling)
end

ix.actor.LOOK_POSES = {
	head_yaw = {axis = "yaw", group = "head"},
	head_pitch = {axis = "pitch", group = "head"},
	spine_yaw = {axis = "yaw", group = "spine"},
	spine_pitch = {axis = "pitch", group = "spine"},
	body_yaw = {axis = "yaw", group = "spine"},
	body_pitch = {axis = "pitch", group = "spine"},
	chest_yaw = {axis = "yaw", group = "spine"},
	aim_yaw = {axis = "yaw", group = "aim"},
	aim_pitch = {axis = "pitch", group = "aim"}
}

function ix.actor.LookWeights(cfg)
	cfg = istable(cfg) and cfg or {}

	return {
		head = 1,
		spine = Number(cfg.lookSpine, 0, 1, 0),
		aim = Number(cfg.lookAim, 0, 1, 0)
	}
end

function ix.actor.LookPlan(params, cfg)
	local out = {}

	if (!istable(params)) then return out end

	local weights = ix.actor.LookWeights(cfg)

	for _, entry in ipairs(params) do
		local descriptor = istable(entry) and ix.actor.LOOK_POSES[entry.name]
		if (!descriptor) then continue end

		local weight = weights[descriptor.group] or 0
		if (weight <= 0) then continue end

		out[entry.name] = {
			axis = descriptor.axis,
			weight = weight,
			min = tonumber(entry.min) or -180,
			max = tonumber(entry.max) or 180
		}
	end

	return out
end

ix.actor.LOOK_SLACK = 12
ix.actor.LOOK_EASE_SCALE = 45

function ix.actor.LookAim(yaw, pitch, cfg, bLooking)
	cfg = istable(cfg) and cfg or {}

	yaw = math.NormalizeAngle((tonumber(yaw) or 0) + Number(cfg.lookYaw, -180, 180, 0))
	pitch = math.NormalizeAngle((tonumber(pitch) or 0) + Number(cfg.lookPitch, -90, 90, 0))

	local limit = Number(cfg.lookYawLimit, 0, 180, 90)

	if (bLooking) then
		limit = math.min(180, limit + ix.actor.LOOK_SLACK)
	end

	if (math.abs(yaw) > limit) then return 0, 0, false end

	local pitchLimit = Number(cfg.lookPitchLimit, 0, 90, 45)

	return yaw, math.Clamp(pitch, -pitchLimit, pitchLimit), true
end

function ix.actor.LookSettle(previous, yaw, pitch, deadband)
	if (!istable(previous)) then return yaw, pitch end

	deadband = math.max(0, tonumber(deadband) or 0)

	if (math.abs(yaw - previous[1]) <= deadband and math.abs(pitch - previous[2]) <= deadband) then
		return previous[1], previous[2]
	end

	return yaw, pitch
end

function ix.actor.LookEase(current, desired, delta, rate)
	current = tonumber(current) or 0
	desired = tonumber(desired) or 0
	delta = math.max(0, tonumber(delta) or 0)
	rate = math.max(1, tonumber(rate) or 180)

	if (delta <= 0) then return current end

	local move = (desired - current) * (1 - math.exp(-(rate / ix.actor.LOOK_EASE_SCALE) * delta))
	local cap = rate * delta

	return current + math.Clamp(move, -cap, cap)
end

ix.actor.STUDIO_LOOPING = 1

function ix.actor.SequenceLoops(flags)
	return math.floor(tonumber(flags) or 0) % 2 == ix.actor.STUDIO_LOOPING
end

function ix.actor.ShouldReloop(bLoops, bDead, sequence, idleSequence, cycle)
	if (bLoops != false or bDead) then return false end
	if (idleSequence == nil or sequence != idleSequence) then return false end

	return (tonumber(cycle) or 0) >= 1
end

ix.actor.GIZMO_SNAP_ANGLE = 15
ix.actor.GIZMO_SNAP_UNITS = 8
ix.actor.GIZMO_GRAB_PIXELS = 4
ix.actor.GIZMO_MIN_FACING = 0.12
ix.actor.GIZMO_MAX_STEP = 90

function ix.actor.SnapTo(value, step)
	value = tonumber(value) or 0
	step = tonumber(step) or 0

	if (step <= 0) then return value end

	return math.Round(value / step) * step
end

function ix.actor.AngleDelta(now, previous)
	local delta = math.NormalizeAngle((tonumber(now) or 0) - (tonumber(previous) or 0))

	if (math.abs(delta) > ix.actor.GIZMO_MAX_STEP) then return 0 end

	return delta
end

local function SameMap(a, b)
	for key, value in pairs(a) do
		if (b[key] != value) then return false end
	end

	for key, value in pairs(b) do
		if (a[key] != value) then return false end
	end

	return true
end

local function SameColor(a, b)
	for index = 1, 4 do
		if ((tonumber(a[index]) or 255) != (tonumber(b[index]) or 255)) then return false end
	end

	return true
end

function ix.actor.AppearanceDelta(live, cfg)
	live = istable(live) and live or {}
	cfg = istable(cfg) and cfg or {}

	local out

	local function Mark(key, value)
		out = out or {}
		out[key] = value
	end

	if (live.skin and live.skin != (tonumber(cfg.skin) or 0)) then
		Mark("skin", live.skin)
	end

	if (istable(live.bodygroups)
		and !SameMap(live.bodygroups, istable(cfg.bodygroups) and cfg.bodygroups or {})) then
		Mark("bodygroups", live.bodygroups)
	end

	if (istable(live.subMaterials)
		and !SameMap(live.subMaterials, istable(cfg.subMaterials) and cfg.subMaterials or {})) then
		Mark("subMaterials", live.subMaterials)
	end

	if (isstring(live.material) and live.material != (isstring(cfg.material) and cfg.material or "")) then
		Mark("material", live.material)
	end

	if (istable(live.color)
		and !SameColor(live.color, istable(cfg.color) and cfg.color or ix.actor.DEFAULT_COLOR)) then
		Mark("color", live.color)
	end

	return out
end

ix.actor.SEVERITY_ERROR = "error"
ix.actor.SEVERITY_WARN = "warn"

local function Issue(out, section, severity, phrase, arg)
	out[#out + 1] = {section = section, severity = severity, phrase = phrase, arg = arg}
end

function ix.actor.Lint(cfg, probe)
	local out = {}

	if (!istable(cfg)) then return out end

	probe = istable(probe) and probe or {}

	local hasSequence = probe.HasSequence
	local hasDialogue = probe.HasDialogue

	if (ix.actor.SanitiseName(cfg.name) == "") then
		Issue(out, "identity", "warn", "actorIssueName")
	end

	for _, tag in ipairs(istable(cfg.tags) and cfg.tags or {}) do
		if (tag != "" and ix.actor.SanitiseName(tag) == "") then
			Issue(out, "identity", "warn", "actorIssueTag", tag)

			break
		end
	end

	if (!ix.actor.SanitiseModel(cfg.model)) then
		Issue(out, "appearance", "error", "actorIssueModel")
	end

	if (hasSequence) then
		if (isstring(cfg.sequence) and cfg.sequence != "" and !hasSequence(cfg.sequence)) then
			Issue(out, "behaviour", "warn", "actorIssueSequence", cfg.sequence)
		end

		for _, sequence in ipairs(istable(cfg.idleGestures) and cfg.idleGestures or {}) do
			if (sequence != "" and !hasSequence(sequence)) then
				Issue(out, "behaviour", "warn", "actorIssueSequence", sequence)
			end
		end
	end

	local speeches = istable(cfg.speeches) and cfg.speeches or {}

	for index, entry in ipairs(speeches) do
		if (!istable(entry)) then continue end

		local bText = ix.actor.SanitiseText(entry.text, ix.actor.MAX_TEXT) != ""
			or ix.actor.SanitiseName(entry.phrase) != ""
		local bSound = ix.actor.SanitisePath(entry.sound) != nil

		if (!bText and !bSound) then
			Issue(out, "speech", "error", "actorIssueSpeechEmpty", index)
		elseif (!bText and entry.bSubtitle != false) then
			Issue(out, "speech", "warn", "actorIssueSpeechCaption", index)
		end

		if (hasSequence and isstring(entry.gesture) and entry.gesture != ""
			and !hasSequence(entry.gesture)) then
			Issue(out, "speech", "warn", "actorIssueSequence", entry.gesture)
		end
	end

	if (cfg.speechMode == "idle" and #speeches == 0) then
		Issue(out, "speech", "warn", "actorIssueNoLines")
	end

	for index, entry in ipairs(istable(cfg.sounds) and cfg.sounds or {}) do
		if (istable(entry) and !ix.actor.SanitisePath(entry.path)) then
			Issue(out, "sounds", "error", "actorIssueSoundEmpty", index)
		end
	end

	if (cfg.mortal and cfg.deathMode == "anim") then
		local sequence = isstring(cfg.deathSequence) and cfg.deathSequence or ""

		if (sequence == "") then
			Issue(out, "life", "warn", "actorIssueDeathSequence")
		elseif (hasSequence and !hasSequence(sequence)) then
			Issue(out, "life", "warn", "actorIssueSequence", sequence)
		end
	end

	if (cfg.useMode == "dialogue") then
		local defID = isstring(cfg.dialogueID) and cfg.dialogueID or ""

		if (defID == "") then
			Issue(out, "use", "error", "actorIssueDialogueEmpty")
		elseif (hasDialogue and !hasDialogue(defID)) then
			Issue(out, "use", "error", "actorIssueDialogueUnknown", defID)
		end
	elseif (cfg.useMode == "speech" and #speeches == 0) then
		Issue(out, "use", "error", "actorIssueUseSpeech")
	end

	return out
end

function ix.actor.WorstIssue(issues, section)
	local worst

	for _, issue in ipairs(istable(issues) and issues or {}) do
		if (section and issue.section != section) then continue end
		if (issue.severity == ix.actor.SEVERITY_ERROR) then return ix.actor.SEVERITY_ERROR end

		worst = ix.actor.SEVERITY_WARN
	end

	return worst
end

function ix.actor.HasAuthoredHull(cfg)
	return (tonumber(cfg and cfg.hullWide) or 0) > 0 or (tonumber(cfg and cfg.hullTall) or 0) > 0
end

ix.actor.PHYSICS_COVERAGE = 0.7

function ix.actor.PhysicsFits(physMins, physMaxs, modelMins, modelMaxs)
	if (!physMins or !physMaxs or !modelMins or !modelMaxs) then return false end

	local modelHeight = modelMaxs.z - modelMins.z

	if (modelHeight < 1) then return true end

	return ((physMaxs.z - physMins.z) / modelHeight) >= ix.actor.PHYSICS_COVERAGE
end
