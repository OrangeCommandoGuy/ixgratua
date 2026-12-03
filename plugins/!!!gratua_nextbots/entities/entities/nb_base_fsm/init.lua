AddCSLuaFile("shared.lua")
include("shared.lua")

ENT.noSquad = true

function ENT:PreInit()
	self.states = self:SetupStates()
	self:Transition(self.states.idle and "idle" or next(self.states))
end

function ENT:CustomBehaviour()
	local state = self.states and self.states[self.currentState]
	if (!state) then
		if (self.states and self.states.idle) then
			self:Transition("idle")
		end

		return
	end

	if (state.update) then
		state:update(self)
	end
end

function ENT:OnEnterIdle(bUnequipped) end
function ENT:OnEnterCombat(target) end

function ENT:SetupStates()
	return {
		idle = {
			enter = function(state, bot)
				bot:SetStatement(1)
				bot:SetEnemy(false)
				bot.formationDeployUntil = nil

				local unequipped = bot:UnequipWeapon()
				bot:SetLocoActivity("idle")
				bot:OnEnterIdle(unequipped)
			end,
			update = function(state, bot)
				bot:IdleBehaviour()
			end,
			exit = function(state, bot)
				if (bot.randAnimLayerID) then
					if (bot.randAnimLayerID >= 0 and !(bot.GesturesLocked and bot:GesturesLocked())) then
						bot:SetLayerWeight(bot.randAnimLayerID, 0)
						bot:RemoveLayer(bot.randAnimLayerID)
					end

					bot.randAnimLayerID = nil
				end
			end,
			transitions = {enemySpotted = "encounter"}
		},

		encounter = {
			enter = function(state, bot, target)
				bot:EquipWeapon("primary")
				bot:SetLocoActivity("idle")
				bot:OnEnterCombat(target)

				if (IsValid(target)) then
					bot:AddToCoroutine(function()
						local observation = bot:GetCombatObservation(target)
						if (observation and observation.position) then
							bot:FacePos(observation.position, true)
						end
					end)
				end
			end,
			update = function(state, bot)
				coroutine.wait(0.1)

				local targets = bot:GetPriorityTargets(bot:GetTargets(), true)
				if (!targets or #targets == 0) then
					bot:Transition("idle", true)

					return
				end

				local forced = bot.nbForcedTarget
				bot:SetEnemy(
					(IsValid(forced) and bot:IsTargetAlive(forced) and forced)
					or bot:GetGroupFocusTarget(targets) or targets[1].entity
				)
				bot:Transition("combat", true)
			end
		},

		combat = {
			update = function(state, bot)
				bot:RunCombat()
			end
		},

		search = {
			enter = function(state, bot, pos, ent)
				bot:SetStatement(2)
				bot.searchPos = pos or bot:GetPos()
				bot.searchEnt = ent
				bot.searchUntil = CurTime() + bot.searchDuration
				bot:SetLocoActivity("idle")
				bot:Bark("search")
			end,
			update = function(state, bot)
				if (bot.searchPos and bot:GetPos():DistToSqr(bot.searchPos) > 4096) then
					bot:MoveToPos2(bot.searchPos, true, {tolerance = 64}, function()
						return bot.currentState != "search" or CurTime() > bot.searchUntil
					end)
				end

				if (bot.currentState != "search") then return end
				bot:IdleGlance()

				if (CurTime() < bot.searchUntil) then
					local sweep = bot:GetSearchSweepPos()
					if (sweep) then
						bot:MoveToPos2(sweep, true, {tolerance = 64}, function()
							return bot.currentState != "search" or CurTime() > bot.searchUntil
						end)

						if (bot.currentState == "search") then
							bot:IdleGlance()
						end
					end
				end

				if (bot.currentState == "search" and CurTime() > bot.searchUntil) then
					bot:Transition("idle", true)
				end
			end
		}
	}
end

function ENT:OnTargetAdd(target)
	if (self.currentState != "idle" and self.currentState != "search") then return end

	if (target != self.nbForcedTarget) then
		local otype = self.nbOrder and self.nbOrder.type or nil

		if (otype == "move" or otype == "retreat") then return end
	end

	self:Transition("encounter", true, target)
end

function ENT:Transition(newState, bResetBehave, ...)
	local newStateObj = self.states and self.states[newState]
	if (!newStateObj) then return false end

	if (bResetBehave and self.IsBusy and self:IsBusy()) then
		self.pendingTransition = {
			state = newState,
			args = {...},
			n = select("#", ...)
		}

		return
	end

	self.pendingTransition = nil
	self:CancelAction("transition")

	if (bResetBehave) then
		self:ResetBehaviour()
	end

	local oldState = self.states[self.currentState]
	if (oldState and oldState.exit) then
		oldState:exit(self)
	end

	self.currentState = newState

	if (newStateObj.enter) then
		newStateObj:enter(self, ...)
	end
end

function ENT:DispatchEvent(event, ...)
	local state = self.states[self.currentState]
	local trans = state.transitions and state.transitions[event]
	if (trans) then
		if (istable(trans)) then
			self:Transition(trans[math.random(1, #trans)], ...)
		else
			self:Transition(trans, ...)
		end
	end
end
