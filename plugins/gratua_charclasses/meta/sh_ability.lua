local ABILITY = ix.meta.ability or {}
ABILITY.__index = ABILITY
ABILITY.uniqueID = ""
ABILITY.class = ""
ABILITY.name = ""
ABILITY.description = ""
ABILITY.useItem = false
ABILITY.cooldown = false
ABILITY.gestureSequence = ""
ABILITY.activateSound = ""
ABILITY.reloadSound = ""
ABILITY.cancelSound = ""
ABILITY.hooks = {}
ABILITY.icon = ""
ABILITY.bUltimate = false

function ABILITY:__tostring()
	return "ability["..self.uniqueID.."]"
end

function ABILITY:__eq(other)
	return self:GetID() == other:GetID()
end

function ABILITY:GetID()
	return self.uniqueID
end

function ABILITY:GetName(client)
	if (self.nameKey) then
		return SERVER and L(self.nameKey, client) or L(self.nameKey)
	end

	return self.name
end

function ABILITY:GetDescription(client)
	if (self.descriptionKey) then
		return SERVER and L(self.descriptionKey, client) or L(self.descriptionKey)
	end

	return self.description
end

function ABILITY:GetVarKey(state)
	return self:GetID().." "..state
end

function ABILITY:GetTimerID(client)
	return self:GetID().." "..client:SteamID()
end

function ABILITY:GetCoroutineID(client)
	return self:GetID().."."..client:SteamID()
end

local function EmitAbilitySound(client, sound)
	if (sound != "" and IsValid(client)) then
		client:EmitSound(sound)
	end
end

function ABILITY:IsBeingPerformedBy(client)
	if (SERVER) then
		return client.ixAbilities != nil and client.ixAbilities[self] == true
	end

	return client:GetLocalVar(self:GetVarKey("perform"), false) == true
end

function ABILITY:IsOnCooldownFor(client)
	if (SERVER) then
		return timer.Exists(self:GetTimerID(client))
	end

	local endTime = client:GetLocalVar(self:GetVarKey("cooldown"), false)
	return isnumber(endTime) and endTime > CurTime() or endTime == true
end

function ABILITY:GetCooldownRemaining(client)
	local endTime = client:GetLocalVar(self:GetVarKey("cooldown"), false)
	return isnumber(endTime) and math.max(0, endTime - CurTime()) or 0
end

function ABILITY:SetPerform(client)
	client.ixAbilities = client.ixAbilities or {}
	client.ixAbilities[self] = true

	if (SERVER) then
		client:SetLocalVar(self:GetVarKey("perform"), true)
	end
end

function ABILITY:RemovePerform(client)
	if (!IsValid(client)) then return end

	if (SERVER) then
		client:SetLocalVar(self:GetVarKey("perform"), nil)
	end

	if (client.ixAbilities) then
		client.ixAbilities[self] = nil

		if (table.IsEmpty(client.ixAbilities)) then
			client.ixAbilities = nil
		end
	end
end

function ABILITY:CustomInit(character, client) end
function ABILITY:CustomHandle(character, client) end
function ABILITY:CustomPost(character, client) end
function ABILITY:CustomHUDPaint() end
function ABILITY:CustomRenderScreenspaceEffects() end

function ABILITY:ClearCooldown(client)
	if (!IsValid(client)) then return end

	timer.Remove(self:GetTimerID(client))
	EmitAbilitySound(client, self.reloadSound)
	client:SetLocalVar(self:GetVarKey("cooldown"), nil)
end

function ABILITY:StartCooldown(client, duration)
	if (!IsValid(client)) then return end

	if (duration <= 0) then
		self:ClearCooldown(client)

		return
	end

	client:SetLocalVar(self:GetVarKey("cooldown"), CurTime() + duration)

	timer.Create(self:GetTimerID(client), duration, 1, function()
		if (IsValid(client)) then
			EmitAbilitySound(client, self.reloadSound)
			client:SetLocalVar(self:GetVarKey("cooldown"), nil)
		end
	end)
end

function ABILITY:ReduceCooldown(client, amount)
	if (!IsValid(client) or (amount or 0) <= 0) then return false end

	local timerID = self:GetTimerID(client)

	if (!timer.Exists(timerID)) then return false end

	self:StartCooldown(client, math.max(0, timer.TimeLeft(timerID) - amount))

	return true
end

function ABILITY:Init(character, client)
	if (CLIENT) then return false end

	if (self:IsBeingPerformedBy(client)) then
		if (self.OnRetrigger) then
			self:OnRetrigger(character, client)
		else
			EmitAbilitySound(client, self.cancelSound)
		end

		return false
	end

	if (self:IsOnCooldownFor(client)) then
		EmitAbilitySound(client, self.cancelSound)
		return false
	end

	if (self.useItem and !character:GetInventory():HasItem(self.useItem)) then
		EmitAbilitySound(client, self.cancelSound)
		return false
	end

	self:SetPerform(client)
	EmitAbilitySound(client, self.activateSound)

	ix.charclass.coroutines[self:GetCoroutineID(client)] = {
		coroutine = coroutine.create(function()
			self:Handle(character, client)
		end),
		ability = self,
		character = character,
		client = client
	}

	if (self.gestureSequence != "") then
		client:PlayGestureAnimation(client:LookupSequence(self.gestureSequence))
	end

	self:CustomInit(character, client)

	return true
end

function ABILITY:Handle(character, client)
	local bCooldown = self:CustomHandle(character, client)

	coroutine.yield()

	self:Post(character, client, bCooldown)
end

function ABILITY:Post(character, client, bCooldown, bErrored)
	if (IsValid(client)) then
		ix.charclass.coroutines[self:GetCoroutineID(client)] = nil
	end

	self:RemovePerform(client)

	if (self.useItem and !bErrored) then
		local item = character:GetInventory():HasItem(self.useItem)

		if (item) then
			item:Remove()
		end
	end

	if (self.cooldown and bCooldown and IsValid(client)) then
		local cooldown = self.cooldown

		if (character and character.GetStat) then
			cooldown = math.max(0.5, cooldown * character:GetStat("cooldownScale"))
		end

		self:StartCooldown(client, cooldown)
	end

	self:CustomPost(character, client)
end

ix.meta.ability = ABILITY
