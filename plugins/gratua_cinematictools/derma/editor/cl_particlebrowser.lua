local GAMEMODE_FX = {
	"astw2_swbf_blaster_bolt_impact",
	"astw2_swbf_blaster_bolt_impact_heavy",
	"astw2_swbf_explosion_cis_launcher",
	"astw2_swbf_explosion_cis_rocket",
	"astw2_swbf_explosion_cis_wristrocket",
	"astw2_swbf_explosion_concussion_grenade",
	"astw2_swbf_explosion_emp",
	"astw2_swbf_explosion_imp_launcher",
	"astw2_swbf_explosion_imp_rocket",
	"astw2_swbf_explosion_reb_rocket",
	"astw2_swbf_explosion_rep_emp_rocket",
	"astw2_swbf_explosion_rep_rocket",
	"astw2_swbf_explosion_thermal_detonator",
	"astw2_swbf_flamethrower_fx",
	"astw2_swbf_muzzle_cis_bulldog",
	"astw2_swbf_muzzle_cis_sniper",
	"astw2_swbf_muzzle_imp_sniper",
	"astw2_swbf_muzzle_reb_shotgun",
	"astw2_swbf_muzzle_reb_sniper",
	"astw2_swbf_muzzle_rep_sniper",
	"bo3_panzer_landing",
	"bo3_thrasher_aura",
	"doi_artillery_explosion",
	"doom_avile_hand",
	"ds3_cinder_heal_aura",
	"ds3_watcher_dirt_circular",
	"ds3_watcher_thrust",
	"gael_dirt_land",
	"hcea_t25p_tracer_charged_sparks",
	"ins_slide_dirt"
}

local STOCK_FX = {
	"fire_small_01",
	"fire_medium_01",
	"fire_medium_02",
	"fire_large_01",
	"env_fire_small",
	"env_fire_medium",
	"env_fire_large",
	"smoke_small_01",
	"smoke_medium_01",
	"smoke_burning_engine_01",
	"smoke_gib_01",
	"embers_medium_01",
	"burning_gib_01",
	"explosion_turret_break",
	"explosion_turret_fizzle",
	"striderbuster_smoke_trail",
	"rocket_smoke",
	"vortigaunt_beam",
	"vortigaunt_charge_token",
	"vortigaunt_hand_glow",
	"Advisor_Psychic_Beam",
	"advisor_object_charge",
	"water_splash_01",
	"water_splash_02",
	"water_splash_03",
	"blood_impact_red_01",
	"blood_impact_synth_01",
	"antlion_spit_player",
	"antlion_gib_02",
	"dust_bowling_pins",
	"fire_jet_01"
}

ix.cinematic = ix.cinematic or {}

function ix.cinematic.ParticleBrowser(current, onConfirm)
	local items, seen = {}, {}

	for _, list in ipairs({GAMEMODE_FX, STOCK_FX}) do
		for _, n in ipairs(list) do
			if (!seen[n]) then
				seen[n] = true
				items[#items + 1] = n
			end
		end
	end

	table.sort(items)

	return ix.cinematic.ListBrowser(
		"PARTICLE EFFECT  ·  or type any system name",
		items,
		current,
		onConfirm,
		{allowCustom = true}
	)
end
