local FALLBACK_NORMAL = Vector(0, 0, 1)

function SWEP:DoSaberHitFX(position, normal, target, parried, soundHost)
	local kind = parried and "parry" or "block"

	if (IsValid(target)) then
		local actor = target:IsPlayer() or target:IsNPC() or target:IsNextBot()
		kind = actor and "hit" or "object"
		soundHost = target
	end

	if (normal.x == 0 and normal.y == 0 and normal.z == 0) then
		normal = FALLBACK_NORMAL
	end

	local sounds = istable(self.saberSounds) and self.saberSounds or nil
	local definition = sounds and sounds[kind]

	if (definition == nil and kind == "object" and sounds) then
		definition = sounds.hit
	end

	local impactSound

	if (definition != nil) then
		if (istable(definition)) then
			definition = #definition > 0 and definition[math.random(#definition)] or nil
		end

		impactSound = isstring(definition) and definition or ""
	end

	netstream.Start(position, "ixSaberHit", kind, position, normal, soundHost, impactSound)
end

function SWEP:DoHitFX(position, normal, target, parried, soundHost)
	self:DoSaberHitFX(position, normal, target, parried, soundHost)
end
