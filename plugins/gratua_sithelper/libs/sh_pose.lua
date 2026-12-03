ix.pose = ix.pose or {}

ix.pose.PLACEMENT_ID = "pose"
ix.pose.PLACEMENT_CLASS = "ix_pose"

ix.pose.MAX_DISTANCE = 150
ix.pose.REQUEST_DELAY = 0.4

ix.pose.CONTACT_REACH = 10
ix.pose.PENETRATION_LIMIT = 0.5
ix.pose.SAMPLE_INSET = 2
ix.pose.SAMPLE_GRID = {3, 3, 5}

ix.pose.AXIS_LIMIT = 32
ix.pose.AXIS_STEP = 2

ix.pose.VIEW_YAW = 5
ix.pose.ROTATION_STEP = 5

ix.pose.CATEGORIES = {
	{
		id = "sitting", name = "poseCatSitting", aur = "LOWER",
		acts = {"Sit", "SitChair", "SitLean", "SitWall", "Kneel", "Down"}
	},
	{
		id = "standing", name = "poseCatStanding", aur = "UPRIGHT",
		acts = {"Stand", "Lean", "Idle", "Window", "Type", "Check", "Motion"}
	},
	{
		id = "signals", name = "poseCatSignals", aur = "SIGNAL",
		acts = {
			"Wave", "Deny", "Threat", "Knock", "KnockIdle", "Salute",
			"Thumbsup", "Thumbsdown", "Timeout", "Iseeyou", "Respectpease"
		}
	},
	{
		id = "expression", name = "poseCatExpression", aur = "MANNER",
		acts = {"Cheer", "Facepalm", "Dustoffhands", "Dustoffshoulders", "Chum", "Beatvest"}
	},
	{
		id = "dances", name = "poseCatDances", aur = "REVEL",
		acts = {"dancedj", "danceelectro", "dancefeet", "dancegoat"}
	},
	{
		id = "drill", name = "poseCatDrill", aur = "DRILL",
		acts = {"Burpee", "Bodyflex1", "Bodyflex2"}
	},
	{
		id = "distress", name = "poseCatDistress", aur = "DURESS",
		acts = {"Injured", "Arrest", "Pant"}
	},
	{
		id = "other", name = "poseCatOther", aur = "MISC", acts = {}
	}
}

ix.pose.FALLBACK_CATEGORY = "other"

local lookup, rank = {}, {}

for i = 1, #ix.pose.CATEGORIES do
	local category = ix.pose.CATEGORIES[i]

	for j = 1, #category.acts do
		lookup[ category.acts[j] ] = category.id
		rank[ category.acts[j] ] = j
	end
end

function ix.pose.CategoryOf(act)
	return lookup[act] or ix.pose.FALLBACK_CATEGORY
end

function ix.pose.Label(act)
	local text = tostring(act or "")

	text = text:gsub("(%l)(%u)", "%1 %2")
	text = text:gsub("(%a)(%d)", "%1 %2")

	return text:sub(1, 1):upper()..text:sub(2)
end

function ix.pose.SequenceName(data, variant)
	if (!istable(data) or !istable(data.sequence)) then
		return nil
	end

	local entry = data.sequence[tonumber(variant) or 0]

	if (istable(entry)) then
		entry = entry[1]
	end

	if (!isstring(entry) or entry == "") then
		return nil
	end

	return entry
end

function ix.pose.CanUse(modelClass, act, variant)
	if (!isstring(modelClass) or !isstring(act)) then
		return false
	end

	local stored = ix.act and ix.act.stored and ix.act.stored[act]
	if (!istable(stored)) then
		return false
	end

	local data = stored[modelClass]
	if (!istable(data) or !istable(data.sequence)) then
		return false
	end

	if (!isnumber(variant) or variant != math.floor(variant) or variant < 1 or variant > #data.sequence) then
		return false
	end

	return true
end

local function Spread(low, high, count)
	if (count < 2 or high <= low) then
		return {(low + high) * 0.5}
	end

	local out = {}

	for i = 0, count - 1 do
		out[#out + 1] = low + (high - low) * (i / (count - 1))
	end

	return out
end

function ix.pose.SampleOffsets(mins, maxs)
	local inset = ix.pose.SAMPLE_INSET
	local grid = ix.pose.SAMPLE_GRID

	local xs = Spread(mins.x + inset, maxs.x - inset, grid[1])
	local ys = Spread(mins.y + inset, maxs.y - inset, grid[2])
	local zs = Spread(mins.z + inset, maxs.z - inset, grid[3])

	local out = {}

	for i = 1, #xs do
		for j = 1, #ys do
			for k = 1, #zs do
				out[#out + 1] = {x = xs[i], y = ys[j], z = zs[k]}
			end
		end
	end

	return out
end

function ix.pose.IsPenetrationAcceptable(solid, total)
	if ((tonumber(total) or 0) <= 0) then
		return true
	end

	return (tonumber(solid) or 0) / total <= ix.pose.PENETRATION_LIMIT
end

function ix.pose.Build(modelClass)
	local out, byID = {}, {}

	for i = 1, #ix.pose.CATEGORIES do
		local category = ix.pose.CATEGORIES[i]

		out[i] = {
			id = category.id,
			name = category.name,
			aur = category.aur,
			entries = {}
		}

		byID[category.id] = out[i]
	end

	local names = {}

	for act in pairs((ix.act and ix.act.stored) or {}) do
		names[#names + 1] = act
	end

	table.sort(names, function(a, b)
		local ra, rb = rank[a], rank[b]

		if (ra and rb and ra != rb) then
			return ra < rb
		end

		if (ra and !rb) then
			return true
		end

		if (rb and !ra) then
			return false
		end

		return a:lower() < b:lower()
	end)

	for i = 1, #names do
		local act = names[i]
		local data = ix.act.stored[act][modelClass]

		if (istable(data) and istable(data.sequence)) then
			local category = byID[ix.pose.CategoryOf(act)]
			local count = #data.sequence

			for variant = 1, count do
				if (ix.pose.SequenceName(data, variant)) then
					category.entries[#category.entries + 1] = {
						act = act,
						variant = variant,
						count = count,
						sequence = ix.pose.SequenceName(data, variant),
						untimed = data.untimed == true
					}
				end
			end
		end
	end

	local filled = {}

	for i = 1, #out do
		if (#out[i].entries > 0) then
			filled[#filled + 1] = out[i]
		end
	end

	return filled
end

function ix.pose.BaseDefinition()
	return {
		class = ix.pose.PLACEMENT_CLASS,
		name = "poseHudTitle",
		requireGround = false,
		capabilities = {rotate = true, axis = true},
		maxDistance = ix.pose.MAX_DISTANCE,
		axisLimit = ix.pose.AXIS_LIMIT,
		axisStep = ix.pose.AXIS_STEP,
		rotationYaw = 180 + ix.pose.VIEW_YAW,
		rotationStep = ix.pose.ROTATION_STEP
	}
end

function ix.pose.PenetrationFraction(client, pos)
	local mins, maxs = client:GetHull()
	local offsets = ix.pose.SampleOffsets(mins, maxs)
	local solid = 0

	for i = 1, #offsets do
		local offset = offsets[i]

		if (bit.band(util.PointContents(pos + Vector(offset.x, offset.y, offset.z)), CONTENTS_SOLID) != 0) then
			solid = solid + 1
		end
	end

	return solid, #offsets
end

function ix.pose.IsRoomEnough(client, pos)
	return ix.pose.IsPenetrationAcceptable(ix.pose.PenetrationFraction(client, pos))
end

function ix.pose.HasContact(client, pos)
	local mins, maxs = client:GetHull()
	local reach = Vector(ix.pose.CONTACT_REACH, ix.pose.CONTACT_REACH, ix.pose.CONTACT_REACH)

	local trace = util.TraceHull({
		start = pos,
		endpos = pos,
		mins = mins - reach,
		maxs = maxs + reach,
		filter = function(entity)
			return entity != client and !entity:IsPlayer()
		end,
		mask = MASK_SOLID
	})

	return trace.Hit or trace.StartSolid
end
