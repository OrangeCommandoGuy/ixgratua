AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "gc_actor"

ENT.PrintName = "Торговец"
ENT.Author = "Naast"
ENT.Category = "[Gra'tua Cuun] Vendors"

ENT.Spawnable = true
ENT.AdminOnly = true
ENT.actorUseMode = "vendor"

if (SERVER) then
	function ENT:OnInit()
		scripted_ents.GetStored("gc_actor").t.OnInit(self)

		timer.Simple(0, function()
			if (!IsValid(self) or self.ixVendor or self.ixSaveEntsID) then return end

			self:ConfigureVendor({}):Save()
		end)
	end

	function ENT:ConfigureVendor(data, cfg, skin)
		local vendor = ix.vendor.Attach(self, data)

		self:ConfigureActor(cfg, {
			skin = skin,
			sequence = vendor:GetAnimation(),
			lookAtPlayers = true
		})

		return vendor
	end

	function ENT:NeedsSpawnPointRevival()
		return self:GetActive() and self:GetDead() and !self.ixRespawnAt
	end
else
	function ENT:GetActorDisplayLabel()
		local label = self:GetNetVar("ixActorLabel") or self:GetNetVar("ixVendorName")

		return label or L("vendorDefaultName")
	end
end