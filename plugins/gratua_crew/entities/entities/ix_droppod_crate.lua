AddCSLuaFile()

ENT.Type = "anim"

ENT.PrintName = "Дроп-под"
ENT.Author = "Naast"
ENT.Category = "[Gra'tua Cuun] Supplies"

ENT.Spawnable		= true
ENT.AdminOnly		= true
ENT.AutomaticFrameAdvance = true

function ENT:Initialize()
	self:SetModel("models/rim/h2_odst_pod_01.mdl")
	self:PhysicsInit(SOLID_VPHYSICS)
	self:SetSolid(SOLID_VPHYSICS)

	local physObj = self:GetPhysicsObject()
	if (IsValid(physObj)) then
		physObj:EnableMotion(false)
		physObj:Sleep()
	end

	self.goalPos = self.goalPos or self:GetPos() + Vector(0, 0, 1)

	self:SetBodygroup(1, 1)

	self:SetPos(self.goalPos + Vector(0, 0, 6000))
	self.startPos = self:GetPos()
	self.startTime = CurTime()
	self.dropTime = 2
	self.bArrived = false

	self:EmitSound("lvs/vehicles/generic_starfighter/crash.wav", 140, 100, 1, CHAN_AUTO)
	self:EmitSound("lvs/vehicles/laat/flyby4.wav", 140, 100, 1, CHAN_AUTO)

	local effectdata = EffectData()
	effectdata:SetEntity(self)
	effectdata:SetStart(Vector(0, 0, 78))
	effectdata:SetMagnitude(self.dropTime + 0.2)
	effectdata:SetScale(0.25)
	util.Effect("lvs_firetrail", effectdata)

	if (SERVER) then
		self:SetUseType(SIMPLE_USE)

		ix.inventory.New(0, "droppod", function(inventory)
			if (!IsValid(self)) then
				self:DiscardInventory(inventory)

				return
			end

			if (inventory) then
				inventory.vars.isBag = true

				self:SetNetVar("ID", inventory:GetID())
				self:CompleteDepotDelivery(inventory)
			end
		end)
	end
end

function ENT:SetDepotDelivery(depot, client, character, crew, cart)
	self.ixDepotDelivery = {
		depot = depot,
		client = client,
		character = character,
		crew = crew,
		cart = table.Copy(cart)
	}
end

function ENT:CompleteDepotDelivery(inventory)
	local delivery = self.ixDepotDelivery
	self.ixDepotDelivery = nil
	if (!delivery) then return end

	local count, reason = delivery.depot:DeliverToInventory(
		inventory,
		delivery.client,
		delivery.character,
		delivery.crew,
		delivery.cart,
		self
	)

	if (!IsValid(delivery.client) or !rawequal(delivery.client:GetCharacter(), delivery.character)) then return end

	if (count > 0) then
		netstream.Start(delivery.client, "ixCrewEmptyCart")
		delivery.client:NotifyLocalized("depotWithdrawn", count)
	else
		delivery.client:NotifyLocalized(reason or "depotTransferFailed")
	end
end

function ENT:DiscardInventory(inventory)
	if (!inventory) then return end

	local id = inventory:GetID()

	for itemID in pairs(inventory:GetItems()) do
		ix.item.instances[itemID] = nil
	end

	ix.item.inventories[id] = nil
	local query = mysql:Delete("ix_items")
	query:Where("inventory_id", id)
	query:Execute()

	query = mysql:Delete("ix_inventories")
	query:Where("inventory_id", id)
	query:Execute()
end

function ENT:OnRemove()
	if (SERVER) then
		local index = self:GetNetVar("ID")
		if (!self.ixIsSafe and index) then
			local inventory = index != 0 and ix.item.inventories[index]
			if (inventory) then
				self:DiscardInventory(inventory)

				hook.Run("ContainerRemoved", self, inventory)

				self:StopSound("lvs/vehicles/generic_starfighter/crash.wav")
				self:StopSound("lvs/vehicles/laat/flyby4.wav")
			end
		end
	end
end

function ENT:OnArrive()
	if (SERVER) then
		self:EmitSound("lvs/physics/impact_hard"..math.random(1, 3)..".wav")
	end

	local effectdata = EffectData()
	effectdata:SetOrigin(self:GetPos())
	util.Effect("lvs_explosion_small", effectdata)

	self:StopSound("lvs/vehicles/generic_starfighter/crash.wav")
	self:StopSound("lvs/vehicles/laat/flyby4.wav")
	ParticleEffect("gael_dirt_land", self:GetPos() + Vector(0, 0, 10), Angle(0, 0, 0))
end

function ENT:Think()
	if (!self.bArrived) then
		local progress = (CurTime() - self.startTime) / self.dropTime
		local pos = LerpVector(progress, self.startPos, self.goalPos)

		if (SERVER) then
			self:SetPos(pos)
		end

		if (progress >= 1) then
			self.bArrived = true
			self:OnArrive()
		end

		if (CLIENT) then
			self:SetNextClientThink(CurTime() + self.dropTime + 0.1)
		else
			self:NextThink(CurTime())
		end

		return true
	end
end

function ENT:GetInventory()
	return ix.item.inventories[self:GetNetVar("ID")]
end

function ENT:Use(a)
	if (!self:GetInventory()) then return end

	if (!self.opened) then
		self:SetBodygroup(2, 1)
		self:EmitSound("lvs/explosions/close"..math.random(1, 4)..".wav")

		local podDoorPos = self:GetPhysicsObject():LocalToWorldVector(Vector(-50, 0, 35))

		self.dropDoor = ents.Create("prop_physics")
		self.dropDoor:SetModel("models/rim/h2_odst_pod_01_door.mdl")
		self.dropDoor:SetPos(self:GetPos() + podDoorPos)
		self.dropDoor:SetAngles(self:GetAngles())
		self.dropDoor:Spawn()
		self.dropDoor:Activate()

		local physicsObject = self.dropDoor:GetPhysicsObject()
		if (IsValid(physicsObject)) then
			physicsObject:Wake()
			local veloctityDoor = physicsObject:LocalToWorldVector(Vector(2000, 0, 160))
			physicsObject:SetVelocity(veloctityDoor)
		end

		self.opened = true

		return
	end

	local inventory = self:GetInventory()

	ix.storage.Open(a, inventory, {
		name = "Droppod",
		entity = self,
		searchTime = 1
	})
end

if (CLIENT) then
	ENT.PopulateEntityInfo = true

	function ENT:OnPopulateEntityInfo(container)
		local name = container:AddRow("name")
		name:SetImportant()
		name:SetText(self.PrintName)
		name:SizeToContents()

		local description = container:AddRow("description")
		description:SetText(L("crewUsePromptDroppod"))
		description:SizeToContents()
	end
end
