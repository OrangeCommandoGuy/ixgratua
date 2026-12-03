local PLUGIN = PLUGIN

ix.ragdoll = ix.ragdoll or {}

local debugCvar = CreateClientConVar(
	"wn7_seamlessragdoll_debug",
	"0",
	true,
	false,
	"Print seamless ragdoll transition stages to the client console."
)

function PLUGIN:DebugLog(...)
	if (debugCvar:GetBool()) then
		print("[wn7_seamlessragdoll | cl]", ...)
	end
end

PLUGIN.captures = PLUGIN.captures or {}

local CAPTURE_DISTANCE = 3000 * 3000

local STALE_FRAMES = 120

function PLUGIN:RegisterRagdoll(client, ragdoll, ragdollIndex)
	if (!IsValid(client)) then return end

	self:StopTransition(client)

	if (!ragdollIndex and IsValid(ragdoll)) then
		ragdollIndex = ragdoll:EntIndex()
	end

	self.captures[client] = {
		ragdoll = IsValid(ragdoll) and ragdoll or nil,
		ragdollIndex = ragdollIndex,
		bones = {},
		valid = false,
		missing = 0
	}

	self:DebugLog("track start:", client, "ragdoll", ragdoll, "valid now:", IsValid(ragdoll))
end

function PLUGIN:CaptureRagdollPose(client)
	local capture = self.captures[client]
	if (!capture) then return end

	local ragdoll = capture.ragdoll
	if (!IsValid(ragdoll)) then
		ragdoll = Entity(capture.ragdollIndex or -1)
		capture.ragdoll = IsValid(ragdoll) and ragdoll or nil
	end

	if (!IsValid(ragdoll) or ragdoll:IsDormant()) then return end

	local localPlayer = LocalPlayer()
	if (IsValid(localPlayer) and localPlayer:GetPos():DistToSqr(ragdoll:GetPos()) > CAPTURE_DISTANCE) then
		return
	end

	ragdoll:SetupBones()

	local count = ragdoll:GetBoneCount() or 0
	if (count < 1) then return end

	local bones = capture.bones
	local captured = false

	for i = 0, count - 1 do
		local pos, ang

		local matrix = ragdoll:GetBoneMatrix(i)
		if (matrix) then
			pos = matrix:GetTranslation()
			ang = matrix:GetAngles()
		else
			pos, ang = ragdoll:GetBonePosition(i)
		end

		if (!pos) then continue end

		local data = bones[i]
		if (!data) then
			data = {}
			bones[i] = data
		end

		data.pos = pos
		data.ang = ang
		captured = true
	end

	if (captured) then
		if (!capture.valid) then
			self:DebugLog("first pose captured:", client, "bones", table.Count(bones))
		end

		capture.valid = true
		capture.anchor = ragdoll:GetPos()

		if (client == localPlayer) then
			capture.eyePos = EyePos()
			capture.eyeAng = EyeAngles()
		end
	end
end

function PLUGIN:UpdateCaptures()
	for client, capture in pairs(self.captures) do
		if (!IsValid(client)) then
			self.captures[client] = nil
			continue
		end

		self:CaptureRagdollPose(client)

		if (IsValid(capture.ragdoll)) then
			capture.missing = 0
		else
			capture.missing = (capture.missing or 0) + 1

			if (capture.missing > STALE_FRAMES) then
				self.captures[client] = nil
			end
		end
	end
end
