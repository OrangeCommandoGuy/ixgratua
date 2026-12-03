function ENT:CreateRagdoll(damageInfo)
	if (!self.bCustomRagdollCreation) then
		local body = ents.Create("prop_ragdoll")
		if (!IsValid(body)) then return end

		if (self.nbLabRunID and (!ix.nbLab or !ix.nbLab.TrackAuxiliary or !ix.nbLab.TrackAuxiliary(self, body))) then
			body:Remove()

			return
		end

		body:SetModel(self:GetModel())
		body:SetSkin(self:GetSkin())
		body:SetPos(self:GetPos())
		body:SetAngles(self:GetAngles())
		body:SetCollisionGroup(COLLISION_GROUP_WEAPON)
		body:SetRenderMode(RENDERMODE_TRANSCOLOR)
		body.bNoPickup = self.bRagdollNoPickup

		for i = 0, (self:GetNumBodyGroups() - 1) do
			body:SetBodygroup(i, self:GetBodygroup(i))
		end

		body:Spawn()
		body:Activate()

		for i = 0, self:GetBoneCount() do
			local bone = body:GetPhysicsObjectNum(i)
			if (IsValid(bone)) then
				local pos, ang = self:GetBonePosition(body:TranslatePhysBoneToBone(i))
				bone:SetPos(pos)
				bone:SetAngles(ang)
				bone:EnableMotion(true)
			end
		end

		local physObj = body:GetPhysicsObject()

		if (IsValid(physObj)) then
			physObj:ApplyForceOffset(damageInfo:GetDamageForce(), damageInfo:GetDamagePosition())
		end

		if (self.ragdollLiveTime > 0) then
			timer.Simple(self.ragdollLiveTime, function()
				if (IsValid(body)) then
					body:Fire("FadeAndRemove", 1)
				end
			end)
		end

		return body
	else
		self:CreateCustomRagdoll(damageInfo)
	end
end

function ENT:CreateCustomRagdoll()
end

ENT.canBeTakedowned = false

function ENT:Takedown(sequence, client)
	if (!self.canBeTakedowned) then return end
	self.canBeTakedowned = false
	self:SetAngles((self:GetPos() - client:GetPos()):Angle())
	client:SetPos(self:GetPos())
	self:SetCollisionGroup(COLLISION_GROUP_WEAPON)
	self:PlaySequenceAndWait(sequence)

	local dmginfo = DamageInfo()
	dmginfo:SetAttacker(client)
	self:OnKilled(dmginfo)
end
