local PLUGIN = PLUGIN
local BAL = ix.balance

function PLUGIN:GetHookCallPriority(name)
	return BAL.HOOK_PRIORITY[name]
end
