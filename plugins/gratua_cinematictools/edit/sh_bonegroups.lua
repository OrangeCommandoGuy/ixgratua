local ipairs = ipairs
local string_find = string.find
local string_lower = string.lower
local tostring = tostring
local string_sub = string.sub
local table_remove = table.remove
local table_sort = table.sort
local pairs = pairs
local string_Trim = string.Trim
local math_abs = math.abs
local math_sqrt = math.sqrt

ix.cinematic = ix.cinematic or {}

ix.cinematic.bones = ix.cinematic.bones or {}

ix.cinematic.bones.HIDDEN_PATTERNS = {
	"roll",
	"twist",
	"kneeup",
	"helper",
	"anim_attachment",
	"jiggle",
	"%.forward",
	"proc_",
	"_phys",
	"phys_",
	"^static_prop$"
}

ix.cinematic.bones.RULES = {
	{
		group = "Fingers",
		patterns = {"finger", "thumb"}
	},
	{
		group = "Arms",
		patterns = {
			"hand",
			"forearm",
			"upperarm",
			"clavicle",
			"shoulder",
			"elbow",
			"wrist",
			"ulna"
		}
	},
	{
		group = "Legs",
		patterns = {"thigh", "calf", "foot", "toe", "ankle", "knee"}
	},
	{
		group = "Head",
		patterns = {"head", "neck", "eye", "jaw", "mouth", "brow"}
	},
	{
		group = "Body",
		patterns = {"spine", "pelvis", "chest", "hip", "root", "bip01$"}
	}
}

ix.cinematic.bones.POSE_RULES = {
	{
		group = "Aim",
		patterns = {"aim_", "head_", "spine_", "body_", "neck_"}
	},
	{
		group = "Locomotion",
		patterns = {"move_", "vertical_velocity", "wallrun", "vehicle_steer", "ladder"}
	},
	{
		group = "Gesture",
		patterns = {"gesture_"}
	}
}

ix.cinematic.bones.GROUP_ORDER = {
	"Body",
	"Head",
	"Arms L",
	"Arms R",
	"Legs L",
	"Legs R",
	"Fingers L",
	"Fingers R",
	"Aim",
	"Locomotion",
	"Gesture",
	"Face",
	"Other"
}

local SIDE_PATTERNS = {
	{
		pattern = "_l_",
		side = "L"
	},
	{
		pattern = "_r_",
		side = "R"
	},
	{
		pattern = "left",
		side = "L"
	},
	{
		pattern = "right",
		side = "R"
	}
}

local SIDED = {Arms = true, Legs = true, Fingers = true}

local function MatchesAny(text, patterns)
	for _, pattern in ipairs(patterns) do
		if (string_find(text, pattern)) then return true end
	end

	return false
end

function ix.cinematic.bones.IsHidden(name)
	return MatchesAny(string_lower(tostring(name or "")), ix.cinematic.bones.HIDDEN_PATTERNS)
end

function ix.cinematic.bones.Side(name)
	local text = string_lower(tostring(name or ""))

	for _, entry in ipairs(SIDE_PATTERNS) do
		if (string_find(text, entry.pattern, 1, true)) then return entry.side end
	end

	if (string_find(text, "_l$")) then return "L" end
	if (string_find(text, "_r$")) then return "R" end

	return ""
end

function ix.cinematic.bones.Classify(name)
	if (ix.cinematic.bones.IsHidden(name)) then return "Other", "", true end

	local text = string_lower(tostring(name or ""))

	for _, rule in ipairs(ix.cinematic.bones.RULES) do
		if (MatchesAny(text, rule.patterns)) then
			local side = SIDED[rule.group] and ix.cinematic.bones.Side(name) or ""

			return rule.group, side, false
		end
	end

	return "Other", "", false
end

function ix.cinematic.bones.ClassifyPose(name)
	local text = string_lower(tostring(name or ""))

	for _, rule in ipairs(ix.cinematic.bones.POSE_RULES) do
		if (MatchesAny(text, rule.patterns)) then return rule.group end
	end

	return "Other"
end

function ix.cinematic.bones.GroupLabel(group, side)
	return (side and side != "") and (group.." "..side) or group
end

local function OrderIndex(label)
	for i, name in ipairs(ix.cinematic.bones.GROUP_ORDER) do
		if (name == label) then return i end
	end

	if (string_sub(label, 1, 5) == "Chain") then return #ix.cinematic.bones.GROUP_ORDER - 0.5 end

	return #ix.cinematic.bones.GROUP_ORDER + 1
end

function ix.cinematic.bones.BuildGroups(names, classify, bShowHidden)
	classify = classify or ix.cinematic.bones.Classify

	local byLabel, order = {}, {}

	for _, name in ipairs(names or {}) do
		local group, side, bHidden = classify(name)
		local label = ix.cinematic.bones.GroupLabel(group, side)

		local bucket = byLabel[label]
		if (!bucket) then
			bucket = {
				id = string_lower(label):gsub("%s", "_"),
				label = label,
				group = group,
				side = side,
				items = {},
				hiddenCount = 0
			}
			byLabel[label] = bucket
			order[#order + 1] = bucket
		end

		if (bHidden) then
			bucket.hiddenCount = bucket.hiddenCount + 1

			if (!bShowHidden) then continue end
		end

		bucket.items[#bucket.items + 1] = {name = name, hidden = bHidden or false}
	end

	for i = #order, 1, -1 do
		if (#order[i].items == 0) then
			table_remove(order, i)
		end
	end

	table_sort(order, function(a, b)
		local ia, ib = OrderIndex(a.label), OrderIndex(b.label)
		if (ia != ib) then return ia < ib end

		return a.label < b.label
	end)

	return order
end

function ix.cinematic.bones.ChainRoots(entries)
	local byName, classified = {}, {}

	for _, entry in ipairs(entries or {}) do
		byName[entry.name] = entry

		local group, _, bHidden = ix.cinematic.bones.Classify(entry.name)
		classified[entry.name] = (group != "Other") or bHidden
	end

	local roots = {}

	for _, entry in ipairs(entries or {}) do
		if (classified[entry.name]) then continue end

		local root, guard = entry, 0

		while (guard < 64) do
			local parent = root.parent and byName[root.parent]
			if (!parent or classified[parent.name]) then break end

			root = parent
			guard = guard + 1
		end

		roots[entry.name] = root.name
	end

	return roots
end

function ix.cinematic.bones.BuildSkeletonGroups(entries, bShowHidden)
	local roots = ix.cinematic.bones.ChainRoots(entries)
	local names, parentless = {}, {}

	for _, entry in ipairs(entries or {}) do
		names[#names + 1] = entry.name

		if (!entry.parent) then
			parentless[entry.name] = true
		end
	end

	local chainOf = {}

	for name, root in pairs(roots) do
		chainOf[name] = "Chain \xC2\xB7 "..ix.cinematic.bones.ShortName(root)
	end

	return ix.cinematic.bones.BuildGroups(
		names,
		function(name)
			local group, side, bHidden = ix.cinematic.bones.Classify(name)

			if (bHidden and parentless[name]) then
				return "Chain \xC2\xB7 "..ix.cinematic.bones.ShortName(name), "", false
			end

			if (!bHidden and chainOf[name]) then return chainOf[name], "", false end

			return group, side, bHidden
		end,
		bShowHidden
	)
end

function ix.cinematic.bones.BuildPoseGroups(names, bShowHidden)
	return ix.cinematic.bones.BuildGroups(
		names,
		function(name)
			return ix.cinematic.bones.ClassifyPose(name), "", false
		end,
		bShowHidden
	)
end

function ix.cinematic.bones.Filter(groups, query)
	query = string_lower(string_Trim(tostring(query or "")))
	if (query == "") then return groups end

	local out = {}

	for _, bucket in ipairs(groups) do
		local items = {}

		for _, item in ipairs(bucket.items) do
			if (string_find(string_lower(item.name), query, 1, true)) then
				items[#items + 1] = item
			end
		end

		if (#items > 0) then
			out[#out + 1] = {
				id = bucket.id,
				label = bucket.label,
				group = bucket.group,
				side = bucket.side,
				items = items,
				hiddenCount = bucket.hiddenCount
			}
		end
	end

	return out
end

function ix.cinematic.bones.Pickable(entries, bShowHidden)
	local out = {}

	for _, entry in ipairs(entries or {}) do
		local name = entry.name or entry
		if (bShowHidden or !ix.cinematic.bones.IsHidden(name)) then
			out[#out + 1] = entry
		end
	end

	return out
end

function ix.cinematic.bones.PickNearest(points, mx, my, tol)
	local limit = (tol or 10) * (tol or 10)
	local best, bestD

	for _, point in ipairs(points or {}) do
		if (point.visible == false) then continue end

		local dx, dy = point.x - mx, point.y - my
		local d = dx * dx + dy * dy
		if (d > limit) then continue end

		if (!best) then
			best, bestD = point, d
		elseif (math_abs(d - bestD) <= 4) then
			if ((point.dist or math.huge) < (best.dist or math.huge)) then
				best, bestD = point, d
			end
		elseif (d < bestD) then
			best, bestD = point, d
		end
	end

	return best, bestD and math_sqrt(bestD) or nil
end

function ix.cinematic.bones.SkeletonLinks(entries)
	local byName = {}

	for _, entry in ipairs(entries or {}) do
		byName[entry.name] = entry
	end

	local out = {}

	for _, entry in ipairs(entries or {}) do
		local parent = entry.parent and byName[entry.parent]
		local guard = 0

		while (parent and ix.cinematic.bones.IsHidden(parent.name) and guard < 32) do
			parent = parent.parent and byName[parent.parent]
			guard = guard + 1
		end

		if (parent and !ix.cinematic.bones.IsHidden(entry.name)) then
			out[#out + 1] = {from = parent.name, to = entry.name}
		end
	end

	return out
end

function ix.cinematic.bones.ShortName(name)
	local text = tostring(name or "")
	text = text:gsub("^ValveBiped%.", ""):gsub("^Bip01_", "")

	return text
end
