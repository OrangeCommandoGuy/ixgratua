local PLUGIN = PLUGIN

PLUGIN.name = "Dialogue Gestures & Hand Signals"
PLUGIN.author = "Naast & Aspect™"
PLUGIN.description = "Adds dialogue gestures & hand signals."

ix.util.Include("meta/sh_player.lua")
ix.util.Include("meta/sv_player.lua")
ix.util.Include("cl_plugin.lua")
ix.util.Include("sh_options.lua")
ix.util.Include("sv_hooks.lua")

PLUGIN.availableAnimClasses = {
	["metrocop"] = true,
	["citizen_male"] = true,
	["citizen_female"] = true,
	["overwatch"] = true
}

ix.command.Add("Handsignals", {
	description = "@cmdHandsignals",
	OnRun = function(self, client)
		if (!PLUGIN.availableAnimClasses[ix.anim.GetModelClass(client:GetModel())]) then
			return client:NotifyLocalized("gestureModelUnsupported")
		end

		netstream.Start(client, "ixOpenHandSignalMenu")
	end
})

local GESTURE_SLOTS = {
	GESTURE_SLOT_ATTACK_AND_RELOAD,
	GESTURE_SLOT_GRENADE,
	GESTURE_SLOT_JUMP,
	GESTURE_SLOT_SWIM,
	GESTURE_SLOT_FLINCH,
	GESTURE_SLOT_VCD,
	GESTURE_SLOT_CUSTOM
}

local WEIGHT_SMOOTH_TAU = 0.08
local TEARDOWN_EPS = 0.02

local BLENDOUT_LEAD = WEIGHT_SMOOTH_TAU * 4
local BLENDOUT_FLOOR = 0.5

function PLUGIN:UpdateAnimation(client, velocity, maxSeqGroundSpeed)
	local weights = client.ixCustomWeights

	if (weights) then
		local applied = client.ixAppliedWeights

		if (!applied) then
			applied = {}
			client.ixAppliedWeights = applied
		end

		local teardown = client.ixGestureTeardown
		local a = 1 - math.exp(-FrameTime() / WEIGHT_SMOOTH_TAU)

		for _, slot in ipairs(GESTURE_SLOTS) do
			local target = weights[slot]

			if (target == nil) then
				if (!client:HasNativeGestureSlot(slot)) then
					client:AnimSetGestureWeight(slot, 1)
				end
			else
				local cur = Lerp(a, applied[slot] or 0, target)
				applied[slot] = cur
				client:AnimSetGestureWeight(slot, cur)

				if (teardown and teardown[slot] and cur <= TEARDOWN_EPS) then
					if (client.AnimResetGestureSlot) then
						client:AnimResetGestureSlot(slot)
						weights[slot] = nil
						applied[slot] = nil
					else
						weights[slot] = 0
						applied[slot] = 0
					end

					teardown[slot] = nil

					if (client.tweens) then
						client.tweens["gestureWeight_"..tostring(slot)] = nil
					end
				end
			end
		end
	end

	if (client.tweens) then
		for tweenID, tween in pairs(client.tweens) do
			if (tween.delay and tween.delay > 0) then
				tween.delay = tween.delay - FrameTime()
			else
				local ok, done = pcall(tween.t.update, tween.t, FrameTime())

				if (!ok) then
					client.tweens[tweenID] = nil
				elseif (done) then
					if (tween.callback) then
						tween.callback(client)
					end

					client.tweens[tweenID] = nil
				end
			end
		end
	end

	local state = client.ixGestureState

	if (state and weights) then
		local teardown = client.ixGestureTeardown

		for _, slot in ipairs(GESTURE_SLOTS) do
			local info = state[slot]

			if (info and info.oneShot and !(client.tweens and client.tweens["gestureWeight_"..tostring(slot)])) then
				local cycle = client.GetLayerCycle and client:GetLayerCycle(slot)
				local progress, remaining

				if (cycle) then
					progress = cycle
					remaining = info.dur and info.dur * (1 - cycle)
				elseif (info.dur and info.dur > 0) then
					local elapsed = CurTime() - info.start
					progress = elapsed / info.dur
					remaining = info.dur - elapsed
				end

				if (progress and progress >= BLENDOUT_FLOOR and remaining and remaining <= BLENDOUT_LEAD) then
					weights[slot] = 0
					state[slot] = nil

					teardown = teardown or {}
					client.ixGestureTeardown = teardown
					teardown[slot] = true
				end
			end
		end
	end

	if (client.ixForcedAnimRate) then
		client:SetPlaybackRate(client.ixForcedAnimRate)
		return true
	end
end
