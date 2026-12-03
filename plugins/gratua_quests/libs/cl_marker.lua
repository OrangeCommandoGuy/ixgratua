local PLUGIN = PLUGIN

local UNITS_PER_METRE = 52.49

local function GetMarkers()
	if (!ix.gratua) then
		return
	end

	local client = LocalPlayer()
	if (!IsValid(client)) then
		return
	end

	local character = client:GetCharacter()
	if (!character) then
		return
	end

	local pinned = character:GetPinnedQuestID()
	if (!pinned) then
		return
	end

	local active = character:GetActiveQuest(pinned)
	local def = ix.quest.clientDefs[pinned]
	if (!istable(active) or !def) then
		return
	end

	local node = def.nodes[active.node]
	if (!node) then
		return
	end

	local markers = istable(node.markers) and node.markers or (istable(node.marker) and {node.marker} or nil)
	if (!markers) then
		return
	end

	return markers, tostring(node.title or (node.objectiveName and L(node.objectiveName)) or "")
end

local function DrawMarker(marker, label)
	if (!istable(marker) or !istable(marker.pos)) then
		return
	end

	local gc = ix.gratua
	local c = gc.colors

	local pos = Vector(marker.pos.x, marker.pos.y, marker.pos.z + 24)
	local toMarker = pos - EyePos()
	if (LocalPlayer():EyeAngles():Forward():Dot(toMarker) < 0) then
		return
	end

	local screen = pos:ToScreen()
	local sx, sy = screen.x, screen.y

	local radius = gc.Scale(9)
	local shadowOff = math.max(1, radius * 0.22)
	local shadow = Color(0, 0, 0, 210)

	ix.quest.DrawDiamond(sx + shadowOff, sy + shadowOff, radius, radius, shadow)
	ix.quest.DrawDiamond(sx, sy, radius, radius, c.red)

	label = L("questSSM", (label and label != "" and label.."  ·  " or ""), math.Round(toMarker:Length() / UNITS_PER_METRE))
	local font = gc.GetFont("cond", 16)
	local ty = sy - radius - gc.Scale(8)
	local textOff = math.max(1, gc.Scale(1.5))

	gc.DrawText(label, font, sx + textOff, ty + textOff, shadow, TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
	gc.DrawText(label, font, sx, ty, c.tx, TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
end

function PLUGIN:HUDPaint()
	local markers, title = GetMarkers()
	if (!markers) then
		return
	end

	for i, marker in ipairs(markers) do
		DrawMarker(marker, i == 1 and title or nil)
	end
end
