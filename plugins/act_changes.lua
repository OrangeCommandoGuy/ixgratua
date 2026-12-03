PLUGIN.name = "Act Changes"
PLUGIN.author = "Gr4Ss"
PLUGIN.description = "Changes some action animations."

local function FacingWall(client)
	local data = {}
	data.start = client:EyePos()
	data.endpos = data.start + client:GetForward() * 20
	data.filter = client

	if (!util.TraceLine(data).Hit) then
		return "@faceWall"
	end
end

function PLUGIN:PostSetupActs()
	ix.act.Register("Sit", {"citizen_male", "metrocop"}, {
		start = {
			"",
			"",
			"",
			"",
			"",
			"",
			"",
			""
		},
		sequence = {
			"gratua_male_sit_ground",
			"gratua_male_sit01",
			"gratua_male_sit02",
			"gratua_male_sit03",
			"gratua_male_sit04",
			"gratua_male_sit05",
			"gratua_male_sit06",
			"gratua_male_sit07"
		},
		finish = {
			{"", duration = 2.1},
			"",
			"",
			"",
			"",
			"",
			"",
			""
		},
		untimed = true
	})

	ix.act.Register("Sit", "citizen_female", {
		start = {
			"idle_to_sit_ground",
			"",
			"",
			"",
			"",
			"",
			"",
			""
		},
		sequence = {
			"gratua_female_sit_ground",
			"gratua_female_sit03",
			"gratua_female_sit04",
			"gratua_female_sit06",
			"sitccouchtv1",
			"gratua_female_sit01",
			"gratua_female_sit09",
			"gratua_female_sit07"
		},
		finish = {
			{"sit_ground_to_idle", duration = 2.1},
			"",
			"",
			"",
			"",
			"",
			"",
			""
		},
		untimed = true
	})

	ix.act.Register("SitWall", {"citizen_male", "metrocop"}, {
		sequence = {"gratua_male_sitwall"},
		untimed = true
	})

	ix.act.Register("SitWall", {"citizen_female", "metrocop_female"}, {
		sequence = {"gratua_female_sitwall"},
		untimed = true
	})

	ix.act.Register("Sit", "vortigaunt", {
		sequence = "chess_wait",
		untimed = true
	})

	ix.act.Register("Stand", {"citizen_male", "metrocop"}, {
		sequence = {
			"gratua_male_stand01",
			"gratua_male_stand02",
			"gratua_male_stand03",
			"gratua_male_stand04",
			"gratua_male_stand05"
		},
		untimed = true
	})

	ix.act.Register("Stand", "citizen_female", {
		sequence = {
			"gratua_female_stand01",
			"gratua_female_stand02",
			"gratua_female_stand03",
			"gratua_female_stand04",
			"gratua_female_stand05"
		},
		untimed = true
	})

	ix.act.Register("Cheer", "citizen_male", {
		sequence = {{"cheer1", duration = 1.6}, "cheer2", "wave_smg1"}
	})

	ix.act.Register("Cheer", "citizen_female", {
		sequence = {"cheer1", "wave_smg1"}
	})

	ix.act.Register("Lean", {"citizen_male", "metrocop"}, {
		sequence = {"gratua_male_lean01", "gratua_male_lean02"},
		untimed = true
	})

	ix.act.Register("Lean", {"citizen_female", "metrocop_female"}, {
		sequence = {"gratua_female_lean01", "gratua_female_lean02"},
		untimed = true
	})

	ix.act.Register("Injured", {"citizen_male", "metrocop"}, {
		sequence = {"gratua_male_injured"},
		untimed = true
	})

	ix.act.Register("Injured", "citizen_female", {
		sequence = "gratua_female_injured",
		untimed = true
	})

	ix.act.Register("Arrest", {"citizen_male", "metrocop"}, {
		sequence = {"gratua_male_arrest", "gratua_male_arrest_sit01", "gratua_male_handsup"},
		untimed = true
	})

	ix.act.Register("Arrest", "citizen_female", {
		sequence = {"gratua_female_arrest", "gratua_female_arrest_sit01", "gratua_female_handsup"},
		untimed = true
	})

	ix.act.Register("Window", "citizen_male", {
		sequence = "d1_t03_tenements_look_out_window_idle",
		untimed = true
	})

	ix.act.Register("Window", "citizen_female", {
		sequence = "d1_t03_lookoutwindow",
		untimed = true
	})

	ix.act.Register("Down", {"citizen_male", "metrocop"}, {
		sequence = {"gratua_male_down01", "gratua_male_down02", "gratua_male_down03"},
		untimed = true
	})

	ix.act.Register("Down", "citizen_female", {
		sequence = {"gratua_female_down01", "gratua_female_down02", "gratua_female_down03"},
		untimed = true
	})

	ix.act.Register("Check", {"citizen_male", "metrocop"}, {
		sequence = {"gratua_male_check"},
		untimed = true
	})

	ix.act.Register("Check", "citizen_female", {
		sequence = {"gratua_female_check"},
		untimed = true
	})

	ix.act.Register("Iseeyou", {"citizen_male", "metrocop", "citizen_female"}, {
		sequence = {{"gratua_upd_assasin_salute", duration = 2.8}}
	})
	ix.act.Register("Beatvest", {"citizen_male", "metrocop", "citizen_female"}, {
		sequence = {{"gratua_upd_assasin_vest", duration = 3.2}}
	})
	ix.act.Register("Bodyflex1", {"citizen_male", "metrocop", "citizen_female"}, {
		sequence = {{"gratua_upd_body_flex", duration = 4.2}}
	})
	ix.act.Register("Burpee", {"citizen_male", "metrocop", "citizen_female"}, {
		sequence = {{"gratua_upd_burpee", duration = 10}}
	})
	ix.act.Register("Chum", {"citizen_male", "metrocop", "citizen_female"}, {
		sequence = {{"gratua_upd_chum", duration = 10}}
	})
	ix.act.Register("Dustoffhands", {"citizen_male", "metrocop", "citizen_female"}, {
		sequence = {{"gratua_upd_dust_off_hands", duration = 2.7}}
	})
	ix.act.Register("Dustoffshoulders", {"citizen_male", "metrocop", "citizen_female"}, {
		sequence = {{"gratua_upd_dust_off_shoulders", duration = 2.7}}
	})
	ix.act.Register("Facepalm", {"citizen_male", "metrocop", "citizen_female"}, {
		sequence = {{"gratua_upd_facepalm", duration = 3.5}}
	})
	ix.act.Register("Bodyflex2", {"citizen_male", "metrocop", "citizen_female"}, {
		sequence = {{"gratua_upd_hands", duration = 6}}
	})
	ix.act.Register("Respectpease", {"citizen_male", "metrocop", "citizen_female"}, {
		sequence = {{"gratua_upd_respectpeace", duration = 3}}
	})
	ix.act.Register("Salute", {"citizen_male", "metrocop", "citizen_female"}, {
		sequence = {{"gratua_upd_salute", duration = 2.4}}
	})
	ix.act.Register("Thumbsdown", {"citizen_male", "metrocop", "citizen_female"}, {
		sequence = {{"gratua_upd_thumbsdowne", duration = 3.4}}
	})
	ix.act.Register("Thumbsup", {"citizen_male", "metrocop", "citizen_female"}, {
		sequence = {{"gratua_upd_thumbsup", duration = 3.4}}
	})
	ix.act.Register("Timeout", {"citizen_male", "metrocop", "citizen_female"}, {
		sequence = {{"gratua_upd_timeout", duration = 2.2}}
	})
	ix.act.Register("dancedj", {"citizen_male", "metrocop", "citizen_female"}, {
		sequence = {{"gratua_upd_dance_dj", duration = 8}}
	})
	ix.act.Register("danceelectro", {"citizen_male", "metrocop", "citizen_female"}, {
		sequence = {{"gratua_upd_dance_electroswing", duration = 8}}
	})
	ix.act.Register("dancefeet", {"citizen_male", "metrocop", "citizen_female"}, {
		sequence = {{"gratua_upd_dance_fancyfeet", duration = 8}}
	})
	ix.act.Register("dancegoat", {"citizen_male", "metrocop", "citizen_female"}, {
		sequence = {{"gratua_upd_dance_goat", duration = 8}}
	})
end
