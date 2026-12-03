local PLUGIN = PLUGIN

function PLUGIN:DatabaseConnected()
	ix.event.SetupDatabase()
end

local reinstated, mapReady, dbLoaded = false, false, false

local function RunRestore(fn, ...)
	local ok, err = pcall(fn, ...)
	if (!ok) then
		ErrorNoHalt("[ixEvent] Restore failed: "..tostring(err).."\n")
	end
end

local function ReinstateActive()
	if (reinstated or !mapReady or !dbLoaded) then return end

	reinstated = true

	local map = game.GetMap()
	local pending = {}

	for _, ev in pairs(ix.event:GetAll()) do
		if (ev._pendingRestore and (ev.map == "" or ev.map == map)) then
			pending[#pending + 1] = ev
		end
	end

	table.sort(pending, function(a, b) return a.id < b.id end)

	local controls = {}
	ix.event.restoreControls = controls

	for _, ev in ipairs(pending) do
		if (!ev._pendingRestore or !ev.active or !rawequal(ix.event:Get(ev.id), ev)) then continue end

		ev._pendingRestore = nil
		ev.active = false
		RunRestore(ev.Activate, ev)
	end

	ix.event.restoreControls = nil

	for _, control in ipairs(controls) do
		RunRestore(control)
	end
end

function PLUGIN:InitPostEntity()
	timer.Simple(2, function()
		mapReady = true
		ReinstateActive()
	end)
end

function PLUGIN:ixEventsLoaded()
	dbLoaded = true
	ReinstateActive()
end

function PLUGIN:EntityRemoved(ent)
	local evId = ent.ixEvent
	if (evId) then
		timer.Simple(0, function()
			local event = ix.event:Get(evId)
			if (event) then
				ix.event.CheckCleared(event)
			end
		end)
	end

	if (ent.ixEventTeardown) then return end
	ix.event.FireEntityTrigger(ent, "onDeath")
end

function PLUGIN:PlayerUse(client, ent)
	ix.event.FireEntityTrigger(ent, "onUse")
end

function PLUGIN:EntityTakeDamage(target, dmg)
	ix.event.FireEntityTrigger(target, "onDamaged")
end

function PLUGIN:RegionEnter(region, client)
	ix.event.HandleRegionEnter(region, client)
end

function PLUGIN:RegionLeave(region, client)
	ix.event.HandleRegionLeave(region, client)
end

local function ToggleFromHook(source, id, active)
	if (!isstring(id)) then return end

	if (istable(source) and getmetatable(source) == ix.meta.event) then
		if (rawequal(ix.event:Get(source.id), source)) then
			source:ControlEvent(id, active)
		end

		return
	end

	ix.event:Toggle(id, active)
end

function PLUGIN:ixEventToggle(source, value)
	ToggleFromHook(source, value, true)
end

function PLUGIN:ixEventToggleOff(source, value)
	ToggleFromHook(source, value, false)
end
