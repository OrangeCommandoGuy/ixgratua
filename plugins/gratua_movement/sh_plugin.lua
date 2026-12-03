local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Movement"
PLUGIN.author = "Naast / apathyisdeath"
PLUGIN.description = "Does stuff."

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.movement.LoadFrom(PLUGIN.folder.."/movement")

ix.movement.RefreshAllVars()

ix.config.Add(
	"staminaEnabled",
	true,
	"Master switch for the movement stamina system. Off means every stamina gate passes.",
	nil,
	{category = "Movement"}
)

ix.config.Add(
	ix.stamina.CONFIG_MAX,
	100,
	"Maximum stamina, before per-character scaling.",
	nil,
	{
		data = {min = 10, max = 500},
		category = "Movement"
	}
)

ix.config.Add(
	ix.stamina.CONFIG_REGEN,
	18,
	"Stamina regained per SECOND. Helix's number was per quarter-second tick, so it read as 1.75.",
	nil,
	{
		data = {min = 0, max = 200, decimals = 1},
		category = "Movement"
	}
)

ix.config.Add(
	ix.stamina.CONFIG_DELAY,
	0.35,
	"Seconds after a spend or a drain before regeneration resumes.",
	nil,
	{
		data = {min = 0, max = 5, decimals = 2},
		category = "Movement"
	}
)

ix.config.Add(
	ix.stamina.CONFIG_CROUCH,
	1.5,
	"Multiplier on regeneration while crouching.",
	nil,
	{
		data = {min = 1, max = 5, decimals = 2},
		category = "Movement"
	}
)

ix.config.Add(
	ix.stamina.CONFIG_RECOVER,
	0.35,
	"Fraction of maximum stamina needed to clear exhaustion once it has latched.",
	nil,
	{
		data = {min = 0.05, max = 1, decimals = 2},
		category = "Movement"
	}
)

ix.config.Add(ix.movement.UNLOCK_ALL, false,
	"DEBUG: give every player every movement technique, ignoring class and trait unlocks.",
	function(oldValue, newValue)
		for _, client in ipairs(player.GetAll()) do
			local character = client.GetCharacter and client:GetCharacter()

			if (character) then
				ix.movement.ResetUnlocks(character)
			end
		end
	end, {category = "Movement"})
ix.util.Include("cl_movementcamera.lua")
ix.util.Include("cl_jumppack.lua")
ix.util.Include("cl_grapple.lua")
ix.util.Include("cl_hooks.lua")

if (CLIENT) then
	concommand.Add("ix_movement_varcheck", function()
		local client = LocalPlayer()
		if (!IsValid(client)) then return end

		MsgN(
			"[ixMovement] declared vars: "..ix.movement.VarCount()
				.."  registered on you: "..tostring(client.ixMoveVars)
		)

		local missing = 0

		for _, movement in ipairs(ix.movement.ordered) do
			local vars = movement.predictedVars

			if (vars) then
				for _, var in ipairs(vars) do
					local name = "ixMove_"..movement.id.."_"..var.name

					if (!client["Get"..name]) then
						missing = missing + 1
						MsgN("  MISSING accessor: "..name.." (PSet on it is a silent no-op)")
					end
				end
			end
		end

		if (missing == 0) then
			MsgN("  all accessors present")
		end
	end)
end

local jumpSounds = {
	"gratua/bank/warframe/character/GenericJumpA.wav",
	"gratua/bank/warframe/character/GenericJumpB.wav",
	"gratua/bank/warframe/character/GenericJumpC.wav"
}

function PLUGIN:OnPlayerJump(client, speed)
	if (SERVER) then
		client:EmitSound(table.Random(jumpSounds), 60, math.random(90, 110), 0.25)
	end
end

function PLUGIN:PlayerCanUseDoubleJump(client)
	if (client:GetMoveType() == MOVETYPE_NOCLIP) then
		return false
	end

	local jumppack = ix.movement.Get("jumppack")

	if (jumppack and jumppack:IsPackEquipped(client)) then
		return false
	end
end

function PLUGIN:PlayerFootstep(client)
	if (ix.movement.State(client, "slide", "Sliding", false) or ix.movement.IsRestricted(client)) then
		return true
	end
end

PLUGIN.PlayerFootstepSuppress = PLUGIN.PlayerFootstep

function PLUGIN:PlayerSwitchWeapon(client)
	if (ix.movement.AreActionsRestricted(client)) then
		return true
	end
end

function PLUGIN:EntityEmitSound(soundData)
	if (!soundData.Entity:IsPlayer()) then
		return
	end

	if (soundData.SoundName:find("footstep")
		and (ix.movement.State(soundData.Entity, "slide", "Sliding", false)
			or ix.movement.IsRestricted(soundData.Entity))) then
		return false
	end
end

function PLUGIN:OnEntityCreated(ent)
	if (ent:IsPlayer()) then
		ix.movement.RefreshVars(ent)
	end
end

local function HasEquippedPack(client)
	local character = client.GetCharacter and client:GetCharacter()

	if (!character) then
		return false
	end

	local inventory = character.GetInventory and character:GetInventory()
	local items = client.GetItems and client:GetItems() or inventory and inventory:GetItems()

	for _, item in pairs(items or {}) do
		if (item.isJumpPack and item:GetData("equip")) then
			return true
		end
	end

	return false
end

function PLUGIN:PrePlayerLoadedCharacter(client)
	local jumppack = ix.movement.Get("jumppack")

	if (jumppack) then
		jumppack:SetPackEquipped(client, false)
	end
end

function PLUGIN:PlayerLoadedCharacter(client, character)
	local jumppack = ix.movement.Get("jumppack")

	if (jumppack) then
		jumppack:SetPackEquipped(client, HasEquippedPack(client))
	end

	local stamina = ix.movement.Get("stamina")

	if (stamina and character) then
		stamina:SetStamina(client, character:GetData("stamina", ix.stamina.GetMax(client)))
	end
end

function PLUGIN:CharacterPreSave(character)
	local client = character:GetPlayer()

	if (IsValid(client)) then
		character:SetData("stamina", math.Round(ix.stamina.Get(client), 2))
	end
end

local HELIX_STAMINA = {"stamina", "stamina_enhanced"}

if (ix.plugin and ix.plugin.SetUnloaded) then
	for _, id in ipairs(HELIX_STAMINA) do
		ix.plugin.SetUnloaded(id, true)
	end
end

local function DisplaceHelixStamina(client)
	if (!SERVER or !IsValid(client)) then return end

	timer.Remove("ixStam"..client:SteamID())
	client:SetNetVar("brth", nil)
end

hook.Add("PostPlayerLoadout", "ix.gratuaMovement.stamina", DisplaceHelixStamina)

hook.Add("InitPostEntity", "ix.gratuaMovement.stamina", function()
	for _, id in ipairs(HELIX_STAMINA) do
		local plugin = ix.plugin.list[id]

		if (plugin) then
			plugin.PostPlayerLoadout = nil
			plugin.PlayerLoadedCharacter = nil
			plugin.CharacterPreSave = nil
			plugin.Think = nil
			plugin.OnLocalVarSet = nil
		end
	end

	for _, client in ipairs(player.GetAll()) do
		DisplaceHelixStamina(client)
	end
end)
