local VFX = ix.meta.vfx or {}

VFX.id = ""
VFX.order = 100
VFX.blend = "alpha"
VFX.maskMode = "inside"
VFX.maskModeSet = {inside = true}
VFX.maxDistance = 0
VFX.minPixelHeight = 0
VFX.colorModifyWeight = 1
VFX.__index = VFX

function VFX:__tostring()
	return "vfx["..self.id.."]"
end

function VFX:__eq(other)
	return self:GetID() == other:GetID()
end

function VFX:GetID()
	return self.id
end

function VFX:OnStart(ent, state)
end

function VFX:OnEnd(ent, state)
end

function VFX:DrawWorld(ent, state)
end

function VFX:DrawMasked(ent, state)
end

function VFX:DrawScreen(ent, state)
end

function VFX:GetColorModify(ent, state)
	if (!self.colorModify) then
		return nil
	end

	return self.colorModify, self.colorModifyWeight * self:GetStatusAlpha(ent)
end

function VFX:GetStatusAlpha(ent)
	if (!self.statusEffect) then
		return 1
	end

	local applied = ent.ixAppliedStatusEffects
	local effect = applied and applied[self.statusEffect]

	if (!effect or !effect.taskObj or !effect.defaultDuration or effect.defaultDuration <= 0) then
		return 0
	end

	local fraction = math.Clamp((effect.taskObj.finishTime - CurTime()) / effect.defaultDuration, 0, 1)
	local ease = self.ease and math.ease[self.ease]

	if (ease) then
		fraction = math.Clamp(ease(fraction), 0, 1)
	end

	return fraction
end

function VFX:GetScale(ent)
	local scale = ent.GetModelScale and ent:GetModelScale()

	if (!scale or scale <= 0) then
		return 1
	end

	return scale
end

function VFX:GetBillboardSize(ent)
	local mins, maxs = ent:GetModelRenderBounds()

	return math.max(maxs.x - mins.x, maxs.y - mins.y) * 1.5 * self:GetScale(ent)
end

function VFX:GetModelHeight(ent)
	local mins, maxs = ent:GetModelRenderBounds()

	return (maxs.z - mins.z) * self:GetScale(ent)
end

function VFX:GetBillboardNormal(ent)
	local origin = ix.vfx.viewOrigin or EyePos()
	local normal = origin - ent:GetPos()

	if (normal:LengthSqr() < 1) then
		return (ix.vfx.viewAngles or EyeAngles()):Forward() * -1
	end

	return normal:GetNormalized()
end

function VFX:CreateClones(ent, state, count, bBodygroups)
	if (state.clones) then
		return state.clones
	end

	local clones = {}
	local positions = {}
	local angles = {}
	local origin = ent:GetPos()
	local eyeAngles = ent:GetAngles()

	for i = 1, count do
		local clone = ClientsideModel(ent:GetModel())

		if (!IsValid(clone)) then
			continue
		end

		clone:SetPos(origin)
		clone:Spawn()
		clone:SetNoDraw(true)
		clone:SetModelScale(ent:GetModelScale())
		clone.bClone = true

		if (bBodygroups) then
			for _, v in ipairs(ent:GetBodyGroups() or {}) do
				clone:SetBodygroup(v.id, ent:GetBodygroup(v.id))
			end
		end

		clones[#clones + 1] = clone
		positions[#positions + 1] = Vector(origin)
		angles[#angles + 1] = Angle(0, eyeAngles.y, 0)
	end

	state.clones = clones
	state.clonePositions = positions
	state.cloneAngles = angles

	return clones
end

function VFX:RemoveClones(state)
	if (!state.clones) then
		return
	end

	for _, clone in ipairs(state.clones) do
		if (IsValid(clone)) then
			clone:Remove()
		end
	end

	state.clones = nil
	state.clonePositions = nil
	state.cloneAngles = nil
end

function VFX:DrawClones(ent, state, alpha, spread, followRate, bChaotic)
	local clones = state.clones

	if (!clones or #clones == 0) then
		return 0
	end

	local model = ent:GetModel()
	local origin = ent:GetPos()
	local yaw = ent:GetAngles().y
	local sequence = ent:GetSequence()
	local cycle = ent:GetCycle()
	local scale = ent:GetModelScale()
	local moveX = ent:GetPoseParameter("move_x")
	local moveY = ent:GetPoseParameter("move_y")
	local frameTime = FrameTime()
	local time = CurTime()
	local drawn = 0

	spread = spread * self:GetScale(ent)

	render.SetBlend(alpha)

	for i = 1, #clones do
		local clone = clones[i]

		if (!IsValid(clone)) then
			continue
		end

		if (clone:GetSequence() != sequence) then
			clone:ResetSequence(sequence)
		end

		clone:SetPoseParameter("move_x", moveX)
		clone:SetPoseParameter("move_y", moveY)
		clone:SetModelScale(scale)
		clone:SetCycle(cycle)

		local wobble

		if (bChaotic) then
			wobble = Vector(
				math.Rand(-spread, spread),
				math.Rand(-spread, spread),
				math.Rand(-spread, spread) * 0.33
			)
		else
			local phase = i * 1.7

			wobble = Vector(
				math.sin(time * 3.1 + phase) * spread,
				math.cos(time * 2.7 + phase) * spread,
				math.sin(time * 4.3 + phase) * spread * 0.15
			)
		end

		local blendRate = 1 - math.exp(-(followRate / i) * frameTime)

		state.clonePositions[i] = LerpVector(blendRate, state.clonePositions[i], origin + wobble)
		state.cloneAngles[i] = LerpAngle(blendRate, state.cloneAngles[i], Angle(0, yaw, 0))

		render.Model({
			model = model,
			pos = state.clonePositions[i],
			angle = state.cloneAngles[i]
		}, clone)

		drawn = drawn + 1
	end

	render.SetBlend(1)

	return drawn
end

ix.meta.vfx = VFX
