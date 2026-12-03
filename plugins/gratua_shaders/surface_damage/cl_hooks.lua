local PLUGIN = PLUGIN
local SWEEP_INTERVAL = 0.25

local function Sweep()
	ix.surfaceDamage.Tick()
end

timer.Create("ixSurfaceDamage.Sweep", SWEEP_INTERVAL, 0, Sweep)

function PLUGIN:PostCleanupMap()
	ix.surfaceDamage.StopDemo()
	ix.surfaceDamage.Clear()
	ix.surfaceDamage.ResetRenderer()
end
