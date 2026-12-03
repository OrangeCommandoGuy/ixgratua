ix.movement = ix.movement or {}

function ix.movement.RunGate(event, a, b, c, d)
	local getTable = hook.GetTable

	if (!getTable) then
		return hook.Run(event, a, b, c, d)
	end

	local consumers = HOOKS_CACHE
	consumers = consumers and consumers[event]

	if (consumers and next(consumers) != nil) then
		return hook.Run(event, a, b, c, d)
	end

	if (Schema and Schema[event] != nil) then
		return hook.Run(event, a, b, c, d)
	end

	consumers = getTable()
	consumers = consumers and consumers[event]

	if (consumers and next(consumers) != nil) then
		return hook.Run(event, a, b, c, d)
	end

	local gm = GAMEMODE or GM

	if (gm and gm[event] != nil) then
		return hook.Run(event, a, b, c, d)
	end

	return nil
end

function ix.movement.Tick()
	return math.Round(CurTime() / engine.TickInterval())
end

function ix.movement.TickAt(seconds)
	return math.Round(seconds / engine.TickInterval())
end

function ix.movement.State(client, id, name, default)
	local get = client["GetixMove_"..id.."_"..name]

	if (get) then
		return get(client)
	end

	return default
end

function ix.movement.MarkJump(client)
	local get = ix.movement.Get
	local anims = get and get("animations")

	if (anims and anims.PSet) then
		anims:PSet(client, "JumpTick", ix.movement.Tick())
	end
end

local MOVEMENT = ix.meta.movement or {}
MOVEMENT.__index = MOVEMENT
MOVEMENT.id = ""
MOVEMENT.StartCommand = false
MOVEMENT.SetupMove = false
MOVEMENT.Move = false
MOVEMENT.Action = false
MOVEMENT.OnPlayerHitGround = false
MOVEMENT.OnPlayerJump = false
MOVEMENT.EntityTakeDamage = false
MOVEMENT.CreateMove = false
MOVEMENT.PlayerSpawn = false
MOVEMENT.CalcMainActivity = false

MOVEMENT.predictedVars = false

function MOVEMENT:__tostring()
	return "MOVEMENT-"..self.id
end

function MOVEMENT:__eq(other)
	return self:GetID() == other:GetID()
end

function MOVEMENT:GetID()
	return self.id
end

function MOVEMENT:NetworkVar(varType, name)
	self.predictedVars = self.predictedVars or {}
	self.predictedVars[#self.predictedVars + 1] = {type = varType, name = name}
end

function MOVEMENT:PGet(client, name, default)
	local get = client["GetixMove_"..self.id.."_"..name]

	if (get) then
		return get(client)
	end

	return default
end

function MOVEMENT:PGetEx(client, name, id, default)
	local get = client["GetixMove_"..id.."_"..name]

	if (get) then
		return get(client)
	end

	return default
end

function MOVEMENT:HasPredictedBindings(client, names, registration)
	local playerMeta = FindMetaTable("Player")
	if (!playerMeta.GetMovementVarBinding) then return false end

	for i = 1, #names do
		if (!playerMeta.GetMovementVarBinding(client, self, names[i], registration)) then return false end
	end

	return true
end

function MOVEMENT:PSet(client, name, value, guard, receiver, context, registration)
	if (guard) then
		local playerMeta = FindMetaTable("Player")
		if (!playerMeta.GetMovementVarBinding or !playerMeta.CommitMovementVar) then return false end

		local binding = playerMeta.GetMovementVarBinding(client, self, name, registration)
		if (!binding) then return false end

		return playerMeta.CommitMovementVar(client, binding, value, guard, receiver, context)
	end

	local set = client["SetixMove_"..self.id.."_"..name]

	if (set) then
		set(client, value)
	end
end

ix.meta.movement = MOVEMENT
