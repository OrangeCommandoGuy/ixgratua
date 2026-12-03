ix.cinematic.workspace = ix.cinematic.workspace or {}

local TL = ix.cinematic.timeline
local WORKSPACE = ix.cinematic.workspace
local SEARCH_LOWER = string.utf8lower or string.lower

local function Matches(value, query)
	return SEARCH_LOWER(tostring(value or "")):find(query, 1, true) != nil
end

local function SceneIndex(tl)
	local objects, parents, sections, folders = {}, {}, {}, {}
	local ordered = {{group = "camera", roots = {}}, {group = "actor", roots = {}}}
	for _, object in ipairs(tl.objects or {}) do objects[object.id] = object end
	for _, folder in ipairs(WORKSPACE.GroupList(tl, "scene")) do
		local section = {group = "custom", folder = folder, roots = {}}
		ordered[#ordered + 1] = section
		folders[folder.id] = section
	end

	for _, object in ipairs(tl.objects or {}) do
		local parent = objects[object.parent]
		if (parent and !TL.WouldCycle(tl, object.id, parent.id)) then parents[object.id] = parent end
	end

	local function FindSection(object)
		local cached = sections[object.id]
		if (cached) then return cached end

		local parent = parents[object.id]
		local section = folders[object.workspaceGroup] or (parent and FindSection(parent))
			or ordered[object.kind == "camera" and 1 or 2]
		sections[object.id] = section

		return section
	end

	local children = {}
	for _, object in ipairs(tl.objects or {}) do
		local section = FindSection(object)
		local parent = parents[object.id]
		if (parent and FindSection(parent) == section) then
			local branch = children[parent.id] or {}
			branch[#branch + 1] = object
			children[parent.id] = branch
		else
			parents[object.id] = nil
			section.roots[#section.roots + 1] = object
		end
	end

	return ordered, sections, parents, children
end

function ix.cinematic.workspace.SceneGroupMembers(tl, id)
	local _, sections = SceneIndex(tl)
	local members = {}
	for _, object in ipairs(tl.objects or {}) do
		local folder = sections[object.id].folder
		if (folder and folder.id == id) then members[#members + 1] = object end
	end

	return members
end

function ix.cinematic.workspace.SceneRows(tl, folded, filter, groupFolds)
	folded, groupFolds = folded or {}, groupFolds or {}
	local ordered, sections, parents, children = SceneIndex(tl)
	local query = SEARCH_LOWER((filter or ""):match("^%s*(.-)%s*$"))
	local searching = query != ""
	local included, sectionMatch, counts = {}, {}, {}

	if (searching) then
		for _, section in ipairs(ordered) do
			if (section.folder and Matches(section.folder.label, query)) then sectionMatch[section] = true end
		end

		for _, object in ipairs(tl.objects or {}) do
			local section = sections[object.id]
			if (!sectionMatch[section] and !Matches(object.id, query)
				and !Matches(object.label, query) and !Matches(object.model, query)) then continue end

			local ancestor = object
			while (ancestor and !included[ancestor.id]) do
				included[ancestor.id] = true
				ancestor = parents[ancestor.id]
			end
		end
	end

	for _, object in ipairs(tl.objects or {}) do
		if (!searching or included[object.id]) then
			local section = sections[object.id]
			counts[section] = (counts[section] or 0) + 1
		end
	end

	local rows = {}
	local function Emit(list, depth)
		for _, object in ipairs(list) do
			if (searching and !included[object.id]) then continue end

			local branch = children[object.id]
			local collapsed = !searching and folded[object.id] == true
			rows[#rows + 1] = {
				object = object,
				depth = depth,
				branch = branch != nil and !searching,
				folded = collapsed
			}

			if (branch and !collapsed) then Emit(branch, depth + 1) end
		end
	end

	for _, section in ipairs(ordered) do
		local count = counts[section] or 0
		if (searching and count == 0 and !sectionMatch[section]) then continue end

		local folder = section.folder
		local key = folder and ("folder:"..folder.id) or ("kind:"..section.group)
		local collapsed = !searching and groupFolds[key] == true
		rows[#rows + 1] = {
			group = section.group,
			folder = folder,
			count = count,
			foldKey = !searching and count > 0 and key or nil,
			folded = collapsed
		}

		if (!collapsed) then Emit(section.roots, 0) end
	end

	return rows
end
