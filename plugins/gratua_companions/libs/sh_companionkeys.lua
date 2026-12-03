ix.companion = ix.companion or {}

ix.option.Add("companionMenuKey", ix.type.number, KEY_I, {
	category = "companions",
	min = 0,
	max = 200
})

if (ix.option.stored.companionMenuKey) then
	ix.option.stored.companionMenuKey.bKeybind = true
end

if (!CLIENT) then return end

function ix.companion.MenuKey()
	return ix.option.Get("companionMenuKey", KEY_I)
end
