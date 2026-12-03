ix.rift.SYNC_COOLDOWN = 5

netstream.Hook("ixRiftSyncRequest", function(client)
	if (!IsValid(client)) then return end

	local now = CurTime()
	if ((client.ixRiftNextSync or 0) > now) then return end

	client.ixRiftNextSync = now + ix.rift.SYNC_COOLDOWN
	ix.rift.Sync(client)
end)

function ix.rift.Save()
	ix.data.Set("ixRiftAreas", ix.rift.GetSnapshot(), false, false)
end

function ix.rift.Load()
	local snapshot = ix.data.Get("ixRiftAreas", {}, false, false)
	if (!ix.rift.ApplySnapshot(snapshot)) then return false end

	ix.rift.Sync()

	return true
end

function ix.rift.Sync(target)
	local receivers = target or player.GetAll()
	netstream.Start(receivers, "ixRiftSync", ix.rift.GetSnapshot())
end

local DEFAULT_WIDTH = 512
local DEFAULT_DEPTH = 512
local DEFAULT_HEIGHT = 256
local FLOOR_INSET = 32
local MAX_INSET_FRACTION = 0.25

local function CanManage(client)
	return IsValid(client) and client:IsAdmin()
end

local function TracePosition(client)
	local trace = client:GetEyeTrace()
	if (!istable(trace) or !trace.Hit or trace.HitSky or !isvector(trace.HitPos)) then return end

	local pos = trace.HitPos

	for _, value in ipairs({pos.x, pos.y, pos.z}) do
		if (!ix.rift.IsFinite(value) or math.abs(value) > ix.rift.MAX_COORDINATE) then return end
	end

	return Vector(pos.x, pos.y, pos.z)
end

local function NumberArgument(value, default)
	if (value == nil) then return default end
	if (!isnumber(value) and !isstring(value)) then return end

	value = tonumber(value)
	if (ix.rift.IsFinite(value)) then return value end
end

local function AvailableID(client, id)
	if (!ix.rift.IsValidID(id)) then
		client:NotifyLocalized("riftInvalidID")
		return false
	end

	if (ix.rift.Get(id)) then
		client:NotifyLocalized("riftExists", id)
		return false
	end

	return true
end

ix.log.AddType("riftEdit", function(client, action, id, detail)
	return L(action, client:Name(), id, detail or "")
end)

local function SaveChange(client, action, id, detail)
	ix.rift.Save()
	ix.rift.Sync()
	ix.log.Add(client, "riftEdit", action, id, detail)
end

local function CreateVolume(client, id, raw)
	local volume, reason = ix.rift.Set(id, raw)

	if (!volume) then
		client:NotifyLocalized(reason)
		return false
	end

	SaveChange(client, "riftLogCreated", id)
	client:NotifyLocalized("riftCreated", id)

	return true
end

local function FindVolume(client, id)
	if (!ix.rift.IsValidID(id)) then
		client:NotifyLocalized("riftInvalidID")
		return
	end

	local volume = ix.rift.Get(id)
	if (!volume) then
		client:NotifyLocalized("riftMissing", id)
	end

	return volume
end

local commands = {}

function commands.RiftTune(client, id, parameter, value)
	if (!CanManage(client)) then return end

	local volume = FindVolume(client, id)
	if (!volume) then return end

	value = NumberArgument(value)
	if (!isstring(parameter) or !ix.rift.PARAMETERS[parameter] or value == nil) then
		client:NotifyLocalized("riftInvalidParameter")
		return
	end

	local raw = volume:GetSaveData()
	raw[parameter] = value
	local updated, reason = ix.rift.Set(id, raw)
	if (!updated) then
		client:NotifyLocalized(reason)
		return
	end

	SaveChange(client, "riftLogTuned", id, parameter.."="..updated[parameter])
	client:NotifyLocalized("riftTuned", id, parameter, updated[parameter])
end

function commands.RiftEnable(client, id, enabled)
	if (!CanManage(client)) then return end

	local volume = FindVolume(client, id)
	if (!volume) then return end

	if (enabled == "true" or enabled == "1") then
		enabled = true
	elseif (enabled == "false" or enabled == "0") then
		enabled = false
	end

	if (!isbool(enabled)) then
		client:NotifyLocalized("riftInvalidBoolean")
		return
	end

	local raw = volume:GetSaveData()
	raw.enabled = enabled
	local updated, reason = ix.rift.Set(id, raw)
	if (!updated) then
		client:NotifyLocalized(reason)
		return
	end

	SaveChange(client, enabled and "riftLogEnabled" or "riftLogDisabled", id)
	client:NotifyLocalized(enabled and "riftEnabled" or "riftDisabled", id)
end

function commands.RiftRemove(client, id)
	if (!CanManage(client) or !FindVolume(client, id)) then return end

	ix.rift.Remove(id)
	SaveChange(client, "riftLogRemoved", id)
	client:NotifyLocalized("riftRemoved", id)
end

function commands.RiftList(client)
	if (!CanManage(client)) then return end

	local snapshot = ix.rift.GetSnapshot()
	if (#snapshot == 0) then
		client:NotifyLocalized("riftListEmpty")
		return
	end

	client:NotifyLocalized("riftListHeader", #snapshot)

	for _, data in ipairs(snapshot) do
		client:NotifyLocalized(data.enabled and "riftListEnabled" or "riftListDisabled", data.id)
	end
end

function commands.RiftStart(client, id)
	if (!CanManage(client) or !AvailableID(client, id)) then return end

	if (client.ixRiftPending) then
		client:NotifyLocalized("riftPendingExists")
		return
	end

	local pos = TracePosition(client)
	if (!pos) then
		client:NotifyLocalized("riftInvalidTrace")
		return
	end

	client.ixRiftPending = {id = id, pos = pos}
	ix.log.Add(client, "riftEdit", "riftLogStarted", id)
	client:NotifyLocalized("riftStarted", id)
end

function commands.RiftEnd(client)
	if (!CanManage(client)) then return end

	local pending = client.ixRiftPending
	if (!pending) then
		client:NotifyLocalized("riftNoPending")
		return
	end

	if (!AvailableID(client, pending.id)) then return end

	local pos = TracePosition(client)
	if (!pos) then
		client:NotifyLocalized("riftInvalidTrace")
		return
	end

	if (CreateVolume(client, pending.id, {mins = pending.pos, maxs = pos})) then
		client.ixRiftPending = nil
	end
end

function commands.RiftCancel(client)
	if (!CanManage(client)) then return end

	local pending = client.ixRiftPending
	if (!pending) then
		client:NotifyLocalized("riftNoPending")
		return
	end

	client.ixRiftPending = nil
	ix.log.Add(client, "riftEdit", "riftLogCancelled", pending.id)
	client:NotifyLocalized("riftCancelled", pending.id)
end

function commands.RiftBox(client, id, width, depth, height)
	if (!CanManage(client) or !AvailableID(client, id)) then return end

	width = NumberArgument(width, DEFAULT_WIDTH)
	depth = NumberArgument(depth, DEFAULT_DEPTH)
	height = NumberArgument(height, DEFAULT_HEIGHT)

	for _, value in pairs({width = width or false, depth = depth or false, height = height or false}) do
		if (!value or value < ix.rift.MIN_SPAN or value > ix.rift.MAX_SPAN) then
			client:NotifyLocalized("riftInvalidBounds")
			return
		end
	end

	local pos = TracePosition(client)
	if (!pos) then
		client:NotifyLocalized("riftInvalidTrace")
		return
	end

	local bottom = pos.z - math.min(FLOOR_INSET, height * MAX_INSET_FRACTION)

	CreateVolume(client, id, {
		mins = Vector(pos.x - width * 0.5, pos.y - depth * 0.5, bottom),
		maxs = Vector(pos.x + width * 0.5, pos.y + depth * 0.5, bottom + height)
	})
end

function ix.rift.RunCommand(name, client, ...)
	local command = commands[name]
	if (command) then return command(client, ...) end
end
