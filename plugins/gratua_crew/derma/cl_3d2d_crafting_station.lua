local PANEL = {}
local NATIVE_PANEL = FindMetaTable("Panel")
local GC = ix.gratua
local BASE = "ixGCCrewTerminal"
local EMPTY = {}
local IDLE = {phase = "idle", staged = EMPTY}
local PARTS_PER_PAGE = 4
local PLANS_PER_PAGE = 6
local MAX_POINTER_EDGES = 8
local POINTER_RELEASE_GRACE_FRAMES = 1
local INPUT_Z = -32768
local WAIT_FOR_ACK = 0.6
local SNAPSHOT_RETRY = 1
local SNAPSHOT_RANGE = 560
local ZERO_ANGLE = Angle(0, 0, 0)
local TAU = math.pi * 2
local TEETH = 12
local TOOTH_PROFILE = {root = 0.73, start = 0.17, crown = 0.66, endAngle = 0.82}
local CHROME = {outline = 3, frame = 4, grid = 72, gridAlpha = 64, track = 4, scanSpeed = 148}
local MOTION = {turns = 2, waitingSpeed = 0.8, supplyLift = 0.5, supplyPulse = 0.25, supplySpeed = 5}
local WHEEL = {x = 26, y = 116, w = 450, h = 394, cx = 250, cy = 331, radius = 134, node = 43}
local NODE_LABEL = {width = 126, height = 24}
local BLUEPRINT = {x = 492, y = 116, w = 522, h = 394}
local WORKTOP = {x = 26, y = 116, w = 362, h = 394}
local DETAILS = {x = 406, y = 116, w = 608, h = 394}
local PLAN_BACK = {x = 550, y = 23, w = 62, h = 55}
local PLAN_NEXT = {x = 625, y = 23, w = 62, h = 55}
local PICK_PLAN = {x = 713, y = 23, w = 301, h = 55}
local BROWSE = {x = 386, y = 23, w = 224, h = 55}
local TRAY_BACK = {x = 12, y = 47, w = 62, h = 96}
local TRAY_NEXT = {x = 926, y = 47, w = 62, h = 96}
local CLEAR = {x = 623, y = 23, w = 159, h = 55}
local COMBINE = {x = 795, y = 23, w = 219, h = 55}
local PLAN_NODES, WELLS = {}, {}
local pointerTrace = {filter = {}}

for index = 1, PLANS_PER_PAGE do
	local angle = -TAU / 4 + (index - 1) * TAU / PLANS_PER_PAGE
	local x = WHEEL.cx + math.cos(angle) * WHEEL.radius
	local y = WHEEL.cy + math.sin(angle) * WHEEL.radius
	local labelY = y + WHEEL.node
	if (labelY + NODE_LABEL.height > WHEEL.y + WHEEL.h) then
		labelY = y - WHEEL.node - NODE_LABEL.height
	end

	PLAN_NODES[index] = {
		x = x,
		y = y,
		label = {x = x - NODE_LABEL.width / 2, y = labelY, w = NODE_LABEL.width, h = NODE_LABEL.height}
	}
end

for i = 1, PARTS_PER_PAGE do
	local x, y = 82 + (i - 1) * 211, 33
	WELLS[i] = {x = x, y = y, w = 203, h = 120, modelX = x + 45, modelY = y + 56}
end

local C = {
	shadow = Color(6, 5, 4, 154),
	steel = Color(183, 167, 156),
	steelDark = Color(88, 75, 71),
	copper = Color(155, 94, 69),
	cutout = Color(34, 27, 24),
	edge = Color(230, 209, 192)
}

local THEME = GC.colors
local GRADIENTS = {
	Material("vgui/gradient-u"),
	Material("vgui/gradient-d"),
	Material("vgui/gradient-l"),
	(Material("vgui/gradient-r"))
}
local PART_LABEL = {
	rawMaterials = "fabricatorScrap",
	materials = "fabricatorAlloy",
	hqMaterials = "fabricatorPrecision",
	credits = "fabricatorCredits"
}
local PHASE_LABEL = {
	idle = "fabricatorStandby",
	run = "fabricatorProcessing",
	commit = "fabricatorConfirming",
	done = "fabricatorDelivered",
	error = "recipeFailed",
	unknown = "fabricatorUnconfirmed"
}
local PART_ART = {
	rawMaterials = {
		{C.copper, {-30, 6, -20, -12, -1, -18, 20, -8, 28, 13, 15, 22, -18, 22}},
		{C.steelDark, {-25, 5, -15, -22, 9, -19, 18, 1, 4, 14, -13, 14}},
		{C.steel, {-20, 4, -12, -17, 6, -15, 2, -6}},
		{C.edge, {6, 10, 19, -5, 25, 7, 16, 16}}
	},
	materials = {
		{C.steelDark, {-31, 9, -12, -16, 30, -16, 30, 1, 12, 23, -31, 23}},
		{C.steel, {-31, 9, -12, -16, 30, -16, 11, 9}},
		{C.edge, {-15, -10, 24, -10, 21, -7, -18, -7}},
		{C.cutout, {-23, 14, 8, 14, 5, 19, -23, 19}}
	},
	hqMaterials = {
		{C.steelDark, {-29, -12, -15, -24, 18, -24, 29, -10, 29, 13, 16, 23, -18, 23, -29, 11}},
		{C.steel, {-23, -10, -12, -18, 14, -18, 23, -7, 23, 10, 11, 17, -15, 17, -23, 9}},
		{C.cutout, {-13, -9, 14, -9, 14, 8, -13, 8}},
		{C.edge, {-8, -4, 9, -4, 9, 4, -8, 4}}
	},
	credits = {
		{C.copper, {-20, -24, 14, -24, 23, -16, 23, 19, 16, 25, -20, 25}},
		{C.edge, {-23, -24, 12, -24, 19, -17, 19, 17, 12, 22, -23, 22}},
		{C.copper, {-13, -12, 9, -12, 9, -6, -13, -6}},
		{C.copper, {-13, 6, 4, 6, 4, 12, -13, 12}}
	},
	item = {
		{C.steelDark, {-28, -15, -17, -25, 19, -25, 29, -14, 29, 15, 18, 23, -20, 23, -28, 15}},
		{C.steel, {-24, -13, -15, -21, 17, -21, 25, -12, 25, 10, -24, 10}},
		{C.cutout, {-24, -3, 25, -3, 25, 8, -24, 8}},
		{C.copper, {-6, -7, 6, -7, 6, 13, -6, 13}}
	}
}

local NO_OUTPUT_ICON = {kind = "item"}
local BLUEPRINT_COUNT = 3
local BLUEPRINT_ART = {input = 610, output = 900, y = 344, spacing = 66}
local TRAY_FILL = Color(31, 17, 14)
local WELL_FILL = Color(54, 31, 23)
local WELL_HOT = Color(96, 39, 29)
local icons = {}

local function Contains(rect, x, y)
	return x and y and x >= rect.x and x < rect.x + rect.w and y >= rect.y and y < rect.y + rect.h
end

local function Caption(value)
	value = value:gsub("%c", " ")
	if (value:sub(1, 1) == "@") then return L(value:sub(2)) end
	return value
end

local function PartName(part)
	if (!part.id) then return L(PART_LABEL[part.kind]) end
	local item = ix.item.list[part.id]

	return Caption(item and item.name or part.id)
end

local function Text(value, font, x, y, color, width, align)
	draw.SimpleText(
		GC.editor.Ellipsize(value, font, width),
		font,
		x,
		y,
		color,
		align or TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
end

local function Box(rect, fill, edge)
	surface.SetDrawColor(fill)
	surface.DrawRect(rect.x, rect.y, rect.w, rect.h)
	surface.SetDrawColor(edge)
	surface.DrawOutlinedRect(rect.x, rect.y, rect.w, rect.h, CHROME.outline)
end

local function GetItemThumbnail(id)
	if (icons[id] != nil) then return icons[id] end
	local item = ix.item.list[id]
	local model = item and item.model
	if (!isstring(model) or model:sub(-4):lower() != ".mdl") then return end

	local path = "spawnicons/"..model:sub(1, -5):gsub("\\", "/"):lower()..".png"
	local icon = Material(path, "smooth")
	icons[id] = !icon:IsError() and icon or false
	return icons[id]
end

local function DrawPart(part, x, y, scale, alpha)
	local thumbnail = part.id and GetItemThumbnail(part.id)
	if (thumbnail) then
		local size = 62 * scale
		surface.SetMaterial(thumbnail)
		surface.SetDrawColor(255, 255, 255, 255 * alpha)
		surface.DrawTexturedRect(x - size * 0.5, y - size * 0.5, size, size)
		return
	end

	draw.NoTexture()
	surface.SetDrawColor(C.shadow.r, C.shadow.g, C.shadow.b, C.shadow.a * alpha)
	surface.DrawRect(x - 25 * scale, y + 14 * scale, 54 * scale, 12 * scale)

	for _, facet in ipairs(PART_ART[part.kind]) do
		local color, points = facet[1], facet[2]
		local vertices = facet.vertices or {}
		facet.vertices = vertices
		for i = 1, #points, 2 do
			local index = (i + 1) / 2
			local point = vertices[index] or {}
			point.x, point.y = x + points[i] * scale, y + points[i + 1] * scale
			vertices[index] = point
		end

		surface.SetDrawColor(color.r, color.g, color.b, color.a * alpha)
		surface.DrawPoly(vertices)
	end
end

local function Ring(x, y, radius, color)
	surface.DrawCircle(x, y, radius, color.r, color.g, color.b, color.a)
end

local tooth = {{}, {}, {}, {}}
local function DrawGear(x, y, radius, angle, tint)
	draw.NoTexture()
	surface.SetDrawColor(tint)
	local step = TAU / TEETH

	for i = 1, TEETH do
		local a = angle + i * step
		local b, c = a + step * TOOTH_PROFILE.start, a + step * TOOTH_PROFILE.crown
		local d = a + step * TOOTH_PROFILE.endAngle
		local root = radius * TOOTH_PROFILE.root
		tooth[1].x, tooth[1].y = x + math.cos(a) * root, y + math.sin(a) * root
		tooth[2].x, tooth[2].y = x + math.cos(b) * radius, y + math.sin(b) * radius
		tooth[3].x, tooth[3].y = x + math.cos(c) * radius, y + math.sin(c) * radius
		tooth[4].x, tooth[4].y = x + math.cos(d) * root, y + math.sin(d) * root
		surface.DrawPoly(tooth)
	end

	surface.DrawCircle(x, y, radius * 0.74, tint.r, tint.g, tint.b, tint.a)
	surface.DrawCircle(x, y, radius * 0.65, tint.r, tint.g, tint.b, tint.a)
end

local function DrawTrack(x, y, w, fraction, tint)
	surface.SetDrawColor(C.shadow)
	surface.DrawRect(x, y, w, CHROME.track)
	surface.SetDrawColor(tint)
	surface.DrawRect(x, y, w * fraction, CHROME.track)
end

local function SameSnapshot(left, right)
	if (left == right) then return true end
	if (!istable(left) or !istable(right)) then return false end

	for key, value in pairs(left) do
		if (!SameSnapshot(value, right[key])) then return false end
	end

	for key in pairs(right) do
		if (left[key] == nil) then return false end
	end

	return true
end

function PANEL:Init()
	self:SetSize(ix.crew.FABRICATOR_WIDTH, ix.crew.FABRICATOR_HEIGHT)
	self.bSkip3D2DInput = true
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)

	self.titleFont = GC.GetFontExact("disp", 38)
	self.labelFont = GC.GetFontExact("label", 24)
	self.smallFont = GC.GetFontExact("cond", 18)
	self.page, self.planPage, self.planFocus = 1, 1, 1
	self.state, self.staged = IDLE, EMPTY
	self.parts, self.outputs, self.plans = EMPTY, EMPTY, EMPTY
	self.planVisuals = {}
	self.partsByWire = EMPTY
	self.fabricatorMatParts = EMPTY
end

function PANEL:UpdateMatParts()
	local state = self.state
	local outputs = state.phase == "done" and (state.result and state.result.parts or EMPTY) or nil
	self.fabricatorMatParts = ix.crew.BuildFabricatorPiles(state.slots, self.partsByWire, outputs)
end

function PANEL:GetFabricatorMatState()
	return self.fabricatorMatParts, self.state.phase, self.state.at, self.state.changedSlot
end

function PANEL:GetFabricatorMatPointer()
	if (!self:CanOperate()) then return end

	local drag = self.gesture
	local slot = self.dropSlot
	if (self.dragPoint and drag and drag.part and !drag.upFrame
		and drag.code == MOUSE_LEFT and drag.state == self.state) then
		return self.matSlot or slot, drag.part, slot, self.dragPoint
	end

	return self.matSlot or slot
end

function PANEL:ReadPublicState()
	local entity = self:GetAnchorEntity()
	local revision = IsValid(entity) and entity.GetFabricatorRevision and entity:GetFabricatorRevision() or 0
	local snapshot = revision > 0 and entity:GetNetVar("CrewFabricator") or nil
	local current = snapshot and revision == snapshot.revision
	local state = revision == 0 and IDLE or self.state

	if (current and self.lastSnapshot != snapshot) then
		self.lastSnapshot = snapshot

		if (state.revision != revision or !SameSnapshot(state, snapshot)) then
			state = snapshot
		end
	elseif (!current) then
		self.lastSnapshot = nil
	end

	local recipes = ix.crew:GetRecipes()
	local candidate = recipes[state.recipe]
	if (self.recipeCandidate != candidate) then
		self.recipeCandidate = candidate
		self.recipeSeal = candidate and candidate:GetFabricatorSeal()
	end

	local recipe = candidate and self.recipeSeal == state.seal and candidate or nil
	local layoutChanged = self.recipes != recipes or self.recipe != recipe
	self.snapshotCurrent = current
	self.recipeCurrent = !state.recipe or recipe != nil

	if (layoutChanged) then
		if (self.recipes != recipes) then
			self.plans = ix.crew:GetFabricatorRecipes()
			self.planVisuals = {}
		end

		self.recipes, self.recipe = recipes, recipe
		self.parts = recipe and ix.crew:GetFabricatorParts(recipe.cost) or EMPTY
		self.outputs = recipe and ix.crew:GetFabricatorParts(recipe.output) or EMPTY
		self.partsByWire = {}

		for _, part in ipairs(self.parts) do
			self.partsByWire[ix.crew.GetFabricatorWireKey(part.key)] = part
		end

		self.page = 1
		self.planPage = math.min(self.planPage, self:GetPlanPages())
	end

	if (self.state != state or layoutChanged) then
		local previous = self.state
		self.state = state
		self.staged = {}

		if (previous.revision != state.revision) then
			self.waitingUntil = nil
		end

		if (!state.recipe or previous.recipe != state.recipe or state.phase != "stage") then
			self.browsing = nil
		end

		if (!state.recipe and previous.recipe) then
			self.planPage, self.planFocus = 1, 1
		end

		for _, part in ipairs(self.parts) do
			self.staged[part.key] = state.staged[ix.crew.GetFabricatorWireKey(part.key)]
		end

		self:UpdateMatParts()
	end
end

function PANEL:IsOperator()
	local entity, client = self:GetAnchorEntity(), LocalPlayer()

	return !self.bClosing and IsValid(entity) and IsValid(client) and client:Alive()
		and client:Get3D2DInteraction() == entity and entity:GetUser() == client
end

function PANEL:CanOperate()
	return self:IsOperator() and self.snapshotCurrent and self.recipeCurrent and self.state.phase == "stage"
		and (self.waitingUntil or 0) <= RealTime()
end

function PANEL:UpdateStock()
	local entity = self:GetAnchorEntity()
	local depot = self:IsOperator() and ix.crew.depotList[entity:GetOwnerCrew()] or nil
	if (!depot or !depot.ready) then
		self.stock, self.stockItems, self.stockDepot = nil, nil, nil
		return
	end

	if (self.stockDepot == depot and self.stockItems == depot.items and self.stockParts == self.parts) then return end
	self.stockDepot, self.stockItems, self.stockParts = depot, depot.items, self.parts
	self.stock = {}

	for _, part in ipairs(self.parts) do
		if (part.id) then self.stock[part.key] = ix.crew:GetDepotItemCountByID(depot, part.id) end
	end
end

function PANEL:GetPartStock(part)
	if (!self.stockDepot or !self:IsOperator()) then return end
	if (part.id) then return self.stock[part.key] end
	return self.stockDepot[part.kind]
end

function PANEL:GetPart(index)
	return self.parts[(self.page - 1) * PARTS_PER_PAGE + index]
end

function PANEL:GetMaxPage()
	return math.max(1, math.ceil(#self.parts / PARTS_PER_PAGE))
end

function PANEL:Think()
	self:ReadPublicState()
	self:UpdateStock()
	self:UpdatePointerReceiver()

	if (!self.snapshotCurrent and !self.snapshotTimer) then
		self:QueueSnapshot()
	end
end

local function IsInSnapshotRange(entity, client)
	return IsValid(entity) and IsValid(client)
		and client:GetPos():DistToSqr(entity:GetPos()) <= SNAPSHOT_RANGE * SNAPSHOT_RANGE
end

function PANEL:RetrySnapshot(name, entity, client)
	if (self.snapshotTimer != name) then return end
	self.snapshotTimer = nil

	if (self.bClosing or self:GetAnchorEntity() != entity or !IsInSnapshotRange(entity, client)) then return end
	if (entity:IsDormant()) then return end

	self:ReadPublicState()
	if (!self.snapshotCurrent) then
		netstream.Start("ixCrewFabricatorSnapshot", entity)
	end
end

function PANEL:QueueSnapshot()
	local entity, client = self:GetAnchorEntity(), LocalPlayer()
	if (self.bClosing or !IsInSnapshotRange(entity, client)) then return end
	if (!entity.GetFabricatorRevision or entity:GetFabricatorRevision() == 0) then return end

	ix.crew.fabricatorSnapshotTimer = (ix.crew.fabricatorSnapshotTimer or 0) + 1
	local name = "ixCrewFabricatorSnapshot-"..ix.crew.fabricatorSnapshotTimer
	self.snapshotTimer = name

	timer.Create(name, SNAPSHOT_RETRY, 1, function()
		if (IsValid(self)) then
			self:RetrySnapshot(name, entity, client)
		end
	end)
end

function PANEL:OnRemove()
	self:RemovePointerReceiver()
	if (!self.snapshotTimer) then return end
	timer.Remove(self.snapshotTimer)
	self.snapshotTimer = nil
end

function PANEL:SendAction(action, key, slot, target)
	if (!self:CanOperate()) then return end
	self.waitingUntil = RealTime() + WAIT_FOR_ACK
	netstream.Start("ixCrewFabricatorAction", self:GetAnchorEntity(), self.state.revision, action, key, slot, target)
end

function PANEL:GetPlan(index)
	return index and self.plans[(self.planPage - 1) * PLANS_PER_PAGE + index]
end

function PANEL:GetPlanPages()
	return math.max(1, math.ceil(#self.plans / PLANS_PER_PAGE))
end

function PANEL:IsCatalogueView()
	if (self.state.phase != "stage") then return false end
	return !self.state.recipe or self.browsing == true and self:IsOperator()
end

function PANEL:GetPlanNode(x, y)
	if (!x or !y) then return end
	for index, node in ipairs(PLAN_NODES) do
		if (!self:GetPlan(index)) then continue end

		local dx, dy = x - node.x, y - node.y
		if (dx * dx + dy * dy <= WHEEL.node * WHEEL.node or Contains(node.label, x, y)) then return index end
	end
end

function PANEL:GetPlanVisual(plan)
	local visual = self.planVisuals[plan]
	if (!visual) then
		visual = {cost = ix.crew:GetFabricatorParts(plan.cost), output = ix.crew:GetFabricatorParts(plan.output)}
		self.planVisuals[plan] = visual
	end

	return visual
end

function PANEL:SwitchPlanPage(delta)
	local page = math.Clamp(self.planPage + delta, 1, self:GetPlanPages())
	if (page == self.planPage) then return end
	self.planPage, self.planFocus = page, 1
end

function PANEL:SwitchPage(delta)
	self.page = math.Clamp(self.page + delta, 1, self:GetMaxPage())
end

function PANEL:CanReceivePointer()
	if (!self:IsOperator()) then return false end
	local entity = self:GetAnchorEntity()

	return !entity:IsDormant() and entity:IsFabricatorScreenReady()
		and !LocalPlayer().ixDisable3D2DMouseEvents and system.HasFocus() and vgui.CursorVisible()
		and !gui.IsGameUIVisible() and !gui.IsConsoleVisible()
end

function PANEL:IsBackgroundPointerPanel(panel)
	return !IsValid(panel) or panel == vgui.GetWorldPanel() or panel:GetClassName() == "CGModBase"
end

function PANEL:HasScreenPointerFocus()
	if (!self:CanReceivePointer()) then return false end
	local hovered = vgui.GetHoveredPanel()

	return hovered == self.pointerReceiver or self:IsBackgroundPointerPanel(hovered)
end

function PANEL:QueueBackgroundButton(code, down)
	local hovered = vgui.GetHoveredPanel()
	if (IsValid(hovered) and hovered == self.pointerReceiver) then return end
	if (self:IsBackgroundPointerPanel(hovered)) then
		self:QueuePointerEdge(code, down)
	end
end

function PANEL:RemovePointerReceiver()
	local receiver = self.pointerReceiver
	self.pointerReceiver = nil

	if (IsValid(receiver)) then
		receiver:Remove()
	end
end

function PANEL:UpdatePointerReceiver()
	if (!self:CanReceivePointer()) then
		self:ResetScreenPointer()
		self:RemovePointerReceiver()
		return
	end

	local hovered = vgui.GetHoveredPanel()
	local receiver = self.pointerReceiver
	local parent = hovered != receiver and IsValid(hovered) and self:IsBackgroundPointerPanel(hovered) and hovered
	if (!IsValid(receiver)) then
		receiver = vgui.Create("ixGCFabricatorPointerReceiver", parent or vgui.GetWorldPanel())
		if (!IsValid(receiver)) then return end

		receiver.fabricator = self
		self.pointerReceiver = receiver
	elseif (parent and receiver:GetParent() != parent) then
		receiver:SetParent(parent)
	end

	local w, h = receiver:GetParent():GetSize()
	if (receiver:GetWide() != w or receiver:GetTall() != h) then
		receiver:SetSize(w, h)
	end
end

function PANEL:HasPaintedInputLayout()
	return self.screenPaintCatalogue == self:IsCatalogueView()
		and self.screenPaintPlans == self.plans and self.screenPaintPlanPage == self.planPage
		and self.screenPaintSupplyPage == self.page
end

function PANEL:ProjectScreenPointer(viewOrigin, ray)
	local origin, angles = self.screenOrigin, self.screenAngles
	local relative = WorldToLocal(viewOrigin, ZERO_ANGLE, origin, angles)
	if (relative.z <= 0 or ray:Dot(self.screenNormal) >= 0) then return end

	local hit = util.IntersectRayWithPlane(viewOrigin, ray, origin, self.screenNormal)
	if (!hit) then return end

	local pos = WorldToLocal(hit, ZERO_ANGLE, origin, angles)
	local x, y = pos.x / self.screenScale, -pos.y / self.screenScale
	if (x >= 0 and y >= 0 and x < self:GetWide() and y < self:GetTall()) then
		return x, y, hit
	end
end

function PANEL:IsPointerObstructed(origin, hit)
	pointerTrace.start = origin
	pointerTrace.endpos = hit
	pointerTrace.filter[1] = self:GetAnchorEntity()
	pointerTrace.filter[2] = LocalPlayer()
	local trace = util.TraceLine(pointerTrace)

	return !trace or trace.Hit or trace.StartSolid
end

function PANEL:ClearPointerPosition()
	self.pointerX, self.pointerY = nil, nil
	self.matPart = nil
	self.dropSlot, self.matSlot = nil, nil
	self.trayX, self.trayY = nil, nil
	self.dragPoint = nil
end

function PANEL:ResetScreenPointer()
	self.gesture = nil
	self.queuedEdges = nil
	self:ClearPointerPosition()
end

function PANEL:ResolvePaintedPointer()
	local view = self.paintedPointerView
	local x, y = input.GetCursorPos()
	local ray = util.AimVector(view.angles, view.fov, x - view.x, y - view.y, view.width, view.height)

	return self:ResolvePointerHit(view.origin, ray, self.screenPaintFrame)
end

function PANEL:QueuePointerEdge(code, down, scroll)
	self:ReadPublicState()
	if (!self:HasScreenPointerFocus() or !self:CanOperate()) then
		self:ResetScreenPointer()
		return
	end

	local frame, paint = FrameNumber(), self.screenPaintFrame
	if (paint != frame and paint != frame - 1) then return end
	if (!self:HasPaintedInputLayout() or self.screenPaintState != self.state) then return end

	local queue = self.queuedEdges or {}
	if (#queue >= MAX_POINTER_EDGES) then
		self:ResetScreenPointer()
		return
	end

	queue[#queue + 1] = {
		code = code,
		down = down,
		scroll = scroll,
		hit = self:ResolvePaintedPointer(),
		paintFrame = paint,
		arrivalFrame = frame,
		state = self.state,
		plans = self.plans,
		catalogue = self.screenPaintCatalogue,
		planPage = self.screenPaintPlanPage,
		supplyPage = self.screenPaintSupplyPage,
		planFocus = self.screenPaintPlanFocus
	}
	self.queuedEdges = queue
end

function PANEL:SampleScreenPointer(view)
	self.screenDrawCompleted = false
	self.pointerSampleView = self:CanReceivePointer() and view or nil
end

function PANEL:ResolvePointerHit(origin, ray, frame)
	local x, y, screenHit = self:ProjectScreenPointer(origin, ray)
	local tableHit, dragPoint = self:GetAnchorEntity():ProjectFabricatorMat(origin, ray, frame)
	local overTable = tableHit and (!screenHit or origin:DistToSqr(tableHit.point) < origin:DistToSqr(screenHit))
	local selectedHit = overTable and tableHit.point or screenHit
	if (selectedHit and self:IsPointerObstructed(origin, selectedHit)) then return end

	if (overTable) then
		x, y = nil, nil
	else
		tableHit = EMPTY
	end

	local dropPoint = tableHit.dropPoint
	local blockedDrop = dropPoint and dropPoint != selectedHit and self:IsPointerObstructed(origin, dropPoint)

	return {
		x = x,
		y = y,
		part = tableHit.part,
		slot = tableHit.slot,
		dropSlot = !blockedDrop and tableHit.dropSlot or nil,
		trayX = !blockedDrop and tableHit.trayX or nil,
		trayY = !blockedDrop and tableHit.trayY or nil,
		dragPoint = !x and !blockedDrop and dragPoint or nil
	}
end

function PANEL:ApplyPointerHit(hit)
	self.pointerX, self.pointerY = hit.x, hit.y
	self.matPart, self.matSlot = hit.part, hit.slot
	self.dropSlot = hit.dropSlot
	self.trayX, self.trayY = hit.trayX, hit.trayY
	self.dragPoint = hit.dragPoint
	if (self:IsCatalogueView()) then
		self.planFocus = self:GetPlanNode(hit.x, hit.y) or self.planFocus
	end
end

function PANEL:ScrollPointer(delta)
	if (!self:CanOperate()) then return end
	local catalogue = self:IsCatalogueView()
	if (self.trayX and !catalogue) then
		self:SwitchPage(-delta)
	elseif (self.pointerX and catalogue) then
		self:SwitchPlanPage(-delta)
	end
end

function PANEL:IsPointerEdgeCurrent(edge, frame)
	return edge.paintFrame == frame - 1 and edge.state == self.state and edge.plans == self.plans
		and edge.catalogue == self:IsCatalogueView() and edge.planPage == self.planPage and edge.supplyPage == self.page
end

function PANEL:DispatchPointerEdge(edge)
	local x, y = self.pointerX, self.pointerY
	if (edge.scroll) then
		self:ScrollPointer(edge.scroll)
	elseif (edge.down) then
		self.gesture = nil
		self:PressScreenPointer(edge.code, x, y, edge.planFocus)
	elseif (!edge.down and self.gesture) then
		self:ReleaseScreenPointer(x, y, edge.planFocus)
	end
end

function PANEL:ExpirePointerGesture(frame)
	local gesture = self.gesture
	if (gesture and gesture.upFrame and frame > gesture.upFrame + POINTER_RELEASE_GRACE_FRAMES) then
		self.gesture = nil
	end
end

function PANEL:ConsumePointerEdges(frame)
	local edges = self.queuedEdges
	self.queuedEdges = nil
	if (!edges) then return end

	for _, edge in ipairs(edges) do
		if (edge.paintFrame == frame) then
			self.queuedEdges = self.queuedEdges or {}
			self.queuedEdges[#self.queuedEdges + 1] = edge
			continue
		end

		self:ExpirePointerGesture(edge.arrivalFrame)

		local gesture = self.gesture
		if (gesture and gesture.code != edge.code) then continue end
		if (!self:IsPointerEdgeCurrent(edge, frame) or !edge.hit) then
			self.gesture = nil
			continue
		end

		self:ApplyPointerHit(edge.hit)
		self:DispatchPointerEdge(edge)
	end
end

function PANEL:ValidateHeldGesture(frame)
	local gesture = self.gesture
	if (!gesture) then return end
	if (gesture.state != self.state or gesture.plans != self.plans or gesture.page != self.page
		or gesture.planPage != self.planPage) then
		self.gesture = nil
		return
	end

	if (!gesture.upFrame and !input.IsMouseDown(gesture.code)) then
		gesture.upFrame = frame
	end

	local crossingGap = gesture.part and gesture.code == MOUSE_LEFT
	if (!self.pointerX and !self.dropSlot and !self.matPart and !self.trayX and !crossingGap) then
		self.gesture = nil
	end
end

function PANEL:UpdateScreenPointer()
	self:ReadPublicState()
	local frame, paint = FrameNumber(), self.screenPaintFrame
	if (!self:CanOperate() or !self:HasScreenPointerFocus() or !paint or paint < frame - 1
		or self.screenPaintState != self.state or !self:HasPaintedInputLayout()) then
		self:ResetScreenPointer()
		return
	end

	if (paint != frame or self.pointerFrame == frame) then return end
	self.pointerFrame = frame

	self:ConsumePointerEdges(frame)
	self:ExpirePointerGesture(frame)

	if (!self:HasPaintedInputLayout()) then
		self:ClearPointerPosition()
		return
	end

	local hit = self:ResolvePaintedPointer()
	if (!hit) then
		self.gesture = nil
		self:ClearPointerPosition()
		return
	end

	self:ApplyPointerHit(hit)
	self:ValidateHeldGesture(frame)
end

function PANEL:GetSupplyAtCursor()
	for index, well in ipairs(WELLS) do
		if (Contains(well, self.trayX, self.trayY)) then return self:GetPart(index), well end
	end
end

function PANEL:GetPointerAction(x, y, planFocus)
	if (self:IsCatalogueView()) then
		local index = self:GetPlanNode(x, y)
		local recipe = self:GetPlan(index or planFocus)
		if (recipe and (index or Contains(PICK_PLAN, x, y))) then return "select", recipe.id end
		if (self.planPage > 1 and Contains(PLAN_BACK, x, y)) then return "planPage", -1 end
		if (self.planPage < self:GetPlanPages() and Contains(PLAN_NEXT, x, y)) then return "planPage", 1 end
		return
	end

	if (!self.recipe) then return end
	if (x) then
		if (Contains(BROWSE, x, y)) then return "browse" end
		if (Contains(CLEAR, x, y) and next(self.staged)) then return "clear" end

		if (Contains(COMBINE, x, y) and ix.crew.IsFabricatorMatReady(self.parts, self.staged)) then
			return "combine"
		end

		return
	end

	local tx, ty = self.trayX, self.trayY
	if (self.page > 1 and Contains(TRAY_BACK, tx, ty)) then return "supplyPage", -1 end
	if (self.page < self:GetMaxPage() and Contains(TRAY_NEXT, tx, ty)) then return "supplyPage", 1 end
end

function PANEL:PressScreenPointer(code, x, y, planFocus)
	self:ReadPublicState()
	if (!self:CanOperate() or !self:HasPaintedInputLayout()) then return end

	local part, well, source
	if (!x and !self:IsCatalogueView()) then
		part = self.matPart
		if (part) then
			source = "mat"
		else
			part, well = self:GetSupplyAtCursor()
			source = part and "supply"
		end
	end

	if (code == MOUSE_RIGHT and source == "supply") then return end
	local action, key = self:GetPointerAction(x, y, planFocus)
	if (!part and (code != MOUSE_LEFT or !action)) then return end

	self.gesture = {
		code = code,
		state = self.state,
		plans = self.plans,
		page = self.page,
		planPage = self.planPage,
		part = part,
		well = well,
		slot = self.matSlot,
		source = source,
		action = action,
		key = key
	}
end

function PANEL:ReleasePartGesture(gesture)
	local sameTarget = gesture.source == "supply" and Contains(gesture.well, self.trayX, self.trayY)
		or self.matSlot == gesture.slot and self.matPart == gesture.part
	local action, slot, target = ix.crew.ResolveFabricatorPartDrop(
		gesture.source,
		gesture.code,
		gesture.slot,
		self.dropSlot,
		self.trayX != nil,
		sameTarget
	)
	if (!action) then return end

	if (!slot) then
		slot = ix.crew.GetFabricatorQuickDropSlot(self.state.slotCounts or EMPTY)
	end

	self:SendAction(action, gesture.part.key, slot, target)
end

function PANEL:ReleaseScreenPointer(x, y, planFocus)
	local gesture = self.gesture
	self.gesture = nil

	self:ReadPublicState()
	if (!self:CanOperate() or gesture.state != self.state or gesture.plans != self.plans
		or gesture.page != self.page or gesture.planPage != self.planPage) then return end

	if (gesture.part) then
		self:ReleasePartGesture(gesture)
		return
	end

	local action, key = self:GetPointerAction(x, y, planFocus)
	if (!action or action != gesture.action or key != gesture.key) then return end

	if (action == "planPage") then
		self:SwitchPlanPage(key)
	elseif (action == "supplyPage") then
		self:SwitchPage(key)
	elseif (action == "browse") then
		self.browsing = true
	elseif (action == "select" and self.recipe and self.recipe.id == key) then
		self.browsing = nil
	else
		self:SendAction(action, key)
	end
end

function PANEL:OnClosed()
	self:ResetScreenPointer()
	self:RemovePointerReceiver()
	vgui.GetControlTable(BASE).OnClosed(self)
end

function PANEL:PaintControl(rect, label, enabled, mx, my)
	local over = enabled and Contains(rect, mx, my)
	Box(rect, THEME.well, over and THEME.red or THEME.redLine)
	if (over) then
		surface.SetDrawColor(THEME.redGhost)
		surface.DrawRect(rect.x, rect.y, rect.w, rect.h)
	end

	Text(
		label:utf8upper(),
		self.labelFont,
		rect.x + rect.w / 2,
		rect.y + rect.h / 2,
		enabled and THEME.tx or THEME.txDim,
		rect.w - 12,
		TEXT_ALIGN_CENTER
	)
end

function PANEL:GetFabricatorSupplyModel(index)
	local well, part = WELLS[index], self:GetPart(index)
	if (!well or !part) then return end
	local hovered = self:CanOperate() and !self:IsCatalogueView() and Contains(well, self.trayX, self.trayY)
	local lift = hovered and MOTION.supplyLift + math.sin(CurTime() * MOTION.supplySpeed) * MOTION.supplyPulse or 0

	return part, well.modelX, well.modelY, lift
end

function PANEL:PaintFabricatorTray(w, h)
	local browsing = self:IsCatalogueView() and self:IsOperator()
	local active = !browsing and self:CanOperate()
	local mx, my = self.trayX, self.trayY
	local pages = self:GetMaxPage()
	surface.SetDrawColor(TRAY_FILL)
	surface.DrawRect(0, 0, w, h)
	surface.SetDrawColor(THEME.redLine)
	surface.DrawOutlinedRect(0, 0, w, h, CHROME.frame)
	Text(L("fabricatorSupply"):utf8upper(), self.labelFont, 82, 18, THEME.red, 500)
	if (pages > 1) then
		Text(L("fabricatorPage", self.page, pages), self.smallFont, 917, 18, THEME.txDim, 160, TEXT_ALIGN_RIGHT)
		self:PaintControl(TRAY_BACK, "<", active and self.page > 1, mx, my)
		self:PaintControl(TRAY_NEXT, ">", active and self.page < pages, mx, my)
	end

	for index, well in ipairs(WELLS) do
		local part = self:GetPart(index)
		local over = part and active and !self.matPart and Contains(well, mx, my)
		Box(well, over and WELL_HOT or WELL_FILL, over and THEME.red or THEME.redLine)
		surface.SetDrawColor(C.copper)
		surface.DrawRect(well.x + 7, well.y + 7, 26, 3)
		if (!part) then continue end
		local stock = self:GetPartStock(part)
		local staged = self.staged[part.key] or 0
		local stocked = !stock or stock >= part.amount
		DrawPart(part, well.modelX, well.modelY, 0.42, 0.4)
		Text(PartName(part), self.labelFont, well.x + 82, well.y + 43, THEME.tx, 111)
		local caption = stock and L("fabricatorInStock", stock) or L("fabricatorRequired", part.amount)
		Text(caption, self.smallFont, well.x + 82, well.y + 73, stocked and THEME.txDim or THEME.red, 111)
		DrawTrack(well.x + 4, well.y + well.h - 8, well.w - 8, staged / part.amount, THEME.green)
	end
end

function PANEL:PaintRecipeWheel(active, mx, my)
	Box(WHEEL, THEME.bg1, THEME.redLine)
	local cx, cy = WHEEL.cx, WHEEL.cy
	Text(L("fabricatorRecipes"):utf8upper(), self.labelFont, 46, 141, THEME.red, 394)
	Text(L("fabricatorRecipeCount", #self.plans), self.smallFont, 454, 141, THEME.txDim, 140, TEXT_ALIGN_RIGHT)
	Ring(cx, cy, WHEEL.radius, THEME.redLine)
	Ring(cx, cy, WHEEL.radius + 9, THEME.redGhost)
	DrawGear(cx, cy, 51, self.planPage * TAU / PLANS_PER_PAGE, THEME.redLine)
	Text(L("fabricatorPage", self.planPage, self:GetPlanPages()), self.labelFont,
		cx, cy, THEME.tx, 62, TEXT_ALIGN_CENTER)

	for index, node in ipairs(PLAN_NODES) do
		local plan = self:GetPlan(index)
		local x, y = node.x, node.y
		if (!plan) then
			Ring(x, y, WHEEL.node - 3, THEME.redGhost)
			continue
		end

		local selected = index == self.planFocus
		local tint = selected and THEME.red or THEME.redLine
		local art = self:GetPlanVisual(plan).output[1] or NO_OUTPUT_ICON
		Ring(x, y, WHEEL.node, tint)
		Ring(x, y, WHEEL.node - 3, tint)
		DrawPart(art, x, y, 0.96, selected and 1 or 0.76)
		Text(
			Caption(plan.name):utf8upper(),
			self.smallFont,
			x,
			node.label.y + node.label.h / 2,
			selected and THEME.tx or THEME.txDim,
			node.label.w,
			TEXT_ALIGN_CENTER
		)
	end

	if (self:GetPlanPages() > 1) then
		self:PaintControl(PLAN_BACK, "<", active and self.planPage > 1, mx, my)
		self:PaintControl(PLAN_NEXT, ">", active and self.planPage < self:GetPlanPages(), mx, my)
	end

	local hint = self:GetPlanPages() > 1 and "fabricatorScrollPlans" or "fabricatorPickRecipeHint"
	Text(L(hint), self.smallFont, cx, 539, THEME.txDim, 394, TEXT_ALIGN_CENTER)
end

function PANEL:PaintBlueprintSide(parts, x, y)
	local shown = math.min(#parts, BLUEPRINT_COUNT)
	if (shown == 0) then
		Text("—", self.labelFont, x, y, THEME.txDim, 74, TEXT_ALIGN_CENTER)
		return
	end

	if (shown == 1) then
		local part = parts[1]
		DrawPart(part, x, y, 1.45, 1)
		Text(L("fabricatorBatch", part.amount, PartName(part)), self.smallFont,
			x, y + 57, THEME.tx, 186, TEXT_ALIGN_CENTER)
		return
	end

	for index = 1, shown do
		local part = parts[index]
		local itemX = x + (index - (shown + 1) / 2) * BLUEPRINT_ART.spacing
		DrawPart(part, itemX, y, 0.83, 1)
		Text(tostring(part.amount), self.smallFont, itemX, y + 39, THEME.tx, 60, TEXT_ALIGN_CENTER)
		Text(PartName(part), self.smallFont, itemX, y + 62, THEME.txDim, 63, TEXT_ALIGN_CENTER)
	end

	if (#parts > shown) then
		Text(L("fabricatorMore", #parts - shown), self.smallFont, x, y + 88, THEME.txDim, 186, TEXT_ALIGN_CENTER)
	end
end

function PANEL:PaintRecipeBlueprint(active, mx, my)
	local plan = self:GetPlan(self.planFocus)
	Box(BLUEPRINT, THEME.bg1, THEME.redLine)
	if (!plan) then
		Text(L("fabricatorNoPlan"), self.titleFont, 518, 164, THEME.tx, 468)
		return
	end

	local art = self:GetPlanVisual(plan)
	Text(Caption(plan.name), self.titleFont, 518, 157, THEME.tx, 468)
	Text(L("fabricatorRecipeMeta", plan.minLevel, plan.craftTime), self.labelFont, 518, 197, THEME.txDim, 468)
	Text(Caption(plan.description or ""), self.smallFont, 518, 231, THEME.txDim, 468)

	local row = BLUEPRINT_ART
	Text(L("fabricatorIngredients"):utf8upper(), self.labelFont, row.input, 278, THEME.red, 188, TEXT_ALIGN_CENTER)
	Text(L("fabricatorOutput"):utf8upper(), self.labelFont, row.output, 278, THEME.red, 188, TEXT_ALIGN_CENTER)
	self:PaintBlueprintSide(art.cost, row.input, row.y)
	self:PaintBlueprintSide(art.output, row.output, row.y)

	surface.SetDrawColor(THEME.red)
	surface.DrawRect(728, 343, 46, 3)
	surface.DrawLine(763, 333, 774, 344)
	surface.DrawLine(774, 344, 763, 355)
	self:PaintControl(PICK_PLAN, L("fabricatorOpenPlan"), active, mx, my)
end

function PANEL:PaintWorktopMap(progress, active)
	Box(WORKTOP, THEME.bg1, THEME.redLine)
	Text(L("fabricatorWorktop"):utf8upper(), self.labelFont, 48, 144, THEME.red, 320)
	local tray = {x = 49, y = 180, w = 316, h = 59}
	Box(tray, TRAY_FILL, THEME.redLine)
	for index = 1, PARTS_PER_PAGE do
		local x = tray.x + 10 + (index - 1) * 77
		surface.SetDrawColor(self:GetPart(index) and C.copper or C.cutout)
		surface.DrawRect(x, tray.y + 12, 65, 35)
	end

	for slot = 1, ix.crew.FABRICATOR_SLOTS do
		local x = tray.x + (slot - 1) * 81
		local well = {x = x, y = 267, w = 73, h = 105}
		local pile = self.fabricatorMatParts[slot] or EMPTY
		local hot = active and (self.dropSlot == slot or self.matSlot == slot)
		Box(well, hot and WELL_HOT or WELL_FILL, hot and THEME.red or THEME.redLine)
		local top = pile[#pile]
		if (top) then DrawPart(top, x + 36, 317, 0.76, 1) end
		Text(string.format("%02d", slot), self.smallFont, x + 36, 353, THEME.txDim, 60, TEXT_ALIGN_CENTER)
	end

	DrawTrack(49, 399, 316, progress, THEME.red)
	Text(L("fabricatorPadHelp"), self.smallFont, 49, 438, THEME.txDim, 316)
end

function PANEL:PaintFabricatorDetails(progress, ready, hint, now)
	local phase, result = self.state.phase, self.state.result
	local running = phase == "run" or phase == "commit"
	local landed = phase == "done"
	local name = result and result.name or self.recipe and self.recipe.name
	local title = name and Caption(name) or L("fabricatorNoPlan")
	local rotation = phase == "commit" and (now - self.state.at) * MOTION.waitingSpeed or progress * TAU * MOTION.turns
	local tint = landed and THEME.green or (running or ready) and THEME.red or THEME.redMid
	local gearX, gearY = 910, 352

	Box(DETAILS, THEME.bg1, THEME.redLine)
	Text(title, self.titleFont, 428, 156, THEME.tx, 564)

	if (self.recipe) then
		local meta = L("fabricatorRecipeMeta", self.recipe.minLevel, self.recipe.craftTime)
		Text(meta, self.labelFont, 428, 194, THEME.txDim, 564)
	end

	local output = result and result.parts[1] or self.outputs[1]
	if (output) then
		local count = result and result.total or #self.outputs
		local summary = L("fabricatorYield", output.amount, PartName(output))
		if (count > 1) then
			summary = summary..L("fabricatorMore", count - 1)
		end

		Text(summary, self.labelFont, 428, 228, THEME.tx, 564)
	end

	surface.SetDrawColor(THEME.redLine)
	surface.DrawRect(428, 253, 564, CHROME.outline)
	local section = landed and "fabricatorOutput" or "fabricatorIngredients"
	Text(L(section):utf8upper(), self.labelFont, 428, 281, THEME.red, 394)

	for index = 1, PARTS_PER_PAGE do
		local part = landed and result and result.parts[index] or !landed and self:GetPart(index)
		if (!part) then break end
		local amount = self.staged[part.key] or 0
		local caption = landed and L("fabricatorBatch", part.amount, PartName(part))
			or L("fabricatorPlaced", PartName(part), amount, part.amount)
		local color = (landed or amount >= part.amount) and THEME.green or THEME.txDim
		Text(caption, self.labelFont, 428, 319 + (index - 1) * 28, color, 394)
	end

	DrawGear(gearX, gearY, 49, rotation, tint)
	if (running) then
		local percent = L("fabricatorProgress", math.floor(progress * 100))
		Text(percent, self.smallFont, gearX, gearY, THEME.tx, 58, TEXT_ALIGN_CENTER)
		DrawTrack(gearX - 64, gearY + 59, 128, progress, THEME.red)
	elseif (landed) then
		Text(L("fabricatorDelivered"), self.smallFont, gearX, gearY + 62, THEME.green, 153, TEXT_ALIGN_CENTER)
	end

	Text(L(hint), self.smallFont, 428, 478, phase == "error" and THEME.red or THEME.txDim, 564)
end

function PANEL:PaintTerminalBackground(w, h, now)
	local accent = THEME.red
	surface.SetDrawColor(THEME.ink)
	surface.DrawRect(0, 0, w, h)
	surface.SetDrawColor(accent.r, accent.g, accent.b, CHROME.gridAlpha)
	for x = CHROME.grid * 0.5, w, CHROME.grid do
		surface.DrawRect(x, 0, 2, h)
	end

	for y = CHROME.grid * 0.5, h, CHROME.grid do
		surface.DrawRect(0, y, w, 2)
	end

	surface.SetDrawColor(THEME.redGhost)
	surface.DrawRect(0, (now * CHROME.scanSpeed) % h, w, 2)
	surface.SetDrawColor(THEME.ink)
	for _, gradient in ipairs(GRADIENTS) do
		surface.SetMaterial(gradient)
		surface.DrawTexturedRect(0, 0, w, h)
	end

	surface.SetDrawColor(THEME.redLine)
	surface.DrawOutlinedRect(0, 0, w, h, CHROME.frame)
	surface.DrawRect(26, 95, w - 52, CHROME.outline)
end

function PANEL:Paint3D2D(drawDistance)
	self.screenPaintCompleted = false
	self.screenDrawCompleted = false
	self.screenDrawCompleted = NATIVE_PANEL.Paint3D2D(self, drawDistance) and self.screenPaintCompleted
end

function PANEL:RecordScreenPaint()
	local frame, previous = FrameNumber(), self.screenPaintFrame
	local catalogue = self:IsCatalogueView()
	if (!self.screenDrawCompleted or !self.pointerSampleView
		or !catalogue and !self:GetAnchorEntity():HasFabricatorMatPaint(frame)) then
		self.screenPaintFrame = nil
		self:ResetScreenPointer()
		return
	end

	if (previous != frame and previous != frame - 1) then
		self:ResetScreenPointer()
	end

	self.screenOrigin, self.screenAngles = self.Origin, self.Angle
	self.screenNormal, self.screenScale = self.Normal, self.Scale
	self.screenPaintState = self.state
	self.screenPaintCatalogue = catalogue
	self.screenPaintPlans = self.plans
	self.screenPaintPlanPage, self.screenPaintPlanFocus = self.planPage, self.planFocus
	self.screenPaintSupplyPage = self.page
	self.screenPaintFrame = frame
	self.paintedPointerView = self.pointerSampleView

	self:UpdateScreenPointer()
end

function PANEL:Paint(w, h)
	local phase = self.state.phase
	local now = CurTime()
	local progress = phase == "run" and math.Clamp((now - self.state.at) / (self.state.ends - self.state.at), 0, 1)
		or phase == "commit" and 1 or 0
	local active, operator = self:CanOperate(), self:IsOperator()
	local catalogue = self:IsCatalogueView()
	local mx, my = operator and self.pointerX, operator and self.pointerY
	local ready = self.recipe and ix.crew.IsFabricatorMatReady(self.parts, self.staged)
	local hint = PHASE_LABEL[phase] or (operator and "fabricatorPlaceHint" or "fabricatorObserve")
	if (phase == "stage" and !self.recipeCurrent) then
		hint = "fabricatorUpdatingPlan"
	end

	self:PaintTerminalBackground(w, h, now)
	Text(L("fabricatorTitle"):utf8upper(), self.titleFont, 26, 51, THEME.red, 350)
	local badgeKey = catalogue and "fabricatorChoosePlan" or PHASE_LABEL[phase]
		or (ready and "fabricatorReady" or "fabricatorStaging")
	local badge = L(badgeKey):utf8upper()
	Text(badge, self.labelFont, 1014, 550, ready and THEME.green or THEME.txDim, 520, TEXT_ALIGN_RIGHT)

	if (catalogue) then
		self:PaintRecipeWheel(active, mx, my)
		self:PaintRecipeBlueprint(active, mx, my)
	else
		self:PaintWorktopMap(progress, active)
		self:PaintFabricatorDetails(progress, ready, hint, now)
		self:PaintControl(BROWSE, L("fabricatorRecipes"), active and self.recipe != nil, mx, my)
		self:PaintControl(CLEAR, L("fabricatorClear"), active and next(self.staged) != nil, mx, my)
		self:PaintControl(COMBINE, L("fabricatorCombine"), active and ready, mx, my)
	end

	self.screenPaintCompleted = true
end

vgui.Register("ixGCCraftingStationTerminal", PANEL, BASE)

local RECEIVER = {}

function RECEIVER:Init()
	self:SetKeyboardInputEnabled(false)
	self:SetMouseInputEnabled(true)
	self:SetZPos(INPUT_Z)
end

function RECEIVER:Paint()
end

function RECEIVER:OnCursorExited()
	if (IsValid(self.fabricator) and self.fabricator.pointerReceiver == self
		and !self.fabricator:HasScreenPointerFocus()) then
		self.fabricator:ResetScreenPointer()
	end
end

function RECEIVER:OnMousePressed(code)
	if (code != MOUSE_LEFT and code != MOUSE_RIGHT) then return end
	if (IsValid(self.fabricator) and self.fabricator.pointerReceiver == self) then
		self.fabricator:QueuePointerEdge(code, true)
	end
end

RECEIVER.OnMouseDoublePressed = RECEIVER.OnMousePressed

function RECEIVER:OnMouseReleased(code)
	if (code != MOUSE_LEFT and code != MOUSE_RIGHT) then return end
	if (IsValid(self.fabricator) and self.fabricator.pointerReceiver == self) then
		self.fabricator:QueuePointerEdge(code, false)
	end
end

function RECEIVER:OnMouseWheeled(delta)
	if (!IsValid(self.fabricator) or self.fabricator.pointerReceiver != self or delta == 0) then return end
	self.fabricator:QueuePointerEdge(nil, nil, delta)
	return true
end

vgui.Register("ixGCFabricatorPointerReceiver", RECEIVER, "Panel")
