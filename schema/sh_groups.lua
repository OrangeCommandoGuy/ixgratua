local PLUGIN = PLUGIN
local ix = ix

function Schema:RegisterGroups(plugin)
	if (!ix.xenforo) then return end

	if (SERVER) then
		ix.xenforo:RegisterRestrictedWhitelist(FACTION_SERVERADMIN)
		ix.xenforo:RegisterRestrictedWhitelist(FACTION_EVENT)
	end

	CAMI.RegisterUsergroup({Name = "mentor_active", Inherits = "admin"}, "helix")

	local donationFlags = "pet"
	plugin:RegisterForumGroup("Premium 1", "17", {
		camiGroup = "premium1",
		flags = donationFlags,
		premiumTier = 1,
		whitelists = donatorFactions
	})
	plugin:RegisterForumGroup("Premium 2", "23", {
		camiGroup = "premium2",
		inherits = "premium1",
		flags = donationFlags,
		premiumTier = 2,
		whitelists = donatorFactions
	})
	plugin:RegisterForumGroup("Premium 3", "16", {
		camiGroup = "premium3",
		inherits = "premium2",
		flags = donationFlags,
		premiumTier = 3,
		whitelists = donatorFactions
	})

	plugin:RegisterForumGroup("Developer", "13", {
		camiGroup = "developer",
		priority = 7,
		flags = "petcCrn"
	})
	plugin:RegisterForumGroup("Mentor (Inactive)", "42", {
		camiGroup = "mentor_inactive",
		priority = 8
	})

	local gmFlags = "petrcn"

	plugin:RegisterForumGroup("Gamemaster (Inactive)", "41", {
		camiGroup = "gamemaster_inactive",
		flags = gmFlags,
		whitelists = {
			[FACTION_SERVERADMIN] = true,
			[FACTION_EVENT] = true
		}
	})
	plugin:RegisterForumGroup("Gamemaster (Active)", "gamemaster_active", {
		camiGroup = "gamemaster",
		priority = 9
	})

	plugin:RegisterForumGroup("Mentor (Active)", "mentor_active", {
		camiGroup = "mentor_active",
		flags = "petcr",
		priority = 15
	})

	local adminFactions = {
		[FACTION_SERVERADMIN] = true,
		[FACTION_EVENT] = true
	}
	local adminFlags = "petcCrna"

	plugin:RegisterForumGroup("Trial Admin", "11", {
		camiGroup = "trial_admin",
		inherits = "admin",
		priority = 20,
		flags = adminFlags,
		whitelists = adminFactions
	})
	plugin:RegisterForumGroup("Server Admin", "4", {
		camiGroup = "server_admin",
		inherits = "trial_admin",
		priority = 21,
		flags = adminFlags,
		whitelists = adminFactions
	})
	plugin:RegisterForumGroup("Senior Admin", "30", {
		camiGroup = "senior_admin",
		inherits = "server_admin",
		priority = 22,
		flags = adminFlags,
		whitelists = adminFactions
	})
	plugin:RegisterForumGroup("Head Of Staff", "29", {
		camiGroup = "head_of_staff",
		inherits = "senior_admin",
		priority = 23,
		flags = adminFlags,
		whitelists = adminFactions
	})
	plugin:RegisterForumGroup("Community Manager", "10", {
		camiGroup = "community_manager",
		inherits = "head_of_staff",
		priority = 24,
		flags = adminFlags,
		whitelists = adminFactions
	})
end
