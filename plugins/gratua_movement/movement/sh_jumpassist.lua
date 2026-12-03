local COYOTE = 0.12
local BUFFER = 0.15

MOVEMENT:NetworkVar("Int", "LastGroundTick")
MOVEMENT:NetworkVar("Bool", "CoyoteUsed")
MOVEMENT:NetworkVar("Int", "BufferUntil")
MOVEMENT:NetworkVar("Bool", "DoBufferedJump")

function MOVEMENT:SetupMove(client, mv, cmd)
	if (client:GetMoveType() != MOVETYPE_WALK) then return end

	local tick = ix.movement.Tick()

	if (client:OnGround()) then
		self:PSet(client, "LastGroundTick", tick)
		self:PSet(client, "CoyoteUsed", false)

		if (self:PGet(client, "DoBufferedJump", false)) then
			self:PSet(client, "DoBufferedJump", false)

			local vel = mv:GetVelocity()
			mv:SetVelocity(Vector(vel.x, vel.y, client:GetJumpPower()))
			ix.movement.MarkJump(client)
			hook.Run("OnPlayerJump", client, client:GetJumpPower())
		end

		return
	end

	if (!mv:KeyPressed(IN_JUMP)) then return end
	if (ix.movement.State(client, "wallrun", "WallRunning", false)) then return end
	if (ix.movement.State(client, "grapple", "Anchor", vector_origin):LengthSqr() > 0) then return end

	local lastGround = self:PGet(client, "LastGroundTick", 0)

	if (!self:PGet(client, "CoyoteUsed", false) and lastGround > 0
		and (tick - lastGround) < ix.movement.TickAt(COYOTE) and mv:GetVelocity().z <= 0) then
		local vel = mv:GetVelocity()
		mv:SetVelocity(Vector(vel.x, vel.y, client:GetJumpPower()))
		self:PSet(client, "CoyoteUsed", true)
		ix.movement.MarkJump(client)
		hook.Run("OnPlayerJump", client, client:GetJumpPower())

		return
	end

	self:PSet(client, "BufferUntil", tick + ix.movement.TickAt(BUFFER))
end

function MOVEMENT:OnPlayerHitGround(client)
	if (ix.movement.Tick() < self:PGet(client, "BufferUntil", 0)) then
		self:PSet(client, "DoBufferedJump", true)
	end

	self:PSet(client, "BufferUntil", 0)
end

function MOVEMENT:PlayerSpawn(client)
	self:PSet(client, "LastGroundTick", 0)
	self:PSet(client, "CoyoteUsed", false)
	self:PSet(client, "BufferUntil", 0)
	self:PSet(client, "DoBufferedJump", false)
end
