local HUD = ix.meta.meleeHUD or {}
HUD.__index = HUD

local GC = ix.gratua
local METER = {
	segments = 20,
	facets = 2,
	radius = 34,
	thickness = 3,
	startAngle = 135,
	sweep = 270,
	gapAngle = 3,
	lowStamina = 0.25,
	trackAlpha = 235,
	emptyAlpha = 45,
	fullAlpha = 255
}

local AIM = {
	radius = 3,
	hitExpansion = 2,
	outline = 1,
	directionInner = 18,
	directionOuter = 24,
	directionThickness = 2,
	directionDimAlpha = 55
}

local DIRECTIONS = {
	{"Q_R", 0},
	{"Q_BR", 45},
	{"Q_B", 90},
	{"Q_BL", 135},
	{"Q_L", 180},
	{"Q_TL", 225},
	{"Q_T", 270},
	{"Q_TR", 315}
}

function HUD:New()
	return setmetatable({state = {}}, self)
end

function HUD:ReadState(weapon, client)
	local state = self.state
	state.stamina = nil
	state.direction = nil
	state.phase = nil

	if (ix.config.Get("staminaEnabled", true) and ix.stamina and ix.stamina.GetFraction) then
		state.stamina = math.Clamp(ix.stamina.GetFraction(client), 0, 1)
	end

	if (!weapon.gratuaSaber or !weapon.GetSaberMoveID or !weapon.GetSaberMove) then
		return state
	end

	local move = weapon:GetSaberMove(weapon:GetSaberMoveID())
	if (!move) then
		return state
	end

	state.phase = move.Family

	if (state.phase == "start" or state.phase == "transition") then
		state.direction = move.EndQuadrant
	elseif (state.phase == "attack") then
		state.direction = move.StartQuadrant
	end

	return state
end

function HUD:CanDraw(weapon, client)
	if (!IsValid(client) or !client:Alive() or !client:GetCharacter()) then return false end
	if (!IsValid(weapon) or !weapon.gratuaMelee or weapon:GetOwner() != client) then return false end
	if (weapon.DrawCrosshair == false) then return false end
	if (IsValid(Entity(client:GetLocalVar("ragdoll", 0)))) then return false end
	if (GC.IsInputBlocked()) then return false end
	if (IsValid(g_ContextMenu) and g_ContextMenu:IsVisible()) then return false end

	local characterMenu = ix.gui and ix.gui.characterMenu
	if (IsValid(characterMenu) and !characterMenu:IsClosing()) then return false end

	if (hook.Run("ShouldDrawCrosshair", client, weapon) == false) then return false end
	if (hook.Run("ShouldDrawWeaponHUD", client) == false) then return false end

	return true
end

local function LinePolygon(ax, ay, bx, by, thickness)
	local dx, dy = bx - ax, by - ay
	local length = math.sqrt(dx * dx + dy * dy)
	local ox, oy = -dy / length * thickness * 0.5, dx / length * thickness * 0.5

	return {
		{x = ax - ox, y = ay - oy},
		{x = bx - ox, y = by - oy},
		{x = bx + ox, y = by + oy},
		{x = ax + ox, y = ay + oy}
	}
end

function HUD:RecenterLayout(layout, cx, cy)
	local dx, dy = cx - layout.x, cy - layout.y
	local vertices = layout.vertices

	for index = 1, #vertices do
		local point = vertices[index]
		point.x, point.y = point.x + dx, point.y + dy
	end

	layout.x, layout.y = cx, cy
	layout.cx, layout.cy = cx, cy
end

function HUD:GetLayout(width, height, cx, cy)
	local scale = GC.Scale(1)
	local layout = self.layout

	if (layout and layout.definition == METER and layout.width == width
		and layout.height == height and layout.scale == scale) then
		if (layout.cx != cx or layout.cy != cy) then
			self:RecenterLayout(layout, cx, cy)
		end

		return layout
	end

	layout = {
		definition = METER,
		width = width,
		height = height,
		scale = scale,
		cx = cx,
		cy = cy,
		x = cx,
		y = cy,
		arcs = {},
		directions = {},
		vertices = {},
		aimOuter = {{}, {}, {}, {}},
		aimInner = {{}, {}, {}, {}}
	}

	local outer = GC.Scale(METER.radius)
	local inner = GC.Scale(METER.radius - METER.thickness)
	local step = METER.sweep / METER.segments

	for index = 1, METER.segments do
		local facets = {}
		local start = METER.startAngle + (index - 1) * step
		local sweep = step - METER.gapAngle

		for facet = 1, METER.facets do
			local from = math.rad(start + (facet - 1) / METER.facets * sweep)
			local to = math.rad(start + facet / METER.facets * sweep)
			facets[facet] = {
				{x = layout.x + math.cos(from) * outer, y = layout.y + math.sin(from) * outer},
				{x = layout.x + math.cos(to) * outer, y = layout.y + math.sin(to) * outer},
				{x = layout.x + math.cos(to) * inner, y = layout.y + math.sin(to) * inner},
				{x = layout.x + math.cos(from) * inner, y = layout.y + math.sin(from) * inner}
			}

			for _, point in ipairs(facets[facet]) do
				layout.vertices[#layout.vertices + 1] = point
			end
		end

		layout.arcs[index] = facets
	end

	for _, direction in ipairs(DIRECTIONS) do
		local angle = math.rad(direction[2])
		local dx, dy = math.cos(angle), math.sin(angle)
		layout.directions[ direction[1] ] = LinePolygon(
			cx + dx * GC.Scale(AIM.directionInner),
			cy + dy * GC.Scale(AIM.directionInner),
			cx + dx * GC.Scale(AIM.directionOuter),
			cy + dy * GC.Scale(AIM.directionOuter),
			math.max(1, GC.Scale(AIM.directionThickness))
		)

		for _, point in ipairs(layout.directions[ direction[1] ]) do
			layout.vertices[#layout.vertices + 1] = point
		end
	end

	self.layout = layout

	return layout
end

local function DrawPolygon(polygon, color, alpha)
	surface.SetDrawColor(color.r, color.g, color.b, alpha or color.a or METER.fullAlpha)
	surface.DrawPoly(polygon)
end

local function UpdateDiamond(points, x, y, radius)
	points[1].x, points[1].y = x, y - radius
	points[2].x, points[2].y = x + radius, y
	points[3].x, points[3].y = x, y + radius
	points[4].x, points[4].y = x - radius, y
end

function HUD:PaintAim(state, layout, hit, kill)
	local colors = GC.colors
	local cx, cy = layout.cx, layout.cy
	local size = GC.Scale(AIM.radius + math.Clamp(hit + kill, 0, 1) * AIM.hitExpansion)
	local tint = hit + kill > 0 and colors.redHot or colors.tx

	UpdateDiamond(layout.aimOuter, cx, cy, size)
	UpdateDiamond(layout.aimInner, cx, cy, math.max(0, size - math.max(1, GC.Scale(AIM.outline))))
	DrawPolygon(layout.aimOuter, tint)
	DrawPolygon(layout.aimInner, colors.ink)

	if (state.direction) then
		local color = state.phase == "attack" and colors.redHot or colors.amber

		for _, direction in ipairs(DIRECTIONS) do
			local selected = direction[1] == state.direction
			local alpha = selected and METER.fullAlpha or AIM.directionDimAlpha
			DrawPolygon(layout.directions[ direction[1] ], selected and color or colors.tx, alpha)
		end
	end
end

function HUD:PaintStamina(state, layout)
	local stamina = state.stamina
	if (stamina == nil) then return end

	local colors = GC.colors
	local meterColor = stamina <= METER.lowStamina and colors.amber or colors.red

	for index, facets in ipairs(layout.arcs) do
		local fraction = math.Clamp(stamina * METER.segments - index + 1, 0, 1)

		for _, polygon in ipairs(facets) do
			DrawPolygon(polygon, colors.ink, METER.trackAlpha)
			DrawPolygon(polygon, colors.txDim, METER.emptyAlpha)

			if (fraction > 0) then
				DrawPolygon(polygon, meterColor, math.Round(METER.fullAlpha * fraction))
			end
		end
	end
end

function HUD:Paint(state, cx, cy, hit, kill)
	local layout = self:GetLayout(ScrW(), ScrH(), cx, cy)

	draw.NoTexture()
	self:PaintAim(state, layout, hit or 0, kill or 0)
	self:PaintStamina(state, layout)
end

function HUD:Draw(weapon, cx, cy, hit, kill)
	local client = LocalPlayer()
	if (!self:CanDraw(weapon, client)) then return end

	self:Paint(self:ReadState(weapon, client), cx, cy, hit, kill)
end

ix.meta.meleeHUD = HUD
