ix.movement = ix.movement or {}
ix.movement.list = ix.movement.list or {}

ix.movement.ordered = ix.movement.ordered or {}

function ix.movement:IncludeInList(id, movementObject)
	if (!movementObject) then
		return
	end

	ix.movement.list[id] = movementObject
end

function ix.movement.Get(id)
	return ix.movement.list[id]
end

local function RebuildOrdered()
	local arr = {}

	for _, movement in pairs(ix.movement.list) do
		arr[#arr + 1] = movement
	end

	table.sort(arr, function(a, b) return a.id < b.id end)

	ix.movement.ordered = arr
end

local HOOKS = {
	{method = "StartCommand",      event = "StartCommand",      kind = "fanout", gated = true, restrict = "preCommand"},
	{method = "SetupMove",         event = "SetupMove",         kind = "move",   gated = true, restrict = "postMove"},
	{method = "Move",              event = "Move",              kind = "move",   gated = true, restrict = "postMove"},
	{method = "OnPlayerHitGround", event = "OnPlayerHitGround", kind = "fanout"},
	{method = "OnPlayerJump",      event = "OnPlayerJump",      kind = "fanout"},
	{method = "EntityTakeDamage",  event = "EntityTakeDamage",  kind = "damage"},
	{method = "CreateMove",        event = "CreateMove",        kind = "create", gated = true, restrict = "preCommand"},
	{method = "PlayerSpawn",       event = "PlayerSpawn",       kind = "fanout"},
	{method = "CalcMainActivity",  event = "CalcMainActivity",  kind = "return", gated = true}
}

local EMPTY = {}

local HOOK_METHODS = {"Action"}

for _, info in ipairs(HOOKS) do
	HOOK_METHODS[#HOOK_METHODS + 1] = info.method
end

local function Resolve(gated, client)
	if (!gated) then return nil end

	local get = ix.movement.GetUnlocks

	return get and get(client) or nil
end

local function Ragdolled(client)
	if (SERVER) then
		return IsValid(client.ixRagdoll)
	end

	return client.GetLocalVar and client:GetLocalVar("ragdoll") != nil
end

local function ResetForRagdoll(client, down)
	if (!SERVER or down == client.ixMoveRagdolled) then return end

	client.ixMoveRagdolled = down

	if (!down) then return end

	for _, movement in pairs(ix.movement.list) do
		if (isfunction(movement.PlayerSpawn)) then
			movement:PlayerSpawn(client)
		end
	end
end

local function Gates(gated, client)
	if (!gated) then return nil, false end

	local ragdolled = Ragdolled(client)
	ResetForRagdoll(client, ragdolled)

	return Resolve(gated, client), ragdolled
end

local function AddDispatcher(info)
	local event = info.event
	local method = info.method
	local kind = info.kind
	local gated = info.gated
	local restrict = info.restrict
	local identifier = "ixMovementDispatch."..event

	if (kind == "move") then
		hook.Add(event, identifier, function(client, mv, cmd)
			local ordered = ix.movement.ordered
			local granted, ragdolled = Gates(gated, client)
			local baseline = ix.movement.BASELINE or EMPTY

			for i = 1, #ordered do
				local movement = ordered[i]
				local fn = movement[method]

				if (isfunction(fn) and !ragdolled and (!granted or baseline[movement.id] or granted[movement.id])) then
					fn(movement, client, mv, cmd)
				end
			end

			if (restrict and ix.movement.IsRestricted(client)) then
				ix.movement.RestrictMove(client, mv)
			end
		end)
	elseif (kind == "damage") then
		hook.Add(event, identifier, function(target, dmginfo)
			if (!IsValid(target) or !target:IsPlayer()) then
				return
			end

			local ordered = ix.movement.ordered

			for i = 1, #ordered do
				local movement = ordered[i]
				local fn = movement[method]

				if (isfunction(fn)) then
					fn(movement, target, dmginfo)
				end
			end
		end)
	elseif (kind == "create") then
		if (!CLIENT) then
			return
		end

		hook.Add(event, identifier, function(cmd)
			local client = LocalPlayer()

			if (!IsValid(client)) then
				return
			end

			if (restrict) then
				ix.movement.ApplyCommandRestrictions(client, cmd)
			end

			local ordered = ix.movement.ordered
			local granted, ragdolled = Gates(gated, client)
			local baseline = ix.movement.BASELINE or EMPTY

			for i = 1, #ordered do
				local movement = ordered[i]
				local fn = movement[method]

				if (isfunction(fn) and !ragdolled and (!granted or baseline[movement.id] or granted[movement.id])) then
					fn(movement, client, cmd)
				end
			end
		end)
	elseif (kind == "return") then
		hook.Add(event, identifier, function(client, velocity)
			local ordered = ix.movement.ordered
			local granted, ragdolled = Gates(gated, client)
			local baseline = ix.movement.BASELINE or EMPTY

			for i = 1, #ordered do
				local movement = ordered[i]
				local fn = movement[method]

				if (isfunction(fn) and !ragdolled and (!granted or baseline[movement.id] or granted[movement.id])) then
					local act, seq = fn(movement, client, velocity)

					if (act != nil) then
						return act, seq
					end
				end
			end
		end)
	else
		hook.Add(event, identifier, function(client, a, b, c)
			if (restrict) then
				ix.movement.ApplyCommandRestrictions(client, a)
			end

			local ordered = ix.movement.ordered
			local granted, ragdolled = Gates(gated, client)
			local baseline = ix.movement.BASELINE or EMPTY

			for i = 1, #ordered do
				local movement = ordered[i]
				local fn = movement[method]

				if (isfunction(fn) and !ragdolled and (!granted or baseline[movement.id] or granted[movement.id])) then
					fn(movement, client, a, b, c)
				end
			end
		end)
	end
end

function ix.movement.UnwireHooks(id)
	if (ix.movement.list[id]) then
		ix.movement.list[id] = nil
		RebuildOrdered()
	end
end

function ix.movement.WireHooks(movement)
	RebuildOrdered()
end

function ix.movement:Register(uniqueID, path)
	if (!uniqueID or type(uniqueID) != "string") then
		ErrorNoHalt("Attempted to register movement without valid uniqueID.")
		return
	end

	if (uniqueID) then
		MOVEMENT = ix.movement.list[uniqueID] or setmetatable({}, ix.meta.movement)
		MOVEMENT.id = uniqueID

		MOVEMENT.predictedVars = nil

		for i = 1, #HOOK_METHODS do
			MOVEMENT[HOOK_METHODS[i]] = nil
		end

		if (path) then
			ix.util.Include(path)
		end

		for i = 1, #HOOK_METHODS do
			local method = HOOK_METHODS[i]

			MOVEMENT[method] = MOVEMENT[method] or false
		end

		if (!ix.movement.list[uniqueID]) then
			ix.movement:IncludeInList(uniqueID, MOVEMENT)
		end

		ix.movement.WireHooks(MOVEMENT)

		MOVEMENT = nil
	end
end

function ix.movement.Load(path)
	local uniqueID = path:match("sh_([_%w]+)%.lua")

	if (uniqueID) then
		ix.movement:Register(uniqueID, path)
	end
end

function ix.movement.LoadFrom(directory)
	local files, _ = file.Find(directory.."/*", "LUA")

	for _, v in ipairs(files) do
		ix.movement.Load(directory.."/"..v)
	end
end

for _, info in ipairs(HOOKS) do
	AddDispatcher(info)
end

for id in pairs(ix.movement.list) do
	for _, info in ipairs(HOOKS) do
		hook.Remove(info.event, "ixMovement."..id)
	end
end

RebuildOrdered()
