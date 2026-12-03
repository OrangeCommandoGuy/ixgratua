local PLAYER = FindMetaTable("Player")
local ENTITY = FindMetaTable("Entity")

function PLAYER:IsAlbekor()
	return self:GetModel() == "models/epangelmatikes/revan/revan_opt.mdl"
end

function PLAYER:IsAllowedToPowerDodge()
	return self:IsAlbekor()
end

function PLAYER:IsAllowedToPowerJump()
	return self:IsAlbekor()
end

function PLAYER:IsGestureSlotBusy(slot)
	local tweens = self.tweens

	return tweens != nil and tweens["gestureWeight_"..tostring(slot)] != nil
end

function PLAYER:GetStamina()
	return ix.stamina.Get(self)
end

function PLAYER:HasStamina(amount)
	return ix.stamina.Has(self, amount)
end

function PLAYER:IsExhausted()
	return ix.stamina.IsExhausted(self)
end

function PLAYER:ConsumeStamina(amount)
	ix.stamina.Consume(self, amount)
end

function PLAYER:RestoreStamina(amount)
	ix.stamina.Restore(self, amount)
end

function PLAYER:GetMaxStamina()
	return ix.stamina.GetMax(self)
end

function PLAYER:GetStaminaFraction()
	return ix.stamina.GetFraction(self)
end

function PLAYER:GetStaminaRegenRate()
	return ix.stamina.GetRegenRate(self)
end

function PLAYER:IsMovementRestricted()
	return ix.movement.IsRestricted(self)
end

function PLAYER:GetMovementCap()
	return ix.movement.CapFor(self)
end

function PLAYER:GetMovementUnlocks()
	return ix.movement.GetUnlocks(self)
end

function PLAYER:MeetsMovementRequirement(id)
	return ix.movement.MeetsRequirement(self, id)
end

function PLAYER:CanUseMovement(id)
	return ix.movement.CanUse(self, id)
end

function PLAYER:RefreshMoveVars()
	ix.movement.RefreshVars(self)
end

local IX_MOVE_VAR_BASE = 0
local MAX_MOVE_VAR_SLOTS = 32

function PLAYER:RegisterMovementVar(registration, movement, var, index)
	local name = "ixMove_"..movement.id.."_"..var.name
	local dtVar = self.DTVar
	local data
	local capture = function(client, ...)
		local registered = dtVar(client, ...)

		if (client == self) then
			data = registered
		end

		return registered
	end
	self.DTVar = capture

	local success, err = pcall(self.NetworkVar, self, var.type, index, name)

	if (self.DTVar == capture) then
		self.DTVar = dtVar
	end

	if (!success) then
		error(err, 0)
	end

	if (!data or self.DTVar != dtVar) then return end

	registration.vars[name] = {
		registration = registration,
		movement = movement,
		name = name,
		index = index,
		varType = var.type,
		data = data,
		notify = data.Notify,
		get = self["Get"..name],
		set = self["Set"..name],
		rawGet = data.GetFunc,
		rawSet = data.SetFunc
	}
end

function PLAYER:IsMovementVarBindingCurrent(binding)
	local registration = istable(binding) and binding.registration
	if (!istable(registration) or !istable(registration.vars)
		or registration.client != self or self.ixMoveVarBindings != registration
		or self.dt != registration.dt or self.DTVar != registration.dtVar
		or self.NetworkVar != registration.networkVar or self.NetworkVarNotify != registration.networkVarNotify
		or registration.vars[binding.name] != binding) then return false end

	local movement = binding.movement
	local registered = ix.movement and ix.movement.list
	if (!istable(movement) or !istable(registered) or !rawequal(registered[movement.id], movement)) then return false end

	local data = binding.data
	if (!istable(data)) then return false end

	return self["Get"..binding.name] == binding.get and self["Set"..binding.name] == binding.set
		and data.name == binding.name and data.index == binding.index and data.typename == binding.varType
		and data.Notify == binding.notify and data.GetFunc == binding.rawGet and data.SetFunc == binding.rawSet
		and binding.rawGet == ENTITY["GetDT"..binding.varType]
		and binding.rawSet == ENTITY["SetDT"..binding.varType]
		and self["GetDT"..binding.varType] == binding.rawGet and self["SetDT"..binding.varType] == binding.rawSet
end

function PLAYER:GetMovementVarBinding(movement, name, registration)
	registration = registration or self.ixMoveVarBindings
	local vars = istable(registration) and registration.vars
	local binding = istable(vars) and vars["ixMove_"..movement.id.."_"..name]
	if (!istable(binding) or !rawequal(binding.movement, movement)
		or !PLAYER.IsMovementVarBindingCurrent(self, binding)) then return end

	return binding
end

function PLAYER:CommitMovementVar(binding, value, guard, receiver, context)
	if (!PLAYER.IsMovementVarBindingCurrent(self, binding) or !guard(receiver, context)
		or !PLAYER.IsMovementVarBindingCurrent(self, binding)) then return false end

	local old = binding.rawGet(self, binding.index)
	if (!guard(receiver, context) or !PLAYER.IsMovementVarBindingCurrent(self, binding)) then return false end

	for i = 1, #binding.notify do
		binding.notify[i](self, binding.name, old, value)

		if (!guard(receiver, context) or !PLAYER.IsMovementVarBindingCurrent(self, binding)) then return false end
	end

	if (!guard(receiver, context) or !PLAYER.IsMovementVarBindingCurrent(self, binding)) then return false end

	binding.rawSet(self, binding.index, value)

	return true
end

function PLAYER:SetupDataTables()
	local ordered = ix.movement and ix.movement.ordered or {}
	local slot = {
		Bool = IX_MOVE_VAR_BASE,
		Int = IX_MOVE_VAR_BASE,
		Float = IX_MOVE_VAR_BASE,
		Vector = IX_MOVE_VAR_BASE
	}
	local registered = 0
	local registration = {
		client = self,
		dt = self.dt,
		dtVar = self.DTVar,
		networkVar = self.NetworkVar,
		networkVarNotify = self.NetworkVarNotify,
		vars = {}
	}
	self.ixMoveVarBindings = registration

	for i = 1, #ordered do
		local movement = ordered[i]
		local vars = movement.predictedVars
		if (!vars) then continue end

		for j = 1, #vars do
			local var = vars[j]
			local index = slot[var.type]
			if (!index or index >= MAX_MOVE_VAR_SLOTS) then continue end

			PLAYER.RegisterMovementVar(self, registration, movement, var, index)
			slot[var.type] = index + 1
			registered = registered + 1
		end
	end

	self.ixMoveVars = registered
end
