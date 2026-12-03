SWEP.guns = nil
SWEP.dualHandBones = {"ValveBiped.Bip01_R_Hand", "ValveBiped.Bip01_L_Hand"}
SWEP.dualMirrorRoll = true
SWEP.dualOffset = Vector(0, 0, 0)

function SWEP:ResolveGun()
	local guns = self.guns

	if (!guns or #guns < 2) then return nil, 1 end

	local index = self:Clip1() % #guns + 1

	return guns[index], index
end

function SWEP:GetActiveGun()
	return self.activeGun
end

function SWEP:GetGunBone()
	local gun = self.activeGun

	return (gun and gun.bone) or self.dualHandBones[1]
end
