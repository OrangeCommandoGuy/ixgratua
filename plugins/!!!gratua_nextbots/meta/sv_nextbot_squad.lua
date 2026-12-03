local SQUAD = ix.meta.nbSquad or {}
SQUAD.__index = SQUAD

SQUAD.id = 0
SQUAD.members = nil
SQUAD.leader = nil
SQUAD.focus = nil
SQUAD.focusUntil = 0
SQUAD.maxSize = nil

function SQUAD:New(id, maxSize)
	return setmetatable({
		id = id,
		members = {},
		leader = nil,
		focus = nil,
		focusUntil = 0,
		maxSize = maxSize
	}, self)
end

local function CanShare(a, b)
	return !ix.nbLab or !ix.nbLab.CanInteract or ix.nbLab.CanInteract(a, b)
end

function SQUAD:__tostring()
	return "nbSquad["..self.id.."]"
end

function SQUAD:__eq(other)
	return self:GetID() == other:GetID()
end

function SQUAD:GetID()
	return self.id
end

function SQUAD:GetMaxSize()
	return self.maxSize
end

function SQUAD:IsFull()
	return self.maxSize != nil and self.maxSize > 0 and self:GetMemberCount() >= self.maxSize
end

function SQUAD:AddMember(bot)
	if (!IsValid(bot)) then return self end
	if (self.members[bot]) then return self end
	if (self:IsFull()) then return false end
	if (IsValid(self.leader) and !CanShare(self.leader, bot)) then return false end

	self.members[bot] = true
	bot.nbSquad = self

	if (!IsValid(self.leader)) then
		self.leader = bot
	end

	return self
end

function SQUAD:RemoveMember(bot)
	if (!bot or self.members[bot] == nil) then return end

	self.members[bot] = nil

	if (bot.nbSquad == self) then
		bot.nbSquad = nil
	end

	if (self.leader == bot) then
		self:ElectLeader()
	end

	if (self:IsEmpty()) then
		self:Disband()
	end
end

function SQUAD:HasMember(bot)
	return bot != nil and self.members[bot] == true
end

function SQUAD:GetMembers()
	local list = {}

	for bot in pairs(self.members) do
		if (IsValid(bot) and bot:Health() > 0) then
			list[#list + 1] = bot
		else
			self.members[bot] = nil
		end
	end

	return list
end

function SQUAD:GetMemberCount()
	return #self:GetMembers()
end

function SQUAD:ForEach(fn)
	local n = 0

	for _, bot in ipairs(self:GetMembers()) do
		fn(bot)
		n = n + 1
	end

	return n
end

function SQUAD:GetLeader()
	if (IsValid(self.leader) and self.leader:Health() > 0) then
		return self.leader
	end

	return self:ElectLeader()
end

function SQUAD:SetLeader(bot)
	if (self:HasMember(bot)) then
		self.leader = bot
	end

	return self.leader
end

function SQUAD:ElectLeader()
	self.leader = nil

	for _, bot in ipairs(self:GetMembers()) do
		self.leader = bot
		break
	end

	return self.leader
end

function SQUAD:SetFocus(target)
	if (!IsValid(target)) then return end

	self.focus = target
	self.focusUntil = CurTime() + (ix.nbSquad.focusTime or 5)
end

function SQUAD:GetFocus()
	if (IsValid(self.focus) and self.focusUntil > CurTime()) then
		return self.focus
	end
end

function SQUAD:Broadcast(enemy, from)
	if (!IsValid(enemy)) then return 0 end
	if (!CanShare(from, enemy)) then return 0 end

	local observation = IsValid(from) and from.GetCombatObservation and from:GetCombatObservation(enemy)
	if (!observation or !observation.position) then return 0 end

	local n = 0

	for _, bot in ipairs(self:GetMembers()) do
		if (bot == from or !bot.ReceiveAlert) then continue end
		if (!CanShare(bot, from) or !CanShare(bot, enemy)) then continue end

		local pos = observation.position
		bot:ReceiveAlert(enemy, from, Vector(pos.x, pos.y, pos.z), {
			observedAt = observation.observedAt,
			source = observation.source
		})
		n = n + 1
	end

	return n
end

function SQUAD:GetCentroid()
	local members = self:GetMembers()
	if (#members == 0) then return end

	local sum = Vector(0, 0, 0)

	for _, bot in ipairs(members) do
		sum = sum + bot:GetPos()
	end

	return sum / #members
end

function SQUAD:IsEmpty()
	return next(self.members) == nil
end

function SQUAD:Disband()
	for bot in pairs(self.members) do
		if (IsValid(bot) and bot.nbSquad == self) then
			bot.nbSquad = nil
		end

		self.members[bot] = nil
	end

	self.leader = nil
	self.focus = nil

	if (ix.nbSquad and ix.nbSquad.list) then
		ix.nbSquad.list[self.id] = nil
	end
end

ix.meta.nbSquad = SQUAD
