local MOVEMENT = MOVEMENT

MOVEMENT:NetworkVar("Bool", "Downed")

local CRAWL_ANGLE = 45
local CRAWL_BACK = 135
local MOVE_EPSILON = 4

local BLOCKED = bit.bor(IN_JUMP, IN_SPEED, IN_GRENADE1, IN_GRENADE2)
local BLOCKED_WEAPON = bit.bor(IN_ATTACK, IN_ATTACK2, IN_RELOAD)

local CRAWL = {
	forward = "laststand_crawl_forward",
	backward = "laststand_crawl_backward",
	left = "laststand_crawl_left",
	right = "laststand_crawl_right"
}

local IDLE = "laststand_idle"

function ix.movement.AreDownedWeaponsAllowed()
	return ix.config.Get("DownAllowWeapons", false) == true
end

function ix.movement.IsDownedVisually(client)
	local character = client.GetCharacter and client:GetCharacter()

	if (!character or !character.GetDowned) then
		return false
	end

	return character:GetDowned() > 0
end

function ix.movement.DownedSequence(velocity, eyeYaw, bWeapon)
	local suffix = bWeapon and "_wep" or ""

	if (velocity:Length2D() <= MOVE_EPSILON) then
		return IDLE..suffix
	end

	local diff = math.NormalizeAngle(velocity:Angle().y - eyeYaw)
	local name

	if (diff > CRAWL_ANGLE and diff <= CRAWL_BACK) then
		name = CRAWL.left
	elseif (diff < -CRAWL_ANGLE and diff >= -CRAWL_BACK) then
		name = CRAWL.right
	elseif (diff > CRAWL_BACK or diff < -CRAWL_BACK) then
		name = CRAWL.backward
	else
		name = CRAWL.forward
	end

	return name..suffix
end

local function LookupWithFallback(client, name)
	local seqID = client:LookupSequence(name)

	if (seqID and seqID > 0) then
		return seqID
	end

	local bare = name:gsub("_wep$", "")

	if (bare == name) then
		return nil
	end

	seqID = client:LookupSequence(bare)

	return (seqID and seqID > 0) and seqID or nil
end

local function GetScriptedAnim(client)
	local anim = client:GetNetVar("ixDownAnim")

	return istable(anim) and anim.s and anim or nil
end

function MOVEMENT:StartCommand(client, cmd)
	if (!self:PGet(client, "Downed", false)) then
		return
	end

	local blocked = ix.movement.AreDownedWeaponsAllowed() and BLOCKED or bit.bor(BLOCKED, BLOCKED_WEAPON)

	cmd:SetButtons(bit.bor(bit.band(cmd:GetButtons(), bit.bnot(blocked)), IN_DUCK))

	if (GetScriptedAnim(client)) then
		cmd:ClearMovement()
	end
end

function MOVEMENT:SetupMove(client, mv, cmd)
	if (!self:PGet(client, "Downed", false)) then
		return
	end

	local speed = ix.config.Get("DownCrawlSpeed", 28)

	mv:SetMaxClientSpeed(speed)
	mv:SetButtons(bit.bor(mv:GetButtons(), IN_DUCK))

	if (GetScriptedAnim(client)) then
		local velocity = mv:GetVelocity()

		mv:SetVelocity(Vector(0, 0, velocity.z))
	end
end

function MOVEMENT:CalcMainActivity(client, velocity)
	local anim = GetScriptedAnim(client)

	if (anim) then
		local seqID = LookupWithFallback(client, anim.s)

		if (seqID) then
			local duration = client:SequenceDuration(seqID)

			if (!duration or duration <= 0) then
				duration = 1
			end

			local cycle = math.Clamp((CurTime() - anim.t) / duration, 0, 0.99)

			if (client:GetSequence() != seqID) then
				client:SetSequence(seqID)
			end

			client:SetCycle(cycle)
			client:SetPlaybackRate(1)
			client.ixForcedAnimRate = 1
			client.ixDownedSeq = seqID

			return ACT_HL2MP_IDLE, seqID
		end
	end

	if (!ix.movement.IsDownedVisually(client)) then
		client.ixDownedSeq = nil

		return
	end

	local seqID = LookupWithFallback(
		client,
		ix.movement.DownedSequence(velocity, client:EyeAngles().y, ix.movement.AreDownedWeaponsAllowed())
	)

	if (!seqID) then
		return
	end

	if (client:GetSequence() != seqID) then
		client:SetSequence(seqID)
		client:SetCycle(0)
	end

	client:SetPlaybackRate(1)
	client.ixForcedAnimRate = 1
	client.ixDownedSeq = seqID

	return ACT_HL2MP_IDLE, seqID
end

function MOVEMENT:PlayerSpawn(client)
	client.ixDownedSeq = nil

	self:PSet(client, "Downed", false)
end
