Schema.name = "Gra'tua Cuun"
Schema.author = "Naast"
Schema.description = "A star wars journey."
Schema.ver = "0.3.2"
Schema.state = "unstable: alpha"

ix.util.Include("sh_commands.lua")

ix.util.Include("sh_groups.lua")
ix.util.Include("sh_hooks.lua")
ix.util.Include("cl_hooks.lua")
ix.util.Include("sv_schema.lua")
ix.util.Include("libs/cl_shadermask.lua")
ix.util.Include("libs/thirdparty/cl_tinysvg.lua")
ix.util.Include("libs/thirdparty/cl_imgui.lua")
ix.util.Include("libs/thirdparty/cl_3d2dvgui.lua")
ix.util.Include("libs/thirdparty/sh_async.lua")
ix.util.Include("libs/thirdparty/cl_mdx.lua")

ix.anim.SetModelClass("models/epangelmatikes/e3_elite_suit_arc9.mdl", "player")
ix.anim.SetModelClass("models/epangelmatikes/e3_elite_suit.mdl", "player")

ix.anim.SetModelClass("models/konnie/starwars/starkiller.mdl", "player")

ix.anim.SetModelClass("models/epangelmatikes/revan/revan_opt.mdl", "player")
ix.anim.SetModelClass("models/nada/purgetrooperelectrostaff.mdl", "player")
ix.anim.SetModelClass("models/nada/purgetroopercommander.mdl", "player")

ix.anim.SetModelClass("models/konnie/asapgaming/destiny2/wovenfiresmith.mdl", "player")

ix.anim.SetModelClass("models/eoj/army_black/jtac_female.mdl", "player")
ix.anim.SetModelClass("models/eoj/army_black/jtac_male.mdl", "player")
local backgroundColor = Color(22, 22, 22)

local mainColor = Color(223, 62, 50)
local backMainColor = Color(201, 50, 35)

local gameAddParticles = game.AddParticles

gameAddParticles("particles/doi_explosion_fx.pcf")
gameAddParticles("particles/doi_explosion_fx_b.pcf")
gameAddParticles("particles/doi_explosion_fx_c.pcf")
gameAddParticles("particles/doi_explosion_fx_grenade.pcf")
gameAddParticles("particles/doi_explosion_fx_new.pcf")
gameAddParticles("particles/doi_impact_fx.pcf")
gameAddParticles("particles/doi_weapon_fx.pcf")

gameAddParticles("particles/gb_water.pcf")
gameAddParticles("particles/gb5_100lb.pcf")
gameAddParticles("particles/gb5_500lb.pcf")
gameAddParticles("particles/gb5_1000lb.pcf")
gameAddParticles("particles/gb5_jdam.pcf")
gameAddParticles("particles/gb5_large_explosion.pcf")
gameAddParticles("particles/gb5_napalm.pcf")
gameAddParticles("particles/gb5_light_bomb.pcf")
gameAddParticles("particles/gb5_high_explosive_2.pcf")
gameAddParticles("particles/gb5_high_explosive.pcf")
gameAddParticles("particles/gb5_fireboom.pcf")
gameAddParticles("particles/neuro_tank_ap.pcf")

gameAddParticles("particles/ins_rockettrail.pcf")
gameAddParticles("particles/ammo_cache_ins.pcf")
gameAddParticles("particles/doi_rockettrail.pcf")
gameAddParticles("particles/mnb_flamethrower.pcf")
gameAddParticles("particles/impact_fx_ins.pcf")
gameAddParticles("particles/environment_fx.pcf")
gameAddParticles("particles/water_impact.pcf")
gameAddParticles("particles/explosion_fx_ins.pcf")
gameAddParticles("particles/weapon_fx_tracers.pcf")
gameAddParticles("particles/weapon_fx_ins.pcf")

gameAddParticles("particles/gred_particles.pcf")
gameAddParticles("particles/fire_01.pcf")
gameAddParticles("particles/doi_explosions_smoke.pcf")
gameAddParticles("particles/explosion_fx_ins_b.pcf")
gameAddParticles("particles/ins_smokegrenade.pcf")
gameAddParticles("particles/ww1_gas.pcf")

function Schema:GetPlayerPainSound(client)
	return ""
end

function Schema:InitializedChatClasses()
	for id, _ in pairs(ix.chat.classes) do
		local chatClass = ix.chat.classes[id]
		local icon = chatClass.icon

		chatClass.icon = icon and string.Replace(icon, "willardnetworks/chat", "gratua/chat") or nil
		chatClass.GetColor = function(self, speaker, text)
			if (LocalPlayer():GetEyeTrace().Entity == speaker) then
				return backMainColor
			end

			return mainColor
		end

		ix.chat.Register(id, chatClass)
	end
end

function Schema:ZeroNumber(number, length)
	number = tostring(number)
	local amount = math.max(0, length - string.len(number))

	return string.rep("0", amount)..number
end

function Schema:IsGratua()
	return true
end

hook.Remove("InitPostEntity", "INSTALL TFA BASE")
