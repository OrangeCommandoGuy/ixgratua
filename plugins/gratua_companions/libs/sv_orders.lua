local ORDER_COOLDOWN = 0.25
local AIM_RANGE = 4096

local function Throttled(client)
	local now = CurTime()

	if (now - (client.ixCmpOrderAt or 0) < ORDER_COOLDOWN) then
		return true
	end

	client.ixCmpOrderAt = now

	return false
end

local function AimTrace(client)
	local trace = util.TraceLine({
		start = client:EyePos(),
		endpos = client:EyePos() + client:GetAimVector() * AIM_RANGE,
		filter = {client, ix.companion.GetDeployed(client)},
		mask = MASK_SHOT
	})

	trace.Entity = ix.companion.ResolveBody(trace.Entity)

	return trace
end

netstream.Hook("ixCmpOrder", function(client, orderType)
	if (!isstring(orderType) or Throttled(client)) then return end

	local droid = ix.companion.GetDeployed(client)

	if (!IsValid(droid)) then
		client:NotifyLocalized("cmpNotDeployed")

		return
	end

	local order = ix.companion.GetOrder(orderType)

	if (!order) then
		client:NotifyLocalized("cmpUnknownOrder")

		return
	end

	if (orderType == "follow") then
		droid:StopDrag()
	end

	if (!order.bWantsAim) then
		droid:SetOrder(orderType)

		return
	end

	local trace = AimTrace(client)

	droid:SetOrder(orderType, trace.Entity, trace.HitPos + trace.HitNormal * droid.hoverHeight)
end)

netstream.Hook("ixCmpAbility", function(client, abilityID)
	if (!isstring(abilityID) or Throttled(client)) then return end

	local droid = ix.companion.GetDeployed(client)

	if (!IsValid(droid)) then
		client:NotifyLocalized("cmpNotDeployed")

		return
	end

	local ability = droid:GetAbility(abilityID)

	if (!ability) then
		client:NotifyLocalized("cmpUnknownAbility")

		return
	end

	local target

	if (ability.method != "PerformBubble" and ability.method != "PerformBarrier"
		and ability.method != "PerformShock") then
		local trace = AimTrace(client)

		target = IsValid(trace.Entity) and trace.Entity or nil

		if (!IsValid(target)
			and (ability.method == "PerformHeal" or ability.method == "PerformRecharge")) then
			target = client
		end
	end

	local bOk, reason = droid:UseAbility(abilityID, target)

	if (!bOk and reason) then
		client:NotifyLocalized(reason)
	end
end)

netstream.Hook("ixCmpToggle", function(client)
	if (Throttled(client)) then return end

	if (ix.companion.Recall(client)) then
		return
	end

	local character = client:GetCharacter()

	if (!character) then return end

	local item = ix.companion.FindEquipped(character)

	if (item) then
		ix.companion.Deploy(client, item)

		return
	end

	client:NotifyLocalized("cmpNothingEquipped")
end)
