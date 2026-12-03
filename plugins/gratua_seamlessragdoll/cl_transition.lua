local PLUGIN = PLUGIN

ix.ragdoll = ix.ragdoll or {}

PLUGIN.transitions = PLUGIN.transitions or {}

local STAGGER_PER_DEPTH = 0.035
local MAX_STAGGER = 0.3
local VERTICAL_LAG = 1.6
local EYE_BLEND_RANGE = 250 * 250

local function Ease(frac)
	frac = math.Clamp(frac, 0, 1)
	return 0.5 - math.cos(frac * math.pi) * 0.5
end

local function RotationSlerp(fromMat, toMat, frac)
	local delta = toMat * fromMat:GetInverseTR()
	local trace = delta:GetField(1, 1) + delta:GetField(2, 2) + delta:GetField(3, 3)
	local angle = math.acos(math.Clamp((trace - 1) * 0.5, -1, 1))

	if (angle < 0.001) then
		local matrix = Matrix()
		matrix:SetAngles(toMat:GetAngles())
		return matrix
	end

	if (angle > math.pi - 0.05) then
		local matrix = Matrix()
		matrix:SetAngles(LerpAngle(frac, fromMat:GetAngles(), toMat:GetAngles()))
		return matrix
	end

	local s = 2 * math.sin(angle)
	local axis = Vector(
		(delta:GetField(3, 2) - delta:GetField(2, 3)) / s,
		(delta:GetField(1, 3) - delta:GetField(3, 1)) / s,
		(delta:GetField(2, 1) - delta:GetField(1, 2)) / s
	)
	axis:Normalize()

	local theta = angle * frac
	local c, sn = math.cos(theta), math.sin(theta)
	local omc = 1 - c
	local x, y, z = axis.x, axis.y, axis.z

	local partial = Matrix({
		{omc * x * x + c, omc * x * y - sn * z, omc * x * z + sn * y, 0},
		{omc * x * y + sn * z, omc * y * y + c, omc * y * z - sn * x, 0},
		{omc * x * z - sn * y, omc * y * z + sn * x, omc * z * z + c, 0},
		{0, 0, 0, 1}
	})

	return partial * fromMat
end

local function GetUprightness(client, bones)
	local minZ, maxZ

	for _, bone in pairs(bones) do
		local z = bone.pos.z

		if (!minZ or z < minZ) then
			minZ = z
		end
		if (!maxZ or z > maxZ) then
			maxZ = z
		end
	end

	if (!minZ) then return 1 end

	local height = client:OBBMaxs().z - client:OBBMins().z
	if (height <= 0) then return 1 end

	return math.Clamp((maxZ - minZ) / height, 0, 1)
end

function PLUGIN:BeginTransition(client, duration)
	if (!IsValid(client)) then return end

	local capture = self.captures[client]
	self.captures[client] = nil

	if (!duration or duration <= 0 or !capture) then
		self:DebugLog("get-up ignored:", client, "duration", duration, "has capture:", capture != nil)
		return
	end

	if (IsValid(capture.ragdoll)) then
		self.captures[client] = capture
		self:CaptureRagdollPose(client)
		self.captures[client] = nil
	end

	if (!capture.valid) then
		self:DebugLog("get-up has no captured pose yet:", client)
		return
	end

	self:StopTransition(client)

	local uprightness = GetUprightness(client, capture.bones)
	duration = duration * math.Clamp(math.Remap(uprightness, 0.35, 0.9, 1, 0.5), 0.5, 1)

	local boneCount = client:GetBoneCount() or 0
	if (boneCount < 1) then return end

	local parent, depth = {}, {}
	local order, queued = {}, {}
	local maxDepth = 0

	local function Visit(i)
		if (queued[i] or i < 0 or i >= boneCount) then return end

		local p = client:GetBoneParent(i)
		parent[i] = p

		if (p and p >= 0 and p < boneCount) then
			Visit(p)
			depth[i] = (depth[p] or 0) + 1
		else
			depth[i] = 0
		end

		if (depth[i] > maxDepth) then
			maxDepth = depth[i]
		end

		queued[i] = true
		order[#order + 1] = i
	end

	for i = 0, boneCount - 1 do
		Visit(i)
	end

	local startWorld = {}

	for i, bone in pairs(capture.bones) do
		local matrix = Matrix()
		matrix:SetAngles(bone.ang)
		matrix:SetTranslation(bone.pos)
		startWorld[i] = matrix
	end

	local startLocal, startRoot = {}, {}

	for i = 0, boneCount - 1 do
		local sw = startWorld[i]

		if (sw) then
			local p = parent[i]

			if (p and p >= 0 and startWorld[p]) then
				startLocal[i] = startWorld[p]:GetInverseTR() * sw
			else
				startRoot[i] = sw
			end
		end
	end

	local maxDelay = math.min(duration * MAX_STAGGER, maxDepth * STAGGER_PER_DEPTH)
	local delay = {}

	for i = 0, boneCount - 1 do
		delay[i] = maxDepth > 0 and ((depth[i] or 0) / maxDepth) * maxDelay or 0
	end

	local data = {
		start = CurTime(),
		duration = duration,
		boneLength = duration - maxDelay,
		order = order,
		parent = parent,
		delay = delay,
		startLocal = startLocal,
		startRoot = startRoot,
		anchor = capture.anchor or client:GetPos(),
		eyePos = capture.eyePos,
		eyeAng = capture.eyeAng
	}

	data.callbackID = client:AddCallback("BuildBonePositions", function(entity, count)
		PLUGIN:BlendBones(entity, count)
	end)

	self.transitions[client] = data

	self:DebugLog(
		"begin blend:",
		client,
		"dur",
		math.Round(duration, 2),
		"upright",
		math.Round(uprightness, 2),
		"bones",
		boneCount
	)
end

function PLUGIN:BlendBones(entity, boneCount)
	local data = self.transitions[entity]
	if (!data) then return end

	local elapsed = CurTime() - data.start
	if (elapsed >= data.duration) then return end

	if (!data.logged) then
		data.logged = true
		self:DebugLog("blending", boneCount, "bones for", entity)
	end

	local live = {}

	for i = 0, boneCount - 1 do
		live[i] = entity:GetBoneMatrix(i)
	end

	local offset = entity:GetPos() - data.anchor
	local boneLength = data.boneLength
	local world = {}

	for _, i in ipairs(data.order) do
		if (i >= boneCount) then continue end

		local lw = live[i]
		if (!lw) then continue end

		local t = math.Clamp((elapsed - (data.delay[i] or 0)) / boneLength, 0, 1)
		local frac = Ease(t)
		local result

		local root = data.startRoot[i]
		if (root) then
			result = RotationSlerp(root, lw, frac)

			local sp, lp = root:GetTranslation(), lw:GetTranslation()
			local vert = Ease(t ^ VERTICAL_LAG)

			result:SetTranslation(Vector(
				Lerp(frac, sp.x + offset.x, lp.x),
				Lerp(frac, sp.y + offset.y, lp.y),
				Lerp(vert, sp.z + offset.z, lp.z)
			))
		else
			local p = data.parent[i]
			local localStart = data.startLocal[i]

			if (localStart and p and live[p] and world[p]) then
				local liveLocal = live[p]:GetInverseTR() * lw

				result = RotationSlerp(localStart, liveLocal, frac)
				result:SetTranslation(liveLocal:GetTranslation())
				result = world[p] * result
			else
				result = lw
			end
		end

		world[i] = result
		entity:SetBoneMatrix(i, result)
	end
end

function PLUGIN:StopTransition(client)
	local data = self.transitions[client]
	if (!data) then return end

	if (IsValid(client) and data.callbackID) then
		client:RemoveCallback("BuildBonePositions", data.callbackID)
	end

	self.transitions[client] = nil
end

function PLUGIN:CalcView(client, origin, angles, fov)
	local data = self.transitions[client]
	if (!data or !data.eyePos) then return end

	local frac = (CurTime() - data.start) / data.duration
	if (frac >= 1) then return end

	if (data.eyePos:DistToSqr(origin) > EYE_BLEND_RANGE) then
		data.eyePos = nil
		return
	end

	local eased = Ease(frac)
	local vert = Ease(math.Clamp(frac, 0, 1) ^ VERTICAL_LAG)

	return {
		origin = Vector(
			Lerp(eased, data.eyePos.x, origin.x),
			Lerp(eased, data.eyePos.y, origin.y),
			Lerp(vert, data.eyePos.z, origin.z)
		),
		angles = LerpAngle(eased, data.eyeAng, angles),
		fov = fov
	}
end

function PLUGIN:Think()
	self:UpdateCaptures()

	for client, data in pairs(self.transitions) do
		if (!IsValid(client) or (client:IsPlayer() and !client:Alive())
		or (CurTime() - data.start) >= data.duration) then
			self:StopTransition(client)
		end
	end
end

netstream.Hook(ix.ragdoll.netStart, function(client, index)
	if (!IsValid(client)) then return end

	PLUGIN:RegisterRagdoll(client, Entity(index), index)
end)

netstream.Hook(ix.ragdoll.netStop, function(client, duration)
	if (!IsValid(client)) then return end

	PLUGIN:DebugLog("get-up received:", client, "duration", duration)
	PLUGIN:BeginTransition(client, duration)
end)

function ix.ragdoll.RegisterRagdoll(entity, ragdoll)
	return PLUGIN:RegisterRagdoll(entity, ragdoll)
end

function ix.ragdoll.GetBody(entity)
	local capture = PLUGIN.captures[entity]
	local body = capture and capture.ragdoll
	if (IsValid(body) and !body:IsDormant()) then return body end

	if (entity == LocalPlayer()) then
		body = Entity(entity:GetLocalVar("ragdoll", 0))
		if (IsValid(body) and body:IsRagdoll() and !body:IsDormant()) then return body end
	end

	if (!entity:IsPlayer() or !entity:GetNoDraw()) then return end

	local newest
	for _, candidate in ipairs(ents.FindByClass("prop_ragdoll")) do
		if (!IsValid(candidate) or candidate:IsDormant() or candidate:GetNoDraw()) then continue end
		if (candidate:GetNetVar("player") != entity) then continue end

		if (!newest or candidate:GetCreationTime() > newest:GetCreationTime()) then
			newest = candidate
		end
	end

	return newest
end

function ix.ragdoll.BeginTransition(entity, duration)
	return PLUGIN:BeginTransition(entity, duration)
end

function ix.ragdoll.StopTransition(entity)
	return PLUGIN:StopTransition(entity)
end
