local PLUGIN = PLUGIN
local ix = ix

PLUGIN.corpses = {}

PLUGIN.HitGroupBonesCache = {
	{"ValveBiped.Bip01_R_UpperArm", HITGROUP_RIGHTARM},
	{"ValveBiped.Bip01_R_Forearm", HITGROUP_RIGHTARM},
	{"ValveBiped.Bip01_L_UpperArm", HITGROUP_LEFTARM},
	{"ValveBiped.Bip01_L_Forearm", HITGROUP_LEFTARM},
	{"ValveBiped.Bip01_R_Thigh", HITGROUP_RIGHTLEG},
	{"ValveBiped.Bip01_R_Calf", HITGROUP_RIGHTLEG},
	{"ValveBiped.Bip01_R_Foot", HITGROUP_RIGHTLEG},
	{"ValveBiped.Bip01_R_Hand", HITGROUP_RIGHTARM},
	{"ValveBiped.Bip01_L_Thigh", HITGROUP_LEFTLEG},
	{"ValveBiped.Bip01_L_Calf", HITGROUP_LEFTLEG},
	{"ValveBiped.Bip01_L_Foot", HITGROUP_LEFTLEG},
	{"ValveBiped.Bip01_L_Hand", HITGROUP_LEFTARM},
	{"ValveBiped.Bip01_Pelvis", HITGROUP_STOMACH},
	{"ValveBiped.Bip01_Spine2", HITGROUP_CHEST},
	{"ValveBiped.Bip01_Spine1", HITGROUP_CHEST},
	{"ValveBiped.Bip01_Head1", HITGROUP_HEAD},
	{"ValveBiped.Bip01_Neck1", HITGROUP_HEAD}
}

function PLUGIN:CalculateRagdollHitGroup(ragdoll, position)
	local dist, hitGroup
	for _, v in pairs(self.HitGroupBonesCache) do
		local bone = ragdoll:LookupBone(v[1])
		if (bone) then
			local bonePosition = ragdoll:GetBonePosition(bone)
			if (bonePosition) then
				local distance = bonePosition:DistToSqr(position)
				if (!dist or distance < dist) then
					dist = distance
					hitGroup = v[2]
				end
			end
		end
	end

	if (hitGroup) then
		return hitGroup
	else
		return HITGROUP_GENERIC
	end
end

ix.log.AddType("playerDeath", function(client)
	return -1
end, FLAG_DANGER)

ix.log.AddType("playerDeathNew", function(client, ...)
	local arg = {...}
	return L("sfxSKilledSS", client, arg[1], client:Name(), arg[2] and (L("sfxWithS", client, arg[2])) or "")
end, FLAG_DANGER)

--[[
	Below code is taken from the Persistent Corpses plugin made by `impulse, available here under the MIT license: https://github.com/nebulouscloud/helix-plugins/blob/master/persistent_corpses.lua
	Copyright 2018 - 2020 Igor Radovanovic
	Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
	The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
	THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
]]
function PLUGIN:HandlePlayerDeathFallback(victim, damage)
	local attacker = damage:GetAttacker()
	local weapon = damage:GetInflictor()

	local name = "world"

	if (IsValid(attacker)) then
		local given = attacker:GetName()
		name = (given != "" and given) or attacker:GetClass()
	end

	ix.log.Add(victim, "playerDeathNew", name, IsValid(weapon) and weapon:GetClass() or nil)

	victim:Kill()
end

function PLUGIN:CleanupCorpses(maxCorpses)
	maxCorpses = maxCorpses or ix.config.Get("corpseMax", 8)
	local toRemove = {}

	for i = #self.corpses, 1, -1 do
		if (!IsValid(self.corpses[i])) then
			table.remove(self.corpses, i)
		end
	end

	while (#self.corpses > maxCorpses) do
		local corpse = table.remove(self.corpses, 1)

		if (IsValid(corpse)) then
			corpse:Remove()
		end
	end
end
