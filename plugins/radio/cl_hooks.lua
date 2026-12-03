local PLUGIN = PLUGIN
local ix = ix

CHAT_RECOGNIZED = CHAT_RECOGNIZED or {}

local LocalPlayer = LocalPlayer
local IsValid = IsValid
local draw = draw

local mainColor = Color(223, 62, 50)

net.Receive("ixRadioChannels", function(len)
	local id = net.ReadUInt(32)
	local character = ix.char.loaded[id]
	local channels = {}

	local total = net.ReadUInt(16)
	for _ = 1, total do
		channels[#channels + 1] = net.ReadString()
	end

	character.vars.radioChannels = channels
end)

function PLUGIN:InitializedPlugins()
	CHAT_RECOGNIZED["radio"] = true
	CHAT_RECOGNIZED["radio_eavesdrop"] = true
	CHAT_RECOGNIZED["radio_eavesdrop_yell"] = true
end
