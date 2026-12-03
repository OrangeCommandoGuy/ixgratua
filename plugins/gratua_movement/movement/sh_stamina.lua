local MOVEMENT = MOVEMENT

local MIRROR_STEP = 2
local EXHAUST_RECOVER = 0.35
local SPEND_GRACE = 0.05
local SPEND_VARS = {"Stamina", "Exhausted", "StamSpentTick"}

MOVEMENT:NetworkVar("Float", "Stamina")
MOVEMENT:NetworkVar("Int", "StamTick")
MOVEMENT:NetworkVar("Int", "StamSpentTick")
MOVEMENT:NetworkVar("Bool", "Exhausted")

function MOVEMENT:GetStamina(client, guard, receiver, context, registration)
	local max = ix.stamina.GetMax(client)
	if (!self:IsStaminaSpendCurrent(client, guard, receiver, context, registration)) then return end

	return self:PGet(client, "Stamina", max)
end

function MOVEMENT:IsExhausted(client)
	return self:PGet(client, "Exhausted", false) == true
end

function MOVEMENT:IsStaminaSpendCurrent(client, guard, receiver, context, registration)
	if (!guard) then return true end
	if (!guard(receiver, context) or client.ixMoveVarBindings != registration) then return false end
	if (ix.movement.list and !rawequal(ix.movement.list[self.id], self)) then return false end

	return !registration or self:HasPredictedBindings(client, SPEND_VARS, registration)
end

function MOVEMENT:SetStamina(client, value, guard, receiver, context, registration)
	local max = ix.stamina.GetMax(client)
	local clamped = math.Clamp(value, 0, max)

	if (!self:IsStaminaSpendCurrent(client, guard, receiver, context, registration)) then return false end
	if (self:PSet(client, "Stamina", clamped, guard, receiver, context, registration) == false) then return false end
	if (!self:IsStaminaSpendCurrent(client, guard, receiver, context, registration)) then return false end

	local exhausted = self:IsExhausted(client)
	if (!self:IsStaminaSpendCurrent(client, guard, receiver, context, registration)) then return false end

	if (exhausted) then
		local recover = ix.config.Get(ix.stamina.CONFIG_RECOVER, EXHAUST_RECOVER)
		if (!self:IsStaminaSpendCurrent(client, guard, receiver, context, registration)) then return false end

		if (clamped >= max * recover) then
			if (self:PSet(client, "Exhausted", false, guard, receiver, context, registration) == false) then return false end
			if (!self:IsStaminaSpendCurrent(client, guard, receiver, context, registration)) then return false end

			client.ixExhausted = false

			if (SERVER) then
				hook.Run("PlayerStaminaRecovered", client)
			end
		end
	elseif (clamped <= 0) then
		if (self:PSet(client, "Exhausted", true, guard, receiver, context, registration) == false) then return false end
		if (!self:IsStaminaSpendCurrent(client, guard, receiver, context, registration)) then return false end

		client.ixExhausted = true

		if (SERVER) then
			hook.Run("PlayerStaminaExhausted", client)
		end
	end

	if (!self:IsStaminaSpendCurrent(client, guard, receiver, context, registration)) then return false end
	if (!SERVER) then return true end

	local mirrored = client.ixStaminaMirror

	if (!mirrored or math.abs(mirrored - clamped) >= MIRROR_STEP
		or (clamped <= 0) != (mirrored <= 0) or clamped >= max) then
		client.ixStaminaMirror = clamped
		client:SetLocalVar("stm", clamped)
	end

	return self:IsStaminaSpendCurrent(client, guard, receiver, context, registration)
end

function MOVEMENT:Consume(client, amount, guard, receiver, context)
	if (amount <= 0) then return true end

	local registration = client.ixMoveVarBindings
	local enabled = ix.config.Get("staminaEnabled", true)
	if (!self:IsStaminaSpendCurrent(client, guard, receiver, context, registration)) then return false end
	if (!enabled) then return true end

	local current = self:GetStamina(client, guard, receiver, context, registration)
	if (current == nil or !self:IsStaminaSpendCurrent(client, guard, receiver, context, registration)) then return false end
	if (current < amount) then return false end

	if (self:SetStamina(client, current - amount, guard, receiver, context, registration) == false) then return false end

	local tick = ix.movement.Tick()
	if (!self:IsStaminaSpendCurrent(client, guard, receiver, context, registration)) then return false end
	if (self:PSet(client, "StamSpentTick", tick, guard, receiver, context, registration) == false) then return false end

	return true
end

function MOVEMENT:Restore(client, amount)
	if (amount <= 0) then return end

	self:SetStamina(client, self:GetStamina(client) + amount)
end

function MOVEMENT:SetupMove(client, mv, cmd)
	if (!ix.config.Get("staminaEnabled", true)) then return end

	local tick = ix.movement.Tick()

	if (tick <= self:PGet(client, "StamTick", 0)) then return end

	self:PSet(client, "StamTick", tick)

	local moveType = client:GetMoveType()

	if (!client:Alive() or moveType == MOVETYPE_NOCLIP or moveType == MOVETYPE_OBSERVER) then
		return
	end

	local dt = engine.TickInterval()
	local drain = ix.stamina.TotalDrain(client, mv)

	drain = ix.movement.RunGate("AdjustStaminaDrain", client, drain) or drain

	if (drain > 0) then
		self:SetStamina(client, self:GetStamina(client) - drain * dt)
		self:PSet(client, "StamSpentTick", tick)

		return
	end

	local delay = ix.config.Get(ix.stamina.CONFIG_DELAY, SPEND_GRACE)

	if ((tick - self:PGet(client, "StamSpentTick", 0)) <= ix.movement.TickAt(delay)) then
		return
	end

	local regen = ix.stamina.GetRegenRate(client)

	if (client:Crouching() or !client:OnGround()) then
		regen = regen * (client:Crouching()
			and ix.config.Get(ix.stamina.CONFIG_CROUCH, 1.5) or 1)
	end

	if (regen > 0) then
		self:SetStamina(client, self:GetStamina(client) + regen * dt)
	end
end

function MOVEMENT:PlayerSpawn(client)
	local max = ix.stamina.GetMax(client)

	self:PSet(client, "Stamina", max)
	self:PSet(client, "StamTick", 0)
	self:PSet(client, "StamSpentTick", 0)
	self:PSet(client, "Exhausted", false)

	client.ixExhausted = false

	if (SERVER) then
		client.ixStaminaMirror = nil
		client:SetLocalVar("stm", max)
	end
end
