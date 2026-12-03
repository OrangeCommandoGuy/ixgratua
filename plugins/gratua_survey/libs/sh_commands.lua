ix.command.Add("SurveyBuilder", {
	description = "@surveyOpenTheSurveyBuilderA",
	adminOnly = true,
	privilege = "Manage Surveys",
	OnRun = function(self, client)
		ix.survey.OpenBuilder(client)
	end
})

ix.command.Add("SurveyResults", {
	description = "@surveyOpenTheSurveyResultsPanel",
	adminOnly = true,
	privilege = "Manage Surveys",
	OnRun = function(self, client)
		ix.survey.OpenResults(client)
	end
})

ix.command.Add("SurveyEnd", {
	description = "@surveyEndASurveyEarlyId",
	adminOnly = true,
	privilege = "Manage Surveys",
	arguments = {
		bit.bor(ix.type.string, ix.type.optional)
	},
	OnRun = function(self, client, id)
		if (!id or id == "") then
			local newest
			for _, survey in pairs(ix.survey.stored) do
				if (survey:IsActive() and (!newest or survey:GetCreated() > newest:GetCreated())) then
					newest = survey
				end
			end

			if (!newest) then return L("surveyNoActiveSurveys") end
			id = newest:GetID()
		elseif (!ix.survey.stored[id]) then
			return L("surveyNoSurveyWithThatId")
		end

		ix.survey.CloseByID(id, "manual")
		return L("surveySurveyEnded")
	end
})
