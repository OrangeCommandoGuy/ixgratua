ix.command.Add("Event", {
	description = "@cmdEvent",
	arguments = ix.type.text,
	privilege = "Event",
	OnRun = function(self, client, message)
		local doubleCommand = false

		if (string.Left(string.lower(message), 6) == "/event") then
			doubleCommand = true

			message = string.Right(message, #message - 7)
		elseif (string.Left(string.lower(message), 5) == "event") then
			doubleCommand = true

			message = string.Right(message, #message - 6)
		end

		if (doubleCommand) then
			client:NotifyLocalized("textDoubleCommand", "/Event")
		end

		ix.chat.Send(client, "event", message)
	end
})

do
	ix.command.Add("CharSearch", {
		description = "@cmdCharSearch",
		OnCheckAccess = function(self, client)
			if (client:IsRestricted()) then
				return false, "@notNow"
			end

			return true
		end,
		OnRun = function(self, client)
			local data = {}
			data.start = client:GetShootPos()
			data.endpos = data.start + client:GetAimVector() * 96
			data.filter = client

			local target = util.TraceLine(data).Entity
			local isRagdoll = false

			if (target:IsRagdoll() and target.ixPlayer) then
				target = target.ixPlayer
				isRagdoll = true
			end

			if (IsValid(target) and target:IsPlayer()) then
				if (target:IsRestricted() or isRagdoll) then
					Schema:SearchPlayer(client, target)
				elseif (!IsValid(target.ixSearchRequest)) then
					if (!client.ixLastSearchRequest or client.ixLastSearchRequest.target != target) then
						client.ixLastSearchRequest = {
							target = target,
							time = 0,
							count = 1
						}
					elseif (count == 1) then
						if (os.time() < client.ixLastSearchRequest.time) then
							client.ixLastSearchRequest.count = 2
						end
					elseif (count == 2) then
						if (os.time() < client.ixLastSearchRequest.time) then
							client:NotifyLocalized("searchWaitThird")
							return
						end
					end
					client.ixLastSearchRequest.time = os.time() + 15

					client:NotifyLocalized("searchRequestSent")
					netstream.Start(target, "SearchRequest", client)
					target.ixSearchRequest = client
				else
					return "@notNow"
				end
			else
				return "@plyNotValid"
			end
		end
	})
end

ix.command.Add("CharFallOver", {
	description = "@cmdCharFallOver",
	arguments = bit.bor(ix.type.number, ix.type.optional),
	OnRun = function(self, client, time)
		if (!client:Alive() or client:GetMoveType() == MOVETYPE_NOCLIP) then
			return "@notNow"
		end

		if (hook.Run("PlayerCanFallOver", client) == false) then
			return "@notNow"
		end

		if (time and time > 0) then
			time = math.Clamp(time, 1, 60)
		end

		if (!IsValid(client.ixRagdoll)) then
			client:SetRagdolled(true, time)
		end
	end
})

ix.command.Add("ListColors", {
	description = "@cmdListColors",
	OnRun = function(self, client)
		client:SendLua([[for colorName, color in pairs(Schema.colors) do MsgC(color, "██████████ " .. colorName:upper() .. "\n") end]])

		return "@ColorsPrinted"
	end
})

ix.command.Add("PlyNotify", {
	description = "@cmdPlyNotify",
	adminOnly = true,
	arguments = {
		ix.type.player,
		ix.type.text
	},
	OnRun = function(self, client, target, notification)
		target:Notify(notification)

		return "@notificationSent"
	end
})

ix.command.Add("WhisperDirect", {
	alias = {"WD"},
	description = "@cmdWD",
	combineBeep = true,
	arguments = {
		ix.type.string,
		ix.type.text
	},
	OnRun = function(self, client, target, text)
		if (target == "@") then
			local traceEnt = client:GetEyeTraceNoCursor().Entity

			if (traceEnt and traceEnt:IsPlayer()) then
				target = traceEnt
			end
		else
			target = ix.util.FindPlayer(target)
		end

		if (!target or isstring(target)) then
			return "@charNoExist"
		end

		if (target:GetPos():Distance(client:GetPos()) <= ix.config.Get("chatRange", 280) * 0.25) then
			ix.chat.Send(client, "wd", text, false, {client, target}, {target = target})
		else
			return "@targetTooFar"
		end
	end
})

ix.command.Add("UnStuck", {
	description = "@cmdUnstuck",
	OnRun = function(self, client)
		local curTime = CurTime()
		local nextCommandUse = client:GetLocalVar("nextUnstuck", 0)

		if (nextCommandUse > curTime) then return "@unstuckCooldown" end

		local operators = {"+", "-", "*"}

		local unstuckNumberOne = math.random(1, 100)
		local unstuckNumberTwo = math.random(1, 100)
		local unstuckOperator = operators[math.random(1, 3)]
		local problem = unstuckNumberOne.." "..unstuckOperator.." "..unstuckNumberTwo

		client:RequestString(L("unstuckTitle"), L("unstuckPrompt", problem), function(text)
			if (text) then
				text = tonumber(text)
			end

			if (text and isnumber(text)) then
				local answer = 0

				if (unstuckOperator == "+") then
					answer = unstuckNumberOne + unstuckNumberTwo
				elseif (unstuckOperator == "-") then
					answer = unstuckNumberOne - unstuckNumberTwo
				else
					answer = unstuckNumberOne * unstuckNumberTwo
				end

				if (text == answer) then
					for _, player in ipairs(player.GetAll()) do
						if (player:IsAdmin()) then
							player:ChatNotifyLocalized("unstuckAdmins", client:GetName(), client:SteamName(), client:GetArea())
						end
					end

					client:NotifyLocalized("unstuckPlayer")

					client:Spawn()
					client:SetLocalVar("nextUnstuck", curTime + 3600)
				else
					client:NotifyLocalized("unstuckAnswerIncorrect")
				end
			else
				client:NotifyLocalized("unstuckAnswerInvalid")
			end
		end, "")
	end
})

ix.command.Add("Dossier", {
	description = "@cmdDossier",
	OnRun = function(self, client)
		local target = client:GetEyeTrace().Entity
		local character = IsValid(target) and target:IsPlayer() and target:GetCharacter()

		if (!character or client:GetPos():DistToSqr(target:GetPos()) > 160 * 160) then
			character = client:GetCharacter()
			target = client
		end

		if (!character) then
			return "@noChar"
		end

		netstream.Start(client, "ixGratuaDossier", target)
	end
})

ix.command.Add("BotAdd", {
	description = "@cmdBotAdd",
	adminOnly = true,
	OnRun = function(self, client)
		if (#player.GetAll() >= game.MaxPlayers()) then
			return "@botAddFull"
		end

		RunConsoleCommand("bot")

		return "@botAdded"
	end
})
