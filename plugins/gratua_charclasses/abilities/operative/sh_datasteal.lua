ABILITY.nameKey = "abilityDatasteal"
ABILITY.descriptionKey = "abilityDatastealDesc"
ABILITY.useItem = false
ABILITY.cooldown = 30
ABILITY.gestureSequence = "g_scan_id"
ABILITY.activateSound = "everfall/republiccommando/int_gen_proxminefull_01.wav"
ABILITY.reloadSound = "everfall/republiccommando/int_gen_hudhlthchrgd_01.wav"
ABILITY.cancelSound = "everfall/republiccommando/int_gen_button_02.wav"
ABILITY.icon = "hfgjvs/kraken/sith oper concealment/2581121543_2769091741.png"
ABILITY.bUltimate = true

function ABILITY:CustomHandle(character, client)
	coroutine.wait(4)

	return true
end
