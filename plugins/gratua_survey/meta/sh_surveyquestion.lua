local QUESTION = ix.meta.surveyquestion or {}
QUESTION.__index = QUESTION

function QUESTION:New(data)
	data = data or {}
	data.config = istable(data.config) and data.config or {}

	return setmetatable(data, self)
end

function QUESTION:GetID() return self.id end
function QUESTION:GetText() return tostring(self.text != nil and self.text or "") end
function QUESTION:GetTypeID() return ix.survey.types[self.type] and self.type or "scale" end
function QUESTION:GetTypeDef() return ix.survey.GetType(self.type) end
function QUESTION:GetOptions() return self:GetTypeDef().Options(self) end

function QUESTION:GetConfig(key, default)
	local value = self.config and self.config[key]
	if (value != nil) then return value end

	local fallback = ix.survey.ConfigDefault(self:GetTypeDef(), key)
	if (fallback != nil) then return fallback end
	return default
end

function QUESTION:Validate(value)
	return self:GetTypeDef().Validate(self, value)
end

function QUESTION:DefaultValidate(value)
	local def = self:GetTypeDef()
	if (def.numeric) then
		value = tonumber(value)
	end
	if (value == nil) then return nil end

	for _, opt in ipairs(def.Options(self)) do
		if (opt.value == value) then return value end
	end

	return nil
end

function QUESTION:Aggregate(answers)
	local def = self:GetTypeDef()
	local options = def.Options(self)
	local counts, voters, total, sum, numericTotal = {}, {}, 0, 0, 0

	for _, answer in ipairs(answers) do
		local value = answer.value
		counts[value] = (counts[value] or 0) + 1

		if (answer.name) then
			voters[value] = voters[value] or {}
			voters[value][#voters[value] + 1] = answer.name
		end
		total = total + 1
		if (def.numeric and isnumber(value)) then
			sum = sum + value
			numericTotal = numericTotal + 1
		end
	end

	local maxCount = 1
	for _, opt in ipairs(options) do maxCount = math.max(maxCount, counts[opt.value] or 0) end

	local bars, top, topCount = {}, nil, -1
	for _, opt in ipairs(options) do
		local count = counts[opt.value] or 0
		local list = voters[opt.value]
		if (list) then
			table.sort(list)
		end
		bars[#bars + 1] = {
			label = opt.label,
			aur = opt.aur,
			value = opt.value,
			count = count,
			frac = count / maxCount,
			pct = total > 0 and math.Round(count / total * 100) or 0,
			accent = opt.accent or "red",
			voters = list
		}
		if (count > topCount) then
			top, topCount = opt.label, count
		end
	end

	local results = {
		id = self:GetID(),
		text = self:GetText(),
		type = self.type,
		typeCode = def.code,
		total = total,
		average = (def.numeric and numericTotal > 0) and (sum / numericTotal) or nil,
		orientation = def.orientation,
		bars = bars,
		top = total > 0 and top or nil,
		notes = {}
	}

	if (def.Summary) then
		def.Summary(self, results, counts)
	end
	return results
end

ix.meta.surveyquestion = QUESTION
