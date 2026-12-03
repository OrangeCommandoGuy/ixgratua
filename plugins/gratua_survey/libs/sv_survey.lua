local PLUGIN = PLUGIN

ix.survey.stored = ix.survey.stored or {}
ix.survey.dbIDs = ix.survey.dbIDs or {}
ix.survey.viewers = ix.survey.viewers or {}

function ix.survey.CanManage(client)
	return IsValid(client) and CAMI.PlayerHasAccess(client, "Helix - Manage Surveys")
end

function ix.survey.GenerateID()
	return os.time()..string.sub(util.CRC(SysTime().."_"..math.random(1, 1e9)), 1, 6)
end

function ix.survey.Notify(client, message, bError)
	if (!IsValid(client)) then return end
	client:Notify((bError and "✕ " or "")..message)
end

function ix.survey.RecipientPlayers(survey)
	return survey:GetRecipientPlayers()
end

function ix.survey.SanitizeConfig(typeID, config)
	local def = ix.survey.GetType(typeID)
	config = istable(config) and config or {}

	local clean = {}
	for _, field in ipairs(def.configFields) do
		local value = config[field.key]

		if (field.kind == "number") then
			value = tonumber(value) or field.default or 0
			if (field.min) then
				value = math.max(field.min, value)
			end

			if (field.max) then
				value = math.min(field.max, value)
			end
			local step = field.step or 1
			value = math.Round(value / step) * step
		elseif (field.kind == "text") then
			value = string.sub(tostring(value != nil and value or field.default or ""), 1, 80)
		elseif (field.kind == "choices") then
			local list = {}
			if (istable(value)) then
				local maxChoices = ix.config.Get("surveyMaxChoices", 8)
				for _, item in ipairs(value) do
					local text = string.sub(string.Trim(tostring(item)), 1, 80)
					if (text != "") then
						list[#list + 1] = text
					end
					if (#list >= maxChoices) then break end
				end
			end

			if (#list < 2) then
				list = field.default or {L("surveyOption1"), L("surveyOption2")}
			end
			value = list
		else
			value = config[field.key]
		end

		clean[field.key] = value
	end

	return clean
end

function ix.survey.SanitizeQuestions(rawList)
	rawList = istable(rawList) and rawList or {}

	local out = {}
	for _, raw in ipairs(rawList) do
		if (istable(raw)) then
			local typeID = ix.survey.types[raw.type] and raw.type or "scale"
			out[#out + 1] = {
				id = "q"..(#out + 1),
				text = string.sub(tostring(raw.text or ""), 1, 400),
				type = typeID,
				config = ix.survey.SanitizeConfig(typeID, raw.config)
			}
		end

		if (#out >= 30) then break end
	end

	if (#out == 0) then
		out[1] = {id = "q1", text = "", type = "scale", config = ix.survey.SeedConfig("scale")}
	end

	return out
end

function ix.survey.Publish(client, def)
	if (!ix.survey.CanManage(client)) then return end
	if (!istable(def)) then return end

	local audienceID = ix.survey.audiences[def.audience] and def.audience or "all"
	local audience = ix.survey.GetAudience(audienceID)

	local recipients = {}
	for _, ply in ipairs(audience.GetRecipients(client) or {}) do
		if (IsValid(ply)) then
			recipients[#recipients + 1] = ply:SteamID64()
		end
	end

	if (#recipients == 0) then
		ix.survey.Notify(client, L("surveyNoRecipientsForTheSelected", client), true)
		return
	end

	local settings = istable(def.settings) and def.settings or {}
	local character = client:GetCharacter()

	local survey = ix.survey.New({
		id = ix.survey.GenerateID(),
		title = string.sub(tostring(def.title or L("surveySurvey", client)), 1, 120),
		questions = ix.survey.SanitizeQuestions(def.questions),
		settings = {
			anon = settings.anon != false,
			results = settings.results != false,
			comment = settings.comment == true,
			required = settings.required == true
		},
		timer = math.Clamp(tonumber(def.timer) or ix.config.Get("surveyDefaultTimer", 60), 0, 3600),
		audience = audienceID,
		author = client:SteamID64(),
		authorName = character and character:GetName() or client:Nick(),
		tag = ix.config.Get("surveyGMTag", L("surveyGameMasterSurvey", client)),
		created = os.time(),
		closed = 0,
		recipients = recipients,
		responses = {}
	})

	ix.survey.stored[survey.id] = survey
	ix.survey.Save(survey)
	ix.survey.Broadcast(survey)
	ix.survey.ScheduleClose(survey)
	ix.survey.PruneHistory()

	ix.survey.Notify(client, L("surveySurveyOnAirRecipientsS", client, #recipients))
	return survey
end

function ix.survey.Broadcast(survey)
	local players = ix.survey.RecipientPlayers(survey)
	if (#players > 0) then
		netstream.Start(players, "ixSurveyShow", survey:GetClientPayload())
	end
end

function ix.survey.ScheduleClose(survey)
	local timerName = "ixSurveyClose_"..survey.id
	timer.Remove(timerName)

	local seconds = survey:GetTimer()
	if (seconds > 0) then
		timer.Create(timerName, seconds, 1, function()
			ix.survey.CloseByID(survey.id, "timeout")
		end)
	end
end

function ix.survey.HandleResponse(client, id, answers, comment)
	local survey = ix.survey.stored[id]
	if (!survey) then return end

	local ok, reason = survey:AddResponse(client, answers, comment)
	netstream.Start(client, "ixSurveyAck", id, ok == true, reason or "")

	if (!ok) then return end

	ix.survey.MarkDirty(survey)
	ix.survey.PushResults(survey)

	if (survey:GetResponseCount() >= survey:GetRecipientCount()) then
		ix.survey.CloseByID(id, "complete")
	end
end

function ix.survey.CloseByID(id, why)
	local survey = ix.survey.stored[id]
	if (!survey or !survey:IsActive()) then return end

	survey:Close()
	timer.Remove("ixSurveyClose_"..id)
	timer.Remove("ixSurveyDirty_"..id)
	ix.survey.Save(survey)

	local recipients = ix.survey.RecipientPlayers(survey)
	if (#recipients > 0) then
		netstream.Start(recipients, "ixSurveyClose", id)
	end

	if (survey:ShowsResults()) then
		local respondents = {}
		for _, ply in ipairs(recipients) do
			if (survey:HasResponded(ply:SteamID64())) then
				respondents[#respondents + 1] = ply
			end
		end

		if (#respondents > 0) then
			netstream.Start(respondents, "ixSurveyOutcome", id, survey:GetResults())
		end
	end

	ix.survey.PushResults(survey)
end

function ix.survey.AddViewer(client, id)
	if (!ix.survey.CanManage(client)) then return end
	local survey = ix.survey.stored[id]
	if (!survey) then return end

	ix.survey.viewers[id] = ix.survey.viewers[id] or {}
	ix.survey.viewers[id][client] = true
	netstream.Start(client, "ixSurveyResults", id, survey:GetResults(true))
end

function ix.survey.RemoveViewer(client, id)
	if (id) then
		if (ix.survey.viewers[id]) then
			ix.survey.viewers[id][client] = nil
		end
	else
		for _, set in pairs(ix.survey.viewers) do set[client] = nil end
	end
end

function ix.survey.PushResults(survey)
	local set = ix.survey.viewers[survey.id]
	if (!set) then return end

	local results = survey:GetResults(true)
	for client in pairs(set) do
		if (IsValid(client)) then
			netstream.Start(client, "ixSurveyResults", survey.id, results)
		else
			set[client] = nil
		end
	end
end

function ix.survey.OpenBuilder(client, source)
	if (!ix.survey.CanManage(client)) then return end

	local counts = {}
	for _, audience in ipairs(ix.survey.GetAudiences()) do
		counts[audience.id] = #(audience.GetRecipients(client) or {})
	end

	local character = client:GetCharacter()
	netstream.Start(client, "ixSurveyOpenBuilder", {
		audiences = counts,
		online = #(ix.survey.GetAudience("all").GetRecipients(client) or {}),
		defaultTimer = ix.config.Get("surveyDefaultTimer", 60),
		maxChoices = ix.config.Get("surveyMaxChoices", 8),
		gmName = character and character:GetName() or client:Nick(),
		tag = ix.config.Get("surveyGMTag", L("surveyGameMasterSurvey", client)),
		sample = source and source:GetBuilderSample() or nil
	})
end

function ix.survey.OpenResults(client)
	if (!ix.survey.CanManage(client)) then return end

	local list = {}
	for _, survey in pairs(ix.survey.stored) do
		list[#list + 1] = survey:GetSummary()
	end
	table.sort(list, function(a, b) return a.created > b.created end)

	netstream.Start(client, "ixSurveyOpenResults", list)
end

function ix.survey.Save(survey)
	local id = survey:GetID()
	local json = util.TableToJSON(survey:GetSaveData())

	if (ix.survey.dbIDs[id]) then
		local query = mysql:Update("ix_surveys")
		query:Update("author", survey.author or "")
		query:Update("created", survey:GetCreated())
		query:Update("closed", survey:GetClosed())
		query:Update("data", json)
		query:Where("id", id)
		query:Execute()
	else
		ix.survey.dbIDs[id] = true

		local query = mysql:Insert("ix_surveys")
		query:Insert("id", id)
		query:Insert("author", survey.author or "")
		query:Insert("created", survey:GetCreated())
		query:Insert("closed", survey:GetClosed())
		query:Insert("data", json)
		query:Execute()
	end
end

function ix.survey.MarkDirty(survey)
	timer.Create("ixSurveyDirty_"..survey.id, 0.6, 1, function()
		if (ix.survey.stored[survey.id]) then
			ix.survey.Save(survey)
		end
	end)
end

function ix.survey.Delete(id)
	ix.survey.stored[id] = nil
	ix.survey.viewers[id] = nil
	timer.Remove("ixSurveyClose_"..id)
	timer.Remove("ixSurveyDirty_"..id)

	if (ix.survey.dbIDs[id]) then
		ix.survey.dbIDs[id] = nil

		local query = mysql:Delete("ix_surveys")
		query:Where("id", id)
		query:Execute()
	end
end

function ix.survey.PruneHistory()
	local keep = ix.config.Get("surveyHistory", 40)

	local closed = {}
	for _, survey in pairs(ix.survey.stored) do
		if (!survey:IsActive()) then
			closed[#closed + 1] = survey
		end
	end

	if (#closed <= keep) then return end

	table.sort(closed, function(a, b) return a:GetClosed() > b:GetClosed() end)
	for i = keep + 1, #closed do
		ix.survey.Delete(closed[i]:GetID())
	end
end

function ix.survey.LoadFromDB()
	local query = mysql:Select("ix_surveys")
	query:Callback(function(result)
		if (istable(result)) then
			for _, row in ipairs(result) do
				local data = row.data and util.JSONToTable(row.data)
				if (istable(data)) then
					ix.survey.dbIDs[row.id] = true

					local survey = ix.survey.New(data)
					ix.survey.stored[survey.id] = survey
					if (survey:IsActive()) then
						ix.survey.ScheduleClose(survey)
					end
				end
			end
		end

		ix.survey.PruneHistory()
	end)
	query:Execute()
end

function PLUGIN:DatabaseConnected()
	local query = mysql:Create("ix_surveys")
	query:Create("id", "VARCHAR(255) NOT NULL")
	query:Create("author", "VARCHAR(32)")
	query:Create("created", "INT(11)")
	query:Create("closed", "INT(11)")
	query:Create("data", "LONGTEXT")
	query:PrimaryKey("id")
	query:Callback(function() ix.survey.LoadFromDB() end)
	query:Execute()
end

function PLUGIN:PlayerLoadedCharacter(client, character)
	timer.Simple(2, function()
		if (!IsValid(client)) then return end
		local steamID = client:SteamID64()

		for _, survey in pairs(ix.survey.stored) do
			if (survey:IsActive() and survey:IsRecipient(steamID) and !survey:HasResponded(steamID)) then
				netstream.Start(client, "ixSurveyShow", survey:GetClientPayload())
			end
		end
	end)
end

function PLUGIN:PlayerDisconnected(client)
	ix.survey.RemoveViewer(client)
end
