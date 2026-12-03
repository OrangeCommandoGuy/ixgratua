local PLUGIN = PLUGIN

local HULL_MINS = Vector(-2, -2, -2)
local HULL_MAXS = Vector(2, 2, 2)
local TRACE_MIN_DEPTH = 16
local GROUND_TOLERANCE = 5
local MOVE_SPEED_MIN = 12
local LADDER_SPEED_MIN = 0.1
local LADDER_DELAY_SCALE = 3
local LADDER_VOLUME = 0.5

PLUGIN.stepState = ix.footstep.NewState()

local function ResolveSoundScript(path)
	local properties = sound.GetProperties(path)

	if (!properties) then
		return path
	end

	return ix.footstep.PickSound(properties["sound"]) or path
end

local function GetSurfaceIndexFromTrace(tr)
	if (!tr.Hit) then
		return
	end

	if (tr.SurfaceProps != -1) then
		return tr.SurfaceProps
	end

	local name = ix.footstep.GetMaterialName(tr.MatType)

	return name and util.GetSurfaceIndex(name)
end

local function PlayStep(client, position, side, surfaceIndex, volumeScale)
	local set = ix.footstep.GetActive(client)
	local surfaceData = surfaceIndex and util.GetSurfaceData(surfaceIndex)
	local material = surfaceData and surfaceData.material
	local path = ix.footstep.PickSound(
		ix.footstep.GetStepSound(set, surfaceData, side, ix.footstep.GetMaterialName(material))
	)

	if (!path or path == "") then
		return
	end

	path = ResolveSoundScript(path)

	if (!path or path == "") then
		return
	end

	local volume = volumeScale or ix.footstep.CalcVolume(
		material,
		ix.footstep.IsRunning(client),
		client:Crouching(),
		client:WaterLevel()
	)

	ix.footstep.emitting = true
	client:EmitSound(
		path,
		set.level,
		math.random(set.pitch[1], set.pitch[2]),
		volume * set.volume,
		CHAN_BODY
	)
	ix.footstep.emitting = false
end

local function EmitStep(client, position, side, surfaceIndex, volumeScale)
	PlayStep(client, position, side, surfaceIndex, volumeScale)

	netstream.Start("ixFootstep", side, surfaceIndex or 0, position)
end

local function UpdateLadder(client, now, tuning)
	local state = PLUGIN.stepState

	if (client:GetVelocity():Length() < LADDER_SPEED_MIN or now < (state.nextLadder or 0)) then
		return
	end

	state.nextLadder = now + tuning.minDelay * LADDER_DELAY_SCALE
	state.ladderSide = state.ladderSide == ix.footstep.LEFT and ix.footstep.RIGHT or ix.footstep.LEFT

	local index = util.GetSurfaceIndex("ladder")

	if (!index) then
		return
	end

	EmitStep(client, client:GetPos(), state.ladderSide, index, LADDER_VOLUME)
end

local function UpdateGround(client, now, tuning)
	local origin = client:GetPos()
	local traceDepth = math.max(tuning.plantHeight + 2, TRACE_MIN_DEPTH)
	local waterLevel = client:WaterLevel()

	client:SetupBones()

	for side = ix.footstep.LEFT, ix.footstep.RIGHT do
		local bone = client:LookupBone(ix.footstep.BONES[side])

		if (!bone) then continue end

		local matrix = client:GetBoneMatrix(bone)

		if (!matrix) then continue end

		local footPos = matrix:GetTranslation()
		local tr = util.TraceHull({
			start = footPos,
			endpos = footPos - Vector(0, 0, traceDepth),
			mins = HULL_MINS,
			maxs = HULL_MAXS,
			filter = client,
			mask = MASK_PLAYERSOLID,
			collisiongroup = COLLISION_GROUP_PLAYER_MOVEMENT
		})

		local grounded = tr.Hit and (footPos.z - tr.HitPos.z) < (tuning.plantHeight + GROUND_TOLERANCE)

		if (!ix.footstep.StepUpdate(PLUGIN.stepState, side, footPos.z - origin.z, grounded, now, tuning)) then
			continue
		end

		local surfaceIndex

		if (waterLevel == 1 or waterLevel == 2) then
			surfaceIndex = util.GetSurfaceIndex(waterLevel == 1 and "water" or "wade")
		else
			surfaceIndex = GetSurfaceIndexFromTrace(tr)
		end

		EmitStep(client, tr.HitPos, side, surfaceIndex)
	end
end

function PLUGIN:Think()
	if (!ix.config.Get(ix.footstep.CONFIG_ENABLED, true)) then
		return
	end

	local client = LocalPlayer()

	if (!IsValid(client)) then
		return
	end

	if (!client:Alive()) then
		self.stepState = ix.footstep.NewState()
		return
	end

	if (client:InVehicle()) then
		return
	end

	local moveType = client:GetMoveType()

	if (moveType == MOVETYPE_NOCLIP or moveType == MOVETYPE_OBSERVER) then
		return
	end

	local onLadder = moveType == MOVETYPE_LADDER

	if (!onLadder and (!client:OnGround() or client:GetVelocity():Length2D() < MOVE_SPEED_MIN)) then
		return
	end

	if (ix.footstep.IsSuppressed(client)) then
		return
	end

	local now = CurTime()
	local tuning = ix.footstep.GetTuning(client)

	if (onLadder) then
		UpdateLadder(client, now, tuning)
		return
	end

	UpdateGround(client, now, tuning)
end

function PLUGIN:EntityEmitSound(data)
	if (ix.footstep.emitting or !ix.config.Get(ix.footstep.CONFIG_ENABLED, true)) then
		return
	end

	local entity = data.Entity

	if (!IsValid(entity) or !entity:IsPlayer() or !ix.footstep.IsStepSound(data.SoundName)) then
		return
	end

	return false
end

netstream.Hook("ixFootstep", function(client, side, surfaceIndex, position)
	if (!IsValid(client) or client == LocalPlayer()) then
		return
	end

	if (ix.footstep.IsSuppressed(client)) then
		return
	end

	PlayStep(client, position, side, surfaceIndex != 0 and surfaceIndex or nil)
end)
