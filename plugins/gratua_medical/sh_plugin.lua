local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Medical"
PLUGIN.author = "Gr4Ss / apathyisdeath"
PLUGIN.description = "Heal-over-time medical treatment, an animated last stand, and bleedout before death."

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)

ix.util.Include("sv_healing.lua")
ix.util.Include("sv_down.lua")
ix.util.Include("sv_vitals.lua")
ix.util.Include("sv_hooks.lua")
ix.util.Include("cl_hooks.lua")
ix.util.Include("cl_down.lua")
ix.util.Include("cl_vitals.lua")

if (CLIENT) then
	ix.option.Add("medFXScale", ix.type.number, 100, {
		category = "medicalfx",
		min = 0,
		max = 100,
		decimals = 0
	})

	ix.option.Add("medFXBlur", ix.type.bool, true, {
		category = "medicalfx"
	})
end

ix.config.Add(
	"HealthRegenTime",
	6,
	"How many hours it takes for someone to passively regain full health.",
	nil,
	{
		data = {min = 0, max = 24},
		category = "Medical"
	}
)

ix.config.Add(
	"HealingRegenRate",
	5,
	"How much health healing items will restore per minute.",
	nil,
	{
		data = {min = 1, max = 100},
		category = "Medical"
	}
)

ix.config.Add(
	"HealingRegenBoostFactor",
	2,
	"How much faster someone heals when using healing boosters (e.g. disinfectant).",
	nil,
	{
		data = {min = 0, max = 100, decimals = 1},
		category = "Medical"
	}
)

ix.config.Add(
	"HealingPainkillerRate",
	30,
	"How much health per minute painkillers temporarily restore.",
	nil,
	{
		data = {min = 1, max = 100},
		category = "Medical"
	}
)

ix.config.Add(
	"HealingPainkillerDuration",
	15,
	"How long painkillers will last in minutes.",
	nil,
	{
		data = {min = 1, max = 100},
		category = "Medical"
	}
)

ix.config.Add(
	"HealingPainkillerDecayRate",
	10,
	"How fast painkillers decay after their duration ran out in HP per minute.",
	nil,
	{
		data = {min = 1, max = 100},
		category = "Medical"
	}
)

ix.config.Add(
	"BleedoutTime",
	10,
	"How many minutes it takes for someone to bleedout and die.",
	nil,
	{
		data = {min = 1, max = 100},
		category = "Medical"
	}
)

ix.config.Add(
	"WakeupTreshold",
	33,
	"How much health someone needs to wake up after being knocked unconscious into bleedout.",
	nil,
	{
		data = {min = 1, max = 100},
		category = "Medical"
	}
)

ix.config.Add(
	"bleedoutGodmode",
	false,
	"Block all damage against players who are ragdolled due to bleedout. Protection stops once they are no longer ragdolled, or their bleedout is stopped.",
	nil,
	{
		category = "Medical"
	}
)

ix.config.Add(
	"DownEnabled",
	true,
	"Drop players into an animated last stand before bleedout instead of sending them straight to it.",
	nil,
	{
		category = "Last Stand"
	}
)

ix.config.Add(
	"DownTime",
	45,
	"How many seconds a downed player can hold their last stand before falling through to bleedout.",
	nil,
	{
		data = {min = 5, max = 600},
		category = "Last Stand"
	}
)

ix.config.Add(
	"DownGibFraction",
	75,
	"A single hit dealing at least this percentage of max health skips the last stand and kills outright.",
	nil,
	{
		data = {min = 1, max = 1000},
		category = "Last Stand"
	}
)

ix.config.Add(
	"DownCrawlSpeed",
	28,
	"How fast a downed player crawls, in units per second.",
	nil,
	{
		data = {min = 1, max = 200},
		category = "Last Stand"
	}
)

ix.config.Add(
	"DownReviveTime",
	6,
	"How many seconds it takes to revive a downed player.",
	nil,
	{
		data = {min = 1, max = 60},
		category = "Last Stand"
	}
)

ix.config.Add(
	"DownReviveRange",
	96,
	"How close you must stay to keep reviving a downed player.",
	nil,
	{
		data = {min = 16, max = 512},
		category = "Last Stand"
	}
)

ix.config.Add(
	"DownReviveHealth",
	25,
	"How much health a revived player gets back.",
	nil,
	{
		data = {min = 1, max = 100},
		category = "Last Stand"
	}
)

ix.config.Add(
	"DownSelfReviveTime",
	4,
	"How many seconds a self-revive takes. Self-reviving also consumes a medical item.",
	nil,
	{
		data = {min = 1, max = 60},
		category = "Last Stand"
	}
)

ix.config.Add(
	"DownAllowWeapons",
	false,
	"Let downed players keep and fire their weapon while crawling. Off holsters it for the duration.",
	nil,
	{
		category = "Last Stand"
	}
)

ix.char.RegisterVar("bleedout", {
	bNoDisplay = true,
	default = ix.medical.NO_BLEEDOUT
})

ix.char.RegisterVar("downed", {
	bNoDisplay = true,
	default = ix.medical.DOWN_NONE
})

ix.char.RegisterVar("healing", {
	default = {},
	field = "healing",
	fieldType = ix.type.text,
	bNoDisplay = true,
	OnSet = PLUGIN.OnSetHealing,
	OnGet = function(character, healType)
		local healing = character.vars.healing

		if (healType) then
			return (healing and healing[healType] != nil and healing[healType]) or 0
		end

		return healing
	end
})

ix.command.Add("CharGetHealing", {
	description = "@cmdCharGetHealing",
	adminOnly = true,
	arguments = {ix.type.character},
	OnRun = function(self, client, target)
		local healing = target:GetHealing()

		if (!ix.medical.IsHealingActive(healing)) then
			return client:NotifyLocalized("healingListEmpty", target:GetName())
		end

		client:NotifyLocalized("healingList",
			target:GetName(),
			target:GetPlayer():Health(),
			healing.bandage,
			healing.disinfectant,
			healing.painkillers,
			healing.painkillersDuration,
			healing.fakeHealth,
			healing.healingAmount
		)
	end
})

ix.command.Add("CharStopBleedout", {
	description = "@cmdCharStopBleedout",
	adminOnly = true,
	arguments = {ix.type.character},
	OnRun = function(self, client, target)
		if (target:GetBleedout() <= 0) then
			return client:NotifyLocalized("bleedoutNotActive", target:GetName())
		end

		ix.medical.StopBleedout(target:GetPlayer())

		client:NotifyLocalized("bleedoutStopped", target:GetName())
	end
})

ix.command.Add("CharDown", {
	description = "@cmdCharDown",
	adminOnly = true,
	arguments = {ix.type.character},
	OnRun = function(self, client, target)
		ix.medical.EnterDown(target:GetPlayer())

		client:NotifyLocalized("downForced", target:GetName())
	end
})

ix.command.Add("CharRevive", {
	description = "@cmdCharRevive",
	adminOnly = true,
	arguments = {ix.type.character},
	OnRun = function(self, client, target)
		local targetClient = target:GetPlayer()

		if (target:GetDowned() <= ix.medical.DOWN_NONE and target:GetBleedout() <= 0) then
			return client:NotifyLocalized("downNotActive", target:GetName())
		end

		ix.medical.Revive(targetClient)

		client:NotifyLocalized("downRevivedAdmin", target:GetName())
	end
})
