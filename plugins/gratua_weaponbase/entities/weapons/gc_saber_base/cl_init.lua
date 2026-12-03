include("shared.lua")

local AXES = {forward = "Forward", right = "Right", up = "Up"}
local MAX_BLADE_LENGTH = 128
local COORDINATE_LIMIT = 32768
local CONTACT_SOUND_INTERVAL = 0.1
local SCORCH_DISTANCE_SQR = 4
local SCORCH_SCALE = 0.3
local CONTACT_SOUND_LEVEL = 75
local SHADER_SURFACE_CONTACT = 1
local SCORCH_MATERIAL = Material(util.DecalMaterial("FadingScorch"))

local function FiniteVector(value)
	return isvector(value) and value.x == value.x and value.y == value.y and value.z == value.z
		and math.abs(value.x) <= COORDINATE_LIMIT and math.abs(value.y) <= COORDINATE_LIMIT
		and math.abs(value.z) <= COORDINATE_LIMIT
end

function SWEP:UpdateSaberContactFX(renderedModel)
	if (!IsValid(renderedModel) or self:GetNoDraw() or render.GetRenderTarget()) then return end
	if (!ix.saberEffects or !ix.saberEffects.ready) then return end

	local native = self.isGratuaNextbotWep == true
	local owner = native and self:GetWepOwner() or self:GetOwner()
	if (!IsValid(owner) or owner:IsDormant() or owner:GetNoDraw() or owner:Health() <= 0) then return end

	local axis, length, sounds

	if (native) then
		local descriptor = self:GetNetVar("saberEffects")
		if (!istable(descriptor) or renderedModel != self
			or !owner.GetNetWeapon or owner:GetNetWeapon() != self) then return end

		axis, length, sounds = descriptor.axis, descriptor.length, descriptor.sounds
	else
		local element = self.WElements and self.WElements[self.trailElement]
		if (!element or element.type != "Model" or element.hide or element.modelEnt != renderedModel) then return end
		if (!owner:IsPlayer() or !owner:Alive() or owner:GetActiveWeapon() != self) then return end

		axis, length, sounds = self.trailAxis, self.trailLength, self.saberSounds
	end

	local getAxis = AXES[axis]
	if (!getAxis or !isnumber(length) or !(length > 0 and length <= MAX_BLADE_LENGTH)) then return end

	local frame = FrameNumber()
	if (self.ixSaberScorchFrame == frame) then return end

	local first, angles = renderedModel:GetPos(), renderedModel:GetAngles()
	local last = first + angles[getAxis](angles) * length
	if (!FiniteVector(first) or !FiniteVector(last)) then return end

	self.ixSaberScorchFrame = frame
	self.ixSaberContact = nil

	local trace = util.TraceLine({
		start = first,
		endpos = last,
		mask = MASK_SHOT_HULL,
		filter = {owner, self, renderedModel}
	})

	if (!trace or !trace.Hit or trace.HitSky or trace.StartSolid or trace.AllSolid
		or !FiniteVector(trace.HitPos) or !FiniteVector(trace.HitNormal)
		or (!trace.HitWorld and !IsValid(trace.Entity))) then
		self.ixSaberScorchPosition, self.ixSaberScorchEntity = nil, nil
		local contact = self.ixSaberSurfaceContact
		self.ixSaberSurfaceContact = nil

		if (contact) then
			contact:End()
		end

		return
	end

	local target = trace.Entity
	local actor = !trace.HitWorld and (target:IsPlayer() or target:IsNPC() or target:IsNextBot())
	local now = CurTime()
	local surfaceDamage = ix.surfaceDamage
	local shaders = surfaceDamage and ix.plugin.Get("gratua_shaders")
	local canShader = shaders and shaders:GetOption("surfaceDamage.enabled", true)
		and surfaceDamage.IsSuitableTrace(trace)
	local contact = self.ixSaberSurfaceContact

	if (contact and (contact.ended or !canShader
		or self.ixSaberSurfaceModel != renderedModel or self.ixSaberSurfaceOwner != owner)) then
		self.ixSaberSurfaceContact = nil
		contact:End()
		contact = nil
	end

	local shaderContact = false

	if (canShader) then
		if (contact) then
			shaderContact = contact:ExtendTrace(trace) and true or false
		else
			contact = surfaceDamage.BeginSaberContact(trace)
			shaderContact = contact != nil
			self.ixSaberSurfaceContact = contact
			self.ixSaberSurfaceModel, self.ixSaberSurfaceOwner = renderedModel, owner
		end
	end

	local nextSound = self.ixSaberContactSoundNext or 0
	if (!actor and (now >= nextSound or nextSound - now > CONTACT_SOUND_INTERVAL)) then
		local contactSounds

		if (istable(sounds)) then
			contactSounds = sounds.contact

			if (contactSounds == nil and !trace.HitWorld) then
				contactSounds = sounds.object
			end

			if (contactSounds == nil) then
				contactSounds = sounds.hit
			end
		end

		if (contactSounds == nil) then
			contactSounds = trace.HitWorld and "saber_hitwall_spark" or "saber_lighthit"
		end

		self.ixSaberContactSoundNext = now + CONTACT_SOUND_INTERVAL
		ix.saberEffects.PlaySound(contactSounds, trace.HitPos, CONTACT_SOUND_LEVEL)
	end

	local position = trace.HitWorld and trace.HitPos or target:WorldToLocal(trace.HitPos)
	if (self.ixSaberScorchEntity == target and self.ixSaberScorchShader == shaderContact
		and self.ixSaberScorchPosition
		and self.ixSaberScorchPosition:DistToSqr(position) <= SCORCH_DISTANCE_SQR) then return end

	self.ixSaberScorchPosition, self.ixSaberScorchEntity = position, target
	self.ixSaberScorchShader = shaderContact

	if (trace.HitWorld) then
		ix.saberEffects.Play(
			"saber_hitwall",
			trace.HitPos,
			trace.HitNormal,
			shaderContact and SHADER_SURFACE_CONTACT or nil
		)

		return
	end

	if (!shaderContact) then
		util.DecalEx(
			SCORCH_MATERIAL,
			target,
			trace.HitPos,
			trace.HitNormal,
			color_white,
			SCORCH_SCALE,
			SCORCH_SCALE
		)
	end

	if (!actor) then
		ix.saberEffects.Play("saber_hit_generic", trace.HitPos, trace.HitNormal)
	end
end

function SWEP:OnDrawWM(renderedModel)
	self:UpdateSaberContactFX(renderedModel)
end
