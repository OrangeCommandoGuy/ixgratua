local PLUGIN = PLUGIN

function PLUGIN:CanPlayerUseCharacter(client, character)
	if (!ix.pcs.currentSession) then return end

	local run = ix.pcs.assignmentRun
	if (!run or !run.outcome or run.outcome[client]) then return false end
end

function PLUGIN:PlayerDisconnected(client)
	ix.pcs.observers[client] = nil

	local info = ix.pcs.active[client]

	if (!info) then
		return
	end

	ix.pcs.active[client] = nil

	if (info.reusable) then
		local character = ix.char.loaded[info.id]

		if (character) then
			character:Save()
		end

		ix.char.loaded[info.id] = nil
	else
		timer.Simple(0, function()
			ix.pcs:DeleteStoredCharacter(info.id, info.steamID)
		end)
	end
end

local redClr = Color(255, 0, 0, 128)
local blackClr = Color(8, 8, 8, 255)
function PLUGIN:StunInvincible(client)
	client:SetNetVar("ixPCSStun", true)
	client:EmitSound("weapons/star_wars_battlefront/common/exp_obj_small03.wav")
	client:SetNetVar("ixLockCamera", true)
	client:ViewPunch(AngleRand(-2, 2))
	client:ScreenFade(SCREENFADE.IN, redClr, 0.3, 0.5)

	netstream.Start(client, "ixPCSStunStart")

	PLUGIN:StunViewPunchTimer(client)

	client:ForceSequence("laststand_down", function()
		client:SetNetVar("ixLockCamera", nil)
		client:ViewPunch(AngleRand(-2, 2))
		client:ScreenFade(SCREENFADE.IN, redClr, 0.3, 0.5)
		netstream.Start(client, "ixPCSStunEnd")

		client:ForceSequence("laststand_standup", function()
			client:ScreenFade(SCREENFADE.IN, blackClr, 0.2, 0)

			client:SetHealth(client:GetMaxHealth())
			client:SetNetVar("ixPCSStun", nil)
		end, nil)
	end, 10)
end

function PLUGIN:StunViewPunchTimer(client)
	local uniqueID = "ixStunContusion"..client:SteamID()
	timer.Create(uniqueID, 0.25, 0, function()
		local bStun = client:GetNetVar("ixPCSStun", false)
		if (!bStun) then
			return timer.Remove(uniqueID)
		end

		client:ViewPunch(AngleRand(-2, 2))
	end)
end

function PLUGIN:EntityTakeDamage(target, dmgInfo)
	if (!target:IsPlayer()) then return end

	local bStun = target:GetNetVar("ixPCSStun", false)
	if (bStun) then return true end

	local bInvincible = target.ixPCSInvincible
	if (!bInvincible) then return end

	local damage = dmgInfo:GetDamage()
	if ((target:Health() - damage) > 0) then return end

	PLUGIN:StunInvincible(target)

	return true
end
