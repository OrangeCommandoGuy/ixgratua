local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Sit Helper"
PLUGIN.author = "Naast"
PLUGIN.description = "A pose entry on the hand wheel: browse every registered act by category with a live preview of your own character, then place yourself into the chosen pose through the placement API."

ix.util.Include("sv_pose.lua")
ix.util.Include("cl_pose.lua")

function PLUGIN:PostSetupActs()
	local act = ix.plugin.Get("act")

	if (!act or !isfunction(act.PostSetupActs)) then
		return
	end

	for name in pairs(ix.act.stored) do
		if (!ix.command.list["act"..name:lower()]) then
			act:PostSetupActs()

			return
		end
	end
end
