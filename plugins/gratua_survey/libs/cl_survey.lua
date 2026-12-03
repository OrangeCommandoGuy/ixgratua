ix.survey = ix.survey or {}

function ix.survey.FadeIn(panel, delay, duration)
	if (!IsValid(panel)) then return end
	panel:SetAlpha(0)
	panel:AlphaTo(255, duration or 0.26, delay or 0)
end

function ix.survey.FadeOutRemove(panel, duration, onDone)
	if (!IsValid(panel)) then
		if (onDone) then
			onDone()
		end

		return
	end
	panel:AlphaTo(0, duration or 0.18, 0, function()
		if (IsValid(panel)) then
			panel:Remove()
		end

		if (onDone) then
			onDone()
		end
	end)
end

function ix.survey.StaggerChildren(scroll, step, cap)
	if (!IsValid(scroll)) then return end
	local canvas = scroll.GetCanvas and scroll:GetCanvas() or scroll
	if (!IsValid(canvas)) then return end

	step = step or 0.02
	for i, child in ipairs(canvas:GetChildren()) do
		ix.survey.FadeIn(child, math.min((i - 1) * step, cap or 0.5), 0.24)
	end
end

function ix.survey.SetBarTip(bar)
	if (!bar or !bar.voters or #bar.voters == 0) then return end

	local lines = {}
	for i = 1, math.min(#bar.voters, 18) do lines[#lines + 1] = bar.voters[i] end
	if (#bar.voters > 18) then
		lines[#lines + 1] = L("surveyAndSMore", (#bar.voters - 18))
	end

	ix.survey.hoverTip = {t = CurTime(), title = bar.label.." · "..#bar.voters, lines = lines}
end

function ix.survey.Intro(start, delay, duration)
	if (!start) then return 1, 0 end
	local t = math.Clamp((CurTime() - start - (delay or 0)) / (duration or 0.3), 0, 1)
	local e = 1 - (1 - t) * (1 - t) * (1 - t)
	return e, (1 - e) * ix.gratua.Scale(14)
end

function ix.survey.ShowPoll(payload)
	if (!istable(payload)) then return end

	if (!IsValid(ix.gui.surveyPoll)) then
		ix.gui.surveyPoll = vgui.Create("ixSurveyPoll")
	end
	ix.gui.surveyPoll:Enqueue(payload)
end

function ix.survey.ClosePoll(id)
	if (IsValid(ix.gui.surveyPoll)) then
		ix.gui.surveyPoll:OnSurveyClosed(id)
	end
end

function ix.survey.ShowOutcome(id, results)
	if (IsValid(ix.gui.surveyPoll)) then
		ix.gui.surveyPoll:ShowOutcome(id, results)
	end
end

function ix.survey.OnAck(id, ok, reason)
	if (IsValid(ix.gui.surveyPoll)) then
		ix.gui.surveyPoll:OnAck(id, ok, reason)
	end
end

function ix.survey.OpenBuilder(context)
	if (IsValid(ix.gui.surveyBuilder)) then
		ix.gui.surveyBuilder:Remove()
	end
	ix.gui.surveyBuilder = vgui.Create("ixSurveyBuilder")
	ix.gui.surveyBuilder:SetContext(context)
end

function ix.survey.OpenResults(list)
	if (IsValid(ix.gui.surveyResults)) then
		ix.gui.surveyResults:Remove()
	end
	ix.gui.surveyResults = vgui.Create("ixSurveyResults")
	ix.gui.surveyResults:SetList(list)
end

function ix.survey.UpdateResults(id, results)
	if (IsValid(ix.gui.surveyResults)) then
		ix.gui.surveyResults:OnResults(id, results)
	end
end
