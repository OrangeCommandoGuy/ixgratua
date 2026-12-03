ix.takedown = ix.takedown or {}
ix.takedown.list = ix.takedown.list or {}

function ix.takedown:Register(id, tbl)
	if (!id or !tbl) then return end
	ix.takedown.list[id] = tbl
end

function ix.takedown:Get(id)
	return ix.takedown.list[id]
end

function ix.takedown:SearchByCategory(cat)
	local takedowns = {}
	for k, v in pairs(ix.takedown.list) do
		if (v.category == cat) then
			takedowns[#takedowns + 1] = k
		end
	end

	return takedowns[math.random(1, #takedowns)]
end

ix.takedown:Register("execution_rifle_01", {
	category = "rifle",
	attackerSequence = "execution_07_attacker_stand",
	victimSequence = "execution_07_victim_stand",
	takedownSound = "tdmg/takedowns/execution_007_laststand.wav",
	time = 2.8,
	takedown = function(client, ent, wep)
		timer.Simple(1.8, function()
			if (!IsValid(client) or !IsValid(wep)) then return end
			wep:ScenicShot(ent)
		end)
	end
})
ix.takedown:Register("execution_rifle_02", {
	category = "rifle",
	attackerSequence = "execution_08_attacker_stand",
	victimSequence = "execution_08_victim_stand",
	takedownSound = "tdmg/takedowns/execution_008_laststand.wav",
	time = 2.6,
	takedown = function(client, ent, wep)
		timer.Simple(2, function()
			if (!IsValid(client) or !IsValid(wep)) then return end
			wep:ScenicShot(ent)
		end)
	end
})
ix.takedown:Register("execution_rifle_03", {
	category = "rifle",
	attackerSequence = "execution_09_attacker_stand",
	victimSequence = "execution_09_victim_stand",
	takedownSound = "tdmg/takedowns/execution_009_laststand.wav",
	time = 3.2,
	takedown = function(client, ent, wep)
		timer.Simple(0.4, function()
			if (!IsValid(client) or !IsValid(wep)) then return end
			wep:ScenicShot(ent)
		end)
		timer.Simple(1.6, function()
			if (!IsValid(client) or !IsValid(wep)) then return end
			wep:ScenicShot(ent)
		end)
	end
})
ix.takedown:Register("execution_rifle_04", {
	category = "rifle",
	attackerSequence = "execution_11_attacker_stand",
	victimSequence = "execution_11_victim_stand",
	takedownSound = "tdmg/takedowns/execution_011_laststand.wav",
	time = 2.8,
	takedown = function(client, ent, wep)
		timer.Simple(2.2, function()
			if (!IsValid(client) or !IsValid(wep)) then return end
			wep:ScenicShot(ent)
		end)
		timer.Simple(2.4, function()
			if (!IsValid(client) or !IsValid(wep)) then return end
			wep:ScenicShot(ent)
		end)
		timer.Simple(2.6, function()
			if (!IsValid(client) or !IsValid(wep)) then return end
			wep:ScenicShot(ent)
		end)
	end
})
ix.takedown:Register("execution_rifle_05", {
	category = "rifle",
	attackerSequence = "execution_12_attacker_stand",
	victimSequence = "execution_12_victim_stand",
	takedownSound = "tdmg/takedowns/execution_012_laststand.wav",
	time = 2.8,
	takedown = function(client, ent, wep)
		timer.Simple(2.2, function()
			if (!IsValid(client) or !IsValid(wep)) then return end
			wep:ScenicShot(ent)
		end)
		timer.Simple(2.4, function()
			if (!IsValid(client) or !IsValid(wep)) then return end
			wep:ScenicShot(ent)
		end)
		timer.Simple(2.6, function()
			if (!IsValid(client) or !IsValid(wep)) then return end
			wep:ScenicShot(ent)
		end)
	end
})

ix.takedown:Register("execution_pistol_01", {
	category = "pistol",
	attackerSequence = "execution_04_attacker_stand",
	victimSequence = "execution_04_victim_stand",
	takedownSound = "tdmg/takedowns/execution_004_laststand.wav",
	time = 2.7,
	takedown = function(client, ent, wep)
		timer.Simple(0.3, function()
			if (!IsValid(client) or !IsValid(wep)) then return end
			wep:ScenicShot(ent)
		end)
		timer.Simple(0.6, function()
			if (!IsValid(client) or !IsValid(wep)) then return end
			wep:ScenicShot(ent)
		end)
		timer.Simple(2.3, function()
			if (!IsValid(client) or !IsValid(wep)) then return end
			wep:ScenicShot(ent)
		end)
	end
})

ix.takedown:Register("execution_pistol_02", {
	category = "pistol",
	attackerSequence = "execution_21_attacker_stand",
	victimSequence = "execution_21_victim_stand",
	takedownSound = "tdmg/takedowns/execution_021_laststand.wav",
	time = 2.4,
	takedown = function(client, ent, wep)
		timer.Simple(0.5, function()
			if (!IsValid(client) or !IsValid(wep)) then return end
			wep:ScenicShot(ent)
		end)
		timer.Simple(2.1, function()
			if (!IsValid(client) or !IsValid(wep)) then return end
			wep:ScenicShot(ent)
		end)
	end
})
