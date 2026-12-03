ix.nbHints = ix.nbHints or {}

ix.nbHints.kinds = {
	gunshot = {radius = 2500, cap = 24, cooldown = 0.3},
	explosion = {radius = 4000, cap = 32, cooldown = 0.1},
	death = {radius = 1000, cap = 16, cooldown = 0},
	sound = {radius = 2500, cap = 24, cooldown = 0.3}
}

local scratch = {}
local emitterNext = setmetatable({}, {__mode = "k"})

function ix.nbHints.Emit(kind, pos, emitter, radiusOverride)
	local def = ix.nbHints.kinds[kind]
	if (!def or !pos) then return end

	local observedAt = CurTime()
	local heardEmitter = emitter
	if (kind == "death") then
		heardEmitter = nil
	end

	if (def.cooldown > 0 and emitter != nil and IsValid(emitter)) then
		local slots = emitterNext[emitter]

		if (!slots) then
			slots = {}
			emitterNext[emitter] = slots
		end

		if ((slots[kind] or 0) > CurTime()) then return end

		slots[kind] = CurTime() + def.cooldown
	end

	local bots = ix.nextbotManager.GetBotsInRadius(pos, radiusOverride or def.radius, def.cap, scratch)

	for i = 1, #bots do
		local bot = bots[i]

		if (bot != emitter and bot:Health() > 0 and bot.OnHint
			and (!ix.nbLab or ix.nbLab.CanInteract(bot, emitter))) then
			bot:OnHint(kind, pos, heardEmitter, observedAt)
		end
	end
end

function ix.nbHints.OnFireBullets(entity, bullets)
	if (!IsValid(entity) or entity.isGratuaNextbot or entity.gratuaBase) then return end

	local owner = entity.GetOwner and entity:GetOwner()
	local actor = IsValid(owner) and owner or entity

	if (actor.isGratuaNextbot) then return end

	ix.nbHints.Emit("gunshot", bullets.Src or entity:GetPos(), actor)
end

function ix.nbHints.TranslateSound(data)
	local emitter = data.Entity
	if (!IsValid(emitter) or emitter.isGratuaNextbot or emitter.gratuaBase or !data.SoundName) then return end

	local owner = emitter.GetOwner and emitter:GetOwner()
	local actor = IsValid(owner) and owner or emitter

	if (actor.isGratuaNextbot) then return end

	local combatant = actor.IsPlayer and actor:IsPlayer() or actor.IsNPC and actor:IsNPC()
	if (!combatant) then return end

	local level = data.SoundLevel or 75
	local volume = data.Volume or 1

	if (type(level) != "number" or type(volume) != "number") then return end
	if (level != level or volume != volume) then return end

	if (level < 60 or level > 511 or volume < 0.1 or volume > 1) then return end

	local slots = emitterNext[actor]
	if (slots and (slots.gunshot or 0) > CurTime()) then return end

	local radius = math.min(4000, 2500 * (2 ^ ((math.min(level, 120) - 90) / 6)) * volume)

	local pos = data.Pos
	if (!pos or pos == vector_origin) then
		pos = emitter:GetPos()
	end

	ix.nbHints.Emit("sound", pos, actor, radius)
end
