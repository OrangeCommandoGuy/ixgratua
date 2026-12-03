ix.crew = ix.crew or {}

ix.crew.BUILDER_PAGE_SIZE = 8
ix.crew.BUILDER_SECTOR_GAP = 0
ix.crew.BUILDER_SECTOR_STRIPS = 16

local FULL_CIRCLE = math.pi * 2
local LABEL_FIT_STEPS = 16

function ix.crew.BuilderSlot(x, y, inner, outer, count)
	local radiusSquared = x * x + y * y
	if (count <= 0 or radiusSquared < inner * inner or radiusSquared > outer * outer) then return end

	local width = FULL_CIRCLE / count
	local angle = (math.atan2(y, x) + math.pi * 0.5 + width * 0.5) % FULL_CIRCLE
	local within = angle % width
	if (within < ix.crew.BUILDER_SECTOR_GAP or within > width - ix.crew.BUILDER_SECTOR_GAP) then return end

	return math.floor(angle / width) + 1
end

function ix.crew.BuilderPage(ids, page)
	local size = ix.crew.BUILDER_PAGE_SIZE
	local total = math.max(1, math.ceil(#ids / size))
	page = math.Clamp(math.floor(tonumber(page) or 1), 1, total)
	local entries = {}

	for index = (page - 1) * size + 1, math.min(page * size, #ids) do
		entries[#entries + 1] = ids[index]
	end

	return entries, total, page
end

function ix.crew.BuilderSector(cx, cy, inner, outer, count, index)
	if (count <= 0) then return {} end

	local width = FULL_CIRCLE / count
	local start = -math.pi * 0.5 + (index - 1) * width - width * 0.5 + ix.crew.BUILDER_SECTOR_GAP
	local sweep = width - ix.crew.BUILDER_SECTOR_GAP * 2
	local strips = ix.crew.BUILDER_SECTOR_STRIPS
	local quads = {}

	for strip = 0, strips - 1 do
		local a = start + sweep * strip / strips
		local b = start + sweep * (strip + 1) / strips
		quads[#quads + 1] = {
			{x = cx + math.cos(a) * outer, y = cy + math.sin(a) * outer},
			{x = cx + math.cos(b) * outer, y = cy + math.sin(b) * outer},
			{x = cx + math.cos(b) * inner, y = cy + math.sin(b) * inner},
			{x = cx + math.cos(a) * inner, y = cy + math.sin(a) * inner}
		}
	end

	return quads
end

function ix.crew.BuilderLabelWidth(angle, inner, outer, count, halfHeight, padding)
	if (count <= 0 or outer <= inner) then return 0 end

	local radius = (inner + outer) * 0.5
	local x, y = math.cos(angle) * radius, math.sin(angle) * radius
	local minRadius, maxRadius = inner + padding, outer - padding
	local halfAngle = math.pi / count - padding / radius
	local lower, upper = 0, outer

	for _ = 1, LABEL_FIT_STEPS do
		local halfWidth = (lower + upper) * 0.5
		local fits = true

		for dx = -1, 1, 2 do
			for dy = -1, 1, 2 do
				local px, py = x + dx * halfWidth, y + dy * halfHeight
				local distance = math.sqrt(px * px + py * py)
				local delta = (math.atan2(py, px) - angle + math.pi) % FULL_CIRCLE - math.pi
				if (distance < minRadius or distance > maxRadius or math.abs(delta) > halfAngle) then
					fits = false
				end
			end
		end

		if (fits) then
			lower = halfWidth
		else
			upper = halfWidth
		end
	end

	return lower * 2
end

function ix.crew:GetBuilderCatalogue()
	local ids = {}

	for id in pairs(self.structures) do
		ids[#ids + 1] = id
	end

	table.sort(ids)

	return ids
end
