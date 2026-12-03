include("shared.lua")

netstream.Hook("ixKeypadSinePing", function(ent, diff, accepted)
	if (!ix.doorlock.IsKeypad(ent) or !ix.doorlock.IsFinite(diff)) then return end

	ent.lastKnownPolarity = diff
	ent.lastHackAccepted = accepted == true
end)

ENT.shots = {
	[1] = {
		pos = Vector(0.4462583065033, 41.822647094727, 1.5600497722626),
		ang = Angle(1.7158154249191, -90, 0),
		fov = 33,
		associatedPanels = {"ixGCKeyPad"},
		excludedPanels = {"ixGCKeypadHack"},
		onSwitch = function(self)

		end
	},
	[2] = {
		pos = Vector(0.19800880551338, 19.005592346191, 6.6204171180725),
		ang = Angle(45, -90, 0),
		fov = 53,
		associatedPanels = {"ixGCKeyPad", "ixGCKeypadHack"},
		excludedPanels = {},
		onSwitch = function(self)

		end
	}
}

ENT.storedPanels = {
	["ixGCKeyPad"] = {
		pos = Vector(4, 1.5, 7),
		ang = Angle(0, 180, 90),
		res = 0.01
	},
	["ixGCKeypadHack"] = {
		pos = Vector(6, 0, -8),
		ang = Angle(0, 180, 60),
		res = 0.01
	}
}

ENT.hackModel = "models/niksacokica/tech/hand_held_ravager_device.mdl"
ENT.hackTransform = {
	pos = Vector(-0.017979994416237, 4.9349675178528, -15.142224311829),
	ang = Angle(58.69278717041, 90, -0.25575906038284)
}

function ENT:CreateHackDevice()
	if (IsValid(self.hackDevice)) then
		return
	end

	self.hackDevice = ClientsideModel(self.hackModel)
	self.hackDevice:SetPos(self:LocalToWorld(self.hackTransform.pos))
	self.hackDevice:SetAngles(self:LocalToWorldAngles(self.hackTransform.ang))
	self.hackDevice:Spawn()
end

function ENT:RemoveHackDevice()
	if (IsValid(self.hackDevice)) then
		self.hackDevice:Remove()
	end
end

function ENT:OnRemove(fullUpdate)
	self:RemoveHackDevice()

	local base = scripted_ents.GetStored(self.Base)

	if (base and base.t.OnRemove) then
		base.t.OnRemove(self, fullUpdate)
	end
end
