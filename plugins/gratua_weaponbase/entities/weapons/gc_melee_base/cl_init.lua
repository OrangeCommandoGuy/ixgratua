include("shared.lua")

function SWEP:GetBoneOrientation(basetab, tab, ent, boneOverride)
	return ix.wepModel.GetBoneOrientation(self, basetab, tab, ent, boneOverride)
end

function SWEP:DrawWorldModel()
	ix.wepModel.DrawWorldModel(self)
end

function SWEP:OnDrawWM()
end

function SWEP:CreateModels(tab)
	ix.wepModel.CreateModels(self, tab)
end

function SWEP:UpdateBonePositions(vm)
	ix.wepModel.UpdateBonePositions(self, vm)
end

function SWEP:ResetBonePositions(vm)
	ix.wepModel.ResetBonePositions(vm)
end

function SWEP:DoDrawCrosshair()
	if (ix.gcReticle) then
		ix.gcReticle.Draw(self)
	end

	return true
end
