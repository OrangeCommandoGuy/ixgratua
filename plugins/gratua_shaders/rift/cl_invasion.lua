local PLUGIN = PLUGIN
local TRACE_BUDGET = 4
local OWNER_LIMIT = 32
local INACTIVE_GAP = 0.25
local MAIN_VIEW = VIEW_MAIN or 0

if (ix.rift.ClearInvasion) then
	ix.rift.ClearInvasion()
end

local tracked = {}
local selected = {}
local lastFrame = -1
local lastDrawTime = 0
local lastError
local material = CreateMaterial("ixRiftInvasionOpaque", "UnlitGeneric", {
	["$basetexture"] = "color/white",
	["$vertexcolor"] = "1",
	["$vertexalpha"] = "0",
	["$translucent"] = "0",
	["$ignorez"] = "0"
})

local function Allowed()
	return PLUGIN:GetOption("rift.enabled", true) and PLUGIN:GetOption("rift.structures", true)
		and system.HasFocus() and !(ix.shadermask and ix.shadermask.Suppressed())
end

function ix.rift.ClearInvasion(clearLayout)
	if (clearLayout == nil) then
		clearLayout = true
	end

	for volume in pairs(tracked) do
		volume:StopInvasion(clearLayout)

		if (clearLayout) then
			tracked[volume] = nil
		end
	end

	for index = #selected, 1, -1 do
		selected[index] = nil
	end

	if (clearLayout) then
		lastFrame = -1
	end
end

local function Sweep()
	for volume in pairs(tracked) do
		if (!rawequal(ix.rift.stored[volume.id], volume)) then
			volume:StopInvasion(true)
			tracked[volume] = nil
		elseif (!volume.enabled or volume.intensity <= 0) then
			volume:StopInvasion(false)
		end
	end
end

local function SelectVolumes(origin, forward, maximumSqr, limit)
	for index = #selected, 1, -1 do
		selected[index] = nil
	end

	for _, volume in pairs(ix.rift.stored) do
		if (volume.enabled and volume.intensity > 0) then
			local distance = volume:DistanceSqr(origin)
			local mins, maxs = volume.mins, volume.maxs
			local x = forward.x >= 0 and maxs.x or mins.x
			local y = forward.y >= 0 and maxs.y or mins.y
			local z = forward.z >= 0 and maxs.z or mins.z
			local facing = (x - origin.x) * forward.x + (y - origin.y) * forward.y
				+ (z - origin.z) * forward.z

			if (distance <= maximumSqr and facing > 0) then
				volume.invasionDistance = distance
				local position = #selected + 1

				for index = 1, #selected do
					local other = selected[index]

					if (distance < other.invasionDistance
						or distance == other.invasionDistance and volume.id < other.id) then
						position = index
						break
					end
				end

				if (position <= limit) then
					table.insert(selected, position, volume)
					selected[limit + 1] = nil
				end
			end
		end
	end

	for volume in pairs(tracked) do
		tracked[volume] = false
	end

	for index = 1, #selected do
		tracked[selected[index]] = true
	end

	for volume, active in pairs(tracked) do
		if (!active) then
			volume:StopInvasion(false)
		end
	end
end

local function DrawSelected(now, origin, forward, audioAllowed, maximum)
	local remaining = TRACE_BUDGET

	for index = 1, #selected do
		selected[index]:GenerateInvasion(0)
	end

	for _ = 1, TRACE_BUDGET do
		for index = 1, #selected do
			if (remaining <= 0) then break end

			local _, used = selected[index]:GenerateInvasion(1)
			remaining = remaining - used
		end
	end

	render.SetMaterial(material)

	for index = 1, #selected do
		local volume = selected[index]
		volume:AdvanceInvasion(now, origin, forward, audioAllowed, maximum)
		volume:DrawInvasion()
	end
end

function ix.rift.DrawInvasion(depth, skybox, skybox3D)
	Sweep()

	if (!Allowed()) then
		ix.rift.ClearInvasion(false)
		return
	end

	if (depth or skybox or skybox3D or render.GetRenderTarget()) then return end

	local view = render.GetViewSetup(true)

	if (!view or view.ortho or view.offcenter or view.subrect
		or view.viewid and view.viewid != MAIN_VIEW
		or shaderlib and shaderlib.CanDrawEffects and !shaderlib.CanDrawEffects(view)) then
		return
	end

	local frame = FrameNumber()
	if (frame == lastFrame) then return end

	lastFrame = frame
	local maximum = math.max(0, PLUGIN:GetOption("rift.drawDistance", 8192))
	local limit = math.Clamp(math.floor(PLUGIN:GetOption("rift.maxVisible", 4)), 0, OWNER_LIMIT)
	local origin, forward = view.origin, view.angles:Forward()
	SelectVolumes(origin, forward, maximum * maximum, limit)

	if (#selected == 0) then return end

	local now = RealTime()
	lastDrawTime = now
	local blend = render.GetBlend()
	local red, green, blue = render.GetColorModulation()
	render.SetBlend(1)
	render.SetColorModulation(1, 1, 1)
	local success, message = pcall(
		DrawSelected,
		now,
		origin,
		forward,
		PLUGIN:GetOption("rift.audio", true),
		maximum
	)
	render.SetColorModulation(red, green, blue)
	render.SetBlend(blend)

	if (!success) then
		ix.rift.ClearInvasion(false)

		if (lastError != message) then
			lastError = message
			ErrorNoHalt("[Rift invasion] "..tostring(message).."\n")
		end
	else
		lastError = nil
	end
end

local function Maintain()
	Sweep()

	if (!Allowed() or RealTime() - lastDrawTime > INACTIVE_GAP) then
		ix.rift.ClearInvasion(false)
	end
end

local function Clear()
	ix.rift.ClearInvasion()
end

local function OptionChanged(newValue, _, key)
	local clearLayout = newValue == false and (key == "rift.enabled" or key == "rift.structures")
	ix.rift.ClearInvasion(clearLayout)
end

PLUGIN:BindRenderHook("rift.enabled", "PostDrawTranslucentRenderables", "ixShaders.RiftInvasion", function(...)
	ix.rift.DrawInvasion(...)
end)
PLUGIN:BindRenderHook("rift.enabled", "Think", "ixShaders.RiftInvasionCleanup", Maintain)
PLUGIN:OnOptionChanged("rift.enabled", "ixShaders.RiftInvasionCleanup", OptionChanged)
PLUGIN:OnOptionChanged("rift.structures", "ixShaders.RiftInvasionCleanup", OptionChanged)
PLUGIN:OnOptionChanged("rift.audio", "ixShaders.RiftInvasionCleanup", OptionChanged)
hook.Add("ShutDown", "ixShaders.RiftInvasionCleanup", Clear)
hook.Add("PreCleanupMap", "ixShaders.RiftInvasionCleanup", Clear)
