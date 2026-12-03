local PLUGIN = PLUGIN

local IsValid = IsValid
local ix = ix

PLUGIN.minHealthLeft = 2

local TICK_RATE = 0.1

ix.medical.downed = ix.medical.downed or {}

ix.log.AddType("medicalDown", function(client)
	return string.format("%s went down into their last stand.", client:GetName())
end, FLAG_DANGER)

ix.log.AddType("medicalDownExpired", function(client)
	return string.format("%s ran out of last stand and started bleeding out.", client:GetName())
end, FLAG_DANGER)

ix.log.AddType("medicalRevived", function(client, byClient)
	if (byClient) then
		return string.format("%s was revived by %s.", client:GetName(), byClient:GetName())
	end

	return string.format("%s was revived.", client:GetName())
end)

ix.log.AddType("medicalSelfRevived", function(client, itemName)
	return string.format("%s self-revived using %s.", client:GetName(), itemName)
end)

local function SetMoveState(client, name, value)
	local movement = ix.movement and ix.movement.Get and ix.movement.Get("downed")

	if (movement) then
		movement:PSet(client, name, value)
	end
end

function ix.medical.PlayLastStandAnim(client, kind, bHold)
	local sequence = kind and ix.medical.ANIM_SEQUENCE[kind]

	client:SetNetVar("ixDownAnim", sequence and {s = sequence, t = CurTime()} or nil)

	if (!sequence or bHold) then
		return
	end

	local duration = client:SequenceDuration(client:LookupSequence(sequence))

	timer.Simple(math.max(duration or 0, 0.1), function()
		if (!IsValid(client)) then
			return
		end

		local current = client:GetNetVar("ixDownAnim")

		if (istable(current) and current.s == sequence) then
			client:SetNetVar("ixDownAnim", nil)
		end
	end)
end

function ix.medical.StopLastStandAnim(client, kind)
	if (!IsValid(client)) then
		return
	end

	local current = client:GetNetVar("ixDownAnim")

	if (istable(current) and current.s == ix.medical.ANIM_SEQUENCE[kind]) then
		client:SetNetVar("ixDownAnim", nil)
	end
end

function ix.medical.ReleaseReviver(client)
	local info = ix.medical.downed[client]

	if (!info) then
		return
	end

	info:ReleaseReviver()
end

function ix.medical.IsDowned(client)
	local character = IsValid(client) and client:GetCharacter()

	return character and character:GetDowned() > ix.medical.DOWN_NONE or false
end

function ix.medical.StopBleedout(client)
	if (!IsValid(client)) then
		return
	end

	local character = client:GetCharacter()

	if (!character or character:GetBleedout() <= 0) then
		return
	end

	character:SetBleedout(ix.medical.NO_BLEEDOUT)
	netstream.Start(client, "ixMedicalBleedout", 0)

	if (IsValid(client.ixRagdoll)) then
		client.ixRagdoll.bleedoutGetup = nil
	end
end

local function SetWeaponsAllowed(client, bAllowed)
	if (bAllowed) then
		if (!client.ixDownDisarmed) then
			return
		end

		client.ixDownDisarmed = nil
		client:SetNetVar("canShoot", nil)

		if (client.ixDownWeapon and client:HasWeapon(client.ixDownWeapon)) then
			client:SelectWeapon(client.ixDownWeapon)
		end

		client.ixDownWeapon = nil

		return
	end

	local weapon = client:GetActiveWeapon()

	client.ixDownDisarmed = true
	client.ixDownWeapon = IsValid(weapon) and weapon:GetClass() or nil
	client:SetNetVar("canShoot", false)
	client:SetWepRaised(false, weapon)
	client:SelectWeapon("ix_hands")
end

function ix.medical.EnterDown(client)
	if (!IsValid(client) or !client:Alive()) then
		return false
	end

	local character = client:GetCharacter()

	if (!character or ix.medical.IsDowned(client)) then
		return false
	end

	local cfg = ix.medical.GetDownConfig()

	character:SetDowned(CurTime() + cfg.time)
	character:SetBleedout(ix.medical.NO_BLEEDOUT)

	client:SetHealth(PLUGIN.minHealthLeft)
	client.bleedoutDamageGrace = RealTime() + 0.5

	if (IsValid(client.ixRagdoll)) then
		client:SetRagdolled(false)
	end

	SetMoveState(client, "Downed", true)
	ix.medical.PlayLastStandAnim(client, ix.medical.ANIM_DOWN)

	if (!cfg.allowWeapons) then
		SetWeaponsAllowed(client, false)
	end

	ix.medical.downed[client] = ix.meta.lastStand:New(client)

	netstream.Start(client, "ixMedicalDown", character:GetDowned())
	ix.log.Add(client, "medicalDown")
	hook.Run("OnPlayerDowned", client)

	return true
end

local function ClearDown(client)
	local character = client:GetCharacter()

	if (character) then
		character:SetDowned(ix.medical.DOWN_NONE)
	end

	ix.medical.ReleaseReviver(client)

	ix.medical.downed[client] = nil

	SetMoveState(client, "Downed", false)
	SetWeaponsAllowed(client, true)

	netstream.Start(client, "ixMedicalDown", 0)
end

function ix.medical.Revive(client, byClient)
	if (!IsValid(client)) then
		return false
	end

	local character = client:GetCharacter()

	if (!character) then
		return false
	end

	local bWasDowned = ix.medical.IsDowned(client)
	local bWasBleeding = character:GetBleedout() > 0

	if (!bWasDowned and !bWasBleeding) then
		return false
	end

	ix.medical.StopBleedout(client)

	if (bWasDowned) then
		ClearDown(client)
		ix.medical.PlayLastStandAnim(client, ix.medical.ANIM_STANDUP)
	end

	if (IsValid(client.ixRagdoll)) then
		client:SetRagdolled(false)
	end

	local target = ix.config.Get("DownReviveHealth", 25)

	if (client:Health() < target) then
		client:SetHealth(math.min(target, client:GetMaxHealth()))
	end

	client.bleedoutDamageGrace = RealTime() + 1

	ix.log.Add(client, "medicalRevived", IsValid(byClient) and byClient or nil)
	hook.Run("OnPlayerRevived", client, byClient)

	return true
end

function ix.medical.EnterBleedout(client)
	if (!IsValid(client)) then
		return false
	end

	local character = client:GetCharacter()

	if (!character or character:GetBleedout() > 0) then
		return false
	end

	if (ix.medical.IsDowned(client)) then
		ClearDown(client)
		ix.medical.PlayLastStandAnim(client, nil)
	end

	local bleedoutTime = ix.config.Get("BleedoutTime", 10) * 60

	client.bleedoutDamageGrace = RealTime() + 0.5
	character:SetBleedout(bleedoutTime)
	client:SetHealth(PLUGIN.minHealthLeft)

	if (!IsValid(client.ixRagdoll)) then
		client:SetRagdolled(true, nil, bleedoutTime + 60)
	elseif (client.ixRagdoll.ixStart) then
		client.ixRagdoll.ixStart = nil
		client.ixRagdoll.ixFinish = nil
		timer.Remove("ixUnRagdoll"..client:SteamID())
		client:SetAction()
	end

	if (IsValid(client.ixRagdoll)) then
		client.ixRagdoll.ixGrace = nil
		client.ixRagdoll.bleedoutGetup = true
	end

	netstream.Start(client, "ixMedicalBleedout", bleedoutTime)
	ix.log.Add(client, "medicalBleedoutKO")
	hook.Run("OnPlayerBleedout", client)

	return true
end

local function IsValidReviver(client, target, cfg)
	if (!IsValid(client) or !client:IsPlayer() or client == target) then
		return false
	end

	if (!client:Alive() or !client:GetCharacter() or ix.medical.IsDowned(client)) then
		return false
	end

	if (client:GetCharacter():GetBleedout() > 0) then
		return false
	end

	if (!ix.medical.IsInReviveRange(client:GetPos():DistToSqr(target:GetPos()), cfg)) then
		return false
	end

	return client:KeyDown(IN_USE) and client:GetEyeTrace().Entity == target
end

function ix.medical.FindReviver(target, cfg)
	for _, client in ipairs(player.GetAll()) do
		if (IsValidReviver(client, target, cfg)) then
			return client
		end
	end
end

function PLUGIN:FindSelfReviveItem(client)
	local character = client:GetCharacter()
	local inventory = character and character:GetInventory()

	if (!inventory) then
		return
	end

	for _, item in pairs(inventory:GetItems()) do
		if (item.selfRevive) then
			return item
		end
	end
end

timer.Create("ixMedicalDownTick", TICK_RATE, 0, function()
	local cfg = ix.medical.GetDownConfig()
	local now = CurTime()

	for client, info in pairs(ix.medical.downed) do
		if (!IsValid(client) or !client:Alive() or !ix.medical.IsDowned(client)) then
			ix.medical.ReleaseReviver(client)

			ix.medical.downed[client] = nil
		else
			local character = client:GetCharacter()

			if (client:Health() > PLUGIN.minHealthLeft
				and client:Health() >= ix.medical.GetWakeupHealth(client:GetMaxHealth())) then
				ix.medical.Revive(client)
			elseif (character:GetDowned() <= now) then
				ix.log.Add(client, "medicalDownExpired")
				ix.medical.EnterBleedout(client)
			elseif (!info:TickRevive(cfg, TICK_RATE)) then
				info:TickSelfRevive(cfg, TICK_RATE)
			end
		end
	end
end)

netstream.Hook("ixMedicalSelfRevive", function(client, bStart)
	local info = ix.medical.downed[client]

	if (!info or !ix.medical.IsDowned(client)) then
		return
	end

	if (!bStart) then
		info:StopSelfRevive()

		if (istable(client:GetNetVar("ixDownAnim"))) then
			ix.medical.PlayLastStandAnim(client, nil)
		end

		return
	end

	if (info.selfHolding) then
		return
	end

	local item = PLUGIN:FindSelfReviveItem(client)

	if (!item) then
		return
	end

	info:BeginSelfRevive(item)

	ix.medical.PlayLastStandAnim(client, ix.medical.ANIM_SELFREVIVE)
end)
