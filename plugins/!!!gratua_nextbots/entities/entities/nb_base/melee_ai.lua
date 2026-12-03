local CHASE_TIMEOUT = 8
local REPATH_INTERVAL = 0.2
local SIGHT_INTERVAL = 0.1
local CONTACT_RANGE = 48
local LOOK_AHEAD_DISTANCE = 80
local STRATEGY_INTERVAL = 0.1
local MAX_ATTACKS = 16
local MAX_COMBO_LIGHTS = 8

local function AddMeleeStrategy(bot, weapon, strategies, chain, kind)
	local identifiers = {}

	for i = 1, #chain do
		local def = chain[i]
		if (!def or !isstring(def.saberMove)) then return end
		if (i > 1 and def.saberMove == chain[i - 1].saberMove) then return end

		identifiers[i] = def.saberMove
	end

	local plan = bot:BuildSaberPlan(chain, weapon)
	if (!plan or #plan == 0) then return end

	strategies[#strategies + 1] = {id = table.concat(identifiers, "+"), kind = kind, chain = chain}
end

function ENT:SelectMeleeStrategy(weapon)
	local names, strategies = {}, {}

	for name, def in pairs(self.meleeAttacks or {}) do
		if (isstring(name) and istable(def) and isstring(def.saberMove)) then
			names[#names + 1] = name
		end

		if (#names >= MAX_ATTACKS) then break end
	end

	table.sort(names)

	for i = 1, #names do
		AddMeleeStrategy(self, weapon, strategies, {self.meleeAttacks[ names[i] ]}, "single")
	end

	local lights = self.meleeComboLights or {}
	local count = math.min(#lights, MAX_COMBO_LIGHTS)

	for i = 1, count do
		local first = self.meleeAttacks[ lights[i] ]
		local second = self.meleeAttacks[ lights[i % count + 1] ]

		if (first and second) then
			AddMeleeStrategy(self, weapon, strategies, {first, second}, "combo")
		end
	end

	if (#strategies == 0) then return end

	local previous = self.nbMeleeStrategy
	if (!previous or previous.weapon != weapon) then
		return strategies[math.random(#strategies)]
	end

	local alternate, changed, varied = {}, {}, {}

	for i = 1, #strategies do
		local strategy = strategies[i]

		if (strategy.id != previous.id) then
			alternate[#alternate + 1] = strategy

			if (strategy.chain[1].saberMove != previous.moveID) then
				changed[#changed + 1] = strategy

				if (strategy.kind != previous.kind) then
					varied[#varied + 1] = strategy
				end
			end
		end
	end

	local choices = #varied > 0 and varied or #changed > 0 and changed
		or #alternate > 0 and alternate or strategies

	return choices[math.random(#choices)]
end

local function GetMeleeChaseObservation(bot, enemy)
	local observation = bot:GetCombatObservation(enemy)
	if (!observation or !isvector(observation.position) or !isnumber(observation.observedAt)) then return end

	local age = CurTime() - observation.observedAt
	local memory = math.min(bot.memoryTime, bot.loseContactTime or bot.memoryTime)
	if (age != age or age < 0 or age > memory) then return end

	return observation
end

local function CleanupMeleeChase(bot, action)
	local chase = action.meleeChase
	if (!chase or bot.nbMeleeChase != chase) then return end

	bot.nbMeleeChase = nil
	chase.path:Invalidate()

	if (!bot.nbAction) then
		bot:SetLocoActivity("idle")
	end
end

function ENT:IsMeleeChaseCurrent(chase)
	if (!IsValid(self) or !chase or self.nbMeleeChase != chase or self.nbAction != chase.action
		or self.BehaveThread != chase.thread or self.nbMoveToken != chase.moveToken
		or self.nbLabRunID != chase.labRunID or self.nbLabGeneration != chase.labGeneration) then return false end
	if (!self:IsActionCurrent(chase.action) or !self:CanRunSaberMelee(chase.weapon)) then return false end
	if (self:GetEnemy() != chase.enemy or !self:IsTargetAlive(chase.enemy)) then return false end
	if (self:GetModel() != chase.model or self:GetUnitClass() != chase.class) then return false end
	if (ix.nbLab and ix.nbLab.CanInteract and !ix.nbLab.CanInteract(self, chase.enemy)) then return false end

	return self.nbMeleeChase == chase and self.nbAction == chase.action
end

function ENT:ChaseMeleeEnemy(enemy)
	local thread, main = coroutine.running()
	if (!thread or main) then return "notCoroutine" end
	if (self.nbAction) then return "busy" end

	local weapon = self:GetCurrentWeapon()
	if (!self:UsesSaberMelee(weapon) or !self:CanRunSaberMelee(weapon)) then return "unavailable" end

	local action = self:BeginAction("ChaseMeleeEnemy", CHASE_TIMEOUT)
	local path = self:GetCachedPath("Follow")
	local chase = {
		action = action,
		path = path,
		enemy = enemy,
		weapon = weapon,
		thread = thread,
		moveToken = self.nbMoveToken,
		model = self:GetModel(),
		class = self:GetUnitClass(),
		labRunID = self.nbLabRunID,
		labGeneration = self.nbLabGeneration
	}

	if (self.nbAction != action or action.finished) then return action.outcome or "cancelled" end

	action.meleeChase = chase
	self.nbMeleeChase = chase
	self:AddActionCleanup(action, "meleeChase", CleanupMeleeChase)

	if (self:IsMeleeChaseCurrent(chase)) then
		path:Invalidate()
	end

	if (self:IsMeleeChaseCurrent(chase)) then
		path:SetMinLookAheadDistance(LOOK_AHEAD_DISTANCE)
	end

	if (self:IsMeleeChaseCurrent(chase)) then
		path:SetGoalTolerance(CONTACT_RANGE)
	end

	local nextSight, nextRepath, nextStrategy = 0, 0, 0
	local readyAt
	local outcome = "cancelled"

	while (self:IsMeleeChaseCurrent(chase)) do
		local observation = GetMeleeChaseObservation(self, enemy)
		if (!self:IsMeleeChaseCurrent(chase)) then break end

		if (!observation) then
			outcome = "noContact"

			break
		end

		local now = CurTime()
		if (now >= nextSight) then
			nextSight = now + SIGHT_INTERVAL
			self:CanSee(enemy)
			observation = GetMeleeChaseObservation(self, enemy)
			if (!observation or !self:IsMeleeChaseCurrent(chase)) then break end
		end

		local visual = observation.visible and observation.source == "visual"
			and now - observation.observedAt <= self.visualObservationTTL

		if (visual) then
			readyAt = readyAt or now + self.reactionTime
		else
			readyAt = nil
		end

		if (self:GetPos():DistToSqr(observation.position) > CONTACT_RANGE * CONTACT_RANGE) then
			if (now >= nextRepath) then
				nextRepath = now + REPATH_INTERVAL

				local granted = ix.nextbotManager.CanCompute(self)
				if (!self:IsMeleeChaseCurrent(chase)) then break end

				if (granted) then
					local started = SysTime()
					path:Compute(self, observation.position)
					ix.nextbotManager.ReportCompute(SysTime() - started)
					if (!self:IsMeleeChaseCurrent(chase)) then break end

					if (!path:IsValid()) then
						outcome = "failed"

						break
					end
				end
			end

			if (path:IsValid()) then
				local gait = self.runAllowed == false and "walk" or "run"

				if (self.currentLocoActivity != gait) then
					self:SetLocoActivity(gait)
				end

				if (!self:IsMeleeChaseCurrent(chase)) then break end

				path:Update(self)
				if (!self:IsMeleeChaseCurrent(chase)) then break end

				if (self.loco:IsStuck()) then
					self:HandleStuck()
					outcome = "stuck"

					break
				end
			end
		elseif (self.currentLocoActivity != "idle") then
			self:SetLocoActivity("idle")
		end

		if (!self:IsMeleeChaseCurrent(chase)) then break end

		self.loco:FaceTowards(observation.position)
		if (!self:IsMeleeChaseCurrent(chase)) then break end

		local attackRange = weapon.saberReach or self.MeleeRange or CONTACT_RANGE

		if (!self.nbSaber and !self.nbSaberGuard and readyAt and now >= readyAt and now >= nextStrategy
			and self:GetPos():DistToSqr(observation.position) <= attackRange * attackRange) then
			nextStrategy = now + STRATEGY_INTERVAL

			local weapon = self:GetCurrentWeapon()
			local strategy = self:SelectMeleeStrategy(weapon)
			if (!self:IsMeleeChaseCurrent(chase)) then break end

			local def = strategy and strategy.chain[1]
			local range = def and def.range or CONTACT_RANGE

			if (def and self:GetPos():DistToSqr(observation.position) <= range * range) then
				local accepted = self:StartSaberAttack(def, enemy, strategy.chain)
				if (!self:IsMeleeChaseCurrent(chase)) then break end

				if (accepted) then
					self.nbMeleeStrategy = {
						weapon = weapon,
						id = strategy.id,
						kind = strategy.kind,
						moveID = strategy.chain[#strategy.chain].saberMove
					}
				end
			end
		end

		coroutine.yield()
	end

	self:FinishAction(action, outcome)

	return action.outcome or outcome
end
