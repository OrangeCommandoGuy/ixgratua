SWEP.magCaliber = "blaster"

SWEP.animReload = ACT_GESTURE_RELOAD_SMG1

SWEP.reloadTime = 2

SWEP.spawnClips = 3

function SWEP:GetReloadTime()
	local owner = self:GetOwner()
	local speed = IsValid(owner) and owner.GetCharStat and owner:GetCharStat("reloadSpeed", 1) or 1

	return self.reloadTime * self:GetMods().reloadTimeMul / math.max(0.01, speed)
end

function SWEP:OnReload()
end

function SWEP:CanStartReload()
	if (self.charging or self.chargePending or (self.GetCharging and self:GetCharging())) then return false end
	if (self:GetReloadEnd() > CurTime()) then return false end
	if (self.Primary.ClipSize == -1) then return false end
	if (self:GetSpareRounds() <= 0) then return false end

	if (self:GetMagFed()) then
		if (self:GetMagCap() > 0 and self:Clip1() >= self:GetMagCap()) then return false end
	elseif (self:Clip1() >= self.Primary.ClipSize) then
		return false
	end

	return true
end

function SWEP:StartAmmoReload()
	if (!SERVER) then return false end

	local owner = self:GetOwner()
	local ammoType = self:GetPrimaryAmmoType()

	if (!IsValid(owner) or owner:GetAmmoCount(ammoType) < 1) then return false end

	local reloadTime = self:GetReloadTime()

	self:PlayReloadFX(reloadTime)
	self:OnReload()
	self:SetNextPrimaryFire(CurTime() + reloadTime)
	self:SetReloadEnd(CurTime() + reloadTime)

	timer.Create("gc_reload"..self.EID, reloadTime + 0.1, 1, function()
		if (!IsValid(self)) then return end

		self:SetReloadEnd(0)

		local reloadOwner = self:GetOwner()

		if (!IsValid(reloadOwner)) then return end

		local want = math.max(0, self.Primary.ClipSize - self:Clip1())
		local moved = math.min(want, reloadOwner:GetAmmoCount(ammoType))

		if (moved > 0) then
			reloadOwner:RemoveAmmo(moved, ammoType)
			self:SetClip1(self:Clip1() + moved)
			self:EmitReloadEnd()
		end

		ix.wepItems.RecountSpare(self)
	end)

	return true
end

function SWEP:EmitReloadEnd()
	if (!SERVER or !self.soundReloadEnd) then return end

	self:EmitSound(self.soundReloadEnd, 70, 100, 1, CHAN_ITEM)
end

SWEP.reloadFXSchedule = {0.06, 0.63, 0.91}
SWEP.reloadFXScheduleShort = {0.07, 0.5, 0.93}

function SWEP:GetReloadFXSchedule()
	local anim = self.animReload

	if (anim == ACT_HL2MP_GESTURE_RELOAD_AR2 or anim == ACT_HL2MP_GESTURE_RELOAD_SMG1
		or anim == ACT_HL2MP_GESTURE_RELOAD_SHOTGUN or anim == ACT_HL2MP_GESTURE_RELOAD_CROSSBOW
		or anim == ACT_HL2MP_GESTURE_RELOAD_RPG or anim == ACT_HL2MP_GESTURE_RELOAD_PHYSGUN) then
		return self.reloadFXSchedule
	end

	if (anim == ACT_GESTURE_RELOAD_SMG1 or anim == ACT_HL2MP_GESTURE_RELOAD_REVOLVER
		or anim == ACT_HL2MP_GESTURE_RELOAD_DUEL) then
		return self.reloadFXScheduleShort
	end
end

function SWEP:PlayReloadFX(duration)
	duration = duration or self:GetReloadTime()

	self:GetOwner():PlayGestureAnimationEx(self.animReload, true, GESTURE_SLOT_ATTACK_AND_RELOAD,
		self:GetGestureWeight(self.gestureWeightReload), 0,
		self:GetGestureRate(self.animReload, self.gestureRateReload, duration))

	local schedule = self:GetReloadFXSchedule()

	if (!schedule) then return end

	local sounds = {self.soundMagout, self.soundMagin, self.soundBoltpull}

	for i = 1, 3 do
		local snd = sounds[i]

		if (snd) then
			timer.Create("gc_reloadsound_"..i..self.EID, math.max(0.05, duration * schedule[i]), 1, function()
				if (!IsValid(self)) then return end

				self:EmitSound(snd, 75, 100, 1, CHAN_AUTO)
			end)
		end
	end
end

local function ResolveSwapMag(self, character)
	if (self.ixSwapTarget) then
		local item = ix.item.instances[self.ixSwapTarget]

		if (item and item.base == "base_gcmag" and item.invID == character:GetInventory():GetID()
			and (item.caliber or "blaster") == (self.magCaliber or "blaster")) then
			return item
		end

		return nil
	end

	local best = ix.wepItems.BestMag(self:MagCandidates(character), self.magCaliber)

	return (best and best.count > 0) and best.key or nil
end

function SWEP:GetMagCapacityFor(magItem)
	if (magItem and magItem.GetCapacityFor) then return magItem:GetCapacityFor(self) end

	local size = self.Primary.ClipSize

	return (size and size > 0) and size or 1
end

function SWEP:MagCandidates(character)
	return ix.wepItems.MagCandidates(character:GetInventory(), self.magCaliber, function(item)
		return self:GetMagCapacityFor(item)
	end)
end

function SWEP:StartMagSwap(targetItemID)
	if (!SERVER) then return false end
	if (self.charging or self.chargePending or self:GetCharging()) then return false end
	if (self:GetReloadEnd() > CurTime()) then return false end
	if (self.Primary.ClipSize == -1) then return false end

	local owner = self:GetOwner()
	local character = IsValid(owner) and owner.GetCharacter and owner:GetCharacter()

	if (!character) then return false end

	if (targetItemID) then
		local item = ix.item.instances[targetItemID]

		if (!item or item.base != "base_gcmag"
			or item.invID != character:GetInventory():GetID()) then return false end
		if ((item.caliber or "blaster") != (self.magCaliber or "blaster")) then return false, "wepItemBadCaliber" end
	else
		local best = ix.wepItems.BestMag(self:MagCandidates(character), self.magCaliber)

		if (!best or best.count <= self:Clip1()) then return false end
	end

	local reloadTime = self:GetReloadTime()

	self.ixSwapTarget = targetItemID
	self:PlayReloadFX(reloadTime)
	self:OnReload()
	self:SetNextPrimaryFire(CurTime() + reloadTime)
	self:SetReloadEnd(CurTime() + reloadTime)

	timer.Create("gc_reload"..self.EID, reloadTime + 0.1, 1, function()
		if (!IsValid(self)) then return end

		local swapOwner = self:GetOwner()
		local swapCharacter = IsValid(swapOwner) and swapOwner.GetCharacter and swapOwner:GetCharacter()

		if (!swapCharacter) then
			self.ixSwapTarget = nil
			self:SetReloadEnd(0)

			return
		end

		local magItem = ResolveSwapMag(self, swapCharacter)

		self.ixSwapTarget = nil

		if (!magItem) then
			self:SetReloadEnd(0)

			return
		end

		if (self.ixMag and self.ixMagUID) then
			ix.wepItems.MaterializeMag(swapOwner, self.ixMagUID, self.ixMag)
		end

		local comp = ix.magcomp.Copy(magItem:GetComp())
		local spill, spillCap = ix.magcomp.Resize(comp, self:GetMagCapacityFor(magItem))

		self.ixMag = comp
		self.ixMagUID = magItem.uniqueID
		magItem:Remove()

		ix.wepItems.ReturnRounds(swapOwner, spill, spillCap)

		self:SetClip1(ix.magcomp.Count(self.ixMag))
		self:SetMagCap(self.ixMag.cap)
		self:SetReloadEnd(0)
		self:EmitReloadEnd()

		ix.wepItems.PersistSWEP(self)
		ix.wepItems.RecountSpare(self)
	end)

	return true
end

function SWEP:Reload()
	if (!self:IsValid()) then return end
	if (!self:CanStartReload()) then return end

	if (SERVER) then
		if (self:GetMagFed()) then
			self:StartMagSwap(nil)
		else
			self:StartAmmoReload()
		end
	else
		self:SetNextPrimaryFire(CurTime() + self:GetReloadTime())
	end
end
