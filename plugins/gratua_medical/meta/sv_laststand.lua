local IsValid = IsValid
local ix = ix
local pairs = pairs

local DOWN = ix.meta.lastStand or {}
DOWN.__index = DOWN
DOWN.progress = 0
DOWN.selfProgress = 0

function DOWN:New(client)
	return setmetatable({client = client}, DOWN)
end

function DOWN:__tostring()
	return "lastStand["..tostring(self.client).."]"
end

function DOWN:GetPlayer()
	return self.client
end

function DOWN:GetProgress()
	return self.progress
end

function DOWN:GetReviver()
	return self.reviver
end

function DOWN:ReleaseReviver()
	local reviver = self.reviver

	if (!IsValid(reviver)) then
		return
	end

	reviver:SetLocalVar("ixReviveProgress", nil)
	ix.medical.StopLastStandAnim(reviver, ix.medical.ANIM_STARTREVIVE)

	self.reviver = nil
end

function DOWN:SetReviver(reviver)
	if (self.reviver == reviver) then
		return
	end

	self:ReleaseReviver()

	self.reviver = reviver

	ix.medical.PlayLastStandAnim(reviver, ix.medical.ANIM_STARTREVIVE, true)
end

function DOWN:TickRevive(cfg, delta)
	local client = self.client
	local reviver = ix.medical.FindReviver(client, cfg)
	local bHolding = IsValid(reviver)

	if (bHolding) then
		self:SetReviver(reviver)
	else
		self:ReleaseReviver()
	end

	self.progress = ix.medical.AdvanceRevive(self.progress, delta, bHolding, cfg.reviveTime)

	if (bHolding) then
		reviver:SetLocalVar("ixReviveProgress", self.progress)
	end

	if (self.progress >= 1) then
		self:ReleaseReviver()
		ix.medical.Revive(client, reviver)

		return true
	end

	client:SetLocalVar("ixRevivedProgress", self.progress > 0 and self.progress or nil)
end

function DOWN:BeginSelfRevive(item)
	local client = self.client
	local duration = client:SequenceDuration(client:LookupSequence(
		ix.medical.ANIM_SEQUENCE[ix.medical.ANIM_SELFREVIVE]))

	self.selfHolding = true
	self.selfItem = item.id
	self.selfProgress = 0
	self.selfDuration = (duration and duration > 0) and duration or nil
end

function DOWN:StopSelfRevive()
	self.selfHolding = nil
	self.selfItem = nil
	self.selfProgress = 0
	self.selfDuration = nil

	self.client:SetLocalVar("ixSelfReviveProgress", nil)
end

function DOWN:TickSelfRevive(cfg, delta)
	local client = self.client

	if (!self.selfHolding or !self.selfItem) then
		if (self.selfProgress > 0) then
			self.selfProgress = 0
			client:SetLocalVar("ixSelfReviveProgress", nil)
		end

		return
	end

	self.selfProgress = ix.medical.AdvanceRevive(self.selfProgress, delta, true,
		self.selfDuration or cfg.selfReviveTime)
	client:SetLocalVar("ixSelfReviveProgress", self.selfProgress)

	if (self.selfProgress < 1) then
		return
	end

	local item = ix.item.instances[self.selfItem]
	local character = client:GetCharacter()
	local inventory = character and character:GetInventory()

	self.selfItem = nil
	self.selfHolding = nil
	client:SetLocalVar("ixSelfReviveProgress", nil)

	if (!inventory or !item or !item.selfRevive or item.invID != inventory:GetID()) then
		return
	end

	ix.log.Add(client, "medicalSelfRevived", item.GetName and item:GetName() or item.uniqueID)

	if (item.healing) then
		for healType, value in pairs(item.healing) do
			character:SetHealing(healType, value, character)
		end
	end

	item:Remove()

	client:EmitSound("items/medshot4.wav", 110)

	ix.medical.Revive(client)

	return true
end

ix.meta.lastStand = DOWN
