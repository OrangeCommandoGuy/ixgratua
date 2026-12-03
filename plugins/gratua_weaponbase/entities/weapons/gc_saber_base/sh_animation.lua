local MOVE_EPSILON = 1
local FULL_BODY_EXIT_SPEED = 8
local SWIMMING_LEVEL = 2
local DEFAULT_PLAYBACK_RATE = 1
local MAX_PLAYBACK_RATE = 1.25
local DEFAULT_POSE_SMOOTH = 0.12
local DEFAULT_RATE_SMOOTH = 0.12
local MAX_FRAME_DELTA = 0.1
local RUN_ENTER_SCALE = 1.15
local RUN_EXIT_SCALE = 1.05
local DEFAULT_BLEND_IN = 0.12
local DEFAULT_BLEND_OUT = 0.14
local MAX_NATIVE_LAYERS = 15
local GESTURE_SLOT = GESTURE_SLOT_ATTACK_AND_RELOAD
local SECOND_GESTURE_SLOT = GESTURE_SLOT_GRENADE
local GESTURE_VERSION = 2
local NATIVE_WEIGHT_EPSILON = 0.00001
local ORIENTATION_EPSILON = 0.00001

local function LayerMatches(client, state)
	return state.layer != nil and client:IsValidLayer(state.layer)
		and client:GetLayerSequence(state.layer) == state.sequence
end

local function FindLayer(client, sequence, previous, excluded)
	local found
	local changes = 0

	for layer = 0, MAX_NATIVE_LAYERS - 1 do
		if (layer != excluded and client:IsValidLayer(layer)
			and client:GetLayerSequence(layer) == sequence) then
			local before = previous[layer]
			local changed = !before or before.sequence != sequence

			if (!changed) then
				changed = before.cycle != client:GetLayerCycle(layer)
					or before.weight != client:GetLayerWeight(layer)
					or before.rate != client:GetLayerPlaybackRate(layer)
			end

			if (changed) then
				found = layer
				changes = changes + 1
			end
		end
	end

	if (changes == 1) then return found end
end

local function ForeignGesture(client, slot)
	return client.tweens and client.tweens["gestureWeight_"..tostring(slot)]
		or client.ixGestureState and client.ixGestureState[slot]
		or client.ixGestureTeardown and client.ixGestureTeardown[slot]
end

local function OwnsGestureFields(weapon, state)
	local client = state.client
	local slot = state.slot

	return IsValid(client) and client.ixSaberWeapon == weapon
		and client.ixCustomWeights == state.weights and state.weights[slot] == state.weight
		and client.ixAppliedWeights == state.applied and state.applied[slot] == state.weight
		and client.ixGestureGenerations == state.generations
		and (!state.generations or state.generations[slot] == state.generation)
		and !ForeignGesture(client, slot)
end

local function OwnsGesture(weapon, state)
	if (!state or !OwnsGestureFields(weapon, state)) then return false end

	local owned = state.client:GetModel() == state.model
		and LayerMatches(state.client, state)
		and math.abs(state.client:GetLayerWeight(state.layer) - (state.nativeWeight or state.weight)) <= NATIVE_WEIGHT_EPSILON
		and math.abs(state.client:GetLayerCycle(state.layer) - state.cycle) <= NATIVE_WEIGHT_EPSILON
		and math.abs(state.client:GetLayerPlaybackRate(state.layer) - (state.rate or 0)) <= NATIVE_WEIGHT_EPSILON

	return owned and OwnsGestureFields(weapon, state)
end

local function OwnsController(weapon, state)
	return state and weapon.ixSaberGesture == state and !state.rejected and OwnsGesture(weapon, state.current)
		and (!state.outgoing or OwnsGesture(weapon, state.outgoing))
		and OwnsGestureFields(weapon, state.current)
end

local function GestureWeight(state)
	local fraction = state.blendDuration > 0
		and math.Clamp((CurTime() - state.blendAt) / state.blendDuration, 0, 1) or 1
	local eased = fraction * fraction * (3 - 2 * fraction)

	return state.blendFrom + (state.blendTo - state.blendFrom) * eased
end

local function BlendGesture(state, target, duration)
	state.blendAt = CurTime()
	state.blendFrom = state.opacity or state.weight
	state.blendTo = target
	state.blendDuration = duration
end

local function SetGestureWeight(weapon, state, weight)
	if (!OwnsGesture(weapon, state)) then return false end

	state.weight = weight
	state.nativeWeight = weight
	state.weights[state.slot] = weight
	state.applied[state.slot] = weight
	state.client:AnimSetGestureWeight(state.slot, weight)

	return OwnsGesture(weapon, state)
end

local function SetGestureCycle(weapon, state, cycle)
	if (!OwnsGesture(weapon, state)) then return false end

	state.rate = 0
	state.client:SetLayerPlaybackRate(state.layer, 0)

	if (!OwnsGesture(weapon, state)) then return false end

	state.cycle = cycle
	state.client:SetLayerCycle(state.layer, cycle)

	return OwnsGesture(weapon, state)
end

local function ReleaseGesture(weapon, state)
	if (!state or !OwnsGestureFields(weapon, state)) then return end

	local reset = OwnsGesture(weapon, state)

	if (reset) then
		state.client:AnimResetGestureSlot(state.slot)
	end

	local retainedReset = reset and OwnsGesture(weapon, state)

	if (!retainedReset and state.client:GetModel() == state.model and state.layer and state.client:IsValidLayer(state.layer)
		and OwnsGestureFields(weapon, state)) then
		state.client:RelinquishGestureSlot(state.slot, state.layer, state.model)
	end

	if (!OwnsGestureFields(weapon, state)) then return end

	state.weights[state.slot] = nil
	state.applied[state.slot] = nil
end

local function FreeGestureSlot(client, slot)
	return !client:HasNativeGestureSlot(slot) and !ForeignGesture(client, slot)
		and !(client.ixCustomWeights and client.ixCustomWeights[slot] != nil)
		and !(client.ixAppliedWeights and client.ixAppliedWeights[slot] != nil)
end

local function AcquireGesture(weapon, controller, moveID, start, sequenceName, binding)
	local client = controller.client
	local peer = controller.current
	local slot = peer and (peer.slot == GESTURE_SLOT and SECOND_GESTURE_SLOT or GESTURE_SLOT) or GESTURE_SLOT

	if (!peer and !FreeGestureSlot(client, slot)) then slot = SECOND_GESTURE_SLOT end
	if (!FreeGestureSlot(client, slot)) then return end

	local sequence = client:LookupSequence(sequenceName)
	if (!sequence or sequence < 0) then return end

	if (!FreeGestureSlot(client, slot)) then return end

	client.ixCustomWeights = client.ixCustomWeights or {}
	client.ixAppliedWeights = client.ixAppliedWeights or {}
	client.ixGestureGenerations = client.ixGestureGenerations or {}
	local generations = client.ixGestureGenerations
	generations[slot] = (generations[slot] or 0) + 1
	local state = {
		client = client,
		model = controller.model,
		slot = slot,
		sequence = sequence,
		sequenceName = sequenceName,
		fullBody = sequenceName == binding.FullSequence,
		moveID = moveID,
		start = start,
		weight = 0,
		contribution = 0,
		weights = client.ixCustomWeights,
		applied = client.ixAppliedWeights,
		generations = generations,
		generation = generations[slot],
		cycle = weapon:GetSaberCycle(moveID, CurTime() - start)
	}
	local previous = {}

	for layer = 0, MAX_NATIVE_LAYERS - 1 do
		if (client:IsValidLayer(layer)) then
			previous[layer] = {
				sequence = client:GetLayerSequence(layer),
				cycle = client:GetLayerCycle(layer),
				weight = client:GetLayerWeight(layer),
				rate = client:GetLayerPlaybackRate(layer)
			}
		end
	end

	local model = client:GetModel()

	if (peer and !OwnsGesture(weapon, peer)) then return end

	if (!FreeGestureSlot(client, slot) or model != controller.model or weapon.ixSaberGesture != controller
		or controller.rejected or client.ixCustomWeights != state.weights or client.ixAppliedWeights != state.applied
		or client.ixGestureGenerations != generations or generations[slot] != state.generation
		or client.ixSaberWeapon and client.ixSaberWeapon != weapon
		or peer and !OwnsGestureFields(weapon, peer)) then return end

	client.ixSaberWeapon = weapon
	state.weights[slot] = 0
	state.applied[slot] = 0
	client:AddVCDSequenceToGestureSlot(slot, sequence, state.cycle, false)
	state.layer = FindLayer(client, sequence, previous, peer and peer.layer)

	if (!OwnsGestureFields(weapon, state)) then return end

	if (!state.layer) then
		client:AnimResetGestureSlot(slot)

		if (OwnsGestureFields(weapon, state)) then
			state.weights[slot] = nil
			state.applied[slot] = nil
		end

		return
	end

	local cycle = state.cycle
	state.nativeWeight = client:GetLayerWeight(state.layer)
	state.rate = client:GetLayerPlaybackRate(state.layer)
	state.cycle = client:GetLayerCycle(state.layer)

	if (!SetGestureWeight(weapon, state, 0) or !SetGestureCycle(weapon, state, cycle)) then
		ReleaseGesture(weapon, state)

		return
	end

	return state
end

local function SameSpineAngle(first, last)
	return first.p == last.p and first.y == last.y and first.r == last.r
end

local function SpineIdentityMatches(client, state, spine)
	return client:GetModel() == state.model
		and client:LookupBone("ValveBiped.Bip01_Spine") == spine.bone
		and client:GetBoneName(spine.bone) == "ValveBiped.Bip01_Spine"
		and client:LookupBone("ValveBiped.Bip01_Pelvis") == spine.pelvis
		and client:GetBoneName(spine.pelvis) == "ValveBiped.Bip01_Pelvis"
		and client:GetBoneParent(spine.bone) == spine.pelvis
end

local function SpineMappingMatches(client, state, spine)
	return client:GetBoneCount() == spine.boneCount and SpineIdentityMatches(client, state, spine)
end

local function RejectSpine(weapon, state)
	local client = state.client

	if (IsValid(client) and client.ixSaberSpineWeapon == weapon and client.ixSaberSpineState == state) then
		client.ixSaberSpineWeapon = nil
		client.ixSaberSpineState = nil
	end

	if (weapon.ixSaberSpineCleanup == state) then weapon.ixSaberSpineCleanup = nil end

	state.spine = nil
	state.spineRejected = true
end

local SPINE_CLEANUP_INTERVAL = 0.25
local SPINE_CLEANUP_RETRIES = 16
local ClearSpine

ClearSpine = function(weapon, state)
	state = state or weapon.ixSaberSpineCleanup
	if (!state or !state.spine) then return end

	local client, spine = state.client, state.spine

	if (!IsValid(client) or client.ixSaberSpineWeapon != weapon or client.ixSaberSpineState != state) then
		RejectSpine(weapon, state)

		return
	end

	if (!SpineIdentityMatches(client, state, spine)) then
		weapon.ixSaberSpineCleanup = state

		if (!spine.cleanupQueued and (spine.cleanupRetries or 0) < SPINE_CLEANUP_RETRIES) then
			spine.cleanupQueued = true
			spine.cleanupRetries = (spine.cleanupRetries or 0) + 1
			timer.Simple(
				SPINE_CLEANUP_INTERVAL,
				function()
					spine.cleanupQueued = nil

					if (state.spine == spine and weapon.ixSaberSpineCleanup == state) then
						ClearSpine(weapon, state)
					end
				end
			)
		end

		return
	end

	if (!SameSpineAngle(client:GetManipulateBoneAngles(spine.bone), spine.written)) then
		RejectSpine(weapon, state)

		return
	end

	client:ManipulateBoneAngles(spine.bone, Angle(0, 0, 0), false)
	RejectSpine(weapon, state)
	state.spineRejected = nil
end

local function ClearGesture(weapon)
	local state = weapon.ixSaberGesture
	ClearSpine(weapon, state)
	weapon.ixSaberGesture = nil

	if (!state or !IsValid(state.client) or state.client.ixSaberWeapon != weapon) then return end

	local client = state.client

	if (state.version == GESTURE_VERSION) then
		ReleaseGesture(weapon, state.outgoing)
		ReleaseGesture(weapon, state.current)
	else
		local weights = client.ixCustomWeights
		local lease = {
			client = client,
			slot = GESTURE_SLOT,
			weight = state.weight,
			weights = state.weights,
			applied = client.ixAppliedWeights,
			generations = client.ixGestureGenerations,
			generation = client.ixGestureGenerations and client.ixGestureGenerations[GESTURE_SLOT]
		}
		local owned = weights and lease.applied and !lease.generation and OwnsGestureFields(weapon, lease)

		if (owned and client:GetModel() == state.model and LayerMatches(client, state)
			and OwnsGestureFields(weapon, lease)) then
			client:AnimResetGestureSlot(GESTURE_SLOT)
		end

		if (owned and OwnsGestureFields(weapon, lease)) then
			weights[GESTURE_SLOT] = nil
			lease.applied[GESTURE_SLOT] = nil
		end
	end

	if (client.ixSaberWeapon == weapon and !weapon.ixSaberGesture) then client.ixSaberWeapon = nil end
end

local function RejectGesture(weapon, state)
	ClearSpine(weapon, state)
	ReleaseGesture(weapon, state.outgoing)
	ReleaseGesture(weapon, state.current)
	state.current = nil
	state.outgoing = nil
	state.rejected = true

	if (weapon.ixSaberGesture == state and IsValid(state.client) and state.client.ixSaberWeapon == weapon) then
		state.client.ixSaberWeapon = nil
	end
end

local function ApplyGesture(weapon, state)
	if (!OwnsController(weapon, state)) then
		RejectGesture(weapon, state)

		return
	end

	state.opacity = GestureWeight(state)
	local mix = state.outgoing and GestureWeight(state.mix) or 1
	local current = state.current
	local outgoing = state.outgoing
	current.contribution = state.opacity * mix

	if (outgoing) then outgoing.contribution = state.opacity * (1 - mix) end

	local low = current.slot == GESTURE_SLOT and current or outgoing
	local high = current.slot == SECOND_GESTURE_SLOT and current or outgoing
	local highWeight = high and high.contribution or 0
	local lowWeight = low and highWeight < 1 and low.contribution / (1 - highWeight) or 0

	if (low and low.fullBody and high and !high.fullBody) then
		lowWeight = low.contribution
	end

	if (high and !SetGestureWeight(weapon, high, highWeight)) then
		RejectGesture(weapon, state)

		return
	end

	if (low and !SetGestureWeight(weapon, low, math.Clamp(lowWeight, 0, 1))) then
		RejectGesture(weapon, state)

		return
	end

	if (low) then low.contribution = low.weight * (1 - highWeight) end

	if (high) then high.contribution = high.weight end

	state.weight = (low and low.contribution or 0) + (high and high.contribution or 0)

	if (outgoing and mix >= 1) then
		ReleaseGesture(weapon, outgoing)
		state.outgoing = nil
		state.mix = nil
	end

	if (!OwnsController(weapon, state)) then
		RejectGesture(weapon, state)

		return
	end

	state.cycle = current.cycle

	if (state.fading and state.weight <= 0) then
		ClearGesture(weapon)
	end
end

local WALLCLIMB_DURATION = 0.9

local function CanAnimate(weapon, client, locomotion)
	if (!IsValid(client) or !client:Alive() or client:GetActiveWeapon() != weapon
		or !client:IsWepRaised() or client:GetMoveType() != MOVETYPE_WALK
		or client:InVehicle() or client:WaterLevel() >= SWIMMING_LEVEL
		or client:IsRestricted() or client:GetNetVar("forcedSequence") or client:GetNetVar("ixDownAnim")
		or client.ixDodge) then return false end

	if (locomotion and (!client:IsOnGround() or client:Crouching())) then return false end

	local movement = ix.movement
	if (!movement) then return true end
	if (movement.IsRestricted(client) or movement.IsDownedVisually(client)) then return false end

	local state = movement.State
	local climbTime = state(client, "wallclimb", "ClimbTime", 0)

	return state(client, "dodge", "DodgeDir", vector_origin):LengthSqr() == 0
		and state(client, "grapple", "Anchor", vector_origin):LengthSqr() == 0
		and state(client, "mantle", "TraversalKind", 0) == 0
		and !state(client, "wallrun", "WallRunning", false)
		and !state(client, "slide", "Sliding", false)
		and !state(client, "jumppack", "Thrusting", false)
		and !state(client, "sprint", "Tactical", false)
		and state(client, "shuffle", "ShuffleSlideEnd", 0) <= CurTime()
		and (climbTime <= 0 or CurTime() - climbTime >= WALLCLIMB_DURATION)
end

local function ClearMain(weapon)
	local state = weapon.ixSaberMain
	weapon.ixSaberMain = nil

	if (!state or !IsValid(state.client) or state.client.ixSaberMainWeapon != weapon) then return end

	local client = state.client
	client.ixSaberMainWeapon = nil

	if (client:GetModel() != state.model or client:GetSequence() != state.sequence) then return end

	if (client.ixForcedAnimRate == state.rate) then
		client.ixForcedAnimRate = nil
	end

	client:SetPoseParameter("move_x", 0)
	client:SetPoseParameter("move_y", 0)

	if (client:GetPlaybackRate() == state.rate) then
		client:SetPlaybackRate(DEFAULT_PLAYBACK_RATE)
	end
end

function SWEP:ClearSaberAnimation()
	ClearMain(self)
	ClearGesture(self)
end

function SWEP:CanSaberAnimation(locomotion)
	return CanAnimate(self, self:GetOwner(), locomotion)
end

function SWEP:CalcSaberMainActivity(velocity)
	local client = self:GetOwner()

	if (!self.saberLocomotion) then
		ClearMain(self)

		return
	end

	if (!CanAnimate(self, client, true)) then
		ClearMain(self)

		if (!CanAnimate(self, client, false)) then
			ClearGesture(self)
		end

		return
	end

	local style = self:GetSaberStyle()
	local locomotion = style and style.Locomotion

	if (!locomotion) then
		self:ClearSaberAnimation()

		return
	end

	local speed = velocity:Length2D()
	local state = self.ixSaberMain
	local walkSpeed = client:GetWalkSpeed()
	local runScale = state and state.gait == "Run" and RUN_EXIT_SCALE or RUN_ENTER_SCALE
	local gait = speed <= MOVE_EPSILON and "Idle" or speed > walkSpeed * runScale and "Run" or "Walk"
	local sequence = client:LookupSequence(locomotion[gait])
	if (!sequence or sequence < 0) then
		self:ClearSaberAnimation()

		return
	end

	local model = client:GetModel()

	if (state and (state.client != client or state.model != model)) then
		self:ClearSaberAnimation()
		state = nil
	end

	if (!state) then
		state = {client = client, model = model}
		self.ixSaberMain = state
	end

	local frequency = state.frequency

	if (!frequency and state.sequence) then
		local duration = client:SequenceDuration(state.sequence)

		if (duration > 0) then frequency = (state.rate or DEFAULT_PLAYBACK_RATE) / duration end
	end

	if (client:GetSequence() != sequence) then
		local phase = state.gait and state.gait != "Idle" and gait != "Idle" and client:GetCycle() or 0
		client:SetSequence(sequence)
		client:SetCycle(phase)
	end

	local moveX, moveY = 0, 0

	if (gait != "Idle") then
		local yaw = math.rad(client:EyeAngles().y)
		moveX = (velocity.x * math.cos(yaw) + velocity.y * math.sin(yaw)) / speed
		moveY = (velocity.x * math.sin(yaw) - velocity.y * math.cos(yaw)) / speed
	end

	local now = CurTime()
	local elapsed = math.Clamp(state.updatedAt and now - state.updatedAt or FrameTime(), 0, MAX_FRAME_DELTA)
	local poseTime = self.saberPoseSmoothTime or DEFAULT_POSE_SMOOTH
	local rateTime = self.saberRateSmoothTime or DEFAULT_RATE_SMOOTH
	local poseFraction = poseTime > 0 and 1 - math.exp(-elapsed / poseTime) or 1
	local rateFraction = rateTime > 0 and 1 - math.exp(-elapsed / rateTime) or 1
	local previousBlend = state.moveBlend
		or math.sqrt((state.moveX or 0) ^ 2 + (state.moveY or 0) ^ 2)
	local moveAngle = gait != "Idle" and math.atan2(moveY, moveX) or state.moveAngle or 0
	local previousAngle = state.moveAngle
		or (previousBlend > 0 and math.atan2(state.moveY, state.moveX) or moveAngle)
	local turn = (moveAngle - previousAngle + math.pi) % (2 * math.pi) - math.pi

	if (math.abs(turn + math.pi) <= ORIENTATION_EPSILON) then turn = math.pi end

	state.moveAngle = (previousAngle + turn * poseFraction + math.pi) % (2 * math.pi) - math.pi
	moveX, moveY = math.cos(state.moveAngle), math.sin(state.moveAngle)
	local moveBlend = 0

	if (gait != "Idle") then
		client:SetPoseParameter("move_x", moveX)
		client:SetPoseParameter("move_y", moveY)
		local nominal = client:GetSequenceGroundSpeed(sequence)
		moveBlend = nominal > 0 and math.Clamp(speed / nominal, 0, 1) or 1
	end

	state.moveBlend = previousBlend + (moveBlend - previousBlend) * poseFraction
	state.moveX = moveX * state.moveBlend
	state.moveY = moveY * state.moveBlend
	client:SetPoseParameter("move_x", state.moveX)
	client:SetPoseParameter("move_y", state.moveY)
	local rate = DEFAULT_PLAYBACK_RATE

	if (gait != "Idle") then
		local blendedSpeed = client:GetSequenceGroundSpeed(sequence)

		if (blendedSpeed > 0) then
			rate = speed / blendedSpeed
		end
	end

	local maxRate = self.saberMaxPlaybackRate or MAX_PLAYBACK_RATE

	if (gait == "Run" and self.saberMaxRunPlaybackRate) then
		maxRate = math.min(maxRate, self.saberMaxRunPlaybackRate)
	end

	rate = math.min(rate, maxRate)
	local duration = client:SequenceDuration(sequence)

	if (duration > 0) then
		frequency = frequency or (state.rate or DEFAULT_PLAYBACK_RATE) / duration
		frequency = frequency + (rate / duration - frequency) * rateFraction
		rate = math.min(frequency * duration, maxRate)
		state.frequency = rate / duration
	else
		rate = (state.rate or DEFAULT_PLAYBACK_RATE)
			+ (rate - (state.rate or DEFAULT_PLAYBACK_RATE)) * rateFraction
		state.frequency = nil
	end

	state.updatedAt = math.max(state.updatedAt or now, now)
	client:SetPlaybackRate(rate)
	client.ixForcedAnimRate = rate
	client.ixSaberMainWeapon = self
	state.sequence = sequence
	state.gait = gait
	state.rate = rate

	return ACT_HL2MP_IDLE, sequence
end

local function SpineNumber(value)
	return isnumber(value) and value == value and math.abs(value) < math.huge
end

local function SpineAngle(values)
	if (type(values) != "table" or !SpineNumber(values[1])
		or !SpineNumber(values[2]) or !SpineNumber(values[3])) then return end

	return Angle(values[1], values[2], values[3])
end

local function SpineQuaternion(matrix)
	local angle = matrix:GetAngles()
	local pitch, yaw, roll = math.rad(angle.p) / 2, math.rad(angle.y) / 2, math.rad(angle.r) / 2
	local cp, sp = math.cos(pitch), math.sin(pitch)
	local cy, sy = math.cos(yaw), math.sin(yaw)
	local cr, sr = math.cos(roll), math.sin(roll)

	return sr * cp * cy - cr * sp * sy,
		cr * sp * cy + sr * cp * sy,
		cr * cp * sy - sr * sp * cy,
		cr * cp * cy + sr * sp * sy
end

local function BlendSpineOrientation(first, last, fraction)
	if (fraction <= 0) then return first end
	if (fraction >= 1) then return last end

	local ax, ay, az, aw = SpineQuaternion(first)
	local bx, by, bz, bw = SpineQuaternion(last)
	local dot = ax * bx + ay * by + az * bz + aw * bw

	if (dot < 0) then
		bx, by, bz, bw = -bx, -by, -bz, -bw
		dot = -dot
	end

	local angle = math.acos(math.Clamp(dot, 0, 1))
	local sine = math.sin(angle)
	local a, b = 1 - fraction, fraction

	if (sine > ORIENTATION_EPSILON) then
		a = math.sin((1 - fraction) * angle) / sine
		b = math.sin(fraction * angle) / sine
	end

	local x, y, z, w = ax * a + bx * b, ay * a + by * b, az * a + bz * b, aw * a + bw * b
	local length = math.sqrt(x * x + y * y + z * z + w * w)
	x, y, z, w = x / length, y / length, z / length, w / length
	local result = Matrix()
	result:SetAngles(
		Angle(
			math.deg(math.asin(math.Clamp(2 * (w * y - z * x), -1, 1))),
			math.deg(math.atan2(2 * (w * z + x * y), 1 - 2 * (y * y + z * z))),
			math.deg(math.atan2(2 * (w * x + y * z), 1 - 2 * (x * x + y * y)))
		)
	)

	return result
end

local function SpinePose(weapon, state, cycle)
	if (!state or !SpineNumber(cycle)) then return end

	local _, binding = weapon:GetSaberMove(state.moveID)
	local _, catalogue = weapon:GetSaberStyle()
	local parent = binding and catalogue and catalogue.Parents and catalogue.Parents[binding.ParentAnimation]
	local rebase = parent and parent.GaitRebase

	if (!rebase or binding.Mask != "upper_body" or !binding.ManualCycle
		or state.sequenceName != binding.Sequence or rebase.Bone != "ValveBiped.Bip01_Spine"
		or type(rebase.Rigs) != "table") then return end

	local rig
	local boneCount = state.client:GetBoneCount()

	for _, candidate in pairs(rebase.Rigs) do
		if (type(candidate) == "table" and candidate.BoneCount == boneCount) then
			rig = candidate
			break
		end
	end

	rig = rig or rebase.Rigs[rebase.DefaultRig]
	local frames = rig and rig.Frames

	if (type(frames) != "table" or #frames == 0) then return end

	local frame = math.Clamp(cycle, 0, 1) * (#frames - 1) + 1
	local first = math.floor(frame)
	local last = math.min(first + 1, #frames)
	local firstAngle = SpineAngle(frames[first])
	local lastAngle = SpineAngle(frames[last])
	local referenceAngle = SpineAngle(rig.Pelvis)

	if (!firstAngle or !lastAngle or !referenceAngle) then return end

	local pose = Matrix()
	pose:SetAngles(LerpAngle(frame - first, firstAngle, lastAngle))
	local yaw = Matrix()
	yaw:SetAngles(Angle(0, state.client:EyeAngles().y, 0))
	local reference = Matrix()
	reference:SetAngles(referenceAngle)

	return pose, yaw * reference * pose, rig
end

function SWEP:UpdateSaberSpine(state, cycle, weight)
	if (self.ixSaberSpineCleanup) then
		ClearSpine(self, self.ixSaberSpineCleanup)

		return
	end

	if (!state or state.spineRejected) then return end
	if (self.ixSaberGesture != state or !OwnsController(self, state)
		or !CanAnimate(self, state.client, false) or !SpineNumber(cycle)
		or !SpineNumber(weight) or weight != state.weight) then
		ClearSpine(self, state)

		return
	end

	local current = state.current
	local pose, target, rig = SpinePose(self, current, cycle)
	local outgoing = state.outgoing
	local handoff = false

	if (outgoing) then
		local previousPose, previousTarget, previousRig = SpinePose(self, outgoing, outgoing.cycle)

		if (pose and previousPose and weight > 0) then
			local currentFirst = current.slot == GESTURE_SLOT
			local high = currentFirst and outgoing or current
			local fraction = high.contribution / weight
			pose = BlendSpineOrientation(
				currentFirst and pose or previousPose,
				currentFirst and previousPose or pose,
				fraction
			)
			target = BlendSpineOrientation(
				currentFirst and target or previousTarget,
				currentFirst and previousTarget or target,
				fraction
			)
		elseif (previousPose and current.contribution <= 0) then
			pose, target, rig = previousPose, previousTarget, previousRig
		else
			handoff = true
			rig = rig or previousRig or state.spine and state.spine.rig
		end
	end

	if ((!pose and !handoff) or !rig) then
		ClearSpine(self, state)

		return
	end

	local client = state.client
	local spine = state.spine

	if (spine and (client.ixSaberSpineWeapon != self or client.ixSaberSpineState != state)) then
		RejectSpine(self, state)

		return
	end

	if (spine and !SpineMappingMatches(client, state, spine)) then
		ClearSpine(self, state)

		return
	end

	if (spine and !SameSpineAngle(client:GetManipulateBoneAngles(spine.bone), spine.written)) then
		RejectSpine(self, state)

		return
	end

	if (!spine) then
		local boneCount = client:GetBoneCount()
		local bone = client:LookupBone("ValveBiped.Bip01_Spine")
		local pelvis = client:LookupBone("ValveBiped.Bip01_Pelvis")

		if (!rig or bone == nil or pelvis == nil or client:GetBoneParent(bone) != pelvis
			or client:GetBoneName(bone) != "ValveBiped.Bip01_Spine"
			or client:GetBoneName(pelvis) != "ValveBiped.Bip01_Pelvis"
			or client.ixSaberSpineWeapon or client.ixSaberSpineState) then
			RejectSpine(self, state)

			return
		end

		local current = client:GetManipulateBoneAngles(bone)
		if (current.p != 0 or current.y != 0 or current.r != 0) then
			RejectSpine(self, state)

			return
		end

		spine = {
			bone = bone,
			pelvis = pelvis,
			boneCount = boneCount,
			rig = rig,
			written = Angle(current.p, current.y, current.r)
		}
	end

	local parentMatrix = client:GetBoneMatrix(spine.pelvis)
	if (!parentMatrix) then
		ClearSpine(self, state)

		return
	end

	local actualParent = Matrix()
	actualParent:SetAngles(parentMatrix:GetAngles())
	local angle = Angle(0, 0, 0)

	if (pose and target) then
		local correction = pose:GetInverseTR() * actualParent:GetInverseTR() * target
		angle = LerpAngle(handoff and state.opacity or weight, Angle(0, 0, 0), correction:GetAngles())
	end

	if (handoff) then
		local receipt = state.spineHandoff
		local scale = receipt.opacity > 0 and math.Clamp(state.opacity / receipt.opacity, 0, 1) or 0
		local from = LerpAngle(scale, Angle(0, 0, 0), receipt.angle)
		angle = LerpAngle(GestureWeight(state.mix), from, angle)
	end

	if (self.ixSaberGesture != state or !OwnsController(self, state)
		or !CanAnimate(self, client, false)) then
		ClearSpine(self, state)

		return
	end

	local ownsSlot = state.spine and client.ixSaberSpineWeapon == self and client.ixSaberSpineState == state
	local freeSlot = !state.spine and !client.ixSaberSpineWeapon and !client.ixSaberSpineState

	if (!(ownsSlot or freeSlot) or !SpineMappingMatches(client, state, spine)
		or !SameSpineAngle(client:GetManipulateBoneAngles(spine.bone), spine.written)) then
		RejectSpine(self, state)

		return
	end

	state.spine = spine
	client.ixSaberSpineWeapon = self
	client.ixSaberSpineState = state
	client:ManipulateBoneAngles(spine.bone, angle, false)
	spine.written = client:GetManipulateBoneAngles(spine.bone)
end

function SWEP:UpdateSaberAnimation(velocity, maxSeqGroundSpeed)
	local client = self:GetOwner()

	if (!CanAnimate(self, client, false)) then
		self:ClearSaberAnimation()

		return
	end

	local main = self.ixSaberMain

	if (main and main.client == client and client.ixSaberMainWeapon == self
		and main.model == client:GetModel() and main.sequence == client:GetSequence()
		and (client.ixForcedAnimRate == nil or client.ixForcedAnimRate == main.rate)) then
		client.ixForcedAnimRate = main.rate
		client:SetPlaybackRate(main.rate)
	end

	local state = self.ixSaberGesture
	local model = client:GetModel()

	if (state and (state.version != GESTURE_VERSION or state.client != client or state.model != model)) then
		ClearGesture(self)
		state = nil
	end

	local moveID = self:GetSaberMoveID()
	local start = self:GetSaberStart()
	local _, binding = self:GetSaberMove(moveID)
	local finish = self:GetSaberEnd()
	local eligible = binding and binding.Mask == "upper_body" and binding.ManualCycle
		and (finish <= 0 or CurTime() <= finish)

	if (state and state.rejected) then
		if (eligible and state.moveID == moveID and state.start == start) then return end

		ClearGesture(self)
		state = nil
	end

	if (state) then
		state.moveID = moveID
		state.start = start
	end

	if (!eligible) then
		if (!state) then return end

		if (!state.fading) then
			state.fading = true
			BlendGesture(state, 0, self.saberBlendOut or DEFAULT_BLEND_OUT)
		end

		ApplyGesture(self, state)

		if (self.ixSaberGesture == state) then self:UpdateSaberSpine(state, state.cycle, state.weight) end

		return
	end

	local current = state and state.current
	local fullBodyLimit = current and current.sequenceName == binding.FullSequence
		and FULL_BODY_EXIT_SPEED or MOVE_EPSILON
	local fullBody = binding.FullSequence and client:IsOnGround() and !client:Crouching()
		and velocity:Length2D() <= fullBodyLimit
	local sequenceName = fullBody and binding.FullSequence or binding.Sequence

	if (!state) then
		if (client.ixSaberWeapon and client.ixSaberWeapon != self) then return end

		state = {
			version = GESTURE_VERSION,
			client = client,
			model = model,
			moveID = moveID,
			start = start,
			weight = 0
		}
		BlendGesture(state, 1, self.saberBlendIn or DEFAULT_BLEND_IN)
		self.ixSaberGesture = state
		state.current = AcquireGesture(self, state, moveID, start, sequenceName, binding)

		if (!state.current) then
			RejectGesture(self, state)

			return
		end
	end

	if (!OwnsController(self, state)) then
		RejectGesture(self, state)

		return
	end

	if (state.fading) then
		state.fading = nil
		BlendGesture(state, 1, self.saberBlendIn or DEFAULT_BLEND_IN)
	end

	current = state.current
	local same = current.moveID == moveID and current.start == start and current.sequenceName == sequenceName

	if (state.outgoing and GestureWeight(state.mix) >= 1) then
		ApplyGesture(self, state)

		if (!OwnsController(self, state)) then return end
	end

	if (!same and !state.outgoing) then
		local incoming = AcquireGesture(self, state, moveID, start, sequenceName, binding)

		if (!incoming) then
			RejectGesture(self, state)

			return
		end

		state.outgoing = current
		state.current = incoming
		state.spineHandoff = {
			angle = state.spine and state.spine.written or Angle(0, 0, 0),
			opacity = state.opacity or state.weight
		}
		state.mix = {weight = 0}
		BlendGesture(state.mix, 1, self.saberBlendIn or DEFAULT_BLEND_IN)
		current = incoming
		same = true
	end

	if (same and !SetGestureCycle(self, current, self:GetSaberCycle(moveID, CurTime() - start))) then
		RejectGesture(self, state)

		return
	end

	ApplyGesture(self, state)

	if (self.ixSaberGesture == state) then self:UpdateSaberSpine(state, state.cycle, state.weight) end
end
