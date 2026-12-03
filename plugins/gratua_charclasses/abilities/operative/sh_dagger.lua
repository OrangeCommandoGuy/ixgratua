ABILITY.nameKey = "abilityDagger"
ABILITY.descriptionKey = "abilityDaggerDesc"
ABILITY.useItem = false
ABILITY.cooldown = 15
ABILITY.gestureSequence = "flinch_shoulder_r"
ABILITY.activateSound = "npcs/holo/ele_gen_holoflash_01.mp3"
ABILITY.reloadSound = "everfall/republiccommando/int_gen_hudhlthchrgd_01.wav"
ABILITY.cancelSound = "everfall/republiccommando/int_gen_button_02.wav"
ABILITY.icon = "hfgjvs/kraken/sith oper concealment/179294669_3399127155.png"

function ABILITY:CustomHandle(character, client)
	coroutine.wait(4)

	return true
end
