ix.gratua = ix.gratua or {}

local UTF8_CHAR = "[%z\1-\127\194-\244][\128-\191]*"
local AUR_GLYPHS = "BCDFGHJKLMNPQRSTVWXZ"
local AUR_MODULUS = 2147483647
local AUR_HASH_MULTIPLIER = 31
local AUR_RANDOM_MULTIPLIER = 48271
local AUR_CACHE_LIMIT = 512
local aurCache = {}
local aurCacheCount = 0

function ix.gratua.AurText(text, bAuthored)
	text = tostring(text or "")

	if (bAuthored or text == "") then return text end
	if (aurCache[text]) then return aurCache[text] end

	local seed = 1

	for i = 1, #text do
		seed = (seed * AUR_HASH_MULTIPLIER + text:byte(i)) % AUR_MODULUS
	end

	seed = math.max(1, seed)
	local out = {}

	for char in text:gmatch(UTF8_CHAR) do
		if ((#char == 1 and char:match("[%s%p]")) or char == "·" or char == "—" or char == "–") then
			out[#out + 1] = char
		else
			seed = seed * AUR_RANDOM_MULTIPLIER % AUR_MODULUS
			local index = seed % #AUR_GLYPHS + 1
			out[#out + 1] = AUR_GLYPHS:sub(index, index)
		end
	end

	if (aurCacheCount >= AUR_CACHE_LIMIT) then
		aurCache = {}
		aurCacheCount = 0
	end

	local result = table.concat(out)
	aurCache[text] = result
	aurCacheCount = aurCacheCount + 1

	return result
end

function ix.gratua.TextLength(text)
	local count = 0

	for _ in tostring(text or ""):gmatch(UTF8_CHAR) do
		count = count + 1
	end

	return count
end

function ix.gratua.TrimText(text, maxChars)
	text = tostring(text or "")
	maxChars = tonumber(maxChars) or 0

	if (maxChars <= 0) then return "" end

	local count = 0
	for _, stop in text:gmatch("()"..UTF8_CHAR.."()") do
		count = count + 1
		if (count == maxChars) then return text:sub(1, stop - 1) end
	end

	return text
end
