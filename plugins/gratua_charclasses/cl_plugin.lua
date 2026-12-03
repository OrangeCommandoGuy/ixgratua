local PLUGIN = PLUGIN

local function ForEachPerformingAbility(callback)
	local client = LocalPlayer()
	if (!IsValid(client)) then return end

	local character = client:GetCharacter()
	if (!character) then return end

	local abilities = ix.charclass.GetAbilityTable(character:GetCharClass())
	if (!abilities) then return end

	for _, ability in pairs(abilities) do
		if (ability:IsBeingPerformedBy(client)) then
			callback(ability)
		end
	end
end

local function PaintAbility(ability)
	ability:CustomHUDPaint()
end

local function RenderAbility(ability)
	ability:CustomRenderScreenspaceEffects()
end

function PLUGIN:HUDPaint()
	ForEachPerformingAbility(PaintAbility)
end

function PLUGIN:RenderScreenspaceEffects()
	ForEachPerformingAbility(RenderAbility)
end

local function TryAcknowledgeSlot(slot)
	local client = LocalPlayer()
	if (!IsValid(client)) then return end

	local character = client:GetCharacter()
	if (!character) then return end

	local slots = character:GetAbilitySlots()
	local abilityID = slots and slots[slot]
	if (!abilityID) then return end

	local ability = ix.charclass.GetAbility(character:GetCharClass(), abilityID)
	if (!ability) then return end

	if (!ability:IsOnCooldownFor(client) and !ability:IsBeingPerformedBy(client)) then
		client:EmitSound("everfall/republiccommando/int_gen_proxminechirp_01.wav", 60, 110, 0.3)
	end

	return abilityID
end

function PLUGIN:PlayerButtonDown(client, button)
	if (!IsFirstTimePredicted()) then return end
	if (ix.gratua.IsInputBlocked()) then return end

	local slot = self.slotBinds[button]
	if (!slot) then return end
	if (!ix.option.Get("abilityDefaultBinds", true)) then return end

	TryAcknowledgeSlot(slot)
end

concommand.Add("ix_ability", function(client, command, arguments)
	local slot = arguments[1]
	if (!slot or !table.HasValue(ix.charclass.slots, slot)) then return end

	local abilityID = TryAcknowledgeSlot(slot)
	if (!abilityID) then return end

	netstream.Start("ixPerformAbility", abilityID)
end)
