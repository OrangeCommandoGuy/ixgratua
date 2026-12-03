local PANEL = {}
local FULL_CIRCLE = math.pi * 2
local SEG_OUTER, SEG_INNER, HUB_RADIUS = 300, 154, 148
local RING_RADIUS, GHOST_RADIUS = 362, 344
local DASH_COUNT, DASH_THICKNESS, DASH_FILL, RING_SPIN = 60, 3, 0.5, 6
local LABEL_HALF_HEIGHT, LABEL_PADDING = 38, 10
local LABEL_MAX_SIZE, LABEL_MIN_SIZE, LABEL_LINES = 22, 16, 2
local OPEN_TIME, CLOSE_TIME, HOVER_SPEED = 0.22, 0.12, 12
local CONTENT_TIME, CLICK_TIME, MOTION_EASE = 0.12, 0.14, 6
local OPEN_ALPHA, CONTENT_ALPHA, CLICK_ALPHA = 0.35, 0.5, 65
local MOTION_LINE_WIDTH = 3
local CIRCLE_SEGMENTS = 96
local CRT_SCAN_PITCH, FX_PADDING, SURFACE_UV_INSET = 5, 2, 1 / 64
local HUB_BLOCKS = {
	name = {style = "disp", size = 24, y = -82, step = 26, lines = 2},
	description = {style = "cond", size = 15, y = -22, step = 18, lines = 2},
	cost = {style = "cond", size = 14, y = 26, step = 17, lines = 2},
	status = {style = "cond", size = 14, y = 62, step = 17, lines = 3}
}

local function EaseArrival(fraction)
	return (1 - math.exp(-MOTION_EASE * math.Clamp(fraction, 0, 1))) / (1 - math.exp(-MOTION_EASE))
end

local function Disc(cx, cy, radius, color)
	if (RNDX) then
		RNDX().Circle(cx, cy, radius * 2):Color(color):Draw()
	else
		ix.gratua.DrawFilledCircle(cx, cy, radius, color, CIRCLE_SEGMENTS)
	end
end

local function Ring(cx, cy, radius, thickness, color)
	if (RNDX) then
		RNDX().Circle(cx, cy, radius * 2):Outline(thickness):Color(color):Draw()
	else
		ix.gratua.DrawRing(cx, cy, radius, thickness, color, CIRCLE_SEGMENTS)
	end
end

function PANEL:Init()
	if (IsValid(ix.gui.builderMenu)) then
		ix.gui.builderMenu:Finish(false)
	end

	ix.gui.builderMenu = self
	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)
	self:MakePopup()
	self:SetKeyboardInputEnabled(false)
	self.ids = ix.crew:GetBuilderCatalogue()
	self.page = 1
	self.opened = RealTime()
	self:Rebuild()
	input.SetCursorPos(ScrW() * 0.5, ScrH() * 0.5)
end

function PANEL:Setup(weapon)
	self.weapon = weapon
	self.reloadDown = input.IsKeyDown(KEY_R)
	netstream.Start("ixCrewBuilderMenu", true)
	self:RefreshVerdicts()
end

function PANEL:Rebuild()
	local GC = ix.gratua
	local width, height = self:GetSize()
	self.cx, self.cy = width * 0.5, height * 0.5
	self.unit = math.min(GC.Scale(1), width / 900, height / 900)
	self.inner, self.outer, self.hub = SEG_INNER * self.unit, SEG_OUTER * self.unit, HUB_RADIUS * self.unit
	self.fxSize = math.ceil((SEG_OUTER * 2 + FX_PADDING * 2) * self.unit)
	self.fxParams = {
		barrel = 0,
		scanDensity = math.Clamp(2 * self.fxSize / CRT_SCAN_PITCH, 16, 2048),
		scanGlow = 0.0025,
		grille = 0.5,
		texel = 1 / self.fxSize,
		uvInset = SURFACE_UV_INSET
	}
	local ids
	ids, self.totalPages, self.page = ix.crew.BuilderPage(self.ids, self.page)
	self.entries = {}

	for index, id in ipairs(ids) do
		local def = ix.crew:GetStructure(id)
		local angle = -math.pi * 0.5 + (index - 1) * FULL_CIRCLE / #ids
		local radius = (self.inner + self.outer) * 0.5
		self.entries[index] = {
			id = id,
			def = def,
			quads = ix.crew.BuilderSector(self.cx, self.cy, self.inner, self.outer, #ids, index),
			fxQuads = ix.crew.BuilderSector(
				self.fxSize * 0.5,
				self.fxSize * 0.5,
				self.inner,
				self.outer,
				#ids,
				index
			),
			angle = angle,
			width = ix.crew.BuilderLabelWidth(
				angle,
				self.inner,
				self.outer,
				#ids,
				LABEL_HALF_HEIGHT * self.unit,
				LABEL_PADDING * self.unit
			),
			x = self.cx + math.cos(angle) * radius,
			y = self.cy + math.sin(angle) * radius,
			allowed = false
		}
	end

	self:RefreshVerdicts()
end

function PANEL:SectorLines(text, width)
	local GC = ix.gratua

	for size = LABEL_MAX_SIZE, LABEL_MIN_SIZE, -1 do
		local font = GC.GetFont("disp", size)
		local fits = true

		for word in text:gmatch("%S+") do
			if (GC.editor.TextWidth(font, word) > width) then
				fits = false
				break
			end
		end

		if (fits) then
			local lines = GC.editor.WrapLines(text, font, width)
			if (#lines <= LABEL_LINES) then return lines, size end
		end
	end

	local font = GC.GetFont("disp", LABEL_MIN_SIZE)
	local words = {}

	for word in text:gmatch("%S+") do
		words[#words + 1] = GC.editor.Ellipsize(word, font, width)
	end

	return GC.editor.TruncLines(table.concat(words, " "), font, width, LABEL_LINES), LABEL_MIN_SIZE
end

function PANEL:HubLines(text, block)
	local u = self.unit
	local top = block.y * u - block.size * u * 0.5
	local bottom = (block.y + (block.lines - 1) * block.step + block.size * 0.5) * u
	local extent = math.max(math.abs(top), math.abs(bottom))
	local radius = self.hub - LABEL_PADDING * u
	local width = 2 * math.sqrt(math.max(0, radius * radius - extent * extent))

	return ix.gratua.editor.TruncLines(text, ix.gratua.GetFont(block.style, block.size), width, block.lines)
end

function PANEL:PerformLayout()
	if (self.ids) then
		self:Rebuild()
	end
end

function PANEL:RefreshVerdicts()
	if (!IsValid(self.weapon)) then return end

	local client = LocalPlayer()
	local character = client:GetCharacter()
	local crew = character and client:HasCrew(true)
	local depot = crew and ix.crew.depotList[crew.id]
	local characterID = character and character:GetID()
	local GC = ix.gratua

	for _, entry in ipairs(self.entries) do
		entry.allowed, entry.reason = ix.crew:CanPlaceStructure(crew, depot, characterID, entry.id)
		if (entry.allowed) then
			entry.allowed, entry.reason = ix.crew:CanPlaceStructureAt(crew, entry.id)
		end

		if (self.weapon:GetDeconstructMode()) then
			entry.allowed, entry.reason = false, "crewBuilderConstructOnly"
		end

		entry.count = ix.crew:CountStructures(crew, entry.id)
		if (entry.allowed and entry.count >= entry.def.limit) then
			entry.allowed, entry.reason = false, "crewBuilderLimit"
		end

		entry.labels, entry.labelSize = self:SectorLines(L(entry.def.name):utf8upper(), entry.width)
		entry.owned = GC.editor.Ellipsize(
			L("crewBuilderOwned", entry.count, entry.def.limit),
			GC.GetFont("cond", 14),
			entry.width
		)
		entry.nameLines = self:HubLines(L(entry.def.name):utf8upper(), HUB_BLOCKS.name)
		entry.description = self:HubLines(L(entry.def.description), HUB_BLOCKS.description)
		local parts = {}

		for _, key in ipairs(ix.crew.STRUCTURE_COSTS) do
			local amount = entry.def.cost[key]
			if (amount and amount > 0) then
				parts[#parts + 1] = L("crewBuilderCost", amount, L("gcCost"..key))
			end
		end

		entry.cost = self:HubLines(#parts > 0 and table.concat(parts, " / ") or L("gcCostFree"), HUB_BLOCKS.cost)
		local status = entry.allowed and "crewBuilderBlueprint" or entry.reason
		entry.status = self:HubLines(L(status or "crewBuilderUnavailable", entry.def.minLevel), HUB_BLOCKS.status)
	end
end

function PANEL:GetSelectedEntry()
	local x, y = self:CursorPos()
	local index = ix.crew.BuilderSlot(x - self.cx, y - self.cy, self.inner, self.outer, #self.entries)

	return index and self.entries[index]
end

function PANEL:UpdateMotion(selected)
	local now = RealTime()
	local elapsed = math.max(0, now - (self.motionAt or self.opened or now))
	local step = 1 - math.exp(-HOVER_SPEED * elapsed)
	self.motionAt = now

	if (self.finished) then
		local fraction = math.Clamp((now - self.closedAt) / CLOSE_TIME, 0, 1)
		local remaining = 1 - fraction * fraction
		self.fade = self.closeFade * remaining
		self.reveal = self.closeReveal * remaining
	else
		local fraction = EaseArrival((now - (self.opened or now)) / OPEN_TIME)
		self.fade = OPEN_ALPHA + (1 - OPEN_ALPHA) * fraction
		self.reveal = fraction
	end

	local selectedID = selected and selected.id or false
	if (selectedID != self.selectedID) then
		self.selectedID, self.hubChangedAt = selectedID, now
	end

	self.hubFade = CONTENT_ALPHA + (1 - CONTENT_ALPHA)
		* EaseArrival((now - (self.hubChangedAt or now)) / CONTENT_TIME)
	self.labelFade = CONTENT_ALPHA + (1 - CONTENT_ALPHA)
		* EaseArrival((now - (self.pageChangedAt or self.opened or now)) / CONTENT_TIME)

	for _, entry in ipairs(self.entries or {}) do
		local hover = entry.hover or 0
		entry.hover = hover + ((entry == selected and 1 or 0) - hover) * step
		entry.click = entry.clickAt and math.max(0, 1 - (now - entry.clickAt) / CLICK_TIME) or 0
		entry.click = math.Clamp(entry.click, 0, 1)
	end
end

function PANEL:OnMousePressed(code)
	if (self.finished or code != MOUSE_LEFT) then return end

	self:RefreshVerdicts()
	local entry = self:GetSelectedEntry()
	if (entry and entry.allowed) then
		entry.clickAt = RealTime()
	end
end

function PANEL:Finish(select)
	if (self.finished) then return end

	self:RefreshVerdicts()
	local entry = select and self:GetSelectedEntry()
	local client = LocalPlayer()
	local weapon = self.weapon
	local canSelect = entry and entry.allowed and IsValid(weapon) and client:Alive()
		and client:GetCharacter() and client:GetActiveWeapon() == weapon and !weapon:GetDeconstructMode()
	self:UpdateMotion(entry)
	self.closedAt, self.closeFade, self.closeReveal = RealTime(), self.fade, self.reveal
	self.confirmedEntry = canSelect and entry or nil
	self.finished = true
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)
	self:MouseCapture(false)

	if (ix.gui.builderMenu == self) then
		ix.gui.builderMenu = nil
	end

	if (IsValid(weapon) and weapon.builderMenu == self) then
		weapon.builderMenu = nil
	end

	netstream.Start("ixCrewBuilderMenu", false)

	if (canSelect) then
		entry.clickAt = RealTime()
		netstream.Start("ixCrewStructureBegin", entry.id)
	end
end

function PANEL:OnRemove()
	if (!self.finished) then
		netstream.Start("ixCrewBuilderMenu", false)
	end

	if (ix.gui.builderMenu == self) then
		ix.gui.builderMenu = nil
	end

	if (IsValid(self.weapon) and self.weapon.builderMenu == self) then
		self.weapon.builderMenu = nil
	end
end

function PANEL:Think()
	if (self.finished) then
		if (RealTime() - self.closedAt >= CLOSE_TIME) then
			self:Remove()
		end

		return
	end

	local client = LocalPlayer()
	if (!IsValid(self.weapon) or !client:Alive() or !client:GetCharacter()
		or client:GetActiveWeapon() != self.weapon or gui.IsGameUIVisible() or gui.IsConsoleVisible()) then
		self:Finish(false)

		return
	end

	if (input.IsKeyDown(KEY_ESCAPE)) then
		self:Finish(false)

		return
	end

	local reload = input.IsKeyDown(KEY_R)
	if (reload and !self.reloadDown and client:IsWepRaised()) then
		self:Finish(false)
		netstream.Start("ixCrewBuilderToggle")

		return
	end

	self.reloadDown = reload

	if (!input.IsMouseDown(MOUSE_RIGHT)) then
		self:Finish(true)

		return
	end

	if (RealTime() >= (self.nextRefresh or 0)) then
		self.nextRefresh = RealTime() + 0.25
		self:RefreshVerdicts()
	end
end

function PANEL:OnMouseWheeled(delta)
	if (self.finished) then return true end

	local page = math.Clamp(self.page - delta, 1, self.totalPages)
	if (page == self.page) then return true end

	self.page, self.pageChangedAt = page, RealTime()
	self:Rebuild()

	return true
end

function PANEL:PaintChrome(cx, cy, capture)
	local GC = ix.gratua
	local c, u = GC.colors, self.unit
	local fade = capture and 1 or (self.fade or 1)
	Disc(cx, cy, self.outer, GC.WithAlpha(c.ink, 209 * fade))
	Ring(cx, cy, self.outer, self.outer - self.inner, GC.WithAlpha(c.red, 15 * fade))
	draw.NoTexture()

	for _, entry in ipairs(self.entries) do
		local hover = entry.hover or 0
		if (hover > 0.01) then
			surface.SetDrawColor(GC.WithAlpha(c.red, 230 * hover * fade))

			for _, quad in ipairs(capture and entry.fxQuads or entry.quads) do
				surface.DrawPoly(quad)
			end
		end

		if ((entry.click or 0) > 0) then
			surface.SetDrawColor(GC.WithAlpha(c.redHot, CLICK_ALPHA * entry.click * fade))

			for _, quad in ipairs(capture and entry.fxQuads or entry.quads) do
				surface.DrawPoly(quad)
			end
		end
	end

	surface.SetDrawColor(GC.WithAlpha(c.redLine, c.redLine.a * fade))
	if (#self.entries > 1) then
		for _, entry in ipairs(self.entries) do
			local angle = entry.angle - math.pi / #self.entries
			local x, y = math.cos(angle), math.sin(angle)
			surface.DrawLine(
				cx + x * self.inner,
				cy + y * self.inner,
				cx + x * self.outer,
				cy + y * self.outer
			)
		end
	end

	Ring(cx, cy, self.outer, 2 * u, GC.WithAlpha(c.redLine, c.redLine.a * fade))
	Ring(cx, cy, self.inner, 2 * u, GC.WithAlpha(c.redLine, c.redLine.a * fade))
	Disc(cx, cy, self.hub, GC.WithAlpha(c.ink, 242 * fade))
	Ring(cx, cy, self.hub, 2 * u, GC.WithAlpha(c.red, 255 * fade))

	if (self.reveal and self.reveal > 0 and self.reveal < 1) then
		local radius = self.hub + (self.outer - self.hub) * self.reveal
		Ring(cx, cy, radius, MOTION_LINE_WIDTH * u, GC.WithAlpha(c.redHot, 255 * fade))
	end
end

function PANEL:PaintEffects()
	if (!ix.shader or !ix.shader.IsReady()) then return false end

	local material = ix.shader.GetMaterial("crt")
	if (!material) then return false end

	local size = self.fxSize
	if (self.fxTargetSize != size) then
		self.fxTarget = GetRenderTargetEx(
			"ixCrewBuilderChrome_"..size,
			size,
			size,
			RT_SIZE_LITERAL,
			MATERIAL_RT_DEPTH_SEPARATE,
			bit.bor(4, 8, 256),
			0,
			IMAGE_FORMAT_BGRA8888
		)
		self.fxTargetSize = size
	end

	render.PushRenderTarget(self.fxTarget)
	render.Clear(0, 0, 0, 0, true, true)
	cam.Start2D()
	local clipping = DisableClipping(true)
	local ok, reason = pcall(self.PaintChrome, self, size * 0.5, size * 0.5, true)
	DisableClipping(clipping)
	cam.End2D()
	render.PopRenderTarget()
	if (!ok) then
		error(reason, 0)
	end

	local params = ix.shader.SetParams("crt", material, "ui", self.fxParams)
	material = params.material or material
	material:SetTexture("$basetexture", self.fxTarget)
	render.ClearStencil()
	render.SetStencilEnable(true)
	render.SetStencilWriteMask(255)
	render.SetStencilTestMask(255)
	render.SetStencilReferenceValue(1)
	render.SetStencilPassOperation(STENCILOPERATION_KEEP)
	render.SetStencilZFailOperation(STENCILOPERATION_KEEP)
	render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_NEVER)
	render.SetStencilFailOperation(STENCILOPERATION_REPLACE)
	ix.gratua.DrawFilledCircle(self.cx, self.cy, self.outer, Color(255, 255, 255), CIRCLE_SEGMENTS)
	render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_EQUAL)
	render.SetStencilFailOperation(STENCILOPERATION_KEEP)
	surface.SetMaterial(material)
	surface.SetDrawColor(255, 255, 255, 255 * self.fade)
	ok, reason = pcall(surface.DrawTexturedRect, self.cx - size * 0.5, self.cy - size * 0.5, size, size)
	render.SetStencilEnable(false)
	if (!ok) then
		error(reason, 0)
	end

	return true
end

function PANEL:PaintOrbit()
	local GC = ix.gratua
	local c, u, fade = GC.colors, self.unit, self.fade
	Ring(self.cx, self.cy, GHOST_RADIUS * u, u, GC.WithAlpha(c.redGhost, c.redGhost.a * fade))
	local radius = RING_RADIUS * u
	local inner, outer = radius - DASH_THICKNESS * u * 0.5, radius + DASH_THICKNESS * u * 0.5
	local step = FULL_CIRCLE / DASH_COUNT
	local spin = math.rad((CurTime() * RING_SPIN) % 360)
	draw.NoTexture()
	surface.SetDrawColor(GC.WithAlpha(c.redLine, c.redLine.a * fade))

	for index = 0, DASH_COUNT - 1 do
		local a, b = spin + index * step, spin + (index + DASH_FILL) * step
		local ca, sa, cb, sb = math.cos(a), math.sin(a), math.cos(b), math.sin(b)
		surface.DrawPoly({
			{x = self.cx + ca * inner, y = self.cy + sa * inner},
			{x = self.cx + ca * outer, y = self.cy + sa * outer},
			{x = self.cx + cb * outer, y = self.cy + sb * outer},
			{x = self.cx + cb * inner, y = self.cy + sb * inner}
		})
	end
end

function PANEL:PaintHubBlock(lines, block, color)
	local GC = ix.gratua

	for index, text in ipairs(lines or {}) do
		GC.DrawText(
			text,
			GC.GetFont(block.style, block.size),
			self.cx,
			self.cy + (block.y + (index - 1) * block.step) * self.unit,
			GC.WithAlpha(color, (color.a or 255) * self.fade * (self.hubFade or 1)),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end
end

function PANEL:Paint(width, height)
	local GC = ix.gratua
	local c, u = GC.colors, self.unit
	local selected
	if (self.finished) then
		selected = self.confirmedEntry
	else
		selected = self:GetSelectedEntry()
	end

	self:UpdateMotion(selected)

	if (!self:PaintEffects()) then
		self:PaintChrome(self.cx, self.cy)
	end

	self:PaintOrbit()

	for _, entry in ipairs(self.entries) do
		local textColor = GC.LerpColor(entry.hover, c.txDim, c.ink)
		local labelTop = #entry.labels > 1 and -20 or -8

		for line, text in ipairs(entry.labels) do
			GC.DrawText(
				text,
				GC.GetFont("disp", entry.labelSize),
				entry.x,
				entry.y + (labelTop + (line - 1) * 24) * u,
				GC.WithAlpha(textColor, 255 * self.fade * self.labelFade),
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)
		end

		GC.DrawText(
			entry.owned,
			GC.GetFont("cond", 14),
			entry.x,
			entry.y + 30 * u,
			GC.WithAlpha(GC.LerpColor(entry.hover, c.redDim, c.ink), 235 * self.fade),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	local mode = IsValid(self.weapon) and self.weapon:GetDeconstructMode()
	local footerWidth = math.min(width - 40 * u, RING_RADIUS * 2 * u)
	local footer = L(mode and "crewBuilderDeconstruct" or "crewBuilderConstruct")
	if (self.totalPages > 1) then
		footer = footer.."  ·  "..L("crewBuilderPage", self.page, self.totalPages)
	end

	local modeLines = GC.editor.TruncLines(footer, GC.GetFont("cond", 15), footerWidth, 2)
	local hints = GC.editor.TruncLines(L("crewBuilderMenuHint"), GC.GetFont("cond", 15), footerWidth, 2)

	for index, text in ipairs(modeLines) do
		GC.DrawText(
			text,
			GC.GetFont("cond", 15),
			self.cx,
			self.cy + (RING_RADIUS + 24 + (index - 1) * 18) * u,
			GC.WithAlpha(c.red, 255 * self.fade),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	for index, text in ipairs(hints) do
		GC.DrawText(
			text,
			GC.GetFont("cond", 15),
			self.cx,
			self.cy + (RING_RADIUS + 34 + #modeLines * 18 + (index - 1) * 18) * u,
			GC.WithAlpha(c.txDim, 255 * self.fade),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	if (selected) then
		self:PaintHubBlock(selected.nameLines, HUB_BLOCKS.name, c.redHot)
		self:PaintHubBlock(selected.description, HUB_BLOCKS.description, c.txDim)
		self:PaintHubBlock(selected.cost, HUB_BLOCKS.cost, c.tx)
		self:PaintHubBlock(selected.status, HUB_BLOCKS.status, c.red)
	else
		local title = {style = "disp", size = 26, y = -38, step = 28, lines = 2}
		local choose = {style = "cond", size = 18, y = 30, step = 20, lines = 2}
		local cancel = {style = "cond", size = 14, y = 80, step = 16, lines = 2}
		self:PaintHubBlock(self:HubLines(L("crewBuilderTool"):utf8upper(), title), title, c.redHot)
		self:PaintHubBlock(self:HubLines(L("crewBuilderChoose"), choose), choose, c.txDim)
		self:PaintHubBlock(self:HubLines(L("crewBuilderHubCancel"), cancel), cancel, c.redDim)
	end
end

vgui.Register("ixCrewBuilderMenu", PANEL, "EditablePanel")
