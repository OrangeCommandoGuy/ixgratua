Schema.genetics = Schema.genetics or {}

local GEN = Schema.genetics

GEN.NONE = "НЕТ"

GEN.eyeColors = {
	{key = "gcEyeBrown", color = Color(107, 74, 47)},
	{key = "gcEyeBlue", color = Color(74, 144, 201)},
	{key = "gcEyeGreen", color = Color(79, 158, 88)},
	{key = "gcEyeGray", color = Color(154, 162, 168)},
	{key = "gcEyeAmber", color = Color(217, 154, 61)},
	{key = "gcEyeRed", color = Color(201, 58, 46)},
	{key = "gcEyeBlack", color = Color(28, 26, 26)},
	{key = "gcEyeCyber", color = Color(47, 195, 214)}
}

GEN.hairColors = {
	{key = "gcHairBlack", color = Color(23, 20, 18)},
	{key = "gcHairBrown", color = Color(93, 64, 48)},
	{key = "gcHairFair", color = Color(168, 135, 90)},
	{key = "gcHairRed", color = Color(180, 80, 42)},
	{key = "gcHairGray", color = Color(185, 182, 176)},
	{key = "gcHairWhite", color = Color(232, 228, 220)},
	{key = "gcHairBlue", color = Color(59, 110, 165)},
	{key = "gcHairNone", color = Color(60, 52, 48)}
}

GEN.ranges = {
	age = {min = 18, max = 120},
	height = {min = 150, max = 220}
}

local function IsBlank(value)
	return value == nil or value == "" or value == GEN.NONE
end

function GEN.Resolve(list, value)
	if (IsBlank(value)) then return nil end

	for _, def in ipairs(list) do
		if (def.key == value) then return def end
	end

	for _, def in ipairs(list) do
		if (ix.lang and L(def.key) == value) then return def end
	end
end

function GEN.IsRegistered(list, value)
	return GEN.Resolve(list, value) != nil
end

function GEN.Name(list, value)
	local def = GEN.Resolve(list, value)

	return def and L(def.key) or nil
end

function GEN.Color(list, value)
	local def = GEN.Resolve(list, value)

	return def and def.color or nil
end

function GEN.ClampRange(field, value)
	local range = GEN.ranges[field]
	local number = tonumber(value)

	if (!range or !number) then return nil end

	return math.Clamp(math.Round(number), range.min, range.max)
end

function GEN.RandomProfile()
	local age, height = GEN.ranges.age, GEN.ranges.height

	return {
		age = tostring(math.random(age.min, age.max)),
		height = tostring(math.random(height.min, height.max)),
		eyeColor = table.Random(GEN.eyeColors).key,
		hairColor = table.Random(GEN.hairColors).key
	}
end

function GEN.Describe(character, faction, bMask)
	local parts = {}

	if (!character) then return parts end

	faction = faction or {}

	if (!faction.noHeight) then
		local height = GEN.ClampRange("height", character:GetHeight())
		if (height) then
			parts[#parts + 1] = L("gcGenHeight", height)
		end
	end

	if (!faction.noAge and !bMask) then
		local age = GEN.ClampRange("age", character:GetAge())
		if (age) then
			parts[#parts + 1] = L("gcGenAge", age)
		end
	end

	if (!faction.noEyeColor and !bMask) then
		local eye = GEN.Name(GEN.eyeColors, character:GetEyeColor())
		if (eye) then
			parts[#parts + 1] = L("gcGenEyes", eye)
		end
	end

	if (!faction.noHairColor and !bMask) then
		local hair = GEN.Name(GEN.hairColors, character:GetHairColor())
		if (hair) then
			parts[#parts + 1] = L("gcGenHair", hair)
		end
	end

	return parts
end
