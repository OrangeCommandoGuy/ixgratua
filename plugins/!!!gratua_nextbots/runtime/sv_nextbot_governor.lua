ix.nextbotGovernor = ix.nextbotGovernor or {}

local EMA_ALPHA = 0.25
local MAX_OVERRUN = 3
local ENTER_AT = {0.15, 0.35, 0.60, 1.00}
local BUDGET_SCALE = {[0] = 1, 0.8, 0.6, 0.45, 0.35}
local STRIDE_SCALE = {[0] = 1, 1, 2, 3, 4}
local ENTER_WINDOWS = 4
local EXIT_WINDOWS = 20

ix.nextbotGovernor.step = 0
ix.nextbotGovernor.overEMA = 0

local enterStreak, exitStreak = 0, 0

function ix.nextbotGovernor.NoteWindow(achievedTicks, expectedTicks)
	if (!achievedTicks or achievedTicks <= 0 or !expectedTicks or expectedTicks <= 0) then return end

	local over = expectedTicks / achievedTicks - 1

	if (over < 0) then
		over = 0
	elseif (over > MAX_OVERRUN) then
		over = MAX_OVERRUN
	end

	ix.nextbotGovernor.overEMA = ix.nextbotGovernor.overEMA + (over - ix.nextbotGovernor.overEMA) * EMA_ALPHA
end

local function SetStep(new)
	if (new == ix.nextbotGovernor.step) then return end

	local old = ix.nextbotGovernor.step
	ix.nextbotGovernor.step = new
	enterStreak = 0
	exitStreak = 0

	if (MsgN) then
		MsgN(string.format("[nbgov] load step %d -> %d (tick overrun avg %.0f%%)", old, new, ix.nextbotGovernor.overEMA * 100))
	end
end

function ix.nextbotGovernor.Evaluate()
	if (ix.config and !ix.config.Get("nbGovernor", true)) then
		SetStep(0)
		ix.nextbotGovernor.overEMA = 0

		return ix.nextbotGovernor.step
	end

	local step = ix.nextbotGovernor.step
	local over = ix.nextbotGovernor.overEMA

	if (step < #ENTER_AT and over >= ENTER_AT[step + 1]) then
		enterStreak = enterStreak + 1
		exitStreak = 0

		if (enterStreak >= ENTER_WINDOWS) then
			SetStep(step + 1)
		end
	elseif (step > 0 and over < ENTER_AT[step] * 0.5) then
		exitStreak = exitStreak + 1
		enterStreak = 0

		if (exitStreak >= EXIT_WINDOWS) then
			SetStep(step - 1)
		end
	else
		enterStreak = 0
		exitStreak = 0
	end

	return ix.nextbotGovernor.step
end

function ix.nextbotGovernor.GetStep()
	return ix.nextbotGovernor.step
end

function ix.nextbotGovernor.GetBudgetScale()
	return BUDGET_SCALE[ix.nextbotGovernor.step] or 1
end

function ix.nextbotGovernor.GetStrideScale()
	return STRIDE_SCALE[ix.nextbotGovernor.step] or 1
end

function ix.nextbotGovernor.ChainTargetingAllowed()
	return ix.nextbotGovernor.step < 2
end

function ix.nextbotGovernor.ZoneTopUpsAllowed()
	return ix.nextbotGovernor.step < 2
end

function ix.nextbotGovernor.SpawnsAllowed()
	return ix.nextbotGovernor.step < 3
end

function ix.nextbotGovernor.ShouldShed(bot)
	if (ix.nextbotGovernor.step < 4) then return false end
	if (bot.nbReflexUntil != nil and bot.nbReflexUntil > CurTime()) then return false end
	if (bot.HasOrder and bot:HasOrder()) then return false end
	if (bot.HaveTargets and bot:HaveTargets()) then return false end
	if (bot.IsObserved and bot:IsObserved()) then return false end

	return true
end

function ix.nextbotGovernor.BlockActivation()
	return false
end

if (hook and hook.Add and engine and engine.TickInterval) then
	local windowTicks = 0

	hook.Add("Tick", "ixNbGovernorSense", function()
		windowTicks = windowTicks + 1
	end)

	if (timer and timer.Create) then
		local lastEval = 0

		timer.Create("ixNbGovernorEval", 0.5, 0, function()
			local now = SysTime()

			if (lastEval > 0) then
				local elapsed = now - lastEval

				if (elapsed > 0.1 and elapsed < 5) then
					ix.nextbotGovernor.NoteWindow(windowTicks, elapsed / engine.TickInterval())
				end
			end

			lastEval = now
			windowTicks = 0

			ix.nextbotGovernor.Evaluate()
		end)
	end
end
