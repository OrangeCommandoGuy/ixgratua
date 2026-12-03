AddCSLuaFile("shared.lua")
AddCSLuaFile("cl_init.lua")
include("shared.lua")

local TICK_INTERVAL = 0.2
local REQUEST_INTERVAL = 0.12
local RESULT_DURATION = 4
local ACK_TIMEOUT = 15
local MIN_RUN_DURATION = 0.8
local MAX_KEY_LENGTH = 260
local RESULT_PARTS = 3
local SPECTATOR_RANGE = 620
local SNAPSHOT_INTERVAL = 0.65
local SOUND = {level = 58, pitch = 100, volume = 0.52, place = "buttons/button15.wav"}

local ACTIONS = {select = true, add = true, remove = true, move = true, clear = true, combine = true}
local PHASE_SOUNDS = {
	run = "buttons/lever7.wav",
	done = "buttons/button9.wav"
}

function ENT:CanUseFabricator(client)
	if (!IsValid(client) or !client:IsPlayer() or !client:Alive() or client:IsAFK()) then
		return false, "fabricatorUnavailable"
	end

	local character = client:GetCharacter()
	local crew = character and character:HasCrew(true)
	local owner = self:GetOwnerCrew()

	if (owner == "") then return false, "mobUnassigned" end
	if (!crew or crew:GetID() != owner or !crew:GetMember(character:GetID())) then
		return false, "mobAccessDenied"
	end

	if (!crew:MemberHasPermission(character:GetID(), "useResources")) then
		return false, "crewNoPermission"
	end

	if (!self:IsConstructed() or self:GetDemolitionProgress() > 0 or IsValid(self:GetBuilderWorker())) then
		return false, "fabricatorUnavailable"
	end
	if (client:GetPos():DistToSqr(self:GetPos()) > self.useRange * self.useRange) then
		return false, "crewBuilderTooFar"
	end

	return true, nil, crew, character
end

function ENT:OwnsFabricatorSession(session)
	if (session.detached or self.ixFabricator != session) then return false end
	local client = session.client
	local allowed, _, crew, character = self:CanUseFabricator(client)

	return allowed and self:GetUser() == client
		and client:Get3D2DInteraction() == self and rawequal(session.crew, crew)
		and rawequal(session.character, character) and session.characterID == character:GetID()
end

local function IsSlot(slot)
	return isnumber(slot) and slot >= 1 and slot <= ix.crew.FABRICATOR_SLOTS and slot == math.floor(slot)
end

function ENT:ResetFabricatorMat(session)
	session.staged, session.slots = {}, {}
	for slot = 1, ix.crew.FABRICATOR_SLOTS do
		session.slots[slot] = {}
	end
end

function ENT:PublishFabricator(session, phase, changedSlot)
	ix.crew.fabricatorRevision = (ix.crew.fabricatorRevision or 0) + 1
	session.phase = phase
	session.revision = ix.crew.fabricatorRevision
	local now = CurTime()

	local staged = {}
	for key, amount in pairs(session.staged) do
		staged[ session.wireKeys[key] ] = amount
	end

	local slots, slotCounts = {}, {}
	for slot, stack in ipairs(session.slots) do
		local visible = {}
		local count = 0
		for _, layer in ipairs(stack) do
			count = count + layer.count
		end

		for index = math.max(1, #stack - ix.crew.FABRICATOR_VISIBLE_LAYERS + 1), #stack do
			local layer = stack[index]
			visible[#visible + 1] = {
				key = session.wireKeys[layer.key],
				amount = layer.unit * layer.count,
				count = layer.count
			}
		end

		slots[slot] = visible
		slotCounts[slot] = count
	end

	local snapshot = {
		revision = session.revision,
		phase = phase,
		recipe = session.recipe and session.recipe.id or nil,
		seal = session.recipeSeal,
		staged = staged,
		slots = slots,
		slotCounts = slotCounts,
		changedSlot = changedSlot,
		at = now,
		ends = phase == "run" and session.deadline or nil,
		result = phase == "done" and session.result or nil
	}

	self:SetFabricatorRevision(session.revision)
	self:SetNetVar("CrewFabricator", snapshot)

	local soundPath = PHASE_SOUNDS[phase] or (changedSlot and SOUND.place)
	if (soundPath) then
		self:EmitSound(soundPath, SOUND.level, SOUND.pitch, SOUND.volume)
	end
end

function ENT:SelectFabricatorRecipe(session, recipe)
	if (recipe and !ix.crew:ValidateRecipe(recipe)) then
		recipe = nil
	end

	session.recipeSeal = recipe and recipe:GetFabricatorSeal()
	session.recipe = session.recipeSeal and recipe or nil
	session.parts = ix.crew:GetFabricatorParts(session.recipe and session.recipe.cost)
	self:ResetFabricatorMat(session)
	session.wireKeys, session.partsByKey = {}, {}

	for _, part in ipairs(session.parts) do
		session.wireKeys[part.key] = ix.crew.GetFabricatorWireKey(part.key)
		session.partsByKey[part.key] = part
	end

	self:PublishFabricator(session, "stage")
end

function ENT:IsFabricatorRecipeCurrent(session)
	local recipe = session.recipe

	return recipe and recipe.enabled and rawequal(ix.crew:GetRecipe(recipe.id), recipe)
		and ix.crew:ValidateRecipe(recipe)
		and recipe:GetFabricatorSeal() == session.recipeSeal
end

function ENT:Use(client)
	if (!self.SetFabricatorRevision or !self.GetUser or IsValid(self:GetUser())
		or (IsValid(client) and client:IsPlayer() and IsValid(client:Get3D2DInteraction()))) then return end
	local allowed, reason, crew, character = self:CanUseFabricator(client)
	if (!allowed) then
		if (IsValid(client) and client:IsPlayer()) then client:NotifyLocalized(reason) end
		return
	end

	local previous = self.ixFabricator
	if (previous and previous.phase == "commit") then
		client:NotifyLocalized("fabricatorConfirming")
		return
	end

	scripted_ents.GetStored("ix_crew_structure").t.Use(self, client)
	if (self:GetUser() != client or client:Get3D2DInteraction() != self) then return end

	local session = {client = client, crew = crew, character = character, characterID = character:GetID()}
	self.ixFabricator = session
	self:SelectFabricatorRecipe(session)
end

local function PushPortion(stack, key, amount)
	local top = stack[#stack]
	if (top and top.key == key and top.unit == amount) then
		top.count = top.count + 1
		return
	end

	stack[#stack + 1] = {key = key, unit = amount, count = 1}
end

function ENT:AddFabricatorPart(session, part, slot, step)
	local key = part.key
	local before = session.staged[key] or 0
	if (before >= part.amount) then return end

	local depot = session.crew:GetDepot()
	if (!depot or !depot.ready) then
		session.client:NotifyLocalized("depotSyncing")
		return
	end

	local stock = part.id and ix.crew:GetDepotItemCountByID(depot, part.id) or (depot[part.kind] or 0)
	local after = math.min(stock, part.amount, before + step)
	if (after <= before) then
		session.client:NotifyLocalized("fabricatorMissingStock")
		return
	end

	PushPortion(session.slots[slot], key, after - before)
	session.staged[key] = after
	self:PublishFabricator(session, "stage", slot)
end

function ENT:ChangeFabricatorPart(session, action, key, slot, target)
	local part = session.partsByKey[key]
	if (!part or !IsSlot(slot)) then return end
	if (action == "move" and (!IsSlot(target) or target == slot)) then return end

	local step = ix.crew.GetFabricatorPortion(part)
	if (action == "add") then
		self:AddFabricatorPart(session, part, slot, step)
		return
	end

	local stack = session.slots[slot]
	local top = stack[#stack]
	if (!top or top.key != key) then return end

	local amount = top.unit
	top.count = top.count - 1
	if (top.count == 0) then stack[#stack] = nil end

	if (action == "move") then
		PushPortion(session.slots[target], key, amount)
		self:PublishFabricator(session, "stage", target)
		return
	end

	local remaining = 0
	for _, pile in ipairs(session.slots) do
		for _, layer in ipairs(pile) do
			if (layer.key == key) then
				remaining = remaining + layer.unit * layer.count
			end
		end
	end

	session.staged[key] = remaining > 0 and remaining or nil
	self:PublishFabricator(session, "stage")
end

function ENT:StartFabricator(session)
	if (!ix.crew.IsFabricatorMatReady(session.parts, session.staged)) then return end

	local can, reason = session.crew:CheckRecipeExecution(session.characterID, session.recipe.id, session.recipeSeal)
	if (!can) then
		session.client:NotifyLocalized(reason)
		return
	end

	session.deadline = CurTime() + math.max(MIN_RUN_DURATION, session.recipe.craftTime)
	self:PublishFabricator(session, "run")
end

function ENT:FinishFabricator(session, success, reason)
	if (!IsValid(self) or self.ixFabricator != session or session.phase != "commit") then return end

	self:ResetFabricatorMat(session)
	session.deadline = CurTime() + RESULT_DURATION
	self:PublishFabricator(session, success and "done" or (reason == "fabricatorUnconfirmed" and "unknown" or "error"))

	local client = session.client
	local character = IsValid(client) and client:GetCharacter()
	if (rawequal(character, session.character) and character:GetID() == session.characterID
		and rawequal(character:HasCrew(true), session.crew) and session.crew:GetMember(session.characterID)
		and session.crew:MemberHasPermission(session.characterID, "useResources")) then
		client:NotifyLocalized(success and "recipeCrafted" or reason or "recipeFailed")
	end
end

function ENT:CommitFabricator(session)
	local outputs = ix.crew:GetFabricatorParts(session.recipe.output)
	session.result = {name = session.recipe.name, parts = {}, total = #outputs}
	for index = 1, math.min(RESULT_PARTS, #outputs) do
		session.result.parts[index] = outputs[index]
	end

	session.deadline = CurTime() + ACK_TIMEOUT
	self:PublishFabricator(session, "commit")

	local function Complete(success, why)
		self:FinishFabricator(session, success, why)
	end

	local accepted, reason = ix.crew:CraftRecipe(
		session.crew,
		session.characterID,
		session.recipe.id,
		Complete,
		session.recipeSeal
	)

	if (!accepted) then self:FinishFabricator(session, false, reason) end
end

function ENT:ReleaseFabricatorOperator(session)
	if (session.detached) then return end
	session.detached = true
	local client = session.client

	if (IsValid(client) and client:Get3D2DInteraction() == self) then
		client:Set3D2DInteraction(nil)
	end

	local user = self:GetUser()
	if (user == client or !IsValid(user)) then
		self:SetUser(nil)
		timer.Remove("ix3D2DUse"..self:EntIndex())
	end
end

function ENT:UpdateFabricator(session)
	local owns = self:OwnsFabricatorSession(session)
	if (!owns) then
		self:ReleaseFabricatorOperator(session)
	end

	local phase = session.phase
	if (phase == "commit") then
		if (CurTime() >= session.deadline) then
			self:FinishFabricator(session, false, "fabricatorUnconfirmed")
		end
		return
	end

	if (phase == "done" or phase == "error" or phase == "unknown") then
		if (CurTime() < session.deadline) then return end
		if (owns) then
			self:PublishFabricator(session, "stage")
		end
	end

	if (!owns) then
		self.ixFabricator = nil
		self:ResetFabricatorMat(session)
		session.recipe, session.recipeSeal = nil, nil
		self:PublishFabricator(session, "idle")
		return
	end

	if (!session.recipe) then return end
	if (!self:IsFabricatorRecipeCurrent(session)) then
		local current = ix.crew:GetRecipe(session.recipe.id)
		self:SelectFabricatorRecipe(session, current and current.enabled and current or nil)
		return
	end

	if (phase == "run" and CurTime() >= session.deadline) then
		self:CommitFabricator(session)
	end
end

function ENT:Think()
	local session = self.ixFabricator
	if (session) then self:UpdateFabricator(session) end

	self:NextThink(CurTime() + TICK_INTERVAL)
	return true
end

function ENT:HandleFabricatorAction(client, revision, action, key, slot, target)
	local session = self.ixFabricator
	if (!session or session.client != client or session.phase != "stage" or revision != session.revision
		or !self:OwnsFabricatorSession(session)) then return end

	if (action == "select") then
		local recipe = ix.crew:GetRecipe(key)
		if (recipe and recipe.enabled and !rawequal(recipe, session.recipe)) then
			self:SelectFabricatorRecipe(session, recipe)
		end
		return
	end

	if (!self:IsFabricatorRecipeCurrent(session)) then return end

	if (action == "clear" and next(session.staged)) then
		self:ResetFabricatorMat(session)
		self:PublishFabricator(session, "stage")
	elseif (action == "add" or action == "remove" or action == "move") then
		self:ChangeFabricatorPart(session, action, key, slot, target)
	elseif (action == "combine") then
		self:StartFabricator(session)
	end
end

netstream.Hook("ixCrewFabricatorAction", function(client, entity, revision, action, key, slot, target)
	if (!IsValid(client) or !client:IsPlayer() or (client.ixNextFabricatorAction or 0) > CurTime()) then return end
	client.ixNextFabricatorAction = CurTime() + REQUEST_INTERVAL

	if (!IsValid(entity) or entity:GetClass() != "ix_crafting_station"
		or !isnumber(revision) or !isstring(action) or !ACTIONS[action]) then return end
	if (key != nil and (!isstring(key) or #key > MAX_KEY_LENGTH)) then return end

	entity:HandleFabricatorAction(client, revision, action, key, slot, target)
end)

netstream.Hook("ixCrewFabricatorSnapshot", function(client, entity)
	if (!IsValid(client) or !client:IsPlayer() or (client.ixNextFabricatorSnapshot or 0) > CurTime()) then return end
	client.ixNextFabricatorSnapshot = CurTime() + SNAPSHOT_INTERVAL

	if (!IsValid(entity) or entity:GetClass() != "ix_crafting_station"
		or client:GetPos():DistToSqr(entity:GetPos()) > SPECTATOR_RANGE * SPECTATOR_RANGE) then return end

	entity:SendNetVar("CrewFabricator", client)
end)
