ix.nbSpace = ix.nbSpace or {}

local TIMER_ID = "ixNbSpaceService"
local SERVICE_INTERVAL = 0.05
local SLICE_SECONDS = 0.0005
local TRACE_LIMIT = 8

ix.nbSpace.enabled = ix.nbSpace.enabled != false
ix.nbSpace.generation = ix.nbSpace.generation or 0

local SPACE = ix.nbSpace

local function NavEditing()
	local convar = GetConVar("nav_edit")

	return convar and convar:GetBool() or false
end

local function Replace(source, options)
	if (ix.nbSpace.current) then
		ix.nbSpace.current:Discard("invalidated", "generationChanged")
	end

	ix.nbSpace.generation = ix.nbSpace.generation + 1
	ix.nbSpace.current = ix.meta.nbAtlas:New(ix.nbSpace.generation, source, options)

	return ix.nbSpace.current
end

function ix.nbSpace.Get()
	if (SPACE.enabled and NavEditing() and !SPACE.requiresRebuild) then
		ix.nbSpace.requiresRebuild = true
		SPACE.Invalidate("navEdit", "suspended")
	end

	return SPACE.current
end

function ix.nbSpace.GetStatus()
	local atlas = ix.nbSpace.Get()
	if (!atlas) then
		return {
			status = "unavailable",
			state = "unavailable",
			reason = "notInitialized",
			generation = ix.nbSpace.generation
		}
	end

	return atlas:GetStatus()
end

function ix.nbSpace.Invalidate(reason, status)
	local atlas = Replace(nil)
	atlas:Discard(status or "invalidated", reason or "invalidated")

	return atlas
end

function ix.nbSpace.Rebuild(options)
	options = options or {}

	if (options.analyze and ix.nbLab and ix.nbLab.active and !ix.nbLab.active.closed and ix.nbLab.active.state != "idle") then return nil, "activeRun" end
	if (!ix.nbSpace.enabled) then return ix.nbSpace.Invalidate("disabled", "disabled") end
	if (NavEditing()) then
		ix.nbSpace.requiresRebuild = true
		return ix.nbSpace.Invalidate("navEdit", "suspended")
	end

	if (options.automatic and ix.nbSpace.requiresRebuild) then return ix.nbSpace.Invalidate("rebuildRequired", "suspended") end

	ix.nbSpace.requiresRebuild = false

	local source = options.source or ix.meta.nbAtlasSource:New()
	if (options.analyze) then
		source:PrewarmBrushes({explicit = true, position = options.position or Vector(0, 0, 0)})
	end

	return Replace(source, options)
end

function ix.nbSpace.SetEnabled(enabled)
	ix.nbSpace.enabled = enabled == true
	if (!ix.nbSpace.enabled) then return ix.nbSpace.Invalidate("disabled", "disabled") end

	return ix.nbSpace.Rebuild({automatic = true})
end

function ix.nbSpace.Service()
	if (!SPACE.enabled) then return end

	if (NavEditing()) then
		if (!SPACE.requiresRebuild) then
			ix.nbSpace.requiresRebuild = true
			SPACE.Invalidate("navEdit", "suspended")
		end

		return
	end

	if (SPACE.requiresRebuild) then
		if (SPACE.current) then
			ix.nbSpace.current.reason = "rebuildRequired"
		end

		return
	end

	local atlas = SPACE.current
	if (atlas and atlas.status == "building") then
		atlas:Step(atlas.clock() + SLICE_SECONDS, TRACE_LIMIT)
	end
end

timer.Remove(TIMER_ID)
timer.Create(TIMER_ID, SERVICE_INTERVAL, 0, function()
	ix.nbSpace.Service()
end)

hook.Add("InitPostEntity", "ixNbSpaceInitialize", function()
	ix.nbSpace.Rebuild({automatic = true})
end)

hook.Add("PreCleanupMap", "ixNbSpaceInvalidate", function()
	ix.nbSpace.Invalidate("cleanup")
end)

hook.Add("PostCleanupMap", "ixNbSpaceRebuild", function()
	ix.nbSpace.Rebuild({automatic = true})
end)

hook.Add("OnReloaded", "ixNbSpaceReload", function()
	ix.nbSpace.Rebuild({automatic = true})
end)

ix.nbSpace.Rebuild({automatic = true})
