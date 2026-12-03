local STATUS = ix.meta.statusEffect or {}
STATUS.__index = STATUS
STATUS.id = 0
STATUS.uniqueID = ""
STATUS.name = ""
STATUS.icon = ""
STATUS.victim = false
STATUS.inflictor = false
STATUS.active = false
STATUS.coroutineResumeStep = 0.1
STATUS.maxStacks = 10
STATUS.currentStack = 1
STATUS.defaultDuration = 2
STATUS.co = false
STATUS.taskObj = false

function STATUS:NewApplied(victim, inflictor)
	local appliedEffect = setmetatable(table.Copy(self), STATUS)
	appliedEffect:SetVictim(victim)
	appliedEffect:SetInflictor(inflictor or false)
	appliedEffect:Initialize()

	return appliedEffect
end

function STATUS:Initialize()
	self.co = coroutine.create(function() self:Behaviour() end)
end

function STATUS:__tostring()
	return "STATUS-"..self.uniqueID.."-"..self.id
end

function STATUS:__eq(other)
	return self:GetID() == other:GetID()
end

function STATUS:GetID()
	return self.id
end

function STATUS:SetID(id)
	self.id = id
end

function STATUS:GetUniqueID()
	return self.uniqueID
end

function STATUS:SetVictim(victim)
	self.victim = victim
end

function STATUS:GetVictim()
	return self.victim
end

function STATUS:SetInflictor(inflictor)
	self.inflictor = inflictor
end

function STATUS:GetInflictor()
	return self.inflictor
end

function STATUS:AddStack()
	self.currentStack = math.min(self.maxStacks, self.currentStack + 1)

	self.victim:EmitSound("hfg/interface/zoomloop.wav", 90, math.random(100, 120), 0.25)

	if (self.taskObj) then
		self.taskObj.finishTime = CurTime() + self.defaultDuration
	end
end

function STATUS:Damage(victim, amount, damageType, attacker)
	if (!IsValid(victim) or (amount or 0) <= 0) then return end

	timer.Simple(0, function()
		if (!IsValid(victim)) then return end

		local d = DamageInfo()
		d:SetDamage(amount)
		d:SetDamageType(damageType or DMG_GENERIC)
		d:SetDamagePosition(victim:LocalToWorld(victim:OBBCenter()))

		if (IsValid(attacker)) then
			d:SetAttacker(attacker)
			d:SetInflictor(attacker)
		end

		ix.statusEffect.MarkArmorBypass(victim, true)
		ix.statusEffect.MarkDamageSource(victim, true)
		victim:TakeDamageInfo(d)
		ix.statusEffect.MarkDamageSource(victim, false)
		ix.statusEffect.MarkArmorBypass(victim, false)
	end)
end

function STATUS:Effect(client, inflictor)
end

function STATUS:EffectClient(client, inflictor)
end

function STATUS:OnStart(client, inflictor)
end

function STATUS:OnEnd(client, inflictor)
end

function STATUS:Behaviour()
	while (true) do
		if (!self.victim or !IsValid(self.victim)) then
			return
		end

		if (self.OnStart) then
			self:OnStart(self.victim, self.inflictor)
			self.OnStart = false

			if (CLIENT and self.victim == LocalPlayer()) then
				local sfBar = ix.gui.sfBar
				if (IsValid(sfBar)) then
					sfBar:AddStatusIcon(self.icon, self)
				end
			end
		end

		if (SERVER) then
			self:Effect(self.victim, self.inflictor)
		end

		if (CLIENT) then
			self:EffectClient(self.victim, self.inflictor)
		end

		coroutine.yield()
	end
end

ix.meta.statusEffect = STATUS
