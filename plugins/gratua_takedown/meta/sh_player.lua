local client = FindMetaTable("Player")

function client:Takedown(ent, category)
	if (ent:IsNextBot() and ent.isGratuaNextbot and ent.canBeTakedowned and !self.ixTakedown) then
		local wep = self:GetActiveWeapon()
		local holdType = wep and (wep.HoldType or wep:GetHoldType()) or "normal"

		if (wep.Base != "astw2_swbf_base") then return end

		local cat = category or false
		if (!cat) then
			if (holdType == "smg" or holdType == "ar2" or holdType == "shotgun"
				or holdType == "crossbow" or holdType == "physgun") then
				cat = "rifle"
			elseif (holdType == "pistol" or holdType == "revolver") then
				cat = "pistol"
			else
				cat = "fists"
			end
		end

		local td = ix.takedown:Get(ix.takedown:SearchByCategory(cat))
		if (!td) then return end

		ix.qte:Perform(self, 1, function()
			self.ixTakedown = true
			self:SetLocalVar("ixTakedown", ent)

			td.takedown(self, ent, wep)
			ent:AddToCoroutine(function() ent:Takedown(td.victimSequence, self) end, true)
			self:AddFlags(FL_FROZEN)

			local posToSet
			timer.Simple(td.time - 0.1, function()
				if (!IsValid(self)) then return end
				posToSet = self:GetBonePosition(self:LookupBone("ValveBiped.Bip01_Pelvis"))
			end)

			self:ForceSequence(td.attackerSequence, function()
				if (!self:IsFlagSet(FL_FROZEN)) then return end
				self:RemoveFlags(FL_FROZEN)
				self:SetEyeAngles(Angle(0, self:GetAngles().y, self:GetAngles().r))
				self:SetPos(posToSet)
				self:DropToFloor()
				self.ixTakedown = nil
				self:SetLocalVar("ixTakedown", nil)
			end, td.time, true)

			self:EmitSound(td.takedownSound)
		end,
		function()
			print("fail")
		end)
	else
		return
	end
end
