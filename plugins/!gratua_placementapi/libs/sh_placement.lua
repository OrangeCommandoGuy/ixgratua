ix.placement = ix.placement or {}
ix.placement.stored = ix.placement.stored or {}

ix.placement.CAPABILITIES = {
	"rotate",
	"pitch",
	"roll",
	"axis",
	"scale",
	"snap",
	"collision",
	"continuous"
}

ix.placement.ROTATION_STEPS = {1, 5, 15, 45, 90}
ix.placement.AXIS_ORDER = {"z", "x", "y"}
ix.placement.DEFAULT_STEP = 45
ix.placement.FLOOR_NORMAL_Z = 0.7

function ix.placement.IsCapability(key)
	for i = 1, #ix.placement.CAPABILITIES do
		if (ix.placement.CAPABILITIES[i] == key) then
			return true
		end
	end

	return false
end

function ix.placement.IsRotationStep(value)
	for i = 1, #ix.placement.ROTATION_STEPS do
		if (ix.placement.ROTATION_STEPS[i] == value) then
			return true
		end
	end

	return false
end

function ix.placement.Validate(def)
	if (!istable(def)) then
		return false, "definition must be a table"
	end

	if (!isstring(def.class) or def.class == "") then
		return false, "class must be a non-empty string"
	end

	if (def.model != nil and !isstring(def.model)) then
		return false, "model must be a string"
	end

	for _, key in ipairs({"allowWalls", "allowCeilings", "requireGround"}) do
		if (def[key] != nil and type(def[key]) != "boolean") then
			return false, key.." must be a boolean"
		end
	end

	if (def.capabilities != nil) then
		if (!istable(def.capabilities)) then
			return false, "capabilities must be a table"
		end

		for key in pairs(def.capabilities) do
			if (!ix.placement.IsCapability(key)) then
				return false, "unknown capability: "..tostring(key)
			end
		end
	end

	if (def.maxDistance != nil and (!isnumber(def.maxDistance) or def.maxDistance <= 0)) then
		return false, "maxDistance must be a positive number"
	end

	if (def.rotationYaw != nil and !isnumber(def.rotationYaw)) then
		return false, "rotationYaw must be a number"
	end

	if (def.rotationStep != nil and !ix.placement.IsRotationStep(def.rotationStep)) then
		return false, "rotationStep must be one of the ROTATION_STEPS"
	end

	if (def.scaleMin != nil and (!isnumber(def.scaleMin) or def.scaleMin <= 0)) then
		return false, "scaleMin must be a positive number"
	end

	if (def.scaleMax != nil and (!isnumber(def.scaleMax) or def.scaleMax <= 0)) then
		return false, "scaleMax must be a positive number"
	end

	if (isnumber(def.scaleMin) and isnumber(def.scaleMax) and def.scaleMin > def.scaleMax) then
		return false, "scaleMin must not exceed scaleMax"
	end

	for _, key in ipairs({"OnValidate", "OnPlace", "CanStart", "GetModel", "OnGhostCreated", "OnGhostThink"}) do
		if (def[key] != nil and !isfunction(def[key])) then
			return false, key.." must be a function"
		end
	end

	return true
end

function ix.placement.Register(id, def)
	if (!isstring(id) or id == "") then
		ErrorNoHalt("[gratua] placement id must be a non-empty string\n")
		return false
	end

	local bValid, err = ix.placement.Validate(def)
	if (!bValid) then
		ErrorNoHalt("[gratua] placement '"..id.."' rejected: "..tostring(err).."\n")
		return false
	end

	local stored = {}

	for key, value in pairs(def) do
		stored[key] = value
	end

	stored.id = id
	stored.capabilities = istable(def.capabilities) and def.capabilities or {
		rotate = true,
		snap = true,
		collision = true
	}

	setmetatable(stored, ix.meta.placement)

	if (SERVER and isstring(stored.model) and util and isfunction(util.PrecacheModel)) then
		util.PrecacheModel(stored.model)
	end

	ix.placement.stored[id] = stored

	return stored
end

function ix.placement.Get(id)
	return ix.placement.stored[id]
end

function ix.placement.SeedEdges(record, down)
	if (!istable(record) or !istable(down)) then
		return record
	end

	for key, bDown in pairs(down) do
		record[key] = bDown == true
	end

	return record
end

function ix.placement.Edge(record, key, bDown)
	if (bDown and !record[key]) then
		record[key] = true
		return true
	end

	if (!bDown) then
		record[key] = false
	end

	return false
end

function ix.placement.CycleIndex(index, delta, count)
	if (count <= 0) then
		return 1
	end

	index = (tonumber(index) or 1) + (tonumber(delta) or 1)

	while (index > count) do
		index = index - count
	end

	while (index < 1) do
		index = index + count
	end

	return index
end

function ix.placement.NormalizeAngle(value)
	value = (tonumber(value) or 0) % 360

	if (value < 0) then
		value = value + 360
	end

	return value
end

function ix.placement.OffsetVector(offsets, forward, right, up)
	offsets = istable(offsets) and offsets or {}

	return forward * (tonumber(offsets.x) or 0)
		+ right * (tonumber(offsets.y) or 0)
		+ up * (tonumber(offsets.z) or 0)
end

ix.placement.LOCKED_KEYS = {IN_ATTACK, IN_ATTACK2, IN_USE, IN_RELOAD, IN_ZOOM}

function ix.placement.LockCommand(cmd)
	if (!cmd) then
		return
	end

	for i = 1, #ix.placement.LOCKED_KEYS do
		cmd:RemoveKey(ix.placement.LOCKED_KEYS[i])
	end
end

function ix.placement.Each()
	return pairs(ix.placement.stored)
end

function ix.placement.GetAll()
	return ix.placement.stored
end
