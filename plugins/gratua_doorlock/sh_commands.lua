local PLUGIN = PLUGIN
local actions = {"Spawn", "Edit", "Select", "Link", "Unlink", "Lock", "Unlock", "Delete"}

for _, action in ipairs(actions) do
	ix.command.Add("DoorLock"..action, {
		description = "@cmdDoorLock"..action,
		adminOnly = true,
		privilege = "Manage Door Locks",
		OnCheckAccess = function(self, client)
			return IsValid(client) and client:IsAdmin()
		end,
		OnRun = function(self, client)
			if (SERVER) then
				return PLUGIN:RunDoorlockCommand(client, action)
			end
		end
	})
end