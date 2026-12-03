local PLUGIN = PLUGIN

local IsValid = IsValid
local ipairs = ipairs
local net = net
local util = util
local player = player
local math = math

local HIT_RANGE = 2048 * 2048

function PLUGIN:PlayerHurt(client, attacker, health, damage)
	if (!IsValid(client) or !client:Alive() or !damage or damage <= 0) then return end
	if (!ix.config.Get("euphoriaEnabled", true) or !ix.config.Get("euphoriaHitReactions", true)) then return end

	local direction

	if (IsValid(attacker) and attacker != client) then
		direction = (client:WorldSpaceCenter() - attacker:WorldSpaceCenter()):GetNormalized()
	end

	if (!direction or direction:LengthSqr() < 0.5) then
		direction = -client:GetForward()
	end

	local origin = client:GetPos()
	local recipients = {}

	for _, ply in ipairs(player.GetAll()) do
		if (ply:GetPos():DistToSqr(origin) < HIT_RANGE) then
			recipients[#recipients + 1] = ply
		end
	end

	if (#recipients == 0) then return end

	netstream.Start(recipients, "ixEuphoriaHit", client, direction, math.min(damage, 100))

	if (GetConVar("developer"):GetInt() > 0) then
		print(("[euphoria] hit sent: victim=%s dmg=%.0f -> %d client(s)"):format(tostring(client), damage, #recipients))
	end
end
