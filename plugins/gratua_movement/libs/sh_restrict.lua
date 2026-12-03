ix.movement = ix.movement or {}

local BLOCKED = bit.bor(IN_FORWARD, IN_BACK, IN_MOVELEFT, IN_MOVERIGHT, IN_JUMP, IN_DUCK, IN_SPEED, IN_WALK)
local BLOCKED_ACTIONS = bit.bor(IN_ATTACK, IN_ATTACK2, IN_RELOAD, IN_USE, IN_ZOOM, IN_GRENADE1, IN_GRENADE2)

ix.movement.RESTRICT_BUTTONS = BLOCKED
ix.movement.RESTRICT_ACTION_BUTTONS = BLOCKED_ACTIONS

function ix.movement.IsRestricted(client)
	if (!IsValid(client)) then
		return false
	end

	return ix.movement.RunGate("PlayerMovementRestricted", client) and true or false
end

function ix.movement.AreActionsRestricted(client)
	if (!IsValid(client)) then
		return false
	end

	return ix.movement.RunGate("PlayerActionsRestricted", client) and true or false
end

function ix.movement.RestrictCommand(cmd)
	cmd:ClearMovement()
	cmd:SetButtons(bit.band(cmd:GetButtons(), bit.bnot(BLOCKED)))
end

function ix.movement.RestrictActions(cmd)
	cmd:SetButtons(bit.band(cmd:GetButtons(), bit.bnot(BLOCKED_ACTIONS)))
end

function ix.movement.RestrictMove(client, mv)
	local moveType = client:GetMoveType()
	local falling = (moveType == MOVETYPE_WALK or moveType == MOVETYPE_STEP) and mv:GetVelocity().z or 0

	mv:SetForwardSpeed(0)
	mv:SetSideSpeed(0)
	mv:SetUpSpeed(0)
	mv:SetMaxSpeed(0)
	mv:SetMaxClientSpeed(0)
	mv:SetButtons(bit.band(mv:GetButtons(), bit.bnot(BLOCKED)))
	mv:SetVelocity(Vector(0, 0, falling))
end

function ix.movement.ApplyCommandRestrictions(client, cmd)
	if (ix.movement.IsRestricted(client)) then
		ix.movement.RestrictCommand(cmd)
	end

	if (ix.movement.AreActionsRestricted(client)) then
		ix.movement.RestrictActions(cmd)
	end
end
