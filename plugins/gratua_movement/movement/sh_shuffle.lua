local MOVEMENT = MOVEMENT

MOVEMENT:NetworkVar("Float", "ShuffleSlideEnd")
MOVEMENT:NetworkVar("Vector", "ShuffleSlideDir")
MOVEMENT:NetworkVar("Float", "ShuffleSlideSpeed")
MOVEMENT:NetworkVar("Int", "ShufArmTick")
MOVEMENT:NetworkVar("Int", "ShufNextTick")
MOVEMENT:NetworkVar("Int", "ShufWindowTick")

local shuffleSounds = {
	"gratua/bank/warframe/character/TennoVaultUpGenericA.wav",
	"gratua/bank/warframe/character/TennoVaultUpGenericB.wav",
	"gratua/bank/warframe/character/TennoVaultUpGenericC.wav",
	"gratua/bank/warframe/character/TennoVaultUpGenericD.wav",
	"gratua/bank/warframe/character/TennoVaultUpGenericE.wav"
}

local DOUBLE_TAP = 0.25
local SLIDE_WINDOW = 0.45
local SLIDE_TIME = 0.7
local SLIDE_BOOST = 1.25
local HOP_COOLDOWN = 0.75
local HOP_FREEZE_TAIL = 0.25

function MOVEMENT:StartCommand(client, cmd)
	if ((self:PGet(client, "ShufNextTick", 0) - ix.movement.Tick()) > ix.movement.TickAt(HOP_FREEZE_TAIL)) then
		cmd:ClearMovement()
	end

	if (self:PGet(client, "ShuffleSlideEnd", 0) > 0) then
		cmd:RemoveKey(IN_SPEED)
		cmd:ClearMovement()
	end
end

local function StopShuffleSlide(client)
	local wasSliding = client.ixShuffleSliding

	client.ixShuffleSliding = nil
	MOVEMENT:PSet(client, "ShuffleSlideEnd", 0)
	MOVEMENT:PSet(client, "ShuffleSlideDir", vector_origin)
	MOVEMENT:PSet(client, "ShuffleSlideSpeed", 0)
	MOVEMENT:PSet(client, "ShufWindowTick", 0)

	if (wasSliding and SERVER) then
		client:AddGestureWeightTween(0, GESTURE_SLOT_CUSTOM, 0.4, "inOutSine", function()
			if (IsValid(client)) then
				client:PlayGestureAnimationEx("posebreaker_idle", true, GESTURE_SLOT_CUSTOM, 1)
			end
		end)
	end
end

function MOVEMENT:SetupMove(client, mv, cmd)
	local shuffleSlideEnd = self:PGet(client, "ShuffleSlideEnd", 0)
	if (shuffleSlideEnd > 0) then
		local now = CurTime()
		local ended = now > shuffleSlideEnd or !client:OnGround()
			or !mv:KeyDown(IN_DUCK) or mv:KeyDown(IN_JUMP) or !client:Alive()

		if (ended) then
			StopShuffleSlide(client)
			return
		end

		local dir = self:PGet(client, "ShuffleSlideDir", vector_origin)
		local frac = math.Clamp((shuffleSlideEnd - now) / SLIDE_TIME, 0, 1)
		local speed = self:PGet(client, "ShuffleSlideSpeed", 0) * frac
		local vz = mv:GetVelocity().z

		mv:SetMoveAngles(dir:Angle())
		mv:SetForwardSpeed(speed)
		mv:SetSideSpeed(0)
		mv:SetMaxSpeed(speed)
		mv:SetMaxClientSpeed(speed)
		mv:SetVelocity(Vector(dir.x * speed, dir.y * speed, vz))
		return
	end

	if (ix.movement.RunGate("PlayerCanUseShuffle", client) == false) then
		return
	end

	if (ix.movement.State(client, "grapple", "Anchor", vector_origin):LengthSqr() > 0) then return end

	local tick = ix.movement.Tick()
	local windowTick = self:PGet(client, "ShufWindowTick", 0)

	if (windowTick > 0 and tick < windowTick
		and mv:KeyPressed(IN_DUCK) and client:OnGround()
		and !ix.movement.State(client, "slide", "Sliding", false) and !mv:KeyDown(IN_SPEED)) then
		local horizontal = mv:GetVelocity()
		horizontal.z = 0

		if (horizontal:Length() > 60) then
			client.ixShuffleSliding = CurTime() + SLIDE_TIME
			self:PSet(client, "ShuffleSlideEnd", CurTime() + SLIDE_TIME)
			self:PSet(client, "ShuffleSlideDir", horizontal:GetNormalized())
			self:PSet(client, "ShuffleSlideSpeed", math.max(horizontal:Length(), client:GetRunSpeed()) * SLIDE_BOOST)

			if (SERVER) then
				client:EmitSound("lvs/vehicles/hsd/hydraulic_start0"..math.random(1, 2)..".wav", 70, 110, 0.5)
			end

			return
		end
	end

	local speed = mv:GetVelocity():LengthSqr()
	local arm = self:PGet(client, "ShufArmTick", 0)
	local pressed = mv:KeyPressed(IN_WALK)

	if (pressed and arm > 0 and tick > arm and (tick - arm) <= ix.movement.TickAt(DOUBLE_TAP)
		and self:PGet(client, "ShufNextTick", 0) < tick and client:IsOnGround() and speed > 10) then
		self:PSet(client, "ShufArmTick", 0)
		self:PSet(client, "ShufNextTick", tick + ix.movement.TickAt(HOP_COOLDOWN))
		self:PSet(client, "ShufWindowTick", tick + ix.movement.TickAt(SLIDE_WINDOW))

		local direction = mv:GetVelocity()
		local shuffleSequence = "wos_bs_shared_b_shuffle_"

		local ang = mv:GetMoveAngles()
		local hor = Vector(direction.x, direction.y, 0)

		if (hor:LengthSqr() > 0.001) then
			local f = hor:Dot(ang:Forward())
			local r = hor:Dot(ang:Right())

			if (math.abs(f) >= math.abs(r)) then
				shuffleSequence = shuffleSequence..(f > 0 and "forward" or "back")
			else
				shuffleSequence = shuffleSequence..(r > 0 and "right" or "left")
			end
		else
			if (mv:KeyDown(IN_FORWARD)) then
				shuffleSequence = shuffleSequence.."forward"
			elseif (mv:KeyDown(IN_BACK)) then
				shuffleSequence = shuffleSequence.."back"
			elseif (mv:KeyDown(IN_MOVERIGHT)) then
				shuffleSequence = shuffleSequence.."right"
			elseif (mv:KeyDown(IN_MOVELEFT)) then
				shuffleSequence = shuffleSequence.."left"
			else
				shuffleSequence = shuffleSequence.."forward"
			end
		end

		direction:Normalize()

		if (SERVER) then
			client:PlayGestureAnimationEx(shuffleSequence, true, GESTURE_SLOT_VCD, 1)
			client:AddGestureWeightTween(0, GESTURE_SLOT_VCD, 0.6, "outSine")
			client:EmitSound(table.Random(shuffleSounds), 100, math.random(90, 110), 0.5)
		end

		mv:SetVelocity(mv:GetVelocity() + direction * (client:GetRunSpeed() * 5))
	elseif (pressed) then
		self:PSet(client, "ShufArmTick", tick)
	end
end

function MOVEMENT:OnPlayerHitGround(client)
	self:PSet(client, "ShufWindowTick", 0)
end

function MOVEMENT:PlayerSpawn(client)
	client.ixShuffleSliding = nil
	self:PSet(client, "ShuffleSlideEnd", 0)
	self:PSet(client, "ShuffleSlideDir", vector_origin)
	self:PSet(client, "ShuffleSlideSpeed", 0)
	self:PSet(client, "ShufArmTick", 0)
	self:PSet(client, "ShufNextTick", 0)
	self:PSet(client, "ShufWindowTick", 0)
end
