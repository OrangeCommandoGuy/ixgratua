local math_floor = math.floor
local math_max = math.max
local ipairs = ipairs
local math_Clamp = math.Clamp
local tostring = tostring
local string_find = string.find
local string_lower = string.lower
local string_Trim = string.Trim
local ix = ix
local string_GetFileFromFilename = string.GetFileFromFilename
local table_remove = table.remove
local setmetatable = setmetatable
local string_Explode = string.Explode

ix.cinematic = ix.cinematic or {}

ix.cinematic.tree = ix.cinematic.tree or {}

ix.cinematic.tree.SCENE_ID = "__scene"

ix.cinematic.tree.ROW_H_REF = 26
ix.cinematic.tree.INDENT_REF = 14
ix.cinematic.tree.HEADER_H_REF = 58

function ix.cinematic.tree.RowY(index, rowH, scrollY)
	return (index - 1) * rowH - (scrollY or 0)
end

function ix.cinematic.tree.RowAt(y, rowH, scrollY, count)
	local index = math_floor((y + (scrollY or 0)) / rowH) + 1
	if (index < 1 or index > (count or 0)) then return nil end

	return index
end

function ix.cinematic.tree.MaxScroll(count, rowH, viewH)
	return math_max(0, count * rowH - viewH)
end

ix.cinematic.tree.GLOBAL_KINDS = {
	{
		kind = "shots",
		label = "Shots"
	},
	{
		kind = "audio",
		label = "Audio"
	},
	{
		kind = "focus",
		label = "Look-at"
	},
	{
		kind = "particle",
		label = "Particles"
	},
	{
		kind = "light",
		label = "Lights"
	},
	{
		kind = "event",
		label = "Events"
	},
	{
		kind = "subtitle",
		label = "Subtitles"
	},
	{
		kind = "fade",
		label = "Fades"
	},
	{
		kind = "subscene",
		label = "Sub-scenes"
	},
	{
		kind = "scalar",
		label = "FX"
	},
	{
		kind = "marker",
		label = "Markers"
	}
}

function ix.cinematic.tree.KindEntry(kind)
	for _, entry in ipairs(ix.cinematic.tree.GLOBAL_KINDS) do
		if (entry.kind == kind) then return entry end
	end
end

local function NewState()
	return {
		expanded = {},
		filter = "",
		onlyAnimated = false,
		showHidden = false,
		scrollY = 0,
		pps = 60,
		scroll = 0
	}
end

function ix.cinematic.tree.SetScroll(state, y, count, rowH, viewH)
	state.scrollY = math_Clamp(y or 0, 0, ix.cinematic.tree.MaxScroll(count, rowH, viewH))

	return state.scrollY
end

function ix.cinematic.tree.ScrollTo(state, index, count, rowH, viewH)
	local y = (index - 1) * rowH
	local top = state.scrollY or 0

	if (y < top) then return ix.cinematic.tree.SetScroll(state, y, count, rowH, viewH) end
	if (y + rowH > top + viewH) then
		return ix.cinematic.tree.SetScroll(state, y + rowH - viewH, count, rowH, viewH)
	end

	return top
end

function ix.cinematic.tree.NewState() return NewState() end

function ix.cinematic.tree.IsExpanded(state, id, bDefault)
	local v = state.expanded[id]
	if (v == nil) then return bDefault == true end

	return v == true
end

function ix.cinematic.tree.Toggle(state, id, bDefault)
	state.expanded[id] = !ix.cinematic.tree.IsExpanded(state, id, bDefault)

	return state.expanded[id]
end

local function ChannelTracks(tl, objectID)
	local out = {}

	for _, track in ipairs((tl and tl.tracks) or {}) do
		if (track.object == objectID and track.channel) then
			out[track.channel.."/"..tostring(track.name)] = track
		end
	end

	return out
end

local function KeyCount(track)
	return track and #(track.keys or track.clips or {}) or 0
end

local function Matches(label, query)
	if (query == "") then return true end

	return string_find(string_lower(label), query, 1, true) != nil
end

local function ChannelRows(out, tl, obj, provider, state, query, depth)
	local existing = ChannelTracks(tl, obj.id)
	local bones = ix.cinematic.bones

	local sections = {}

	local skeleton = provider.Skeleton and provider.Skeleton(obj) or nil
	if (skeleton and #skeleton > 0) then
		for _, bucket in ipairs(bones.BuildSkeletonGroups(skeleton, state.showHidden)) do
			sections[#sections + 1] = {
				label = bucket.label,
				channel = "bone",
				items = bucket.items
			}
		end
	end

	local poses = provider.PoseParams and provider.PoseParams(obj) or nil
	if (poses and #poses > 0) then
		for _, bucket in ipairs(bones.BuildPoseGroups(poses)) do
			sections[#sections + 1] = {
				label = bucket.label,
				channel = "pose",
				items = bucket.items
			}
		end
	end

	local flexes = provider.Flexes and provider.Flexes(obj) or nil
	if (flexes and #flexes > 0) then
		local items = {}

		for _, name in ipairs(flexes) do
			items[#items + 1] = {name = name}
		end

		sections[#sections + 1] = {
			label = "Face",
			channel = "flex",
			items = items
		}
	end

	local motion = {}

	for _, entry in ipairs({{"move", "walk path"}, {"moveang", "facing"}}) do
		motion[#motion + 1] = {name = entry[1], label = entry[2]}
	end

	sections[#sections + 1] = {
		label = "Motion",
		channel = "motion",
		items = motion
	}

	for _, section in ipairs(sections) do
		local rows, animated = {}, 0

		for _, item in ipairs(section.items) do
			local track = existing[section.channel.."/"..item.name]
			local keyed = KeyCount(track) > 0
			if (keyed) then
				animated = animated + 1
			end

			local label = item.label or (bones.ShortName and bones.ShortName(item.name)) or item.name

			if (state.onlyAnimated and !keyed) then continue end
			if (!Matches(label, query) and !Matches(item.name, query)) then continue end
			if (track and track.hidden and !state.showHidden) then continue end

			rows[#rows + 1] = {
				kind = "channel",
				depth = depth + 1,
				id = obj.id.."/"..section.channel.."/"..item.name,
				groupId = obj.id.."/"..section.label,
				label = label,
				object = obj.id,
				channel = section.channel,
				name = item.name,
				trackId = track and track.id or nil,
				trackHidden = (track and track.hidden) or false,
				muted = (track and track.muted) or false,
				keys = KeyCount(track),
				keyed = keyed,
				hidden = item.hidden or false
			}
		end

		if (#rows == 0) then continue end

		local trackIds = {}

		for _, item in ipairs(section.items) do
			local track = existing[section.channel.."/"..item.name]
			if (track and KeyCount(track) > 0) then
				trackIds[#trackIds + 1] = track.id
			end
		end

		local groupID = obj.id.."/"..section.label
		local bExpanded = ix.cinematic.tree.IsExpanded(state, groupID, query != "")
		out[#out + 1] = {
			kind = "group",
			depth = depth,
			id = groupID,
			label = section.label,
			object = obj.id,
			count = #section.items,
			animated = animated,
			expanded = bExpanded,
			trackIds = trackIds
		}

		if (!bExpanded) then continue end

		for _, row in ipairs(rows) do
			out[#out + 1] = row
		end
	end
end

function ix.cinematic.tree.Build(tl, state, provider)
	state = state or NewState()
	provider = provider or {}
	local query = string_lower(string_Trim(tostring(state.filter or "")))

	local out = {}

	local globals = {}

	for _, entry in ipairs(ix.cinematic.tree.GLOBAL_KINDS) do
		for _, track in ipairs(ix.cinematic.timeline.GetTracks(tl, entry.kind)) do
			if (track.object) then continue end

			local label = track.label or entry.label
			if (!Matches(label, query)) then continue end
			if (track.hidden and !state.showHidden) then continue end

			globals[#globals + 1] = {
				kind = "channel",
				depth = 1,
				id = ix.cinematic.tree.SCENE_ID.."/"..track.id,
				label = label,
				channel = entry.kind,
				trackId = track.id,
				trackHidden = track.hidden or false,
				muted = track.muted or false,
				keys = KeyCount(track),
				keyed = KeyCount(track) > 0
			}
		end
	end

	if (#globals > 0) then
		local bExpanded = ix.cinematic.tree.IsExpanded(state, ix.cinematic.tree.SCENE_ID, true)
		out[#out + 1] = {
			kind = "object",
			depth = 0,
			id = ix.cinematic.tree.SCENE_ID,
			label = "SCENE",
			sub = #globals.." tracks",
			objectKind = "scene",
			expanded = bExpanded
		}

		if (bExpanded) then
			for _, row in ipairs(globals) do
				out[#out + 1] = row
			end
		end
	end

	for _, obj in ipairs((tl and tl.objects) or {}) do
		local xform = ix.cinematic.timeline.ObjectXform(tl, obj.id)
		local isCamera = (obj.kind == "camera")

		local objTracks = {}

		for _, track in ipairs((tl and tl.tracks) or {}) do
			if (track.object == obj.id and KeyCount(track) > 0) then
				objTracks[#objTracks + 1] = track.id
			end
		end

		local objRow = {
			kind = "object",
			depth = 0,
			id = obj.id,
			object = obj.id,
			label = obj.label or obj.id,
			sub = obj.model and string_GetFileFromFilename(obj.model) or obj.kind,
			objectKind = obj.kind,
			trackId = xform and xform.id or nil,
			keys = KeyCount(xform),
			trackIds = objTracks,
			expanded = ix.cinematic.tree.IsExpanded(state, obj.id, isCamera or query != "")
		}
		out[#out + 1] = objRow

		local mark = #out

		if (objRow.expanded) then
			local xformLabel = "transform"
			local bKeyed = KeyCount(xform) > 0

			if (xform and Matches(xformLabel, query) and (!state.onlyAnimated or bKeyed)
				and (!xform.hidden or state.showHidden)) then
				local bOpen = ix.cinematic.tree.IsExpanded(state, obj.id.."/xform", isCamera)

				out[#out + 1] = {
					kind = "channel",
					depth = 1,
					id = obj.id.."/xform",
					label = xformLabel,
					object = obj.id,
					channel = "xform",
					trackId = xform.id,
					keys = KeyCount(xform),
					keyed = bKeyed,
					trackHidden = xform.hidden or false,
					muted = xform.muted or false,
					expandable = true,
					expanded = bOpen
				}

				if (bOpen) then
					for _, field in ipairs(ix.cinematic.timeline.XFORM_FIELDS) do
						if (field.cameraOnly and !isCamera) then continue end

						local n = #ix.cinematic.timeline.KeysWith(xform.keys, field.key)
						if (state.onlyAnimated and n == 0) then continue end

						out[#out + 1] = {
							kind = "channel",
							depth = 2,
							id = obj.id.."/xform/"..field.key,
							label = field.label,
							object = obj.id,
							channel = "xform",
							field = field.key,
							trackId = xform.id,
							keys = n,
							keyed = n > 0,
							trackHidden = xform.hidden or false,
							muted = xform.muted or false
						}
					end
				end
			end

			for _, track in ipairs((tl and tl.tracks) or {}) do
				if (track.object == obj.id and ix.cinematic.timeline.IsClipKind(track.kind)
					and (!track.hidden or state.showHidden)) then
					local entry = ix.cinematic.tree.KindEntry and ix.cinematic.tree.KindEntry(track.kind)
					local label = track.label or (entry and entry.label) or track.kind
					if (Matches(label, query)) then
						out[#out + 1] = {
							kind = "channel",
							depth = 1,
							id = obj.id.."/"..track.id,
							label = label,
							object = obj.id,
							channel = track.kind,
							trackId = track.id,
							keys = KeyCount(track),
							keyed = KeyCount(track) > 0,
							trackHidden = track.hidden or false,
							muted = track.muted or false
						}
					end
				end
			end

			if (!isCamera) then
				ChannelRows(out, tl, obj, provider, state, query, 1)
			end
		end

		if (query != "" and #out == mark and !Matches(objRow.label, query)) then
			table_remove(out, mark)
		end
	end

	return out
end

function ix.cinematic.tree.LaneOf(rows, index)
	local row = rows[index]
	if (!row) then return nil end
	if (row.trackId) then return row.trackId end

	return nil
end

function ix.cinematic.tree.MergedSources(tl, row)
	if (row.kind != "object" or row.expanded) then return nil end

	local out = {}

	for _, track in ipairs((tl and tl.tracks) or {}) do
		if (track.object == row.object) then
			out[#out + 1] = track
		end
	end

	return out
end

function ix.cinematic.tree.IndexOf(rows, id)
	for i, row in ipairs(rows) do
		if (row.id == id) then return i end
	end
end

function ix.cinematic.tree.Locate(tl, provider, id)
	local probe = NewState()
	probe.showHidden = true
	setmetatable(probe.expanded, {__index = function() return true end})

	for _, row in ipairs(ix.cinematic.tree.Build(tl, probe, provider)) do
		if (row.id == id) then return row.object, row.groupId, row end
	end
end

function ix.cinematic.tree.RevealPath(state, tl, provider, id)
	if (!id) then return end

	local object, groupId = ix.cinematic.tree.Locate(tl, provider, id)
	if (object) then
		state.expanded[object] = true
	end

	if (groupId) then
		state.expanded[groupId] = true
	end

	if (!object) then
		state.expanded[ (string_Explode("/", id))[1] ] = true
	end

	return object, groupId
end

function ix.cinematic.tree.CountKeyed(rows)
	local n = 0

	for _, row in ipairs(rows) do
		if (row.kind == "channel" and row.keyed) then
			n = n + 1
		end
	end

	return n
end
