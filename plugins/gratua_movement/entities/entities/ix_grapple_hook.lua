AddCSLuaFile()

ENT.Type = "anim"
ENT.PrintName = "Grappling Hook"
ENT.Author = "Naast"
ENT.Spawnable = false

local MODEL = "models/weapons/custom/w_grapplinghook.mdl"
local MODEL_FALLBACK = "models/props_junk/harpoon002a.mdl"
local MODEL_SCALE = 1.3
local MODEL_ANGLE = Angle(80, 0, 0)

local SETTLE_TIME = 0.65
local SETTLE_SWINGS = 5
local SETTLE_ANGLE = 14
local SETTLE_DECAY = 4.5

local ROPE_SEGMENTS = 32
local ROPE_WIDTH = 2.4
local ROPE_TEXEL = 25
local ROPE_ALPHA = 235
local BOUNDS_PAD = 64

local HAND_FORWARD = 6
local HAND_RIGHT = -8
local HAND_UP = -22

local SLACK_SCALE = 0.15
local SLACK_MIN = 10
local SLACK_MAX = 150
local SLACK_REST = 0.6
local SLACK_STIFFNESS = 14
local SLACK_DAMPING = 1
local SLACK_SETTLED = 6
local SLACK_APPROACH = 120
local SLACK_BLEND = 16
local FLIGHT_BOW = 0.35

local WHIP_REFERENCE = 1500
local WHIP_NEAR = 2
local WHIP_FAR = 20
local WHIP_FREQ_NEAR = 5
local WHIP_FREQ_FAR = 25
local WHIP_SPEED = 15
local SNAP_TIME = 0.25
local SNAP_SCALE = 0.5
local SNAP_FREQ = 0.4

local DRAG_XY = 0.02
local DRAG_Z = 0.05
local DRAG_Z_CLAMP = 10
local DRAG_STIFFNESS = 15
local DRAG_DAMPING = 5
local DRAG_RETURN = 18

local WRAP_MAX = 8
local WRAP_OFFSET = 4
local WRAP_MIN_SPAN = 5
local WRAP_MIN_REACH = 25

local GROUND_STEP = 4
local GROUND_PROBE = 50
local GROUND_DROP = 100
local GROUND_CLEAR = 3

local ropeMaterial = Material("cable/cable2")
local ropeColor = Color(68, 56, 56, ROPE_ALPHA)

function ENT:SetupDataTables()
	self:NetworkVar("Vector", 0, "StartPos")
	self:NetworkVar("Vector", 1, "TargetPos")
	self:NetworkVar("Float", 0, "FireTime")
	self:NetworkVar("Float", 1, "LandTime")
	self:NetworkVar("Float", 2, "Bow")
	self:NetworkVar("Entity", 0, "Thrower")
end

function ENT:Initialize()
	self:SetModel(util.IsValidModel(MODEL) and MODEL or MODEL_FALLBACK)
	self:SetModelScale(MODEL_SCALE, 0)
	self:SetMoveType(MOVETYPE_NONE)
	self:SetSolid(SOLID_NONE)
	self:DrawShadow(true)
end

function ENT:UpdateTransmitState()
	return TRANSMIT_ALWAYS
end

function ENT:GetFlightFraction()
	local fire, land = self:GetFireTime(), self:GetLandTime()

	if (land <= fire) then return 1 end

	return math.Clamp((CurTime() - fire) / (land - fire), 0, 1)
end

function ENT:IsAnchored()
	return self:GetFlightFraction() >= 1
end

function ENT:GetSettleAngles()
	local angles = ix.movement.GrappleTangent(self:GetStartPos(), self:GetTargetPos(), 1, self:GetBow())
		+ MODEL_ANGLE
	local fraction = (CurTime() - self:GetLandTime()) / SETTLE_TIME

	if (fraction >= 1) then return angles end

	angles.r = angles.r + math.sin(fraction * math.pi * SETTLE_SWINGS)
		* SETTLE_ANGLE * math.exp(-SETTLE_DECAY * fraction)

	return angles
end

function ENT:Think()
	if (SERVER and !IsValid(self:GetThrower())) then
		self:Remove()

		return
	end

	local from, to = self:GetStartPos(), self:GetTargetPos()
	local fraction = self:GetFlightFraction()

	if (fraction < 1) then
		local bow = self:GetBow()

		self:SetPos(ix.movement.GrappleArc(from, to, fraction, bow))
		self:SetAngles(ix.movement.GrappleTangent(from, to, fraction, bow) + MODEL_ANGLE)
	else
		self:SetPos(to)
		self:SetAngles(self:GetSettleAngles())
	end

	if (CLIENT) then
		self:UpdateRope()
	end

	self:NextThink(CurTime())

	return true
end

if (SERVER) then return end

function ENT:HandPosition()
	local thrower = self:GetThrower()
	if (!IsValid(thrower)) then return self:GetPos() end

	if (thrower == LocalPlayer() and !thrower:ShouldDrawLocalPlayer()) then
		local angles = thrower:EyeAngles()

		return thrower:EyePos() + angles:Forward() * HAND_FORWARD
			+ angles:Right() * HAND_RIGHT + angles:Up() * HAND_UP
	end

	local handID = thrower:LookupAttachment("anim_attachment_RH") or 0
	local hand = handID > 0 and thrower:GetAttachment(handID)

	return (hand and hand.Pos) or thrower:WorldSpaceCenter()
end

function ENT:UpdateWrap(hand)
	local nodes = self.ropeNodes

	if (!nodes or !self:IsAnchored()) then
		nodes = {}
		self.ropeNodes = nodes
	end

	local origin = self:GetPos()
	nodes[1] = origin

	if (!self:IsAnchored()) then return nodes end

	local filter = {self, self:GetThrower()}
	local last = nodes[#nodes]
	local tr = util.TraceLine({
		start = last,
		endpos = hand,
		filter = filter,
		mask = MASK_SOLID_BRUSHONLY
	})

	if (tr.Hit and !tr.HitSky and last:Distance(tr.HitPos) > WRAP_MIN_SPAN) then
		local corner = tr.HitPos + tr.HitNormal * WRAP_OFFSET

		if (#nodes < WRAP_MAX and corner:Distance(origin) > WRAP_MIN_REACH) then
			nodes[#nodes + 1] = corner
		end
	end

	if (#nodes > 1) then
		local clear = util.TraceLine({
			start = nodes[#nodes - 1],
			endpos = hand,
			filter = filter,
			mask = MASK_SOLID_BRUSHONLY
		})

		if (!clear.Hit) then
			nodes[#nodes] = nil
		end
	end

	return nodes
end

function ENT:UpdateSlack(hand)
	local dt = FrameTime()
	local thrower = self:GetThrower()
	local span = self:GetPos():Distance(hand)
	local anchored = self:IsAnchored()
	local resting = anchored and IsValid(thrower) and thrower:OnGround()

	self.slackBlend = math.Approach(self.slackBlend or 0, resting and 1 or 0, dt * SLACK_BLEND)

	local target = -ix.movement.GrappleApex(span, self:GetBow()) * FLIGHT_BOW

	if (anchored) then
		target = resting
			and math.Clamp(span * SLACK_SCALE, SLACK_MIN, SLACK_MAX) * SLACK_REST * self.slackBlend
			or 0
	end

	if (!self.slack) then
		self.slack = target
	end

	if (resting) then
		local held = CurTime() - self:GetLandTime()
		local damping = held > SLACK_SETTLED and SLACK_SETTLED or SLACK_DAMPING

		self.slackVel = (self.slackVel or 0) + (target - self.slack) * SLACK_STIFFNESS * dt
		self.slackVel = self.slackVel * math.max(0, 1 - damping * dt)
		self.slack = self.slack + self.slackVel * dt
	else
		self.slackVel = 0
		self.slack = math.Approach(self.slack, target, SLACK_APPROACH * dt)
	end
end

function ENT:UpdateDrag()
	local dt = FrameTime()
	local thrower = self:GetThrower()

	self.dragOffset = self.dragOffset or Vector(0, 0, 0)
	self.dragVel = self.dragVel or Vector(0, 0, 0)

	if (!self:IsAnchored() or !IsValid(thrower)) then
		self.dragVel = Vector(0, 0, 0)
		self.dragOffset = ix.movement.DampVector(self.dragOffset, vector_origin, DRAG_RETURN, dt)

		return
	end

	local vel = thrower:GetVelocity()
	local target = Vector(
		-vel.x * DRAG_XY,
		-vel.y * DRAG_XY,
		math.Clamp(vel.z * DRAG_Z, -DRAG_Z_CLAMP, DRAG_Z_CLAMP)
	)

	self.dragVel = self.dragVel + (target - self.dragOffset) * DRAG_STIFFNESS * dt
	self.dragVel = self.dragVel * math.max(0, 1 - DRAG_DAMPING * dt)
	self.dragOffset = self.dragOffset + self.dragVel * dt
end

function ENT:UpdateRope()
	local hand = self:HandPosition()

	self.ropeHand = hand
	self:UpdateWrap(hand)
	self:UpdateSlack(hand)
	self:UpdateDrag()
	self:UpdateRenderBounds(hand)
end

function ENT:UpdateRenderBounds(hand)
	local far = self:WorldToLocal(hand)
	local pad = Vector(BOUNDS_PAD, BOUNDS_PAD, BOUNDS_PAD)

	self:SetRenderBounds(
		Vector(math.min(far.x, 0), math.min(far.y, 0), math.min(far.z, 0)) - pad,
		Vector(math.max(far.x, 0), math.max(far.y, 0), math.max(far.z, 0)) + pad
	)
end

local function PointAt(nodes, spans, total, distance)
	local walked = 0

	for i = 1, #nodes - 1 do
		local span = spans[i]

		if (walked + span >= distance) then
			return nodes[i] + (nodes[i + 1] - nodes[i]) * ((distance - walked) / span)
		end

		walked = walked + span
	end

	return nodes[#nodes]
end

function ENT:Draw()
	self:DrawModel()

	local thrower = self:GetThrower()
	if (!IsValid(thrower) or !thrower:Alive()) then return end

	local hand = self.ropeHand or self:HandPosition()
	local nodes = {}

	for _, node in ipairs(self.ropeNodes or {}) do
		nodes[#nodes + 1] = node
	end

	if (#nodes == 0) then
		nodes[1] = self:GetPos()
	end

	nodes[#nodes + 1] = hand

	local spans, total = {}, 0

	for i = 1, #nodes - 1 do
		spans[i] = math.max(nodes[i]:Distance(nodes[i + 1]), 0.001)
		total = total + spans[i]
	end

	if (total <= 0) then return end

	local anchored = self:IsAnchored()
	local sideways = (hand - nodes[1]):Cross(vector_up)

	if (sideways:LengthSqr() <= 0) then return end

	sideways:Normalize()

	local held = CurTime() - self:GetLandTime()
	local reach = math.Clamp(total, 0, WHIP_REFERENCE)
	local amplitude = math.Remap(reach, 0, WHIP_REFERENCE, WHIP_NEAR, WHIP_FAR)
	local frequency = math.Remap(reach, 0, WHIP_REFERENCE, WHIP_FREQ_NEAR, WHIP_FREQ_FAR)
	local phase = CurTime() * WHIP_SPEED
	local slack = self.slack or 0
	local drag = self.dragOffset or vector_origin
	local blend = self.slackBlend or 0
	local grounded = blend > 0.01 and anchored

	local wave = 0

	if (!anchored) then
		wave = amplitude * (1 - self:GetFlightFraction())
	elseif (held < SNAP_TIME) then
		local fade = 1 - math.Clamp(held / SNAP_TIME, 0, 1)

		wave = amplitude * SNAP_SCALE * fade * fade
		frequency = frequency * SNAP_FREQ
	end

	render.SetMaterial(ropeMaterial)
	render.StartBeam(ROPE_SEGMENTS + 1)
	render.AddBeam(nodes[1], ROPE_WIDTH, 0, ropeColor)

	local previous, texel = nodes[1], 0

	for i = 1, ROPE_SEGMENTS do
		local fraction = i / ROPE_SEGMENTS
		local point = i == ROPE_SEGMENTS and hand or PointAt(nodes, spans, total, fraction * total)
		local arc = math.sin(fraction * math.pi)

		if (wave != 0) then
			point = point + sideways * (arc * wave * math.sin(fraction * frequency - phase))
		end

		point.z = point.z - arc * slack
		point = point + drag * (arc * blend)

		if (grounded and i % GROUND_STEP == 0) then
			local floor = util.TraceLine({
				start = point + Vector(0, 0, GROUND_PROBE),
				endpos = point - Vector(0, 0, GROUND_DROP),
				mask = MASK_SOLID_BRUSHONLY
			})

			if (floor.Hit and point.z < floor.HitPos.z + GROUND_CLEAR) then
				point.z = floor.HitPos.z + GROUND_CLEAR
			end
		end

		texel = texel + previous:Distance(point) / ROPE_TEXEL

		render.AddBeam(point, ROPE_WIDTH, texel, ropeColor)

		previous = point
	end

	render.EndBeam()
end
