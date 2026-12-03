local INPUT_INTERVAL = 0.05
local SABER_MOVE_SLOT = 0
local SABER_START_SLOT = 2
local SABER_END_SLOT = 3
local SABER_CHAIN_SLOT = 0
local ENTITY = FindMetaTable("Entity")
local PLAYER = FindMetaTable("Player")
local NativeIsValid = ENTITY.IsValid
local NativeGetOwner = ENTITY.GetOwner
local NativeGetModel = ENTITY.GetModel
local NativeGetDTString = ENTITY.GetDTString
local NativeGetDTFloat = ENTITY.GetDTFloat
local NativeGetDTInt = ENTITY.GetDTInt
local NativeSetDTString = ENTITY.SetDTString
local NativeSetDTFloat = ENTITY.SetDTFloat
local NativeSetDTInt = ENTITY.SetDTInt
local NativeGetActiveWeapon = PLAYER.GetActiveWeapon
local NativeAlive = PLAYER.Alive
local NativeCurTime = CurTime

function SWEP:CaptureSaberCombatMove()
	local owner = NativeGetOwner(self)
	if (!NativeIsValid(owner)) then return end

	return {
		owner = owner,
		model = NativeGetModel(owner),
		moveID = NativeGetDTString(self, SABER_MOVE_SLOT),
		start = NativeGetDTFloat(self, SABER_START_SLOT),
		deadline = NativeGetDTFloat(self, SABER_END_SLOT),
		chainCount = NativeGetDTInt(self, SABER_CHAIN_SLOT),
		hitSet = self.saberHitSet,
		operation = owner.nbSaber,
		action = owner.nbAction,
		labRunID = owner.nbLabRunID,
		labGeneration = owner.nbLabGeneration
	}
end

function SWEP:IsSaberCombatMoveCurrent(epoch)
	local owner = epoch and epoch.owner
	if (!owner or !NativeIsValid(self) or !NativeIsValid(owner)
		or NativeGetOwner(self) != owner or NativeGetActiveWeapon(owner) != self
		or !NativeAlive(owner) or NativeGetModel(owner) != epoch.model
		or NativeGetDTString(self, SABER_MOVE_SLOT) != epoch.moveID
		or NativeGetDTFloat(self, SABER_START_SLOT) != epoch.start
		or NativeGetDTFloat(self, SABER_END_SLOT) != epoch.deadline
		or NativeGetDTInt(self, SABER_CHAIN_SLOT) != epoch.chainCount) then return false end

	return self.saberHitSet == epoch.hitSet and owner.nbSaber == epoch.operation
		and owner.nbAction == epoch.action and owner.nbLabRunID == epoch.labRunID
		and owner.nbLabGeneration == epoch.labGeneration and !owner.nbLabFrozen
		and !owner.nbStunned and !owner.ixEventSuspended and !owner.ixStaggered
end

local IsSaberCombatMoveCurrent = SWEP.IsSaberCombatMoveCurrent

function SWEP:CanSaberCombat()
	local owner = self:GetOwner()
	if (!IsValid(owner) or !owner:IsPlayer() or !owner:Alive()) then return false end
	if (owner:GetActiveWeapon() != self or !owner:IsWepRaised()) then return false end
	if (owner:InVehicle() or owner:IsRestricted() or owner.ixStaggered) then return false end
	if (owner:GetMoveType() != MOVETYPE_WALK or owner:WaterLevel() >= 2) then return false end
	if (owner:GetLocalVar("ragdoll") != nil) then return false end
	if (!self:CanSaberAnimation(false)) then return false end
	if (owner.GetCharacter and !owner:GetCharacter()) then return false end
	if (owner.CanShootWeapon and !owner:CanShootWeapon()) then return false end
	if (hook.Run("CanPlayerMelee", owner) == false) then return false end

	if (ix.movement and ix.movement.AreActionsRestricted(owner)) then return false end

	return true
end

function SWEP:SupportsSaberMove(moveID)
	local _, binding = self:GetSaberMove(moveID)
	local owner = self:GetOwner()
	if (!binding or !IsValid(owner)) then return false end

	return owner:LookupSequence(binding.Sequence) > 0
end

function SWEP:GetRequestedSaberAttack()
	local command = self:GetOwner():GetCurrentCommand()
	if (!command) then return "LS_A_T2B" end

	return self:SelectSaberDirection(command:GetForwardMove(), command:GetSideMove())
end

function SWEP:HasSaberStamina(amount)
	if (!ix.config.Get("staminaEnabled", true)) then return true end

	return ix.stamina.Get(self:GetOwner()) >= amount
end

function SWEP:SetSaberCombatMove(moveID, held, epoch)
	epoch = epoch or self:CaptureSaberCombatMove()
	if (!epoch) then return false end

	local move = self:GetSaberMove(moveID)
	if (!move or !self:SupportsSaberMove(moveID)) then return false end

	local duration = self:GetSaberDuration(moveID)
	if (!isnumber(duration) or !(duration > 0 and duration < math.huge)
		or !self:CanSaberCombat() or (epoch.qualify and !epoch.qualify(self, epoch))) then return false end

	if (move.Family == "attack") then
		if (!IsSaberCombatMoveCurrent(self, epoch)
			or !ix.stamina.Consume(epoch.owner, self.saberStamina)) then return false end
	end

	if ((epoch.current and !epoch.current(self, epoch))
		or !IsSaberCombatMoveCurrent(self, epoch)) then return false end

	local now = NativeCurTime()
	NativeSetDTString(self, SABER_MOVE_SLOT, moveID)
	NativeSetDTFloat(self, SABER_START_SLOT, now)
	NativeSetDTFloat(self, SABER_END_SLOT, (held or moveID == "LS_READY") and 0 or now + duration)
	self.saberHitSet = nil
	self.saberPreviousBlade = nil
	self.saberQueuedAttack = nil

	if (moveID == "LS_READY") then
		NativeSetDTInt(self, SABER_CHAIN_SLOT, 0)
	elseif (move.Family == "attack") then
		NativeSetDTInt(self, SABER_CHAIN_SLOT, epoch.chainCount + 1)
		self.saberHitSet = {}
		self:DoSwingFX({windup = 0, active = duration, trailColor = self.saberTrailColor})
		self:PlayMoveSound(self.swingSounds)
	elseif (move.Family == "start" or move.Family == "transition") then
		hook.Run("ixMeleeWindup", epoch.owner, duration, self)
	end

	return true
end

function SWEP:RequestSaberAttack()
	if (!self:CanSaberCombat() or self:IsGuardBroken() or self:GetGuarding()) then return false end

	local owner = self:GetOwner()
	local requestedID = self:GetRequestedSaberAttack()
	local currentID = self:GetSaberMoveID()
	local current = self:GetSaberMove(currentID)
	if (!current) then return false end
	if (owner:KeyDown(IN_ATTACK2)) then return false end

	self:SetNextPrimaryFire(CurTime() + INPUT_INTERVAL)

	if (current.Family == "attack") then
		local bufferAt = self:GetSaberStart() + self:GetSaberDuration(currentID) * self.saberBufferFraction

		if (owner:KeyPressed(IN_ATTACK) and CurTime() >= bufferAt and CurTime() < self:GetSaberEnd()) then
			self.saberQueuedAttack = requestedID
		end

		return false
	end

	if (currentID != "LS_READY" or !self:HasSaberStamina(self.saberStamina)) then return false end

	local startID = self:GetSaberNextMove(currentID, requestedID)
	local attack = self:GetSaberMove(requestedID)
	if (!self:SupportsSaberMove(startID) or !self:SupportsSaberMove(requestedID)
		or !self:SupportsSaberMove(attack.ChainIdle)) then return false end

	return self:SetSaberCombatMove(startID)
end

function SWEP:ResetSaberCombat()
	self.saberHitSet = nil
	self.saberPreviousBlade = nil
	self.saberQueuedAttack = nil

	if (self:GetSaberMoveID() == "LS_READY" and self:GetSaberEnd() == 0
		and self:GetSaberChainCount() == 0) then return end

	self:SetSaberMoveID("LS_READY")
	self:SetSaberStart(CurTime())
	self:SetSaberEnd(0)
	self:SetSaberChainCount(0)
end

function SWEP:AdvanceSaberCombat()
	local currentID = self:GetSaberMoveID()
	local current = self:GetSaberMove(currentID)
	if (!current) then return self:ResetSaberCombat() end

	local owner = self:GetOwner()
	local requestedID = self.saberQueuedAttack

	if (!requestedID and owner:KeyDown(IN_ATTACK) and !owner:KeyDown(IN_ATTACK2)) then
		requestedID = self:GetRequestedSaberAttack()
	end

	local chainDone = self:GetSaberChainCount() >= self.saberMaxChain
	local nextID = self:GetSaberNextMove(currentID, requestedID, chainDone)
	if (self:SetSaberCombatMove(nextID)) then return end

	local nextMove = self:GetSaberMove(nextID)

	if (nextMove and nextMove.Family == "attack" and self:SetSaberCombatMove(nextMove.ChainIdle)) then
		return
	end

	self:ResetSaberCombat()
end

function SWEP:ThinkSaberCombat()
	if (!self:CanSaberCombat() or !self:SupportsSaberMove(self:GetSaberMoveID())) then
		self:DropGuard()
		self:ResetSaberCombat()

		return
	end

	if (self:ThinkSaberGuard() or self:IsGuardBroken()) then return end

	local deadline = self:GetSaberEnd()

	if (deadline > 0) then
		if (CurTime() >= deadline) then
			self:AdvanceSaberCombat()
		else
			local move = self:GetSaberMove(self:GetSaberMoveID())

			if (move and move.Family == "attack") then
				self:RunSaberHitTick()
			end
		end

		return
	end

	if (self:GetOwner():KeyDown(IN_ATTACK)) then
		self:RequestSaberAttack()
	end
end
