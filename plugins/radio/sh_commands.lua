ix.command.Add("CharAddRadioChannel", {
	description = "@cmdCharAddRadioChannel",
	privilege = "Manage Radio",
	adminOnly = true,
	arguments = {
		ix.type.player,
		ix.type.string
	},
	OnRun = function(self, client, target, channelID)
		local channel = ix.radio:FindByID(channelID)
		if (channel) then
			ix.radio:AddPlayerChannelSubscription(target, channel.uniqueID)

			client:NotifyLocalized("radioSubbed", target:Name(), channel.name)
			target:NotifyLocalized("radioSubbedT", channel.name, client:Name())
		else
			return "@radioChannelNotExist"
		end
	end
})

ix.command.Add("CharRemoveRadioChannel", {
	description = "@cmdCharRemoveRadioChannel",
	privilege = "Manage Radio",
	adminOnly = true,
	arguments = {
		ix.type.player,
		ix.type.string
	},
	OnRun = function(self, client, target, channelID)
		local channel = ix.radio:FindByID(channelID)
		if (channel) then
			ix.radio:RemovePlayerChannelSubscription(target, channel.uniqueID)

			client:NotifyLocalized("radioUnsubbed", target:Name(), channel.name)
			target:NotifyLocalized("radioUnsubbedT", channel.name, client:Name())
		else
			return "@radioChannelNotExist"
		end
	end
})

ix.command.Add("SC", {
	description = "@cmdSC",
	alias = "SetChannel",
	arguments = ix.type.text,
	privilege = "Radio Use",
	OnRun = function(self, client, text)
		text = text:Trim()

		local character = client:GetCharacter()
		local channels = ix.radio:GetAllChannelsFromChar(character)

		for _, v in ipairs(channels) do
			if (v == text) then
				character:SetRadioChannel(v)
				client:NotifyLocalized("radioSetChannel", v)
				return
			end
		end

		local shortest = nil
		for _, v in ipairs(channels) do
			local channel = ix.radio:FindByID(v)
			if (string.find(v, text, 1, true)
				or string.find(channel.name, text, 1, true)) then
				if (!shortest or string.utf8len(shortest) > string.utf8len(v)) then
					shortest = channel.uniqueID
				end
			end
		end

		local channel = ix.radio:FindByID(shortest)
		if (channel) then
			character:SetRadioChannel(channel.uniqueID)
			client:NotifyLocalized("radioSetChannel", channel.name)
			return
		end

		client:NotifyLocalized("radioChannelNotExist")
	end
})

ix.command.Add("Radio", {
	alias = "R",
	arguments = ix.type.text,
	privilege = "Radio Use",
	combineBeep = true,
	OnRun = function(self, client, text)
		return ix.radio:SayOnRadio(client, text, ix.radio.types.talk)
	end
})

ix.command.Add("RadioWhisper", {
	alias = "RW",
	arguments = ix.type.text,
	privilege = "Radio Use",
	combineBeep = true,
	OnRun = function(self, client, text)
		return ix.radio:SayOnRadio(client, text, ix.radio.types.whisper)
	end
})

ix.command.Add("RadioYell", {
	alias = "RY",
	arguments = ix.type.text,
	privilege = "Radio Use",
	combineBeep = true,
	OnRun = function(self, client, text)
		return ix.radio:SayOnRadio(client, text, ix.radio.types.yell)
	end
})
