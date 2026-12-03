include("shared.lua")

AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")

function ENT:Use(activator)
	if (self:GetUser() and IsValid(self:GetUser())) then return end
	if (!activator:IsPlayer()) then return end

	activator:Set3D2DInteraction(self)
	self:SetUser(activator)

	timer.Create("ix3D2DUse"..self:EntIndex(), 1, 0, function()
		if (!IsValid(self) or !IsValid(activator)
			or activator:IsAFK()
			or activator:Get3D2DInteraction() != self
			or activator:GetPos():Distance(self:GetPos()) > self.useRange) then
			if (IsValid(activator) and activator:Get3D2DInteraction() == self) then
				activator:Set3D2DInteraction(nil)
			end

			if (IsValid(self)) then
				self:SetUser(nil)
				if (self:GetCurrentShot() != self.startingShot) then
					self:SetCurrentShot(self.startingShot)
				end
			end

			timer.Remove("ix3D2DUse"..self:EntIndex())
		end
	end)
end
