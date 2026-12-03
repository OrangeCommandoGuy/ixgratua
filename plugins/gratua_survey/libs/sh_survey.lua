ix.survey = ix.survey or {}
ix.survey.types = ix.survey.types or {}
ix.survey.typeList = ix.survey.typeList or {}
ix.survey.audiences = ix.survey.audiences or {}
ix.survey.audienceList = ix.survey.audienceList or {}

CAMI.RegisterPrivilege({
	Name = "Helix - Manage Surveys",
	MinAccess = "admin"
})

local CHOICE_ACCENTS = {"red", "cyan", "amber", "green", "purple"}

function ix.survey.ScaleAccent(frac)
	frac = math.Clamp(tonumber(frac) or 0, 0, 1)
	if (frac < 0.34) then return "red" end
	if (frac < 0.67) then return "amber" end
	return "green"
end

function ix.survey.CycleAccent(i)
	return CHOICE_ACCENTS[((tonumber(i) or 1) - 1) % #CHOICE_ACCENTS + 1]
end

function ix.survey.FormatNumber(n, decimals)
	n = tonumber(n) or 0
	decimals = decimals or 1
	local s = string.format("%."..decimals.."f", n)

	return (s:gsub("%.?0+$", ""))
end

function ix.survey.NewQuestion(data)
	return ix.meta.surveyquestion:New(data)
end

function ix.survey.New(data)
	return ix.meta.survey:New(data)
end

function ix.survey.SeedConfig(typeID)
	local cfg = {}
	for _, field in ipairs(ix.survey.GetType(typeID).configFields) do
		cfg[field.key] = istable(field.default) and table.Copy(field.default) or field.default
	end

	return cfg
end

local questionSeq = 0

function ix.survey.GenerateQuestionID()
	questionSeq = questionSeq + 1

	return "q"..questionSeq.."_"..string.sub(util.CRC(SysTime().."_"..questionSeq), 1, 4)
end

function ix.survey.RegisterType(id, def)
	def = def or {}
	def.id = id

	local existing = ix.survey.types[id]
	if (existing) then
		for k, v in pairs(existing) do
			if (def[k] == nil) then
				def[k] = v
			end
		end
	end

	def.order = tonumber(def.order) or 100
	def.configFields = def.configFields or {}
	def.display = def.display or "options"
	def.orientation = def.orientation or "vertical"

	if (!def.Validate) then
		def.Validate = ix.survey.DefaultValidate
	end

	ix.survey.types[id] = def

	ix.survey.typeList = {}
	for key, t in pairs(ix.survey.types) do ix.survey.typeList[#ix.survey.typeList + 1] = t end
	table.sort(ix.survey.typeList, function(a, b)
		if (a.order == b.order) then return a.id < b.id end
		return a.order < b.order
	end)

	return def
end

function ix.survey.GetType(id)
	return ix.survey.types[id] or ix.survey.types["scale"]
end

function ix.survey.GetTypes()
	return ix.survey.typeList
end

function ix.survey.DefaultValidate(question, value)
	return question:DefaultValidate(value)
end

function ix.survey.ConfigDefault(def, key)
	for _, field in ipairs(def.configFields) do
		if (field.key == key) then return field.default end
	end
end

function ix.survey.RegisterAudience(id, def)
	def = def or {}
	def.id = id
	def.order = tonumber(def.order) or 100
	ix.survey.audiences[id] = def

	ix.survey.audienceList = {}
	for key, a in pairs(ix.survey.audiences) do ix.survey.audienceList[#ix.survey.audienceList + 1] = a end
	table.sort(ix.survey.audienceList, function(a, b)
		if (a.order == b.order) then return a.id < b.id end
		return a.order < b.order
	end)

	return def
end

function ix.survey.GetAudience(id)
	return ix.survey.audiences[id] or ix.survey.audiences["all"]
end

function ix.survey.GetAudiences()
	return ix.survey.audienceList
end

ix.survey.RegisterType("scale", {
	name = "surveyScale1N",
	code = "SCALE",
	order = 1,
	numeric = true,
	display = "cells",
	orientation = "vertical",
	configFields = {
		{
			key = "scaleMax",
			kind = "number",
			label = "surveyScaleMaximum",
			sub = "SCALE MAX · 5–10",
			min = 5,
			max = 10,
			step = 1,
			default = 10
		},
		{key = "lowLabel", kind = "text", label = "surveyLowLabel", default = "Скучно"},
		{key = "highLabel", kind = "text", label = "surveyHighLabel", default = "Огонь"}
	},
	Options = function(survey)
		local max = math.Clamp(survey:GetConfig("scaleMax", 10), 2, 20)
		local out = {}
		for i = 1, max do
			out[i] = {
				value = i,
				label = tostring(i),
				accent = ix.survey.ScaleAccent((i - 1) / (max - 1))
			}
		end

		return out
	end,
	Summary = function(survey, res)
		local max = survey:GetConfig("scaleMax", 10)
		if (res.average) then
			res.headline = {
				value = ix.survey.FormatNumber(res.average),
				suffix = "/"..max,
				label = L("surveyAverage")
			}
		end

		res.notes = {
			{k = L("surveyAverage2"), v = res.average and ix.survey.FormatNumber(res.average) or "—"},
			{k = L("surveyVotes"), v = tostring(res.total)},
			{k = L("surveyTopAnswer"), v = res.top or "—"}
		}
	end
})

ix.survey.RegisterType("nps", {
	name = "surveyLoyalty",
	code = "NPS",
	order = 2,
	numeric = true,
	display = "cells",
	orientation = "vertical",
	configFields = {
		{
			key = "lowLabel",
			kind = "text",
			label = "surveyLowLabel",
			default = "Не порекомендую"
		},
		{
			key = "highLabel",
			kind = "text",
			label = "surveyHighLabel",
			default = "Точно порекомендую"
		}
	},
	Options = function(survey)
		local out = {}
		for i = 0, 10 do
			out[i + 1] = {value = i, label = tostring(i), accent = ix.survey.ScaleAccent(i / 10)}
		end

		return out
	end,
	Summary = function(survey, res, counts)
		local promoters, detractors = 0, 0
		for value, count in pairs(counts) do
			if (value >= 9) then
				promoters = promoters + count
			elseif (value <= 6) then
				detractors = detractors + count
			end
		end

		local nps = res.total > 0 and math.Round((promoters - detractors) / res.total * 100) or 0
		res.headline = {value = (nps >= 0 and "+" or "")..nps, suffix = "NPS", label = "NPS"}

		res.notes = {
			{k = "NPS", v = (nps >= 0 and "+" or "")..nps},
			{k = L("surveyPromoters"), v = res.total > 0 and math.Round(promoters / res.total * 100).."%" or "—"},
			{k = L("surveyDetractors"), v = res.total > 0 and math.Round(detractors / res.total * 100).."%" or "—"}
		}
	end
})

ix.survey.RegisterType("yesno", {
	name = "surveyYesNo",
	code = "BOOL",
	order = 3,
	numeric = true,
	display = "buttons",
	orientation = "horizontal",
	configFields = {
		{key = "yesLabel", kind = "text", label = "surveyYesText", default = "ДА"},
		{key = "noLabel", kind = "text", label = "surveyNoText", default = "НЕТ"}
	},
	Options = function(survey)
		return {
			{value = 1, label = survey:GetConfig("yesLabel", L("gcYes")), accent = "green"},
			{value = 0, label = survey:GetConfig("noLabel", L("gcNo")), accent = "red"}
		}
	end,
	Summary = function(survey, res, counts)
		local yes = counts[1] or 0
		local pct = res.total > 0 and math.Round(yes / res.total * 100) or 0
		res.headline = {
			value = pct.."%",
			suffix = survey:GetConfig("yesLabel", L("gcYes")),
			label = survey:GetConfig("yesLabel", L("gcYes"))
		}

		res.notes = {
			{k = survey:GetConfig("yesLabel", L("gcYes")), v = yes.." · "..pct.."%"},
			{
				k = survey:GetConfig("noLabel", L("gcNo")),
				v = (counts[0] or 0).." · "..(res.total > 0 and (100 - pct) or 0).."%"
			}
		}
	end
})

ix.survey.RegisterType("choice", {
	name = "surveyChoice",
	code = "CHOICE",
	order = 4,
	numeric = false,
	display = "options",
	orientation = "horizontal",
	configFields = {
		{
			key = "choices",
			kind = "choices",
			label = "surveyAnswerOptions",
			default = {"surveyOption1", "surveyOption2", "surveyOption3"}
		}
	},
	Options = function(survey)
		local choices = survey:GetConfig("choices", {})
		local out = {}
		for i, text in ipairs(choices) do
			out[i] = {
				value = i,
				label = tostring(text),
				aur = string.char(64 + math.min(i, 26)),
				accent = ix.survey.CycleAccent(i)
			}
		end

		return out
	end,
	Validate = function(survey, value)
		value = tonumber(value)

		local choices = survey:GetConfig("choices", {})
		if (value and value >= 1 and value <= #choices) then return value end

		return nil
	end,
	Summary = function(survey, res)
		res.notes = {
			{k = L("surveyTopAnswer"), v = res.top or "—"},
			{k = L("surveyVotes"), v = tostring(res.total)},
			{k = L("surveyOptions2"), v = tostring(#survey:GetConfig("choices", {}))}
		}
	end
})

ix.survey.RegisterType("pips", {
	name = "surveyPips1N",
	code = "PIPS",
	order = 5,
	numeric = true,
	display = "pips",
	orientation = "vertical",
	configFields = {
		{
			key = "pips",
			kind = "number",
			label = "surveyPipCount",
			sub = "PIP COUNT · 3–7",
			min = 3,
			max = 7,
			step = 1,
			default = 5
		},
		{key = "lowLabel", kind = "text", label = "surveyLowLabel", default = "Плохо"},
		{
			key = "highLabel",
			kind = "text",
			label = "surveyHighLabel",
			default = "Отлично"
		}
	},
	Options = function(survey)
		local count = math.Clamp(survey:GetConfig("pips", 5), 2, 12)
		local out = {}
		for i = 1, count do
			out[i] = {
				value = i,
				label = tostring(i),
				accent = ix.survey.ScaleAccent((i - 1) / (count - 1))
			}
		end

		return out
	end,
	Summary = function(survey, res)
		local count = survey:GetConfig("pips", 5)
		if (res.average) then
			res.headline = {
				value = ix.survey.FormatNumber(res.average),
				suffix = "/"..count,
				label = L("surveyAverage")
			}
		end

		res.notes = {
			{k = L("surveyAverage2"), v = res.average and ix.survey.FormatNumber(res.average) or "—"},
			{k = L("surveyVotes"), v = tostring(res.total)}
		}
	end
})

local function RealPlayers()
	local out = {}
	for _, ply in ipairs(player.GetAll()) do
		if (IsValid(ply) and ply:GetCharacter()) then
			out[#out + 1] = ply
		end
	end

	return out
end

ix.survey.RegisterAudience("all", {
	name = "surveyAllPlayers",
	code = "ALL",
	order = 1,
	GetRecipients = function(gm)
		return RealPlayers()
	end
})

ix.survey.RegisterAudience("players", {
	name = "surveyNoStaff",
	code = "PLAYERS",
	order = 2,
	GetRecipients = function(gm)
		local out = {}
		for _, ply in ipairs(RealPlayers()) do
			if (!ply:IsAdmin()) then
				out[#out + 1] = ply
			end
		end

		return out
	end
})

ix.survey.RegisterAudience("faction", {
	name = "surveyMyFaction",
	code = "FACTION",
	order = 3,
	GetRecipients = function(gm)
		if (!IsValid(gm)) then return RealPlayers() end
		local out = {}
		for _, ply in ipairs(RealPlayers()) do
			if (ply:Team() == gm:Team()) then
				out[#out + 1] = ply
			end
		end

		return out
	end
})

ix.survey.RegisterAudience("test", {
	name = "surveyOnlyMe",
	code = "SELF",
	order = 9,
	GetRecipients = function(gm)
		return IsValid(gm) and {gm} or {}
	end
})
