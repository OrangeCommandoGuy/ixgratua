local PLUGIN = PLUGIN

PLUGIN.name = "Equipment"
PLUGIN.author = "Naast"
PLUGIN.description = "Worn equipment — deflector shields and the repulsor pack."

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.Include("sv_hooks.lua")
ix.util.Include("cl_hooks.lua")

ix.config.Add(
	ix.shield.CONFIG_MAX,
	100,
	"Maximum deflector shield, before per-character scaling. Zero disables shields.",
	nil,
	{
		data = {min = 0, max = 1000},
		category = "Equipment"
	}
)

ix.config.Add(
	ix.shield.CONFIG_REGEN,
	12,
	"Shield regained per SECOND once regeneration resumes.",
	nil,
	{
		data = {min = 0, max = 200, decimals = 1},
		category = "Equipment"
	}
)

ix.config.Add(
	ix.shield.CONFIG_DELAY,
	5,
	"Seconds after taking a hit before the shield starts regenerating.",
	nil,
	{
		data = {min = 0, max = 30, decimals = 1},
		category = "Equipment"
	}
)

ix.command.Add("ShieldSet", {
	description = "Set a player's current deflector shield.",
	adminOnly = true,
	arguments = {ix.type.player, ix.type.number},
	OnRun = function(self, client, target, amount)
		target:SetShield(amount)

		return "@shieldSet", target:GetName(), math.Round(target:GetShield())
	end
})

ix.command.Add("ShieldSetMax", {
	description = "Set a player's maximum deflector shield. A negative value restores the configured ceiling.",
	adminOnly = true,
	arguments = {ix.type.player, ix.type.number},
	OnRun = function(self, client, target, amount)
		target:SetMaxShield(amount >= 0 and amount or nil)
		target:RestoreShield(true)

		return "@shieldSetMax", target:GetName(), math.Round(target:GetMaxShield())
	end
})

ix.command.Add("ShieldFX", {
	description = "Play a shield effect on yourself: impact, break, recharged or charge.",
	adminOnly = true,
	arguments = {ix.type.string},
	OnRun = function(self, client, which)
		which = string.lower(which)

		if (which == "impact") then
			ix.shield.EmitImpact(client, client:WorldSpaceCenter() + client:GetForward() * 14)
		elseif (which == "break") then
			ix.shield.EmitCycle(client, true)
		elseif (which == "recharged") then
			ix.shield.EmitCycle(client, false)
		elseif (which == "charge") then
			ix.shield.SetCharging(client, false)
			ix.shield.SetCharging(client, true)

			timer.Simple(8, function()
				if (IsValid(client)) then
					ix.shield.SetCharging(client, false)
				end
			end)
		else
			return "@shieldFXUnknown"
		end
	end
})

ix.command.Add("ShieldGrant", {
	description = "Grant the entity you are looking at a deflector shield. Zero removes it.",
	adminOnly = true,
	arguments = {ix.type.number},
	OnRun = function(self, client, amount)
		local target = client:GetEyeTrace().Entity

		if (!IsValid(target)) then
			return "@shieldNoTarget"
		end

		target:SetMaxShield(amount)
		target:RestoreShield(true)

		return "@shieldSetMax", target:GetClass(), math.Round(target:GetMaxShield())
	end
})
