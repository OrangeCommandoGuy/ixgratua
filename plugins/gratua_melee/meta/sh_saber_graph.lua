local METATABLE = ix.meta.saberGraph or {}
METATABLE.__index = METATABLE

function METATABLE:New(styleID)
	return setmetatable({styleID = styleID}, self)
end

function METATABLE:GetStyle()
	local catalogue = GratuaJediAcademy and GratuaJediAcademy.Catalogue

	if (!catalogue or !catalogue.Styles) then return end

	return catalogue.Styles[self.styleID], catalogue
end

function METATABLE:GetMove(moveID)
	local style, catalogue = self:GetStyle()
	if (!style) then return end

	local move = style.Moves[moveID]
	if (!move) then return end

	local binding = catalogue.Animations[move.ResolvedAnimation]
	if (!binding) then return end

	return move, binding
end

local MILLISECONDS = 1000
local MINIMUM_MOVE_DURATION = 0.05

function METATABLE:GetDuration(moveID)
	local move, binding = self:GetMove(moveID)
	if (!move) then return end

	local timerMS = move.Timer and move.Timer.mp_timer_ms_default_undamaged_no_rage
	local duration = isnumber(timerMS) and timerMS > 0 and timerMS / MILLISECONDS or binding.Duration

	return math.max(MINIMUM_MOVE_DURATION, duration)
end

function METATABLE:GetCycle(moveID, elapsed, duration, binding)
	if (!binding) then
		local _, resolved = self:GetMove(moveID)
		binding = resolved
	end

	if (!binding) then return end
	if (binding.FixedPose) then return binding.StartCycle end

	local fraction = math.Clamp(elapsed / (duration or binding.Duration), 0, 1)

	return binding.StartCycle + (binding.EndCycle - binding.StartCycle) * fraction
end

local ATTACK_STARTS = {
	LS_A_TL2BR = "LS_S_TL2BR",
	LS_A_L2R = "LS_S_L2R",
	LS_A_BL2TR = "LS_S_BL2TR",
	LS_A_BR2TL = "LS_S_BR2TL",
	LS_A_R2L = "LS_S_R2L",
	LS_A_TR2BL = "LS_S_TR2BL",
	LS_A_T2B = "LS_S_T2B"
}

function METATABLE:GetNextMove(currentID, requestedID, chainDone)
	local move = self:GetMove(currentID)
	if (!move) then return end

	if (!ATTACK_STARTS[requestedID]) then
		requestedID = nil
	end

	if (currentID == "LS_READY") then
		return ATTACK_STARTS[requestedID] or "LS_READY"
	end

	if (move.Family == "start" or move.Family == "transition") then
		return move.ChainAttack
	end

	if (!requestedID or chainDone) then return move.ChainIdle end
	if (move.Family != "attack") then return move.ChainAttack end

	local _, catalogue = self:GetStyle()

	for _, pair in ipairs(catalogue.AttackPairs) do
		if (pair.current_attack == currentID and pair.requested_attack == requestedID) then
			return pair.when_chain_continues
		end
	end

	return move.ChainIdle
end

function METATABLE:SelectDirection(forward, side)
	if (side > 0) then
		if (forward > 0) then return "LS_A_TL2BR" end
		if (forward < 0) then return "LS_A_BL2TR" end

		return "LS_A_L2R"
	end

	if (side < 0) then
		if (forward > 0) then return "LS_A_TR2BL" end
		if (forward < 0) then return "LS_A_BR2TL" end

		return "LS_A_R2L"
	end

	return "LS_A_T2B"
end

local CONTACT_SIDE_THRESHOLD = 8
local CONTACT_LOW_THRESHOLD = -8

local DEFENCES = {
	UP = {
		parry = "LS_PARRY_UP",
		knockaway = "LS_K1_T_",
		broken_parry = "LS_H1_T_"
	},
	UR = {
		parry = "LS_PARRY_UR",
		knockaway = "LS_K1_TR",
		broken_parry = "LS_H1_TR"
	},
	UL = {
		parry = "LS_PARRY_UL",
		knockaway = "LS_K1_TL",
		broken_parry = "LS_H1_TL"
	},
	LR = {
		parry = "LS_PARRY_LR",
		knockaway = "LS_K1_BR",
		broken_parry = "LS_H1_BR"
	},
	LL = {
		parry = "LS_PARRY_LL",
		knockaway = "LS_K1_BL",
		broken_parry = "LS_H1_BL"
	}
}

function METATABLE:SelectDefenceDirection(side, height)
	local direction = "UP"

	if (math.abs(side) > CONTACT_SIDE_THRESHOLD) then
		if (height < CONTACT_LOW_THRESHOLD) then
			direction = side > 0 and "LR" or "LL"
		else
			direction = side > 0 and "UR" or "UL"
		end
	end

	return direction
end

function METATABLE:GetDefenceMove(direction, family)
	return DEFENCES[direction][family]
end

function METATABLE:GetReactionMove(currentID, family)
	local current = self:GetMove(currentID)
	if (!current or current.Family != "attack") then return end

	local quadrant = family == "deflect" and current.EndQuadrant or current.StartQuadrant
	local style = self:GetStyle()

	for moveID, move in pairs(style.Moves) do
		if (move.Family == family and move.StartQuadrant == quadrant) then
			return moveID
		end
	end
end

ix.meta.saberGraph = METATABLE
