ix.cinematic.workspace = ix.cinematic.workspace or {}

local TL = ix.cinematic.timeline
local MAX_GROUPS, MAX_ID_BYTES, MAX_LABEL_BYTES = 64, 32, 96
local SCOPE = {scene = "objects", timeline = "tracks"}
local KIND_ORDER = {"shots", "camera", "actor", "audio", "event", "subtitle", "focus", "fade", "marker", "light", "particle", "subscene"}
local LABEL_LOWER = string.utf8lower or string.lower
ix.cinematic.workspace.clipboardIdentities = ix.cinematic.workspace.clipboardIdentities or setmetatable({}, {__mode = "k"})

local function GroupLabel(text)
	if (!isstring(text)) then return end

	local label = text:match("^%s*(.-)%s*$")
	if (label == "" or #label > MAX_LABEL_BYTES or label:find("%c")) then return end

	return label
end

function ix.cinematic.workspace.GroupList(tl, scope)
	local groups = tl.workspaceGroups
	local list = SCOPE[scope] and istable(groups) and groups[scope]
	local valid, seen = {}, {}
	if (!istable(list)) then return valid end

	for i = 1, math.min(#list, MAX_GROUPS) do
		local group = list[i]
		local id = istable(group) and group.id
		if (isstring(id) and #id <= MAX_ID_BYTES and id:match("^[a-zA-Z0-9_]+$")
			and !seen[id] and GroupLabel(group.label)) then
			valid[#valid + 1] = group
			seen[id] = true
		end
	end

	return valid
end

function ix.cinematic.workspace.GetGroup(tl, scope, id)
	if (!id) then return end

	for _, group in ipairs(ix.cinematic.workspace.GroupList(tl, scope)) do
		if (group.id == id) then return group end
	end
end

local function SetGroups(tl, scope, list)
	if (!istable(tl.workspaceGroups)) then tl.workspaceGroups = {} end
	tl.workspaceGroups[scope] = #list > 0 and list or nil
	if (!next(tl.workspaceGroups)) then tl.workspaceGroups = nil end
end

function ix.cinematic.workspace.CreateGroup(tl, scope, text)
	local label = GroupLabel(text)
	if (!SCOPE[scope]) then return end
	if (!label) then return nil, "cineWGroupNameInvalid" end

	local list = ix.cinematic.workspace.GroupList(tl, scope)
	if (#list >= MAX_GROUPS) then return nil, "cineWGroupLimit" end

	local used, index = {}, 1
	for _, group in ipairs(list) do used[group.id] = true end
	for _, member in ipairs(tl[ SCOPE[scope] ] or {}) do
		if (isstring(member.workspaceGroup)) then used[member.workspaceGroup] = true end
	end

	while (used["g"..index]) do index = index + 1 end

	local group = {id = "g"..index, label = label}
	list[#list + 1] = group
	SetGroups(tl, scope, list)

	return group
end

function ix.cinematic.workspace.RenameGroup(tl, scope, id, text)
	local label = GroupLabel(text)
	if (!label) then return false, "cineWGroupNameInvalid" end

	local group = ix.cinematic.workspace.GetGroup(tl, scope, id)
	if (!group or group.label == label) then return false end

	group.label = label

	return true
end

function ix.cinematic.workspace.RemoveGroup(tl, scope, id)
	local list = ix.cinematic.workspace.GroupList(tl, scope)
	for i, group in ipairs(list) do
		if (group.id != id) then continue end

		for _, member in ipairs(tl[ SCOPE[scope] ] or {}) do
			if (member.workspaceGroup == id) then member.workspaceGroup = nil end
		end

		table.remove(list, i)
		SetGroups(tl, scope, list)
		return true
	end

	return false
end

function ix.cinematic.workspace.SetGroup(tl, scope, memberID, groupID)
	if (!SCOPE[scope] or (groupID != nil and !ix.cinematic.workspace.GetGroup(tl, scope, groupID))) then
		return false
	end

	local member = (scope == "scene" and TL.GetObject or TL.GetTrack)(tl, memberID)
	if (!member or member.workspaceGroup == groupID) then return false end

	member.workspaceGroup = groupID

	return true
end

local function CaptureIdentities(records, restored)
	local identities = ix.cinematic.workspace.clipboardIdentities
	local bindings = {}

	for _, record in ipairs(records) do
		local identity = (restored and restored[record.id]) or identities[record] or {}
		identities[record] = identity
		bindings[record.id] = identity
	end

	return bindings
end

function ix.cinematic.workspace.ClipboardBindings(tl, restored)
	local groupList = ix.cinematic.workspace.GroupList

	return {
		objects = CaptureIdentities(tl.objects or {}, restored and restored.objects),
		scene = CaptureIdentities(groupList(tl, "scene"), restored and restored.scene),
		timeline = CaptureIdentities(groupList(tl, "timeline"), restored and restored.timeline)
	}
end

local function NextCopyLabel(tl, base)
	local used = {}
	for _, object in ipairs(tl.objects or {}) do
		used[LABEL_LOWER(tostring(object.label or object.id))] = true
	end

	local lower = LABEL_LOWER(base)
	local index = 1

	while (used[lower..index]) do
		index = index + 1
	end

	return base..index
end

function ix.cinematic.workspace.CopyClipboardObject(tl, id)
	local snapshot = TL.CopyObject(tl, id)
	if (!snapshot) then return end

	snapshot.bindings = ix.cinematic.workspace.ClipboardBindings(tl)

	return snapshot
end

function ix.cinematic.workspace.PasteClipboardObject(tl, snapshot)
	if (!snapshot.bindings) then return end

	local current = ix.cinematic.workspace.ClipboardBindings(tl)
	local source = snapshot.object
	local label = NextCopyLabel(tl, tostring(source.label or source.id))

	local function ResolveLink(scope, id)
		local identity = id and current[scope][id]
		if (identity and identity == snapshot.bindings[scope][id]) then return id end
	end

	local function ResolveObject(id)
		return ResolveLink("objects", id)
	end

	return TL.PasteObject(tl, snapshot, label, ResolveObject, ResolveLink)
end

local function AppendTrack(buckets, key, track)
	local bucket = buckets[key]
	if (!bucket) then
		bucket = {}
		buckets[key] = bucket
	end

	bucket[#bucket + 1] = track
end

local CAMERA_FIELDS = {
	{"pos", "cineWPosition"},
	{"ang", "cineWRotation"},
	{"fov", "cineWFov"}
}

function ix.cinematic.workspace.CameraFieldLabel(key)
	for _, field in ipairs(CAMERA_FIELDS) do
		if (field[1] == key) then return field[2] end
	end
end

local function EmitCameraFields(rows, row, folded)
	local key = "transform:"..row.track.id
	row.foldKey, row.folded = key, folded[key] != false
	if (row.folded) then return end

	for _, field in ipairs(CAMERA_FIELDS) do
		rows[#rows + 1] = {track = row.track, field = field[1], captionKey = field[2], depth = row.depth + 1}
	end
end

function ix.cinematic.workspace.TimelineRows(tl, folded)
	folded = folded or {}
	local objects, folderIDs = {}, {}
	local kinds, byObject, byFolder = {}, {}, {}
	local groups = ix.cinematic.workspace.GroupList(tl, "timeline")
	for _, object in ipairs(tl.objects or {}) do objects[object.id] = object end
	for _, group in ipairs(groups) do folderIDs[group.id] = true end

	for _, track in ipairs(tl.tracks or {}) do
		if (folderIDs[track.workspaceGroup]) then
			AppendTrack(byFolder, track.workspaceGroup, track)
		elseif (objects[track.object]) then
			AppendTrack(byObject, track.object, track)
		else
			AppendTrack(kinds, track.kind, track)
		end
	end

	local rows, objectGroups = {}, {camera = {}, actor = {}}
	for _, object in ipairs(tl.objects or {}) do
		if (byObject[object.id]) then
			local list = objectGroups[object.kind == "camera" and "camera" or "actor"]
			list[#list + 1] = object
		end
	end

	local function EmitHeader(key, depth, section, folder, object, count)
		rows[#rows + 1] = {
			foldKey = key,
			folded = folded[key] == true,
			depth = depth,
			section = section,
			folder = folder,
			object = object,
			count = count
		}

		return !folded[key]
	end

	local function EmitTracks(tracks, depth, inObject)
		for _, track in ipairs(tracks) do
			local row = {track = track, depth = depth, inObject = inObject}
			rows[#rows + 1] = row
			local object = objects[track.object]
			if (object and object.kind == "camera" and track.kind == "xform" and !track.channel) then
				EmitCameraFields(rows, row, folded)
			end
		end
	end

	local function EmitKind(kind, tracks)
		if (tracks and EmitHeader("kind:"..kind, 0, kind, nil, nil, #tracks)) then
			EmitTracks(tracks, 1)
		end
	end

	for _, kind in ipairs(KIND_ORDER) do
		local list = objectGroups[kind]
		if (list and #list > 0 and EmitHeader("kind:"..kind, 0, kind, nil, nil, #list)) then
			for _, object in ipairs(list) do
				local tracks = byObject[object.id]
				if (EmitHeader("object:"..object.id, 1, kind, nil, object, #tracks)) then
					EmitTracks(tracks, 2, true)
				end
			end
		end

		EmitKind(kind, kinds[kind])
		kinds[kind] = nil
	end

	local remaining = {}
	for kind in pairs(kinds) do remaining[#remaining + 1] = kind end
	table.sort(remaining)
	for _, kind in ipairs(remaining) do EmitKind(kind, kinds[kind]) end

	for _, group in ipairs(groups) do
		local tracks = byFolder[group.id] or {}
		if (EmitHeader("folder:"..group.id, 0, nil, group, nil, #tracks)) then
			EmitTracks(tracks, 1)
		end
	end

	return rows
end
