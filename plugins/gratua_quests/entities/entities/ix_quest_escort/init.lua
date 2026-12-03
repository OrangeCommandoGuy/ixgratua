AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")
include("shared.lua")

local TICK = 0.05
local IDLE_TICK = 0.5
local STOP_GAP = 32
local USE_RANGE = 320
local LEAD_RANGE = 520

local OBJECTIVE_ID = "escortToPoint"
local ZERO_ANGLE = Angle(0, 0, 0)

function ENT:Initialize()
	self:SetModel(self.ixEscortModel or self.DefaultModel)

	local mins, maxs = self:GetModelBounds()
	local x, y, top, radius = self:GetEscortHullDimensions(mins, maxs)

	self:SetMoveType(MOVETYPE_NONE)
	self:SetSolid(SOLID_OBB)
	self:SetCollisionBounds(Vector(-x, -y, mins.z), Vector(x, y, top))
	self:SetUseType(SIMPLE_USE)

	self.ixEscortSpeed = self.ixEscortSpeed or self.DefaultSpeed
	self.ixEscortGap = radius + STOP_GAP
	self.ixEscortHull = {
		mins = Vector(-radius, -radius, mins.z),
		maxs = Vector(radius, radius, top),
		mask = MASK_SOLID,
		filter = self
	}
end

local function ApplyDecorationAppearance(child, data)
	if (data.skin and data.skin < child:SkinCount()) then
		child:SetSkin(data.skin)
	end

	for _, group in ipairs(data.bodygroups or {}) do
		if (group.id < child:GetNumBodyGroups() and group.value < child:GetBodygroupCount(group.id)) then
			child:SetBodygroup(group.id, group.value)
		end
	end

	if (data.scale) then
		child:SetModelScale(data.scale, 0)
	end

	if (data.material) then
		child:SetMaterial(data.material)
	end

	local color = data.color
	if (color) then
		if (color.a < 255) then
			child:SetRenderMode(RENDERMODE_TRANSCOLOR)
		end

		child:SetColor(Color(color.r, color.g, color.b, color.a))
	end
end

function ENT:CreateDecoration(data)
	if (data.cfg) then
		return ix.ambient and ix.ambient.SpawnMounted
			and ix.ambient.SpawnMounted(self, data.mode, data.offset, data.ang or ZERO_ANGLE, data.cfg)
	end

	local particle = data.mode == "particle"
	if (!particle and !util.IsValidModel(data.asset)) then return end

	local child = ents.Create(particle and "info_particle_system" or "prop_dynamic_override")
	if (!IsValid(child)) then return end

	child.DoNotDuplicate = true
	if (particle) then
		child:SetKeyValue("effect_name", data.asset)
		child:SetKeyValue("start_active", "1")
	else
		child:SetKeyValue("solid", "0")
		child:SetModel(data.asset)
	end

	local ang = data.ang or ZERO_ANGLE
	local pos, worldAng
	if (data.ang) then
		pos, worldAng = LocalToWorld(data.offset, ang, self:GetPos(), self:GetAngles())
	else
		pos, worldAng = self:LocalToWorld(data.offset), self:GetAngles()
	end
	child:SetPos(pos)
	child:SetAngles(worldAng)
	child:Spawn()
	if (!IsValid(child)) then return end

	child:SetMoveType(MOVETYPE_NONE)
	child:SetParent(self)
	child:SetLocalPos(data.offset)
	child:SetLocalAngles(ang)
	child:SetSolid(SOLID_NONE)

	if (data.mode == "merge") then
		child:AddEffects(EF_BONEMERGE)
	end

	child:Activate()
	if (!IsValid(child)) then return end

	if (!particle) then
		ApplyDecorationAppearance(child, data)
	end

	return child
end

function ENT:AddDecoration(data)
	local child = self:CreateDecoration(data)
	if (!IsValid(child)) then return false end

	self:DeleteOnRemove(child)
	self.ixEscortChildren = self.ixEscortChildren or {}
	self.ixEscortChildren[#self.ixEscortChildren + 1] = child

	return true, child
end

function ENT:RemoveDecoration(child)
	local children = self.ixEscortChildren or {}
	for index = #children, 1, -1 do
		if (children[index] != child) then continue end

		table.remove(children, index)
		if (IsValid(child)) then
			self:DontDeleteOnRemove(child)
			child:Remove()
		end

		return
	end
end

function ENT:ClearDecorations()
	local children = self.ixEscortChildren
	self.ixEscortChildren = nil

	for _, child in ipairs(children or {}) do
		if (!IsValid(child)) then continue end

		self:DontDeleteOnRemove(child)
		child:Remove()
	end

end

function ENT:TraceEscortHull(startPos, endPos, filter, footprint)
	local trace = self.ixEscortHull
	if (footprint) then
		trace = {
			mins = trace.mins,
			maxs = Vector(trace.maxs.x, trace.maxs.y, trace.mins.z),
			mask = trace.mask
		}
	end

	trace.start, trace.endpos = startPos, endPos
	trace.filter = filter or self
	local result = util.TraceHull(trace)
	trace.filter = self

	return result
end

function ENT:GetEscortPlacementFilter(previous, replacing)
	local filter = {self}
	if (IsValid(previous)) then filter[#filter + 1] = previous end
	for _, source in ipairs(replacing or {}) do
		filter[#filter + 1] = source
	end

	return #filter == 1 and self or filter
end

function ENT:PlaceOnEscortGround(pos, previous, replacing)
	local origin = pos - Vector(0, 0, self.ixEscortHull.mins.z)
	local filter = self:GetEscortPlacementFilter(previous, replacing)
	local resolved = self:GetEscortPlacementPose(origin, filter)
	if (!resolved) then return false end

	self:SetPos(resolved)

	return true
end

function ENT:SetEscortTrackPose(pos, tangent)
	local yaw = math.deg(math.atan2(tangent.y, tangent.x)) + (self.ixEscortYawOffset or 0)
	self:SetPos(pos)
	self:SetAngles(Angle(0, math.NormalizeAngle(yaw), 0))
end

function ENT:PlaceOnEscortTrack(previous, replacing, wait)
	local route = self.ixEscortTrack
	if (!route) then return false end

	local filter = self:GetEscortPlacementFilter(previous, replacing)
	local pos, tangent = route:Sample(0)
	local resolved = self:GetEscortPlacementPose(pos, filter)
	if (!resolved) then return false end
	if (wait and !self:IsEventEscortCurrent(wait)) then return false end

	self:SetEscortTrackPose(resolved, tangent)
	self.ixEscortElapsed = 0

	return true
end

function ENT:IsRegisteredEscort()
	local tag = self.ixEscortTag
	local entities = ix.quest.escortEntities

	return tag != nil and entities != nil and entities[tag] == self
end

function ENT:IsEventEscortCurrent(wait)
	return IsValid(self) and !self:IsMarkedForDeletion()
		and self.ixEscortClaim == wait and self.ixEscortTrack == wait.track
		and self.ixEscortTag == wait.node.tag and self:IsRegisteredEscort() and wait.event:IsEscortWaitCurrent(wait)
end

function ENT:RestoreEventEscortPose()
	local pose = self.ixEscortReturn
	if (!pose) then return true end

	if (self.ixEscortTrack == pose.track) then
		local solid = self:TraceEscortHull(pose.pos, pose.pos)
		if (solid.Hit or solid.StartSolid or solid.AllSolid) then return false end

		self:SetPos(pose.pos)
		self:SetAngles(pose.ang)
		self.ixEscortElapsed = pose.elapsed
	end

	self.ixEscortReturn = nil
	return true
end

function ENT:ReserveEventEscort(wait)
	if (self.ixEscortClaim) then return false, "eventEscortRouteBusy" end
	if (!self:RestoreEventEscortPose()) then return false, "eventEscortReturnBlocked" end

	local pose = {pos = self:GetPos(), ang = self:GetAngles(), elapsed = self.ixEscortElapsed, track = wait.track}
	self.ixEscortClaim = wait
	if (!self:PlaceOnEscortTrack(nil, nil, wait)) then
		if (self.ixEscortClaim == wait) then self.ixEscortClaim = nil end
		return false, "eventEscortStartBlocked"
	end

	self.ixEscortReturn = pose
	self:NextThink(CurTime())

	return true
end

function ENT:ReleaseEventEscort(wait)
	if (self.ixEscortClaim != wait) then return end
	self.ixEscortClaim = nil
	if (!self:IsMarkedForDeletion()) then self:RestoreEventEscortPose() end
end

function ENT:OnRemove()
	local wait = self.ixEscortClaim
	if (!wait or !wait.event) then return end

	self.ixEscortClaim = nil
	wait.event:FinishEscort(wait, false)
end

function ENT:FindEscortObjective(character)
	local objective = ix.quest:GetObjective(OBJECTIVE_ID)
	if (!objective or !self.ixEscortTag) then return end

	local claim
	for id, runtime in pairs(character:GetActiveQuests()) do
		if (runtime.questID != id) then continue end

		local def = ix.quest:Get(id)
		local node = ix.quest:GetNode(id, runtime.node)
		if (!def or !node or (node.type or "objective") != "objective") then continue end

		local crew, member
		if (def.bCrewQuest) then
			crew = isfunction(character.HasCrew) and character:HasCrew(true)
			if (!crew or crew:GetActiveQuestID() != id) then continue end

			member = crew:GetMember(character:GetID())
			if (!member) then continue end
		end

		for index, sub in ipairs(ix.quest:GetObjectiveList(node)) do
			if (sub.objective != OBJECTIVE_ID or (runtime.obj and (runtime.obj[index] or 0) >= 1)) then continue end

			local args = ix.quest:NormalizeArgs(OBJECTIVE_ID, sub.args)
			if (args.tag != self.ixEscortTag) then continue end

			local destination, radius = objective:GetDestination(args)
			if (!destination) then continue end
			if (claim) then return end

			claim = {
				character = character,
				id = id,
				visit = ix.quest:GetNodeVisit(runtime),
				nodeID = runtime.node,
				node = node,
				crew = crew,
				member = member,
				index = index,
				track = self.ixEscortTrack,
				trackFinish = args.trackFinish == true,
				destination = destination,
				radius = radius
			}
		end
	end

	return claim
end

function ENT:IsEscortClaimCurrent(claim)
	if (claim.event) then
		return !claim.delivered and self:IsEventEscortCurrent(claim) and IsValid(claim.client) and claim.client:Alive()
			and rawequal(claim.client:GetCharacter(), claim.character)
			and self:GetPos():DistToSqr(claim.client:GetPos()) <= LEAD_RANGE * LEAD_RANGE
	end

	if (!IsValid(self) or self:IsMarkedForDeletion() or !self:IsRegisteredEscort() or self.ixEscortTrack != claim.track) then
		return false
	end

	local client, character = claim.client, claim.character
	if (!IsValid(client) or !client:Alive() or client:GetCharacter() != character) then return false end

	if (claim.crew) then
		local crew = character:HasCrew(true)
		if (!rawequal(crew, claim.crew) or crew:GetActiveQuestID() != claim.id
			or !rawequal(crew:GetMember(character:GetID()), claim.member)) then
			return false
		end
	end

	local runtime = character:GetActiveQuest(claim.id)
	if (!runtime or runtime.node != claim.nodeID or ix.quest:GetNodeVisit(runtime) != claim.visit
		or ix.quest:GetNode(claim.id, claim.nodeID) != claim.node) then
		return false
	end

	return (!runtime.obj or (runtime.obj[claim.index] or 0) < 1)
		and self:GetPos():DistToSqr(client:GetPos()) <= LEAD_RANGE * LEAD_RANGE
end

function ENT:Use(client)
	if (!IsValid(client) or !client:IsPlayer() or !client:Alive()) then return end
	if (self:IsMarkedForDeletion() or !self:IsRegisteredEscort()) then return end
	if (self:GetPos():DistToSqr(client:GetPos()) > USE_RANGE * USE_RANGE) then return end

	local current = self.ixEscortClaim
	if (current and current.event) then
		if (current.delivered or !self:IsEventEscortCurrent(current)) then return end
		if (self:IsEscortClaimCurrent(current)) then
			if (current.client == client) then
				current.client, current.character = nil, nil
				client:NotifyLocalized("questEscortStopped")
			end
			return
		end

		local character = client:GetCharacter()
		if (!character) then return end
		current.client, current.character = client, character
		self:NextThink(CurTime())
		client:NotifyLocalized("questEscortTrackLeading")
		return
	end

	if (self.ixEscortDelivered or !self:RestoreEventEscortPose()) then return end
	if (self:GetPos():DistToSqr(client:GetPos()) > USE_RANGE * USE_RANGE) then return end

	if (current and self:IsEscortClaimCurrent(current)) then
		if (current.client == client) then
			self.ixEscortClaim = nil
			client:NotifyLocalized("questEscortStopped")
		end

		return
	end

	local character = client:GetCharacter()
	local claim = character and self:FindEscortObjective(character)
	if (!claim) then return end

	claim.client = client
	self.ixEscortClaim = claim
	self:NextThink(CurTime())
	client:NotifyLocalized(claim.track and "questEscortTrackLeading" or "questEscortLeading")
end

function ENT:StepEscort(target)
	local pos = self:GetPos()
	local dir = target - pos
	dir.z = 0

	local distance = dir:Length()
	local gap = self.ixEscortGap or STOP_GAP
	if (distance <= gap) then return end

	local nextPos = pos + dir * (math.min(distance - gap, self.ixEscortSpeed * TICK) / distance)
	nextPos.z = target.z
	local resolved = self:GetEscortMovePose(pos, nextPos)
	if (!resolved) then return end

	self:SetPos(resolved)
	self:SetAngles(Angle(0, math.deg(math.atan2(dir.y, dir.x)), 0))

	return resolved
end

function ENT:StepEscortTrack(claim)
	local route = claim.track
	local speed = math.min(self.ixEscortSpeed, self.EscortMaxSpeed)
	local duration = route:Duration(speed)
	if (!duration) then return end

	local interval, steps = route:StepInterval(speed)

	for _ = 1, steps do
		local resolved, tangent, elapsed, target = route:AdvanceHover(
			self:GetPos(),
			self.ixEscortElapsed,
			interval,
			speed,
			duration,
			self.GetEscortMovePose,
			self
		)
		if (!resolved) then return end

		if (!IsValid(self)
			or self.ixEscortClaim != claim
			or !self:IsEscortClaimCurrent(claim)) then
			return
		end

		self:SetEscortTrackPose(resolved, tangent)
		self.ixEscortElapsed = elapsed

		if (elapsed >= duration) then return target end
	end
end

function ENT:AdvanceEscortClaim(claim)
	local pos
	if (claim.track) then
		pos = self:StepEscortTrack(claim)
	else
		pos = self:StepEscort(claim.client:GetPos())
	end

	if (!pos or !IsValid(self) or self.ixEscortClaim != claim or !self:IsEscortClaimCurrent(claim)) then return end

	if (claim.event) then
		claim.arrived = true
		claim.event:FinishEscort(claim, true)
		return
	end

	local arrived = claim.trackFinish or ix.region.geo.InSphere(pos, claim.destination, claim.radius)
	if (!arrived) then
		if (claim.track) then self.ixEscortClaim = nil end

		return
	end

	self.ixEscortDelivered = true
	self.ixEscortClaim = nil
	ix.quest:CompleteObjective(claim.character, claim.id, claim.index)
end

function ENT:Think()
	local claim = self.ixEscortClaim
	if (claim and claim.event) then
		if (!self:IsEventEscortCurrent(claim)) then
			claim.event:FinishEscort(claim, false)
			self:ReleaseEventEscort(claim)
		elseif (self:IsEscortClaimCurrent(claim)) then
			self:AdvanceEscortClaim(claim)
		else
			claim.client, claim.character = nil, nil
		end
	elseif (claim and !self:IsEscortClaimCurrent(claim)) then
		self.ixEscortClaim = nil
	elseif (claim) then
		self:AdvanceEscortClaim(claim)
	end

	if (IsValid(self)) then
		local current = self.ixEscortClaim
		local interval = current and current.track and current.track.MOVE_TICK or TICK
		self:NextThink(CurTime() + (current and current.client and interval or IDLE_TICK))

		return true
	end
end
