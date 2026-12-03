ix.minigame = ix.minigame or {}

ix.minigame.sounds = ix.minigame.sounds or {}

local BANK = "gratua/bank/warframe/lasercut/"

local function AddSound(name, files, level, volume)
	sound.Add({
		name = name,
		channel = CHAN_STATIC,
		level = level or 75,
		volume = volume or 1,
		pitch = 100,
		sound = files
	})
	ix.minigame.sounds[name] = true
end

local function AddLoop(name, file, level, volume)
	sound.Add({
		name = name,
		channel = CHAN_STATIC,
		level = level or 72,
		volume = volume or 1,
		pitch = 100,
		sound = file
	})
end

AddSound("gratua.mg.draw",         BANK.."EidolonPlainsMiningLaserDraw.wav", 78)
AddSound("gratua.mg.fireStart", {
	BANK.."EidolonPlainsMiningLaserFireA.wav",
	BANK.."EidolonPlainsMiningLaserFireB.wav",
	BANK.."EidolonPlainsMiningLaserFireC.wav"
}, 75)
AddSound("gratua.mg.fireStop", {
	BANK.."EidolonPlainsMiningLaserFireStopA.wav",
	BANK.."EidolonPlainsMiningLaserFireStopB.wav",
	BANK.."EidolonPlainsMiningLaserFireStopC.wav"
}, 75)
AddSound("gratua.mg.gemAppear",    BANK.."EidolonPlainsMiningLaserGemAppear.wav", 72, 0.8)
AddSound("gratua.mg.gemDisappear", BANK.."EidolonPlainsMiningLaserGemDisappear.wav", 72, 0.8)
AddSound("gratua.mg.fill", {
	BANK.."MiningLaserGemFillA.wav",
	BANK.."MiningLaserGemFillB.wav",
	BANK.."MiningLaserGemFillC.wav"
}, 70, 0.7)
AddSound("gratua.mg.sweet",        BANK.."MiningLaserSweetSpot.wav", 70, 0.7)
AddSound("gratua.mg.miss",         BANK.."MiningLaserMissedDeactivate.wav", 74)
AddSound("gratua.mg.breachGood",   BANK.."MiningLaserRockBreachFanfare.wav", 80)
AddSound("gratua.mg.breachOk",     BANK.."MiningLaserRockBreach.wav", 80)
AddSound("gratua.mg.breachBad",    BANK.."MiningLaserRockBreachSmall.wav", 78)

AddLoop("gratua.mg.fireLoop",   BANK.."EidolonPlainsMiningLaserLoop.wav", 72, 0.5)
AddLoop("gratua.mg.splineLoop", BANK.."EidolonPlainsMiningLaserSplineLoop.wav", 72, 0.45)
AddLoop("gratua.mg.detect",     BANK.."EidolonPlainsMiningMineralDetectLoop.wav", 68, 0.4)

if (CLIENT) then
	function ix.minigame.Sound(name)
		if (!isstring(name) or name == "") then return end
		netstream.Start("ixGCMG_Snd", name)
	end
end

if (SERVER) then
	netstream.Hook("ixGCMG_Snd", function(client, name)
		if (!IsValid(client) or !client:HasMiniGame() or !ix.minigame.sounds[name]) then return end

		local wep = client:GetActiveWeapon()
		if (IsValid(wep)) then
			wep:EmitSound(name)
		end
	end)
end
