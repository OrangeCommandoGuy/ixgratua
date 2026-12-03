local DEFINITIONS = {
	{
		name = "ix_saber_hit",
		channel = CHAN_STATIC,
		volume = 1,
		level = 125,
		pitch = 100,
		sound = {
			"lscs/saber/saberhit1.mp3",
			"lscs/saber/saberhit2.mp3",
			"lscs/saber/saberhit3.mp3"
		}
	},
	{
		name = "ix_saber_lighthit",
		channel = CHAN_STATIC,
		volume = 0.75,
		level = 100,
		pitch = 100,
		sound = {
			"lscs/saber/lighthit1.wav",
			"lscs/saber/lighthit2.wav",
			"lscs/saber/lighthit3.wav",
			"lscs/saber/lighthit4.wav",
			"lscs/saber/lighthit5.wav"
		}
	},
	{
		name = "ix_saber_hitwall",
		channel = CHAN_STATIC,
		volume = 0.3,
		level = 100,
		pitch = {95, 105},
		sound = {
			"lscs/saber/saberhitwall1.mp3",
			"lscs/saber/saberhitwall2.mp3",
			"lscs/saber/saberhitwall3.mp3"
		}
	},
	{
		name = "ix_saber_hitwall_spark",
		channel = CHAN_STATIC,
		volume = 0.75,
		level = 100,
		pitch = {95, 105},
		sound = {
			"lscs/saber/spark1.wav",
			"lscs/saber/spark2.wav",
			"lscs/saber/spark3.wav",
			"lscs/saber/spark4.wav",
			"lscs/saber/spark5.wav",
			"lscs/saber/spark6.wav"
		}
	},
	{
		name = "ix_saber_block",
		channel = CHAN_STATIC,
		volume = 0.5,
		level = 100,
		pitch = 100,
		sound = {
			"lscs/saber/saberblock1.mp3",
			"lscs/saber/saberblock2.mp3",
			"lscs/saber/saberblock3.mp3",
			"lscs/saber/saberblock4.mp3",
			"lscs/saber/saberblock5.mp3",
			"lscs/saber/saberblock6.mp3",
			"lscs/saber/saberblock7.mp3",
			"lscs/saber/saberblock8.mp3",
			"lscs/saber/saberblock9.mp3"
		}
	},
	{
		name = "ix_saber_pblock",
		channel = CHAN_STATIC,
		volume = 0.5,
		level = 100,
		pitch = {100, 100},
		sound = {
			"lscs/saber/saberbounce1.mp3",
			"lscs/saber/saberbounce2.mp3",
			"lscs/saber/saberbounce3.mp3"
		}
	}
}

for _, definition in ipairs(DEFINITIONS) do
	sound.Add(definition)
end
