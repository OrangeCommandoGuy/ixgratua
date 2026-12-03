ix.doorlock = ix.doorlock or {}

ix.doorlock.CLASS = "ix_gc_3d2d_keypad"
ix.doorlock.PRIVILEGE = "Helix - Manage Door Locks"
ix.doorlock.MAX_NAME_LENGTH = 64
ix.doorlock.MAX_TARGET_NAME_LENGTH = 128
ix.doorlock.MAX_LINKS = 32
ix.doorlock.MAX_RELOCK_DELAY = 300
ix.doorlock.MAX_MAP_ID = 2147483647
ix.doorlock.MAX_REQUEST_LENGTH = 64
ix.doorlock.ATTEMPT_DELAY = 0.25
ix.doorlock.ADMIN_DELAY = 0.25
ix.doorlock.DEFAULT_SECURITY_LEVEL = 5
ix.doorlock.DOOR_CLASSES = {
	func_door = true,
	func_door_rotating = true,
	prop_door_rotating = true
}

function ix.doorlock.IsFinite(value)
	return isnumber(value) and value == value and value > -math.huge and value < math.huge
end

function ix.doorlock.IsKeypad(entity)
	return IsValid(entity) and entity:GetClass() == ix.doorlock.CLASS
end

function ix.doorlock.GetAll()
	return ents.FindByClass(ix.doorlock.CLASS)
end

function ix.doorlock.ValidateConfig(config)
	if (!istable(config)) then return nil, "kpInvalidConfig" end
	if (!isstring(config.name) or #config.name > ix.doorlock.MAX_NAME_LENGTH
		or config.name:find("%c")) then return nil, "kpInvalidName" end
	if (!isstring(config.code) or !config.code:match("^%d%d%d%d$")) then
		return nil, "kpInvalidCode"
	end

	local level = config.securityLevel

	if (!ix.doorlock.IsFinite(level) or level != math.floor(level)
		or level < 1 or level > #ix.sinecode.complexity) then return nil, "kpInvalidLevel" end
	if (!ix.doorlock.IsFinite(config.relockDelay) or config.relockDelay < 0
		or config.relockDelay > ix.doorlock.MAX_RELOCK_DELAY) then return nil, "kpInvalidDelay" end

	for _, key in ipairs({"allowHacking", "startLocked", "exclusive"}) do
		if (type(config[key]) != "boolean") then return nil, "kpInvalidConfig" end
	end

	return {
		name = config.name,
		code = config.code,
		securityLevel = level,
		allowHacking = config.allowHacking,
		startLocked = config.startLocked,
		relockDelay = config.relockDelay,
		exclusive = config.exclusive
	}
end

function ix.doorlock.ValidateLinks(links)
	if (!istable(links)) then return nil, "kpInvalidLinks" end

	local clean, seen = {}, {}
	local count = 0

	for index, locator in pairs(links) do
		count = count + 1

		if (count > ix.doorlock.MAX_LINKS) then return nil, "kpTooManyLinks" end

		if (!isnumber(index) or index != math.floor(index) or index < 1
			or index > ix.doorlock.MAX_LINKS or !istable(locator)) then return nil, "kpInvalidLinks" end
		if (!ix.doorlock.IsFinite(locator.mapID) or locator.mapID != math.floor(locator.mapID)
			or locator.mapID < 0 or locator.mapID > ix.doorlock.MAX_MAP_ID) then
			return nil, "kpInvalidTarget"
		end

		if (!isstring(locator.class) or !ix.doorlock.DOOR_CLASSES[locator.class]) then
			return nil, "kpInvalidTarget"
		end

		if (!isstring(locator.name) or #locator.name > ix.doorlock.MAX_TARGET_NAME_LENGTH
			or locator.name:find("%c") or seen[locator.mapID]) then return nil, "kpInvalidLinks" end

		seen[locator.mapID] = true
		clean[index] = {mapID = locator.mapID, class = locator.class, name = locator.name}
	end

	for index = 1, count do
		if (!clean[index]) then return nil, "kpInvalidLinks" end
	end

	return clean
end
