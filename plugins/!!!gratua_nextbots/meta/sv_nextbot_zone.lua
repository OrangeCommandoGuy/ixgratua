local ZONE = ix.meta.nbZone or {}
ZONE.__index = ZONE

ZONE.cap = 6
ZONE.spawnPerCycle = 2
ZONE.activationPad = 600
ZONE.emptyGrace = 10
ZONE.faction = "nb_faction"
ZONE.policy = "keepToppedUp"
ZONE.waveRespawnAt = 0

function ZONE:Initialize(id)
	self.id = id
	self.bots = self.bots or {}
	self.active = false

	return self
end

function ZONE:GetID()
	return self.id
end

function ZONE:ContainsPoint(pos)
	return ix.nbZone.ContainsPoint(self.shape, pos)
end

function ZONE:GetCenter()
	return ix.nbZone.GetCenter(self.shape)
end

function ZONE:AnyPlayerPresent()
	for _, client in player.Iterator() do
		if (!client:IsPlayer() or !client:Alive()) then continue end
		if (client:GetMoveType() == MOVETYPE_NOCLIP) then continue end

		if (ix.nbZone.IsNear(self.shape, client:GetPos(), self.activationPad)) then
			return true
		end
	end

	return false
end

function ZONE:CountLive()
	local out, n = {}, 0

	for i = 1, #self.bots do
		local bot = self.bots[i]
		if (IsValid(bot) and bot:Health() > 0) then
			n = n + 1
			out[n] = bot
		end
	end

	self.bots = out

	return n
end

function ZONE:FindSpawnPos()
	local sawStandable = false

	for _ = 1, 10 do
		local p = ix.nbZone.RandomPointInside(self.shape)
		if (!p) then break end

		p = ix.nbSpawner.SnapToGround(p)

		if (p) then
			sawStandable = true
			if (ix.nbSpawner.IsHiddenFromPlayers(p)) then return p end
		end
	end

	if (!sawStandable and !self.warnedNoGround) then
		self.warnedNoGround = true
		ErrorNoHalt("[gratua_nextbots] zone '"..tostring(self.id).."': no standable spawn ground found inside the shape (missing navmesh?)\n")
	end
end

function ZONE:SpawnBatch(count)
	if (!ix.nbSpawner or !ix.nbSpawner.IsNextbotClass(self.class)) then return 0 end

	local spawned = 0

	for _ = 1, count do
		local pos = self:FindSpawnPos()
		if (!pos) then break end

		local bot = ix.nbSpawner.Spawn(self.class, pos, self.faction, {guardRadius = self.guardRadius})
		if (IsValid(bot)) then
			self.bots[#self.bots + 1] = bot
			spawned = spawned + 1
		end
	end

	return spawned
end

function ZONE:DespawnAll()
	for i = 1, #self.bots do
		local bot = self.bots[i]
		if (IsValid(bot)) then
			bot:Remove()
		end
	end

	self.bots = {}
	self.active = false
end

function ZONE:KeepToppedUp()
	local deficit = self.cap - self:CountLive()
	if (deficit > 0) then
		self:SpawnBatch(math.min(deficit, self.spawnPerCycle))
	end
end

function ZONE:SpawnWave()
	if (self:CountLive() <= self.waveRespawnAt) then
		self:SpawnBatch(self.cap)
	end
end

function ZONE:DirectorStep()
	if (self:AnyPlayerPresent()) then
		self.active = true
		self.emptySince = nil

		local governor = ix.nextbotGovernor

		if (governor and governor.ZoneTopUpsAllowed and !governor.ZoneTopUpsAllowed()) then
			return
		end

		local policy = ix.nbZonePolicies[self.policy] or ix.nbZonePolicies.keepToppedUp
		policy.Update(self)
	elseif (self.active) then
		self.emptySince = self.emptySince or CurTime()
		if (CurTime() - self.emptySince >= self.emptyGrace) then
			self:DespawnAll()
		end
	end
end

ix.meta.nbZone = ZONE
