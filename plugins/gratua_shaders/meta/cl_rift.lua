local RIFT = ix.meta.rift
local boundsMatrix = Matrix()

function RIFT:ApplyMaterial(material, cameraMatrix, historyWeight, elapsedSeconds)
	local mins, maxs = self.mins, self.maxs
	boundsMatrix:SetUnpacked(
		mins.x, maxs.x, 0, 0,
		mins.y, maxs.y, 0, 0,
		mins.z, maxs.z, 0, 0,
		0, 0, 0, 0
	)

	material:SetMatrix("$viewprojmat", cameraMatrix)
	material:SetMatrix("$invviewprojmat", boundsMatrix)
	material:SetFloat("$c0_x", self.distortion)
	material:SetFloat("$c0_y", self.emission)
	material:SetFloat("$c0_z", self.scale)
	material:SetFloat("$c0_w", self.speed)
	material:SetFloat("$c1_x", self.feather)
	material:SetFloat("$c1_y", self.density)
	material:SetFloat("$c1_z", self.membrane)
	material:SetFloat("$c1_w", elapsedSeconds)
	material:SetFloat("$c2_x", self.patternSeed)
	material:SetFloat("$c2_y", self.displacement)
	material:SetFloat("$c2_w", historyWeight)
	material:SetFloat("$c3_z", CurTime())
	material:SetFloat("$c3_w", self.intensity)
end
