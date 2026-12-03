local IsValid = IsValid
local EyePos = EyePos
local ipairs = ipairs
local ix = ix
local surface_SetDrawColor = surface.SetDrawColor
local surface_DrawLine = surface.DrawLine
local surface_DrawRect = surface.DrawRect
local surface_DrawOutlinedRect = surface.DrawOutlinedRect

ix.cinematic = ix.cinematic or {}

ix.cinematic.pick = ix.cinematic.pick or {}

ix.cinematic.pick.TOLERANCE = 11

function ix.cinematic.pick.Entries(model)
	if (!IsValid(model)) then return {} end
	if (model._cineBoneEntries) then return model._cineBoneEntries end

	model:SetupBones()

	local out = {}

	for i = 0, model:GetBoneCount() - 1 do
		local name = model:GetBoneName(i)
		if (name and name != "" and name != "__INVALIDBONE__") then
			local parent = model:GetBoneParent(i)
			out[#out + 1] = {
				name = name,
				index = i,
				parent = (parent and parent >= 0) and model:GetBoneName(parent) or nil
			}
		end
	end

	if (#out == 0) then return out end

	model._cineBoneEntries = out

	return out
end

function ix.cinematic.pick.WorldPos(model, name)
	if (!IsValid(model)) then return end

	local index = model:LookupBone(name or "")
	if (!index or index < 0) then return end

	model:SetupBones()

	local matrix = model:GetBoneMatrix(index)

	return matrix and matrix:GetTranslation() or nil
end

function ix.cinematic.pick.ScreenPoints(model, bShowHidden)
	if (!IsValid(model)) then return {} end

	model:SetupBones()

	local eye = EyePos()
	local out = {}

	for _, entry in ipairs(ix.cinematic.bones.Pickable(ix.cinematic.pick.Entries(model), bShowHidden)) do
		local matrix = model:GetBoneMatrix(entry.index)
		if (!matrix) then continue end
		local world = matrix:GetTranslation()
		local screen = world:ToScreen()
		out[#out + 1] = {
			name = entry.name,
			index = entry.index,
			world = world,
			x = screen.x,
			y = screen.y,
			visible = screen.visible,
			dist = eye:DistToSqr(world)
		}
	end

	return out
end

function ix.cinematic.pick.Bone(model, mx, my, bShowHidden)
	local point = ix.cinematic.bones.PickNearest(
		ix.cinematic.pick.ScreenPoints(model, bShowHidden),
		mx,
		my,
		ix.gratua.Scale(ix.cinematic.pick.TOLERANCE)
	)

	return point and point.name or nil, point
end

function ix.cinematic.pick.DrawSkeleton(model, opts)
	if (!IsValid(model)) then return end

	opts = opts or {}

	local gc, c = ix.gratua, ix.gratua.colors
	local points = ix.cinematic.pick.ScreenPoints(model, opts.showHidden)
	local byName = {}

	for _, point in ipairs(points) do
		byName[point.name] = point
	end

	surface_SetDrawColor(gc.WithAlpha(c.cyan, 70))

	for _, link in ipairs(ix.cinematic.bones.SkeletonLinks(ix.cinematic.pick.Entries(model))) do
		local a, b = byName[link.from], byName[link.to]
		if (a and b and a.visible and b.visible) then
			surface_DrawLine(a.x, a.y, b.x, b.y)
		end
	end

	for _, point in ipairs(points) do
		if (!point.visible) then continue end

		local selected = (opts.selected == point.name)
		local hovered = (opts.hovered == point.name)
		local r = gc.Scale(selected and 5 or (hovered and 4 or 2.5))

		surface_SetDrawColor(selected and c.amber or (hovered and c.cyan or gc.WithAlpha(c.tx, 150)))
		surface_DrawRect(point.x - r, point.y - r, r * 2, r * 2)

		if (selected or hovered) then
			surface_SetDrawColor(c.ink)
			surface_DrawOutlinedRect(point.x - r, point.y - r, r * 2, r * 2, 1)

			gc.DrawText(
				ix.cinematic.bones.ShortName(point.name),
				gc.GetFont("cond", 12),
				point.x + r + gc.Scale(4),
				point.y - gc.Scale(7),
				selected and c.amber or c.cyan,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)
		end
	end
end

function ix.cinematic.pick.ChannelID(objectID, name)
	return objectID.."/bone/"..name
end
