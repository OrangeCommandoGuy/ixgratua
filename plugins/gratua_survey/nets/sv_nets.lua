netstream.Hook("ixSurveyPublish", function(client, def)
	if (!ix.survey.CanManage(client) or !istable(def)) then return end
	ix.survey.Publish(client, def)
end)

netstream.Hook("ixSurveyRespond", function(client, id, answers, comment)
	if (!isstring(id) or !istable(answers)) then return end
	ix.survey.HandleResponse(client, id, answers, comment)
end)

netstream.Hook("ixSurveyWatch", function(client, id)
	if (!isstring(id)) then return end
	ix.survey.AddViewer(client, id)
end)

netstream.Hook("ixSurveyUnwatch", function(client, id)
	ix.survey.RemoveViewer(client, isstring(id) and id or nil)
end)

netstream.Hook("ixSurveyEnd", function(client, id)
	if (!ix.survey.CanManage(client) or !isstring(id)) then return end
	ix.survey.CloseByID(id, "manual")
end)

netstream.Hook("ixSurveyDelete", function(client, id)
	if (!ix.survey.CanManage(client) or !isstring(id)) then return end
	ix.survey.Delete(id)
end)

netstream.Hook("ixSurveyClone", function(client, id)
	if (!ix.survey.CanManage(client) or !isstring(id)) then return end

	local survey = ix.survey.stored[id]
	if (!survey) then return end

	ix.survey.OpenBuilder(client, survey)
end)
