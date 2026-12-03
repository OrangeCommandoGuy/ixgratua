ix.cinematic = ix.cinematic or {}

ix.cinematic.event = ix.cinematic.event or {}

ix.cinematic.event.MAX_STRING = 256
ix.cinematic.event.MAX_CAPTION = 4096

local MAX_COLOR_CHANNEL = 255

function ix.cinematic.event.IsKnown(id)
	return isstring(id) and id != "" and ix.cinematic.actionList[id] != nil
end

function ix.cinematic.event.Action(id)
	if (!isstring(id)) then return nil end
	return ix.cinematic.actionList[id]
end

function ix.cinematic.event.List()
	local out = {}

	for id in pairs(ix.cinematic.actionList or {}) do
		out[#out + 1] = id
	end

	table.sort(out)

	return out
end

local function Num(v, spec)
	v = tonumber(v)
	if (!v) then return tonumber(spec.default) or 0 end

	if (spec.min) then
		v = math.max(spec.min, v)
	end

	if (spec.max) then
		v = math.min(spec.max, v)
	end

	return v
end

local function Str(v, spec)
	if (!isstring(v)) then
		v = (v == nil) and (spec.default or "") or tostring(v)
	end

	if (!isstring(v)) then return "" end

	return string.sub(v, 1, ix.cinematic.event.MAX_STRING)
end

local function Vec(v, spec)
	if (!istable(v)) then
		v = spec.default
	end

	if (!istable(v)) then return {x = 0, y = 0, z = 0} end

	return {x = tonumber(v.x) or 0, y = tonumber(v.y) or 0, z = tonumber(v.z) or 0}
end

local function Ang(v, spec)
	if (!istable(v)) then
		v = spec.default
	end

	if (!istable(v)) then return {p = 0, y = 0, r = 0} end

	return {p = tonumber(v.p) or 0, y = tonumber(v.y) or 0, r = tonumber(v.r) or 0}
end

local function RGB(value)
	if (!istable(value)) then return nil end

	local color = {}

	for _, channel in ipairs({"r", "g", "b"}) do
		local amount = value[channel]
		if (!isnumber(amount) or amount != amount) then return nil end

		color[channel] = math.floor(math.Clamp(amount, 0, MAX_COLOR_CHANNEL))
	end

	return color
end

function ix.cinematic.event.Coerce(spec, value)
	spec = spec or {}
	local kind = spec.type or "string"

	if (kind == "number") then return Num(value, spec) end

	if (kind == "bool") then
		if (value == nil) then return spec.default == true end

		return value == true or value == 1 or value == "1" or value == "true"
	end

	if (kind == "vector") then return Vec(value, spec) end
	if (kind == "angle") then return Ang(value, spec) end
	if (kind == "sound") then return ix.cinematic.audio.VoicePath(value) or "" end
	if (kind == "color") then return RGB(value) end
	if (kind == "caption") then
		return (isstring(value) and #value <= ix.cinematic.event.MAX_CAPTION) and string.Trim(value) or ""
	end

	if (kind == "composition" and spec.allowPath) then
		if (!isstring(value) or #value > ix.cinematic.event.MAX_STRING) then return spec.default or "" end

		return value
	end

	return Str(value, spec)
end

function ix.cinematic.event.CleanParams(id, params)
	local action = ix.cinematic.event.Action(id)
	if (!action) then return {} end

	params = istable(params) and params or {}

	local out = {}
	for _, spec in ipairs(action.params or {}) do
		if (spec.key) then
			out[spec.key] = ix.cinematic.event.Coerce(spec, params[spec.key])
		end
	end

	return out
end

function ix.cinematic.event.Defaults(id)
	return ix.cinematic.event.CleanParams(id, {})
end

local function Playable(clip)
	return ix.cinematic.event.IsKnown(clip.action)
end

function ix.cinematic.event.Started(track, prevT, t)
	if (!track or track.muted) then return {} end

	return ix.cinematic.trigger.Crossings(track.clips, prevT, t, Playable)
end

function ix.cinematic.event.StartedAll(tl, prevT, t)
	return ix.cinematic.trigger.CrossingsOfKind(tl, "event", prevT, t, Playable)
end

function ix.cinematic.event.Problem(clip)
	if (!clip.action or clip.action == "") then return "No action picked." end
	if (!ix.cinematic.event.IsKnown(clip.action)) then
		return "Unknown action '"..tostring(clip.action).."' \xE2\x80\x94 it will not run."
	end

	return nil
end
