AddCSLuaFile("cl_init.lua")
AddCSLuaFile("cl_condition.lua")
AddCSLuaFile("shared.lua")

include("shared.lua")
include("orders.lua")

local STUCK_EPSILON = 4
local STUCK_SPEED = 26
local STUCK_PATIENCE = 1.4
local STUCK_STEP = 24
local REGEN_INTERVAL = 1
local THINK_INTERVAL = 0.05
local ARRIVE_HARD = 12
local PARK_SPEED = 18
local PARK_BRAKE = 12
local ANGULAR_DAMP = 8
local OVERSPEED_BRAKE = 6
local STATION_YAW_RATE = 4

local CAMERA_ON_RIGHT = 1

local TURN_STIFFNESS = 13
local TURN_DAMP = 7
local MAX_TURN = 540
local TURN_WAKE = 2
local MIN_FACE = 28
local MAX_FACE_PITCH = 10
local STRIKE_TIMEOUT = 8

local DRIFT_RADIUS = 15
local DRIFT_RISE = 7
local DRIFT_RATE_A = 0.23
local DRIFT_RATE_B = 0.37
local FACE_RANGE = 4096

local SCAN_ARC = 34
local SCAN_RATE = 0.8
local FIELD_GROUND_DEPTH = 512
local FIELD_GROUND_CLEARANCE = 4
local FIELD_GROUND_MIN_Z = 0.7

function ENT:BeamTo(target, kind)
	if (!IsValid(target)) then return end

	local fx = ix.companion.GetFX(kind)

	netstream.Start(
		self:WorldSpaceCenter(),
		"ixCompanionBeam",
		self,
		target,
		fx and fx.color or self.glowColor,
		fx and fx.beam or "arc"
	)
end

function ENT:CanRecallToOwner()
	local order = self:GetOrderType()

	if (order == "move") then return false end

	if (order == "assist") then
		local target = self.ixOrderTarget

		if (IsValid(target) and target != self:GetCompanionOwner()) then return false end
	end

	return true
end

function ENT:RecallToOwner()
	local owner = self:GetCompanionOwner()

	if (!IsValid(owner) or !self:CanRecallToOwner()) then return false end

	self:WarpTo(owner:GetPos() + Vector(0, 0, self.hoverHeight))

	return true
end

function ENT:WarpTo(pos)
	local from = self:GetPos()

	self:SetPos(pos)
	self:ResetStation()

	local phys = self:GetPhysicsObject()

	if (IsValid(phys)) then
		phys:SetVelocity(vector_origin)
	end

	netstream.Start(from, "ixCompanionWarp", from, pos, self.glowColor)

	self:EmitSound("ambient/machines/teleport1.wav", 65, 130, 0.5)
end

function ENT:PulseAura(target, kind, duration)
	if (!IsValid(target)) then return end

	local fx = ix.companion.GetFX(kind)

	netstream.Start(target:WorldSpaceCenter(), "ixCompanionAura", target, fx and fx.color or self.glowColor, duration or 1.1)
end

function ENT:IsLiving(ent)
	if (!IsValid(ent) or ent == self) then
		return false
	end

	if (ent:IsPlayer()) then
		return ent:Alive()
	end

	return (ent:IsNPC() or ent:IsNextBot()) and ent:Health() > 0
end

function ENT:IsHostile(ent)
	local owner = self:GetCompanionOwner()

	if (!self:IsLiving(ent) or !IsValid(owner) or ent == owner) then
		return false
	end

	if (ent:IsPlayer()) then
		return ent:Team() != owner:Team()
	end

	if (ent.IsEnemyOf) then
		return ent:IsEnemyOf(owner) == true
	end

	return ent:IsNPC() or ent:IsNextBot()
end

function ENT:FieldGroundPos(field, placement, owner)
	local mins, maxs = field:OBBMins(), field:OBBMaxs()
	local start = placement + Vector(0, 0, math.max(0, -mins.z) + FIELD_GROUND_CLEARANCE)

	local trace = util.TraceHull({
		start = start,
		endpos = start - Vector(0, 0, FIELD_GROUND_DEPTH),
		mins = mins,
		maxs = maxs,
		filter = function(ent)
			return ent != field and ent != self and ent != owner and ent != self.ixField
				and !ent:IsPlayer() and !ent:IsNPC() and !ent:IsNextBot()
		end,
		mask = MASK_SOLID
	})

	if (!trace or !trace.Hit or trace.StartSolid or trace.HitSky
		or trace.HitNormal.z < FIELD_GROUND_MIN_Z) then return end

	return trace.HitPos
end

function ENT:DeployField(kind, ability)
	local owner = self:GetCompanionOwner()

	if (!IsValid(owner)) then
		return false, "cmpNoCharacter"
	end

	local trace = util.TraceLine({
		start = owner:EyePos(),
		endpos = owner:EyePos() + owner:GetAimVector() * (ability.range or 320),
		filter = {owner, self},
		mask = MASK_SOLID
	})

	local bBarrier = kind == "barrier"
	local field = ents.Create(bBarrier and "gc_companion_field" or "gc_shield_bubble")

	if (!IsValid(field)) then
		return false, "cmpAbilityFailed"
	end

	field:SetAngles(Angle(0, owner:EyeAngles().y + 180, 0))

	local deployFX = ix.companion.GetFX("deploy")
	field:SetFieldColor(deployFX and deployFX.color or self.glowColor)

	local placement

	if (bBarrier) then
		placement = trace.HitPos + trace.HitNormal * 4
	else
		placement = trace.HitPos + trace.HitNormal * (field.emitterLift or 2)
	end

	field:SetPos(placement)
	field:Spawn()

	local ground = self:FieldGroundPos(field, placement, owner)
	if (!ground) then
		field:Remove()

		return false, "cmpAbilityFailed"
	end

	field:SetPos(ground)

	if (bBarrier) then
		field:Setup(owner, ability.pool or 400, ability.lifetime or 30)
	else
		field:Setup(
			owner,
			ability.radius or field.defaultRadius,
			ability.pool or 250,
			ability.lifetime or 25
		)
	end
	field:SetPos(ground)

	if (IsValid(self.ixField)) then
		self.ixField:Remove()
	end

	self.ixField = field
	self:BeamTo(field, "deploy")

	timer.Create("ixCmpDeploy"..self:EntIndex(), 0.32, 4, function()
		if (IsValid(self) and IsValid(field) and self.ixField == field) then
			self:BeamTo(field, "deploy")
		end
	end)

	return true
end

function ENT:Initialize()
	self:SetModel(self.Model)
	self:SetSolid(SOLID_VPHYSICS)
	self:SetMoveType(MOVETYPE_VPHYSICS)
	self:SetCollisionBounds(
		Vector(-self.hullRadius, -self.hullRadius, 0),
		Vector(self.hullRadius, self.hullRadius, self.hullHeight))

	self:PhysicsInitBox(
		Vector(-self.hullRadius, -self.hullRadius, 0),
		Vector(self.hullRadius, self.hullRadius, self.hullHeight))

	local phys = self:GetPhysicsObject()

	if (IsValid(phys)) then
		phys:SetMass(25)
		phys:EnableGravity(false)
		phys:EnableDrag(false)
		phys:Wake()
	end

	self:SetCustomCollisionCheck(true)

	self:SetColor(self.chassisColor)
	self:SetHealth(self.maxHealth)
	self:SetMaxHealth(self.maxHealth)
	self:SetArmor(self.maxArmor)

	self:StartMotionController()

	self.lastPos = self:GetPos()
	self.stuckSince = nil
	self.faceSeed = math.Rand(0, math.pi * 2)
	self.nextRegen = CurTime() + REGEN_INTERVAL

	self:NextThink(CurTime())
end

function ENT:ShouldCollide(ent)
	if (IsValid(ent) and ent:IsPlayer()) then
		return false
	end

	return true
end

function ENT:BindTo(client, item)
	self:SetCompanionOwner(client)
	self.ixItemID = item and item:GetID() or nil

	if (item) then
		self:SetPower(self:GetStoredPower(item))
	end

	self:SetOrder("follow")
end

function ENT:GetItem()
	return self.ixItemID and ix.item.instances[self.ixItemID] or nil
end

function ENT:SaveToItem()
	local item = self:GetItem()

	if (!item) then return end

	item:SetData(ix.companion.DATA_POWER, self:GetPower())
end

function ENT:SpendPower(amount)
	local before = self:GetPower()

	if (before < amount) then
		return false
	end

	self:SetPower(ix.companion.ClampPower(before - amount, self.maxPower))
	self:SaveToItem()

	return true
end

function ENT:ResetStation()
	local owner = self:GetCompanionOwner()

	self.stationYaw = IsValid(owner) and owner:EyeAngles().y or nil
end

function ENT:UpdateStation(dt)
	local owner = self:GetCompanionOwner()

	if (!IsValid(owner)) then
		return
	end

	local yaw = owner:EyeAngles().y

	if (!self.stationYaw) then
		self.stationYaw = yaw

		return
	end

	self.stationYaw = self.stationYaw
		+ math.NormalizeAngle(yaw - self.stationYaw) * math.min(1, dt * STATION_YAW_RATE)
end

function ENT:GetStationSide()
	local owner = self:GetCompanionOwner()

	if (!IsValid(owner) or !owner:IsPlayer()) then
		return -1
	end

	return ix.option.Get(owner, "thirdpersonHorizontalG", CAMERA_ON_RIGHT) >= 0 and -1 or 1
end

function ENT:GetAnchorPos()
	local owner = self:GetCompanionOwner()

	if (!IsValid(owner)) then
		return self:GetPos()
	end

	local angles = Angle(0, self.stationYaw or owner:EyeAngles().y, 0)

	return owner:GetPos() - angles:Forward() * self.followBack
		+ angles:Right() * self.followSide * self:GetStationSide()
		+ Vector(0, 0, self.hoverHeight)
end

function ENT:ResolveSubject()
	local strike = self.ixStrike

	if (strike and IsValid(strike.target)) then
		return strike.target
	end

	local sustain = self.ixSustain

	if (sustain and IsValid(sustain.target)) then
		return sustain.target
	end

	if (IsValid(self.ixDragging)) then
		return self.ixDragging
	end

	if (IsValid(self.ixOrderTarget)) then
		return self.ixOrderTarget
	end

	return NULL
end

function ENT:BeginStrike(target, range, onArrive)
	if (!IsValid(target)) then
		return false
	end

	self.ixStrike = {
		target = target,
		range = range,
		arrive = onArrive,
		expires = CurTime() + STRIKE_TIMEOUT
	}

	return true
end

function ENT:EndStrike()
	self.ixStrike = nil
end

function ENT:TickStrike()
	local strike = self.ixStrike

	if (!strike) then
		return
	end

	if (!IsValid(strike.target) or !self:IsLiving(strike.target) or CurTime() > strike.expires) then
		self:EndStrike()

		return
	end

	if (!self:InRangeOf(strike.target, strike.range)) then
		return
	end

	local target = strike.target
	local arrive = strike.arrive

	self:EndStrike()

	if (arrive) then
		arrive(self, target)
	end
end

function ENT:GetDesiredPos()
	local strike = self.ixStrike

	if (strike and IsValid(strike.target)) then
		return self:StandoffFrom(strike.target)
	end

	local order = self:GetOrder()
	local desired = order and order:ResolveDesired(self)

	if (desired) then
		return desired
	end

	local sustain = self.ixSustain

	if (sustain and IsValid(sustain.target)) then
		return self:StandoffFrom(sustain.target) + self:IdleDrift()
	end

	return self:GetAnchorPos() + self:IdleDrift()
end

function ENT:IdleDrift()
	local t = CurTime()
	local seed = self.faceSeed or 0

	return Vector(
		math.sin(t * DRIFT_RATE_A + seed) * DRIFT_RADIUS,
		math.cos(t * DRIFT_RATE_B + seed * 1.7) * DRIFT_RADIUS,
		math.sin(t * DRIFT_RATE_B * 0.6 + seed) * DRIFT_RISE
	)
end

function ENT:StandoffFrom(target)
	local center = target:WorldSpaceCenter()
	local away = self:GetPos() - center
	away.z = 0

	if (away:LengthSqr() < 1) then
		away = -target:GetForward()
		away.z = 0
	end

	away:Normalize()

	return center + away * self.standoffRange + Vector(0, 0, self.hoverHeight * 0.4)
end

function ENT:DriveTo(target, dt)
	target = self:TetherToTow(target)
	self.driveTarget = target

	local delta = target - self:GetPos()
	local distance = delta:Length()
	local phys = self:GetPhysicsObject()
	local speed = IsValid(phys) and phys:GetVelocity():Length() or 0

	if (distance < ARRIVE_HARD or speed > STUCK_SPEED) then
		self.stuckSince, self.lastDistance = nil, nil

		return
	end

	if (distance < (self.lastDistance or math.huge) - STUCK_EPSILON) then
		self.lastDistance = distance
		self.stuckSince = nil

		return
	end

	self.stuckSince = self.stuckSince or CurTime()

	if (CurTime() - self.stuckSince < STUCK_PATIENCE) then
		return
	end

	self:StepFree(delta / distance)
	self.lastDistance = self:GetPos():Distance(target)
	self.stuckSince = CurTime()
end

function ENT:UpdateFacing()
	local origin = self:WorldSpaceCenter()
	local subject = self:GetSubject()
	local face, bLocked

	if (IsValid(subject)) then
		face = subject:WorldSpaceCenter() - origin
		bLocked = true
	else
		local owner = self:GetCompanionOwner()

		if (!IsValid(owner)) then
			return
		end

		local order = self:GetOrder()

		if (order and order.bHoldsStation) then
			face = owner:EyePos() - origin
			bLocked = true
		else
			local trace = util.TraceLine({
				start = owner:EyePos(),
				endpos = owner:EyePos() + owner:GetAimVector() * FACE_RANGE,
				filter = {owner, self},
				mask = MASK_SHOT
			})
			local hit = trace.Entity

			if (IsValid(hit) and (hit:IsPlayer() or hit:IsNPC() or hit:IsNextBot())) then
				face = hit:WorldSpaceCenter() - origin
				bLocked = true
			else
				face = trace.HitPos - origin
			end
		end
	end

	if (face:LengthSqr() < MIN_FACE * MIN_FACE) then
		return
	end

	local wanted = face:Angle()
	local want = wanted.y

	if (!bLocked) then
		want = want + math.sin(CurTime() * SCAN_RATE + (self.faceSeed or 0)) * SCAN_ARC
	end

	self.faceYaw = want

	self.facePitch = math.Clamp(math.NormalizeAngle(wanted.p), -MAX_FACE_PITCH, MAX_FACE_PITCH)

	local phys = self:GetPhysicsObject()

	local angles = self:GetAngles()

	if (IsValid(phys) and phys:IsAsleep()
		and (math.abs(math.NormalizeAngle(want - angles.y)) > TURN_WAKE
			or math.abs(math.NormalizeAngle(self.facePitch - angles.p)) > TURN_WAKE
			or math.abs(math.NormalizeAngle(angles.r)) > TURN_WAKE)) then
		phys:Wake()
	end
end

function ENT:PhysicsSimulate(phys, dt)
	local target = self.driveTarget

	if (!target or self.ixBroken) then
		return vector_origin, vector_origin, SIM_NOTHING
	end

	local delta = target - self:GetPos()
	local velocity = phys:GetVelocity()

	local spin = phys:GetAngleVelocity()
	local angles = self:GetAngles()

	local function Steer(target, current, rate)
		return math.Clamp(math.NormalizeAngle(target - current) * TURN_STIFFNESS
			- rate * TURN_DAMP, -MAX_TURN, MAX_TURN)
	end

	local angular = Vector(
		Steer(0, angles.r, spin.x),
		self.facePitch and Steer(self.facePitch, angles.p, spin.y) or (spin.y * -ANGULAR_DAMP),
		self.faceYaw and Steer(self.faceYaw, angles.y, spin.z) or (spin.z * -ANGULAR_DAMP)
	)

	if (delta:LengthSqr() < ARRIVE_HARD * ARRIVE_HARD and velocity:LengthSqr() < PARK_SPEED * PARK_SPEED) then
		return angular, velocity * -PARK_BRAKE, SIM_GLOBAL_ACCELERATION
	end

	local acceleration = delta * self.moveStiffness - velocity * self.moveDamping
	local speed = velocity:Length()

	if (speed > self.moveSpeed) then
		acceleration = acceleration - velocity:GetNormalized() * (speed - self.moveSpeed) * OVERSPEED_BRAKE
	end

	return angular, acceleration, SIM_GLOBAL_ACCELERATION
end

function ENT:StepFree(direction)
	local from = self:GetPos()
	local candidates = {
		direction * STUCK_STEP + Vector(0, 0, STUCK_STEP * 0.5),
		Vector(0, 0, STUCK_STEP),
		direction * STUCK_STEP
	}

	for _, offset in ipairs(candidates) do
		local trace = util.TraceHull({
			start = from,
			endpos = from + offset,
			mins = Vector(-self.hullRadius, -self.hullRadius, 0),
			maxs = Vector(self.hullRadius, self.hullRadius, self.hullHeight),
			filter = self,
			mask = MASK_SOLID
		})

		if (!trace.StartSolid and trace.Fraction > 0.5) then
			self:WarpTo(trace.HitPos)

			return true
		end
	end

	if (self:RecallToOwner()) then
		return true
	end

	return false
end

function ENT:Think()
	local dt = THINK_INTERVAL
	local owner = self:GetCompanionOwner()

	if (!IsValid(owner) or !owner:Alive()) then
		self:Fold()

		return
	end

	local character = owner:GetCharacter()

	if (self.ixCharID and (!character or character:GetID() != self.ixCharID)) then
		self:Fold()

		return
	end

	local leash = ix.config.Get("companionLeashRange", 1400)

	if (self:GetPos():DistToSqr(owner:GetPos()) > leash * leash and self:RecallToOwner()) then
		self:SetOrder("follow")
	end

	self:TickStrike()
	self:TickOrders()
	self:UpdateFacing()
	self:UpdateStation(dt)
	if (self.SetSubject) then
		self:SetSubject(self:ResolveSubject())
	end

	self:DriveTo(self:GetDesiredPos(), dt)

	if (CurTime() >= self.nextRegen) then
		self.nextRegen = CurTime() + REGEN_INTERVAL

		local power = self:GetPower()

		if (power < self.maxPower) then
			self:SetPower(ix.companion.ClampPower(power + self.powerRegen, self.maxPower))
			self:SaveToItem()
		end
	end

	self:NextThink(CurTime() + THINK_INTERVAL)

	return true
end

function ENT:OnTakeDamage(dmginfo)
	if (self.ixBroken) then return end

	local attacker = dmginfo:GetAttacker()

	if (IsValid(attacker) and attacker == self:GetCompanionOwner()) then
		return
	end

	local damage = dmginfo:GetDamage()

	if (damage <= 0) then return end

	local armor = self:GetArmor()
	local soaked = 0

	if (armor > 0) then
		soaked = math.min(armor, damage * 0.5)

		self:SetArmor(math.floor(armor - soaked))
		damage = damage - soaked
	end

	self:SetHealth(self:Health() - damage)

	hook.Run("CompanionDamaged", self, dmginfo, soaked, armor > 0 and self:GetArmor() <= 0)

	if (self:Health() <= 0) then
		self:Break(attacker)
	end
end

function ENT:Break(attacker)
	if (self.ixBroken) then return end

	self.ixBroken = true

	local item = self:GetItem()

	if (item) then
		item:SetData(ix.companion.DATA_READY,
			ix.companion.Deadline(os.time(), ix.config.Get("companionRebuildTime", 300)))
		item:SetData(ix.companion.DATA_POWER, 0)
	end

	hook.Run("CompanionBroken", self, self:GetCompanionOwner(), attacker)

	local effect = EffectData()
	effect:SetOrigin(self:WorldSpaceCenter())
	util.Effect("gc_companion_explosion", effect, true, true)

	self:Remove()
end

function ENT:Fold()
	if (self.ixBroken) then return end

	self:SaveToItem()
	hook.Run("CompanionFolded", self, self:GetCompanionOwner())
	self:Remove()
end

function ENT:OnRemove()
	local owner = self:GetCompanionOwner()

	if (IsValid(owner) and owner.ixCompanion == self) then
		owner.ixCompanion = nil
	end
end
