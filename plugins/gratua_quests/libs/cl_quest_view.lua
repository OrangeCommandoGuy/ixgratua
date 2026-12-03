ix.quest = ix.quest or {}

local ROMAN = {"I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII"}

ix.quest.CATEGORIES = {
	main      = {
		color = "red",
		tag = "questMain",
		vlabel = "storyAdminTitle",
		ax = "STORY ARC"
	},
	sidestory = {
		color = "cyan",
		tag = "questSideStory",
		vlabel = "questSide",
		ax = "SIDE STORY"
	},
	side      = {color = "amber", tag = "questContract",  vlabel = "questContr", ax = "BOUNTY"}
}

function ix.quest:GetCategoryKey(def)
	local key = def and def.category
	if (key and self.CATEGORIES[key]) then
		return key
	end

	return (def and def.bCrewQuest) and "sidestory" or "main"
end

function ix.quest:GetCategoryInfo(def, bDone)
	local gc = ix.gratua
	local meta = self.CATEGORIES[self:GetCategoryKey(def)] or self.CATEGORIES.main
	local accent = gc.Accent(bDone and "green" or meta.color)

	return {
		key = self:GetCategoryKey(def),
		color = accent.main,
		dim = accent.dim,
		glow = accent.glow,
		tag = bDone and L("questComplete2") or L(meta.tag),
		vlabel = meta.vlabel,
		ax = meta.ax
	}
end

local function MoneyText(n)
	return (string.Comma(math.Round(n)):gsub(",", " "))
end

local CHIP_KINDS = {cred = true, item = true, xp = true}

local function BuildRewards(self, def)
	if (istable(def.rewardChips) and #def.rewardChips > 0) then
		local out = {}

		for _, chip in ipairs(def.rewardChips) do
			if (istable(chip)) then
				out[#out + 1] = {
					kind = CHIP_KINDS[chip.kind] and chip.kind or "item",
					label = tostring(chip.label or ""):utf8upper(),
					value = tostring(chip.value or "")
				}
			end
		end

		return out, def.rewardSum
	end

	local rewards, sum = {}, nil

	for _, node in SortedPairs(def.nodes or {}) do
		if (node.type == "complete" and istable(node.rewards)) then
			local rw = node.rewards

			if (rw.money) then
				rewards[#rewards + 1] = {kind = "cred", label = L("gcCredits"), value = MoneyText(rw.money)}
				sum = L("questSCr", MoneyText(rw.money))
			end

			if (rw.crewXP) then
				rewards[#rewards + 1] = {
					kind = "xp",
					label = L("questCrewExperience"),
					value = "+"..rw.crewXP
				}
				sum = sum or ("+"..rw.crewXP.." XP")
			end

			if (istable(rw.items)) then
				for itemID, qty in SortedPairs(rw.items) do
					local idef = ix.item and ix.item.list and ix.item.list[itemID]
					rewards[#rewards + 1] = {
						kind = "item",
						label = tostring(idef and idef.name or itemID):utf8upper(),
						value = "× "..qty
					}
				end
			end

			break
		end
	end

	return rewards, def.rewardSum or sum
end

function ix.quest:BuildQuestView(character, id, bFinished)
	local def = self.clientDefs[id]
	if (!def) then
		return
	end

	local active = (!bFinished) and character:GetActiveQuest(id) or nil
	local curNodeID = istable(active) and active.node or nil
	local info = self:GetCategoryInfo(def, bFinished)

	local stages, visited, walk = {}, {}, def.start

	while (walk and def.nodes[walk] and !visited[walk]) do
		visited[walk] = true

		local node = def.nodes[walk]
		local t = node.type or "objective"

		if ((t == "objective" or t == "dialogue") and node.title and node.title != "") then
			stages[#stages + 1] = {id = walk, title = tostring(node.title):utf8upper()}
		end

		walk = node.next
	end

	local curIdx

	for i, s in ipairs(stages) do
		if (s.id == curNodeID) then
			curIdx = i
			break
		end
	end

	for i, s in ipairs(stages) do
		s.no = ROMAN[i] or tostring(i)

		if (bFinished) then
			s.state = "done"
		elseif (!curIdx) then
			s.state = "next"
		elseif (i < curIdx) then
			s.state = "done"
		elseif (i == curIdx) then
			s.state = "now"
		else
			s.state = "next"
		end
	end

	local objs = {}
	local node = curNodeID and def.nodes[curNodeID] or nil
	if (node and istable(node.subobjectives)) then
		local firstIncomplete = false

		for i, sub in ipairs(node.subobjectives) do
			local cur = (active.obj and active.obj[i]) or 0
			local max = sub.max or 1
			local done = cur >= max
			local failed = (istable(active.objFailed) and active.objFailed[i]) and true or false
			local passive = (sub.timed and sub.fail) and true or false

			local state
			if (failed) then
				state = "failed"
			elseif (done) then
				state = "done"
			elseif (sub.optional or passive) then
				state = "opt"
			elseif (!firstIncomplete) then
				firstIncomplete = true
				state = "now"
			else
				state = "pending"
			end

			local text = self:FormatDescription(
				sub.description or (sub.objectiveName and L(sub.objectiveName)) or "",
				cur,
				max,
				def.name
			)
			local stripped = string.Trim((text:gsub("%s*%[%s*%d+%s*/%s*%d+%s*%]%s*$", "")))
			if (stripped != "") then
				text = stripped
			end

			objs[i] = {
				desc = text,
				cur = cur,
				max = max,
				state = state,
				optional = sub.optional or false,
				timed = sub.timed and true or false,
				duration = sub.duration,
				tfail = sub.fail or nil,
				timerEnd = (sub.timed and istable(active.timerEnd)) and active.timerEnd[i] or nil
			}
		end
	end

	local pct
	if (bFinished) then
		pct = 100
	else
		local objTot, objDone = 0, 0

		for _, o in ipairs(objs) do
			if (!o.optional and !(o.timed and o.tfail)) then
				objTot = objTot + 1
				if (o.cur >= o.max) then
					objDone = objDone + 1
				end
			end
		end

		local nStages = math.max(1, #stages)
		local base = curIdx and (curIdx - 1) or 0
		local frac = (objTot > 0) and (objDone / objTot) or 0
		pct = math.Clamp(math.Round((base + frac) / nStages * 100), 0, 100)
	end

	local rewards, rewardSum = BuildRewards(self, def)
	if (bFinished) then
		rewardSum = L("questReceived")
	end

	local subLine = def.sub
	if (!subLine) then
		if (def.giver or def.region) then
			subLine = (def.giver or "")..((def.giver and def.region) and " · " or "")..(def.region or "")
		else
			subLine = def.description
		end
	end

	local authoredCode = isstring(def.code) and def.code != ""

	return {
		id = id,
		def = def,
		info = info,
		name = tostring(def.name or id):utf8upper(),
		code = string.upper(authoredCode and def.code or tostring(id)),
		authoredCode = authoredCode,
		sub = subLine,
		isNew = (!bFinished) and pct == 0,
		giver = def.giver,
		region = def.region,
		difficulty = tonumber(def.difficulty),
		description = def.description,
		done = bFinished or false,
		tracked = (character:GetPinnedQuestID() == id) and !bFinished,
		stages = stages,
		currentIdx = curIdx,
		stageLabel = (curIdx and stages[curIdx]) and (L("questStageSS2", stages[curIdx].no, stages[curIdx].title))
			or (node and tostring(node.title or (node.objectiveName and L(node.objectiveName)) or ""):utf8upper()) or "",
		currentTitle = node and tostring(node.title or (node.objectiveName and L(node.objectiveName)) or ""):utf8upper() or "",
		objectives = objs,
		rewards = rewards,
		rewardSum = rewardSum,
		pct = pct,
		marker = node and node.marker or nil
	}
end

function ix.quest:GetMarkerDistanceText(marker)
	if (!istable(marker) or !istable(marker.pos)) then
		return
	end
	local d = (Vector(marker.pos.x, marker.pos.y, marker.pos.z) - EyePos()):Length()

	return L("questSM", math.Round(d / 52.49))
end

function ix.quest.DrawDiamond(cx, cy, rx, ry, color)
	ry = ry or rx
	ix.gratua.DrawPoly({
		{x = cx, y = cy - ry, u = 0, v = 0},
		{x = cx + rx, y = cy, u = 0, v = 0},
		{x = cx, y = cy + ry, u = 0, v = 0},
		{x = cx - rx, y = cy, u = 0, v = 0}
	}, color)
end

function ix.quest.DrawTypeGlyph(key, cx, cy, r, color)
	local gc = ix.gratua

	if (key == "sidestory") then
		ix.quest.DrawDiamond(cx, cy, r * 0.42, r, color)
		ix.quest.DrawDiamond(cx, cy, r, r * 0.42, color)
	elseif (key == "side") then
		gc.StrokeClosed({
			{x = cx, y = cy - r},
			{x = cx + r, y = cy},
			{x = cx, y = cy + r},
			{x = cx - r, y = cy}
		}, color, math.max(1, gc.Scale(2)))
		ix.quest.DrawDiamond(cx, cy, r * 0.42, r * 0.42, color)
	else
		ix.quest.DrawDiamond(cx, cy, r, r, color)
	end
end

local MARK_EXTENT = 0.62
local MARK_STROKE = 0.11
local MARK_DIAMOND = 0.26
local MARK_INSET = (1 - MARK_EXTENT) * 0.5
local CHECK_PATHS = {
	{{x = 0.19, y = 0.52}, {x = 0.40, y = 0.72}, {x = 0.81, y = 0.30}}
}
local CROSS_PATHS = {
	{{x = MARK_INSET, y = MARK_INSET}, {x = 1 - MARK_INSET, y = 1 - MARK_INSET}},
	{{x = 1 - MARK_INSET, y = MARK_INSET}, {x = MARK_INSET, y = 1 - MARK_INSET}}
}

local function DrawMark(x, y, size, color, paths)
	if (size <= 0) then return end

	local half = math.max(1, size * MARK_STROKE) * 0.5
	local shapes = {}
	local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge

	for _, path in ipairs(paths) do
		local normals, sides = {}, {}

		for i = 1, #path - 1 do
			local a, b = path[i], path[i + 1]
			local dx, dy = b.x - a.x, b.y - a.y
			local length = math.sqrt(dx * dx + dy * dy)
			normals[i] = {x = -dy / length, y = dx / length}
		end

		for i, point in ipairs(path) do
			local normal = normals[i] or normals[i - 1]
			local nx, ny = normal.x, normal.y
			if (i > 1 and i < #path) then
				local previous = normals[i - 1]
				local denominator = 1 + previous.x * nx + previous.y * ny
				nx, ny = (previous.x + nx) / denominator, (previous.y + ny) / denominator
			end

			local px, py = point.x * size, point.y * size
			local a = {x = px + nx * half, y = py + ny * half, u = 0, v = 0}
			local b = {x = px - nx * half, y = py - ny * half, u = 0, v = 0}
			sides[i] = {a, b}
			left, top = math.min(left, a.x, b.x), math.min(top, a.y, b.y)
			right, bottom = math.max(right, a.x, b.x), math.max(bottom, a.y, b.y)
		end

		for i = 1, #sides - 1 do
			shapes[#shapes + 1] = {sides[i][1], sides[i][2], sides[i + 1][2], sides[i + 1][1]}
		end
	end

	local offsetX = x + (size - left - right) * 0.5
	local offsetY = y + (size - top - bottom) * 0.5
	local drawn = {}

	for _, shape in ipairs(shapes) do
		for _, vertex in ipairs(shape) do
			if (!drawn[vertex]) then
				vertex.x, vertex.y = vertex.x + offsetX, vertex.y + offsetY
				drawn[vertex] = true
			end
		end

		ix.gratua.DrawPoly(shape, color)
	end
end

function ix.quest.DrawCheck(x, y, size, color)
	DrawMark(x, y, size, color, CHECK_PATHS)
end

function ix.quest.DrawCross(x, y, size, color)
	DrawMark(x, y, size, color, CROSS_PATHS)
end

function ix.quest.DrawStateDiamond(x, y, size, color)
	ix.quest.DrawDiamond(x + size * 0.5, y + size * 0.5, size * MARK_DIAMOND, size * MARK_DIAMOND, color)
end

function ix.quest.DrawDiffPips(x, y, w, h, gap, count, color, dimColor, total)
	total = total or 5

	for i = 1, total do
		local px = x + (i - 1) * (w + gap)
		ix.gratua.DrawPoly({
			{x = px + w * 0.5, y = y, u = 0, v = 0},
			{x = px + w, y = y + h * 0.38, u = 0, v = 0},
			{x = px + w * 0.82, y = y + h, u = 0, v = 0},
			{x = px + w * 0.18, y = y + h, u = 0, v = 0},
			{x = px, y = y + h * 0.38, u = 0, v = 0}
		}, (i <= count) and color or dimColor)
	end
end

function ix.quest.FormatDuration(sec)
	sec = math.max(0, math.floor(tonumber(sec) or 0))

	return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

function ix.quest.DrawClock(cx, cy, r, color)
	local gc = ix.gratua
	local pts, n = {}, 14

	for i = 1, n do
		local a = (i / n) * math.pi * 2
		pts[i] = {x = cx + math.cos(a) * r, y = cy + math.sin(a) * r}
	end

	gc.StrokeClosed(pts, color, math.max(1, gc.Scale(1.5)))
	local t = math.max(1, gc.Scale(1.5))
	gc.editor.ThickLine(cx, cy, cx, cy - r * 0.6, t, color)
	gc.editor.ThickLine(cx, cy, cx + r * 0.48, cy + r * 0.12, t, color)
end
