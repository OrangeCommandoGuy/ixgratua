ix.comlink = ix.comlink or {}

local KEYS = {
	{key = "comlinkAcceptKey", default = KEY_Y},
	{key = "comlinkDeclineKey", default = KEY_N}
}

for _, entry in ipairs(KEYS) do
	ix.option.Add(entry.key, ix.type.number, entry.default, {
		category = "comlink",
		min = 0,
		max = 200
	})

	local stored = ix.option.stored[entry.key]

	if (stored) then
		stored.bKeybind = true
	end
end

if (!CLIENT) then return end

function ix.comlink.AcceptKey()
	return ix.option.Get("comlinkAcceptKey", KEY_Y)
end

function ix.comlink.DeclineKey()
	return ix.option.Get("comlinkDeclineKey", KEY_N)
end

function ix.comlink.IsPromptOpen()
	return IsValid(ix.gui.comlinkIncoming) or IsValid(ix.gui.comlinkPlate)
end

hook.Add("PlayerBindPress", "ixComlinkKeySwallow", function(client, bind, pressed)
	if (!pressed or !ix.comlink.IsPromptOpen()) then return end
	if (!bind:find("messagemode")) then return end

	local chatKey = input.GetKeyCode(input.LookupBinding("messagemode") or "")

	if (chatKey and (chatKey == ix.comlink.AcceptKey() or chatKey == ix.comlink.DeclineKey())) then
		return true
	end
end)
