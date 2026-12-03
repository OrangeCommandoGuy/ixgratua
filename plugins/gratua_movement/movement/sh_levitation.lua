local LEVITATE_BLEND = 9
local LEVITATE_TIME = 2

MOVEMENT:NetworkVar("Int", "LevEndTick")
MOVEMENT:NetworkVar("Vector", "LevSavedVel")

function MOVEMENT:StartCommand(client, cmd)
	local endTick = self:PGet(client, "LevEndTick", 0)

	if (endTick > 0 and ix.movement.Tick() > endTick) then
		client:SetGravity(1)
		return
	end

	if (ix.movement.RunGate("PlayerCanUseLevitation", client) == false) then
		return
	end

	if (ix.movement.State(client, "wallrun", "WallRunning", false)) then
		return
	end

	if (cmd:KeyDown(IN_ATTACK2) and !client:IsOnGround()
		and self:PGet(client, "LevSavedVel", vector_origin):LengthSqr() > 0) then
		client:SetGravity(0.1)
	else
		client:SetGravity(1)

		if (SERVER and client.ixLastDiveSeq) then
			client:AddGestureWeightTween(0, GESTURE_SLOT_JUMP, 0.5, "inOutSine", function()
				if (IsValid(client)) then
					client:PlayGestureAnimationEx("posebreaker_idle", true, GESTURE_SLOT_JUMP, 1)
				end
			end)

			client.ixLastDiveSeq = nil
		end
	end
end

function MOVEMENT:SetupMove(client, mv, cmd)
	if (ix.movement.RunGate("PlayerCanUseLevitation", client) == false) then
		return
	end

	if (ix.movement.State(client, "wallrun", "WallRunning", false)) then
		return
	end

	local tick = ix.movement.Tick()
	local endTick = self:PGet(client, "LevEndTick", 0)

	if (cmd:KeyDown(IN_ATTACK2) and !client:IsOnGround() and endTick == 0) then
		endTick = tick + ix.movement.TickAt(LEVITATE_TIME)
		self:PSet(client, "LevEndTick", endTick)
		self:PSet(client, "LevSavedVel", mv:GetVelocity())

		if (SERVER) then
			local translator = {
				["pistol"] = "pistol",
				["revolver"] = "pistol",
				["duel"] = "pistol"
			}

			local baseDive = "omni_dive_"
			local diveSequence = baseDive
			if (cmd:KeyDown(IN_FORWARD)) then
				diveSequence = baseDive.."forward"
			end

			if (cmd:KeyDown(IN_BACK)) then
				diveSequence = baseDive.."backward"
			end

			if (cmd:KeyDown(IN_MOVELEFT)) then
				diveSequence = baseDive.."left"
			end

			if (cmd:KeyDown(IN_MOVERIGHT)) then
				diveSequence = baseDive.."right"
			end

			if (diveSequence == baseDive) then
				diveSequence = baseDive.."forward"
			end

			diveSequence = diveSequence..(translator[client.ixAnimHoldType] and "_"..translator[client.ixAnimHoldType] or "")

			client.ixLastDiveSeq = diveSequence
			client:PlayGestureAnimationEx(diveSequence, false, GESTURE_SLOT_JUMP, 0.5)
		end
	end

	local saved = self:PGet(client, "LevSavedVel", vector_origin)

	if (saved:LengthSqr() <= 0) then return end

	if (tick <= endTick and cmd:KeyDown(IN_ATTACK2)) then
		local speed = saved:Length() * 0.1
		local dir = saved:GetNormalized()

		mv:SetVelocity(
			ix.movement.DampVector(
				mv:GetVelocity(),
				dir * speed,
				LEVITATE_BLEND,
				FrameTime()
			)
		)
	else
		mv:SetVelocity(saved)
		self:PSet(client, "LevSavedVel", vector_origin)
	end
end

function MOVEMENT:OnPlayerHitGround(client, inWater, onFloater, speed)
	self:PSet(client, "LevEndTick", 0)
	self:PSet(client, "LevSavedVel", vector_origin)
end

function MOVEMENT:PlayerSpawn(client)
	self:PSet(client, "LevEndTick", 0)
	self:PSet(client, "LevSavedVel", vector_origin)
	client:SetGravity(1)
end
