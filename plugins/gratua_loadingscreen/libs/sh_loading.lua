ix.config.Add("loadingSession", "ORDO · 07", "Метка сеанса на экране загрузки.", nil, {
	category = "loadLoadingScreen"
})

ix.command.Add("LoadingTest", {
	description = "@loadShowYourselfTheLoadingScreen",
	adminOnly = true,
	arguments = bit.bor(ix.type.number, ix.type.optional),
	OnRun = function(self, client, seconds)
		if (SERVER) then
			client:SendLoadingScreen()

			timer.Simple(math.Clamp(seconds or 6, 1, 120), function()
				if (IsValid(client)) then
					client:FinishLoading()
				end
			end)
		end
	end
})
