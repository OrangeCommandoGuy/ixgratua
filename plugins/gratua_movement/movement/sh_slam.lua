MOVEMENT:NetworkVar("Bool", "SlamUsed")
MOVEMENT:NetworkVar("Int", "SlamArmTick")

function MOVEMENT:OnPlayerJump(client, speed)
	if (self:PGet(client, "SlamArmTick", 0) == 0) then
		self:PSet(client, "SlamArmTick", ix.movement.Tick() + ix.movement.TickAt(0.25))
	end
end

local SLAM_ADD = 1900
local SLAM_MAX = 2400
local SLAM_KEEP = 0.45

local slamDistSqr = 128 * 128

function MOVEMENT:SetupMove(client, mv, cmd)
	if (ix.movement.RunGate("PlayerCanUseSlam", client) == false) then
		return
	end

	if (ix.movement.State(client, "grapple", "Anchor", vector_origin):LengthSqr() > 0) then return end

	local armTick = self:PGet(client, "SlamArmTick", 0)

	if (!self:PGet(client, "SlamUsed", false) and armTick > 0 and ix.movement.Tick() > armTick
		and !client:OnGround() and mv:KeyPressed(IN_DUCK)) then
		local origin = mv:GetOrigin()
		local tr = util.TraceLine({
			start = origin,
			endpos = origin - Vector(0, 0, 10000),
			filter = client,
			mask = MASK_SOLID_BRUSHONLY
		})
		local distance = origin:DistToSqr(tr.HitPos)
		if (slamDistSqr > distance) then
			return
		end

		local vel = mv:GetVelocity()
		local down = math.Clamp(math.min(vel.z, 0) - SLAM_ADD, -SLAM_MAX, 0)

		mv:SetVelocity(Vector(vel.x * SLAM_KEEP, vel.y * SLAM_KEEP, down))

		self:PSet(client, "SlamUsed", true)
		client.ixLastSlam = CurTime()
	end
end

function MOVEMENT:OnPlayerHitGround(client, inWater, onFloater, speed)
	if (SERVER and self:PGet(client, "SlamUsed", false)) then
		local targets = ents.FindInSphere(client:GetPos(), 200)
		local slam = DamageInfo()
		slam:SetDamage(100)
		slam:SetAttacker(client)
		slam:SetInflictor(client)
		slam:SetDamageType(DMG_CRUSH)
		for _, target in ipairs(targets) do
			if (target == client) then
				continue
			end

			if (target and IsValid(target)) then
				if (target:IsWeapon()) then
					continue
				end

				if (target:GetParent() == client) then
					continue
				end

				if (target:GetClass() == "gmod_hands") then
					continue
				end

				target:TakeDamageInfo(slam)
			end
		end
	end

	self:PSet(client, "SlamUsed", false)
	self:PSet(client, "SlamArmTick", 0)
end

hook.Add("CanEdgyLand", "ix.gratuaMovement.slamEdgyLand", function(client)
	if (client.ixLastSlam and (CurTime() - client.ixLastSlam) <= 2.5) then
		return true
	end
end)

function MOVEMENT:EntityTakeDamage(client, dmginfo)
	if (client.ixLastSlam and (CurTime() - client.ixLastSlam) <= 2.5 and dmginfo:GetDamageType() == DMG_FALL) then
		dmginfo:ScaleDamage(0)
		return true
	end
end
