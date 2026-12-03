ix.actor = ix.actor or {}

local math = math
local table = table
local istable = istable

function ix.actor.RefillBag(count, randInt, last)
	local bag = {}

	for i = 1, count do
		bag[i] = i
	end

	for i = count, 2, -1 do
		local j = randInt(1, i)

		bag[i], bag[j] = bag[j], bag[i]
	end

	if (count > 1 and bag[count] == last) then
		bag[count], bag[1] = bag[1], bag[count]
	end

	return bag
end

function ix.actor.Draw(state, count, randInt)
	if (!istable(state) or count < 1) then return nil end

	if (!istable(state.bag) or #state.bag == 0 or state.bagCount != count) then
		state.bag = ix.actor.RefillBag(count, randInt, state.last)
		state.bagCount = count
	end

	local index = table.remove(state.bag)
	state.last = index

	return index
end

function ix.actor.NextTime(now, every, randFloat)
	local lo = tonumber(istable(every) and every[1] or every) or 0
	local hi = tonumber(istable(every) and every[2] or every) or lo

	if (hi < lo) then
		lo, hi = hi, lo
	end

	if (hi <= 0) then return nil end

	return now + lo + (hi - lo) * randFloat()
end

function ix.actor.RollChance(chance, randFloat)
	chance = tonumber(chance) or 1

	if (chance >= 1) then return true end
	if (chance <= 0) then return false end

	return randFloat() < chance
end

function ix.actor.PitchFrom(range, randInt)
	if (!istable(range)) then return math.Clamp(tonumber(range) or 100, 1, 255) end

	local lo = math.Clamp(math.floor(tonumber(range[1]) or 100), 1, 255)
	local hi = math.Clamp(math.floor(tonumber(range[2]) or lo), 1, 255)

	if (hi < lo) then
		lo, hi = hi, lo
	end

	if (hi == lo) then return lo end

	return randInt(lo, hi)
end

function ix.actor.ShouldSpeak(now, state, cfg, bAudience)
	if (!istable(state) or !istable(cfg)) then return false end
	if (cfg.speechMode != "idle") then return false end
	if (#cfg.speeches == 0) then return false end
	if (!bAudience) then return false end
	if ((state.speakUntil or 0) > now) then return false end

	return (state.nextSpeech or 0) <= now
end

function ix.actor.ShouldPlaySound(now, at)
	at = tonumber(at)

	return at != nil and at <= now
end

ix.actor.SPEECH_TAIL = 1.2
ix.actor.SPEECH_FALLBACK = 3

function ix.actor.SpeechHold(entry, readTime)
	if (!istable(entry)) then return ix.actor.SPEECH_FALLBACK end

	local text = entry.text or ""

	if (text == "" or !readTime) then return ix.actor.SPEECH_FALLBACK end

	return math.max(1, readTime(text)) + ix.actor.SPEECH_TAIL
end
