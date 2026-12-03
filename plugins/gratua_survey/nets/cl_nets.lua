netstream.Hook("ixSurveyOpenBuilder", function(context)
	ix.survey.OpenBuilder(context)
end)

netstream.Hook("ixSurveyOpenResults", function(list)
	ix.survey.OpenResults(list)
end)

netstream.Hook("ixSurveyShow", function(payload)
	ix.survey.ShowPoll(payload)
end)

netstream.Hook("ixSurveyClose", function(id)
	ix.survey.ClosePoll(id)
end)

netstream.Hook("ixSurveyOutcome", function(id, results)
	ix.survey.ShowOutcome(id, results)
end)

netstream.Hook("ixSurveyResults", function(id, results)
	ix.survey.UpdateResults(id, results)
end)

netstream.Hook("ixSurveyAck", function(id, ok, reason)
	ix.survey.OnAck(id, ok, reason)
end)
