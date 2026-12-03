local PLAYER = FindMetaTable("Player")

if (SERVER) then
	function PLAYER:PowerDodge(cmd, mv)
		if (self.ixSliding) then
			self.ixDodge = nil
			return
		end

		self.ixDodge = true

		netstream.Start(nil, "ixMovementPowerDodgeStart", self)

		self:PlayGestureAnimationEx("leap", false, GESTURE_SLOT_CUSTOM, 0.75)
		self:EmitSound("val/eldenring/malenia/dash.mp3", 90, math.random(90, 110), 0.5, CHAN_AUTO)
		self:AddGestureWeightTween(1, GESTURE_SLOT_CUSTOM, 0.6, "inOutQuad", function()
			if (!IsValid(self)) then return end

			self.ixSavedVelocity = nil

			self:SetPos(util.TraceHull({
				start = self:GetPos() + self:GetUp() * 10,
				endpos = self:EyePos() + self:EyeAngles():Forward() * 1200,
				filter = self,
				mins = Vector(-16, -16, 0),
				maxs = Vector(16, 16, 72)
			}).HitPos)
			self:EmitSound("roach/er/asn/parry.mp3", 90, math.random(90, 110), 0.25, CHAN_AUTO)

			timer.Simple(0.1, function()
				if (!IsValid(self)) then return end

				local dir = self:EyeAngles():Forward()
				dir.z = 0
				self:SetVelocity(dir * 400)
			end)

			self:PlayGestureAnimationEx("flinch_phys_02", true, GESTURE_SLOT_CUSTOM, 1)
		end)

		timer.Simple(0.6, function()
			if (!IsValid(self)) then return end

			netstream.Start(nil, "ixMovementPowerDodgeEnd", self)
		end)

		timer.Simple(3, function()
			if (!IsValid(self)) then return end

			self.ixDodge = nil
		end)
	end
end

if (CLIENT) then
	netstream.Hook("ixMovementPowerDodgeStart", function(ent)
		if (!IsValid(ent)) then return end

		ParticleEffectAttach("ds3_cinder_heal_aura", PATTACH_POINT_FOLLOW, ent, 0)
		ParticleEffectAttach("bo3_thrasher_aura", PATTACH_POINT_FOLLOW, ent, 0)
	end)

	netstream.Hook("ixMovementPowerDodgeEnd", function(ent)
		if (!IsValid(ent)) then return end

		ent:StopParticles()

		ParticleEffectAttach("ds3_watcher_dirt_circular", PATTACH_POINT_FOLLOW, ent, 0)
		ParticleEffectAttach("bo3_panzer_landing", PATTACH_POINT_FOLLOW, ent, 0)
	end)
end

function MOVEMENT:EntityTakeDamage(client, dmginfo)
	if (dmginfo:IsFallDamage() and client:IsAllowedToPowerDodge()) then
		dmginfo:ScaleDamage(0)
	end
end
