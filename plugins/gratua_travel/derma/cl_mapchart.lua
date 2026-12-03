local function Sw(px) return ix.gratua.ScaleW(px) end
local function Sh(px) return ix.gratua.ScaleH(px) end
local function Ss(px) return ix.gratua.Scale(px) end

local STAT_KEYS = {"distance", "faction", "threat", "cost"}

local function FmtTravelTime(t)
	if (t >= 60) then
		return L("mapTimeMin", math.floor(t / 60), math.floor(t % 60))
	end

	return L("mapTimeSec", t)
end

local shipPathCache = {}

local function ComputeShipPath(fromID, toID)
	if (!fromID or !toID or fromID == "" or fromID == toID) then return end

	local cacheKey = fromID.."|"..toID
	local cached = shipPathCache[cacheKey]

	if (cached != nil) then
		return cached or nil
	end

	local adj = {}
	for id, planet in pairs(ix.spaceFlights.planets) do
		adj[id] = adj[id] or {}
		for _, link in ipairs(planet:GetLinks()) do
			adj[id][#adj[id] + 1] = link.to
			adj[link.to] = adj[link.to] or {}
			adj[link.to][#adj[link.to] + 1] = id
		end
	end

	local prev, visited, queue, head = {}, {[fromID] = true}, {fromID}, 1
	while (head <= #queue) do
		local cur = queue[head]
		head = head + 1
		if (cur == toID) then break end

		for _, nb in ipairs(adj[cur] or {}) do
			if (!visited[nb]) then
				visited[nb] = true
				prev[nb] = cur
				queue[#queue + 1] = nb
			end
		end
	end

	if (!visited[toID]) then
		shipPathCache[cacheKey] = false
		return
	end

	local route, cur = {}, toID
	while (cur) do
		table.insert(route, 1, cur)
		cur = prev[cur]
	end

	shipPathCache[cacheKey] = route
	return route
end

local PANEL = {}

function PANEL:Lbl(parent, preset, sizeRef, text, x, y, ax, glow, color)
	local l = parent:Add("ixGratuaLabel")
	l:SetPreset(preset)
	l:SetTextSize(sizeRef)
	l:SetText(text)
	if (glow) then
		l:SetGlowColor(glow)
	end

	l:SizeToContents()

	if (color) then
		l:SetTextColor(color)
	end

	ax = ax or TEXT_ALIGN_LEFT

	if (ax == TEXT_ALIGN_CENTER) then
		x = x - l:GetWide() * 0.5
	elseif (ax == TEXT_ALIGN_RIGHT) then
		x = x - l:GetWide()
	end

	l:SetPos(x, y)
	return l
end

function PANEL:Box(parent, variant, x, y, w, h)
	local p = parent:Add("ixGratuaPanel")
	if (variant) then
		p:SetVariant(variant)
	end

	p:SetPos(x, y)
	p:SetSize(w, h)
	return p
end

function PANEL:DLbl(parent, preset, sizeRef, text, opts)
	opts = opts or {}
	local l = parent:Add("ixGratuaLabel")
	l:SetPreset(preset)
	l:SetTextSize(sizeRef)
	l:SetText(text)

	if (opts.glow) then
		l:SetGlowColor(opts.glow)
	end

	if (opts.color) then
		l:SetTextColor(opts.color)
	end

	if (opts.alignX) then
		l:SetAlignX(opts.alignX)
	end

	l:SizeToContents()
	l:Dock(opts.dock or TOP)
	l:DockMargin(Ss(opts.lm or 0), Ss(opts.t or 0), Ss(opts.rm or 0), Ss(opts.b or 0))
	return l
end

function PANEL:StatRow(parent, keyText, valueText, opts)
	opts = opts or {}

	local row = parent:Add("Panel")
	row:Dock(TOP)
	row:SetTall(Ss(opts.h or 44))
	row:DockMargin(0, Ss(opts.t or 0), 0, Ss(opts.b or 12))
	row.Paint = function(self, w, h)
		surface.SetDrawColor(ix.gratua.colors.redGhost)
		surface.DrawRect(0, h - 1, w, 1)
	end

	local k = row:Add("ixGratuaLabel")
	k:SetPreset("sub")
	k:SetTextSize(opts.keySize or 14)
	k:SetText(keyText)
	k:SetAlignY(TEXT_ALIGN_CENTER)
	k:Dock(LEFT)
	k:SetWide(Ss(opts.keyW or 200))

	local v = row:Add("ixGratuaLabel")
	v:SetPreset("disp")
	v:SetTextSize(opts.valSize or 24)
	v:SetText(valueText)
	v:SetTextColor(opts.valColor or ix.gratua.colors.tx)
	v:SetAlignX(TEXT_ALIGN_RIGHT)
	v:SetAlignY(TEXT_ALIGN_CENTER)
	v:Dock(FILL)
	return v
end

function PANEL:Init()
	if (ix.gui.galaxyMapChart and IsValid(ix.gui.galaxyMapChart)) then
		ix.gui.galaxyMapChart:Remove()
	end

	ix.gui.galaxyMapChart = self
	self:SetSize(ScrW(), ScrH())

	self:SetAlpha(0)
	self:AlphaTo(255, 1, 0)

	self:CreateMap(self)

	local client = LocalPlayer()
	client:Disable3D2DParallax(true)
	client:Disable3D2DMouseTracking(true)

	self:MakePopup()
end

function PANEL:OnRemove()
	local client = LocalPlayer()
	client:Disable3D2DParallax(nil)
	client:Disable3D2DMouseTracking(nil)
end

function PANEL:Paint(w, h)
	local GC = ix.gratua

	surface.SetDrawColor(15, 13, 12, 175)
	surface.DrawRect(0, 0, w, h)
	GC.DrawScanlines(0, 0, w, h, 34)
end

function PANEL:CreateMap(canvas)
	local GC = ix.gratua

	self:Lbl(canvas, "dispGlow", 56, L("mapTitle"), Sw(56), Sh(40), nil, GC.colors.redGlow)
	self:Lbl(canvas, "aur", 16, L("mapSubtitle"), Sw(56), Sh(108))

	local field = canvas:Add("ixGratuaDotField")
	field:SetPos(Sw(56), Sh(150))
	field:SetSize(Sw(1180), Sh(870))
	field:SetColor(GC.WithAlpha(GC.colors.cyan, 40))
	field:SetSpacing(46)

	local chart = canvas:Add("ixGratuaMapChart")
	chart:SetPos(Sw(56), Sh(150))
	chart:SetSize(Sw(1180), Sh(870))
	self.chart = chart
	self.planetNodes = {}

	local shipLayer = canvas:Add("Panel")
	shipLayer:SetPos(Sw(56), Sh(150))
	shipLayer:SetSize(Sw(1180), Sh(870))
	shipLayer:SetMouseInputEnabled(false)
	shipLayer.Paint = function(s, lw, lh)
		if (!ix.spaceFlights.IsInHyperspace()) then return end

		local route = ComputeShipPath(GetNetVar("ixJumpFrom", ""), GetNetVar("ixJumpTo", ""))
		if (!route or #route < 2) then return end

		local pts = {}
		for _, id in ipairs(route) do
			local node = self.planetNodes[id]
			if (IsValid(node)) then
				local ax, ay = chart:NodeAnchor(node, chart:GetWide(), chart:GetTall())
				pts[#pts + 1] = {ax, ay}
			end
		end

		if (#pts < 2) then return end

		local segLen, total = {}, 0
		for i = 1, #pts - 1 do
			segLen[i] = math.Distance(pts[i][1], pts[i][2], pts[i + 1][1], pts[i + 1][2])
			total = total + segLen[i]
		end

		if (total <= 0) then return end

		local jumpStart = GetNetVar("ixJumpStart", CurTime())
		local jumpEnd = GetNetVar("ixJumpEnd", jumpStart + 6)
		local span = math.max(0.5, jumpEnd - jumpStart)
		local dist = math.Clamp((CurTime() - jumpStart) / span, 0, 1) * total

		local px, py = pts[#pts][1], pts[#pts][2]
		for i = 1, #pts - 1 do
			if (dist <= segLen[i]) then
				local f = (segLen[i] > 0) and (dist / segLen[i]) or 0
				px, py = Lerp(f, pts[i][1], pts[i + 1][1]), Lerp(f, pts[i][2], pts[i + 1][2])
				break
			end
			dist = dist - segLen[i]
		end

		local pulse = 1 + 0.25 * math.sin(CurTime() * 6)
		GC.DrawFilledCircle(px, py, Ss(9) * pulse, GC.WithAlpha(GC.colors.cyan, 45))
		GC.DrawFilledCircle(px, py, Ss(4), GC.colors.cyan)
	end

	local fuelGauge = canvas:Add("Panel")
	fuelGauge:SetPos(Sw(1344), Sh(60))
	fuelGauge:SetSize(Sw(520), Sh(70))
	fuelGauge.Paint = function(s, w, h)
		local fuel, maxFuel = ix.spaceFlights.GetFuel(), ix.spaceFlights.GetMaxFuel()
		local frac = (maxFuel > 0) and math.Clamp(fuel / maxFuel, 0, 1) or 0
		local accent = (frac <= 0.2) and GC.colors.red or ((frac <= 0.5) and GC.colors.amber or GC.colors.cyan)

		GC.DrawText(
			L("mapStatFuel"),
			GC.GetFontExact("sub", Ss(15)),
			0,
			0,
			GC.WithAlpha(GC.colors.cyan, 200),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		GC.DrawText(
			fuel.." / "..maxFuel,
			GC.GetFontExact("disp", Ss(24)),
			w,
			0,
			accent,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_TOP
		)

		local barY, barH = Ss(40), Ss(8)
		surface.SetDrawColor(GC.WithAlpha(GC.colors.cyan, 30))
		surface.DrawRect(0, barY, w, barH)
		surface.SetDrawColor(accent)
		surface.DrawRect(0, barY, w * frac, barH)
	end

	self:Lbl(canvas, "sub", 13, L("mapControls"),
		Sw(70), Sh(986), nil, nil, GC.WithAlpha(GC.colors.cyan, 140))

	for id, planet in SortedPairs(ix.spaceFlights.planets) do
		local pos = planet:GetMapPos()
		local text = planet:GetName()
		if (planet:GetMapState() == "here") then
			text = text..L("mapHereSuffix")
		end

		self.planetNodes[id] = chart:AddNode({
			id = id,
			text = text,
			x = pos.x,
			y = pos.y,
			state = planet:GetMapState()
		})
	end

	local seenLinks = {}
	for id, planet in SortedPairs(ix.spaceFlights.planets) do
		for _, link in ipairs(planet:GetLinks()) do
			local key = (id < link.to) and (id.."|"..link.to) or (link.to.."|"..id)
			if (!seenLinks[key] and self.planetNodes[link.to]) then
				seenLinks[key] = true
				chart:AddLink(id, link.to, link.dashed)
			end
		end
	end

	for id, planet in SortedPairs(ix.spaceFlights.planets) do
		local pos = planet:GetMapPos()
		for i, location in ipairs(planet:GetLocations()) do
			local site = chart:AddNode({
				id = "site_"..location:GetID(),
				text = location:GetName(),
				x = pos.x + 28,
				y = pos.y + 24 + (i - 1) * 26,
				state = "dim"
			})
			site:SetMouseInputEnabled(false)
			site.DoClick = nil
		end
	end

	local panel = self:Box(canvas, "clipTR", Sw(1344), Sh(150), Sw(520), Sh(870))
	panel:SetBrackets("bl")
	self:Lbl(panel, "sub", 14, L("mapDestination"), Ss(34), Ss(30), nil, nil, GC.colors.cyan)
	local nameLbl = self:Lbl(panel, "disp", 62, "", Ss(34), Ss(54))
	local aurLbl = self:Lbl(panel, "aur", 15, "", Ss(34), Ss(130))

	local etaLbl = panel:Add("ixGratuaLabel")
	etaLbl:SetPreset("disp")
	etaLbl:SetTextSize(18)
	etaLbl:SetTextColor(GC.colors.cyan)

	local preview = self:Box(panel, "dashed", Ss(34), Ss(170), Ss(452), Ss(170))
	local rslot = preview:Add("ixGratuaImageSlot")
	rslot:Dock(FILL)
	rslot:SetPlaceholder("Planet render")

	local statCol = panel:Add("Panel")
	statCol:SetPos(Ss(34), Ss(376))
	statCol:SetSize(Ss(452), Ss(220))
	local statVals = {}
	for i, key in ipairs({L("mapStatDistance"), L("mapStatFaction"), L("mapStatThreat"), L("mapStatCost")}) do
		statVals[i] = self:StatRow(statCol, key, "—", {keySize = 14, valSize = 24, keyW = 260, h = 44, b = 10})
	end

	local landTitle = self:Lbl(panel, "sub", 13, L("mapLanding"), Ss(34), Ss(610), nil, nil, GC.colors.cyan)
	local locCol = panel:Add("Panel")
	locCol:SetPos(Ss(34), Ss(636))
	locCol:SetSize(Ss(452), Ss(150))

	local function CloseMap()
		if (self.bClosing) then return end
		self.bClosing = true
		self:AlphaTo(0, 1, 0, function() self:Remove() end)
	end

	local function BuildLocations(planet)
		locCol:Clear()

		local locations = planet:GetLocations()
		landTitle:SetVisible(#locations > 0)

		if (!planet:IsCurrent()) then
			local hint = locCol:Add("ixGratuaLabel")
			hint:SetPreset("sub")
			hint:SetTextSize(13)
			hint:SetText(#locations > 0 and L("mapLandHint") or "")
			hint:SetTextColor(GC.WithAlpha(GC.colors.cyan, 140))
			hint:SizeToContents()
			hint:Dock(TOP)
			return
		end

		for _, location in ipairs(locations) do
			local btn = locCol:Add("ixGratuaButton")
			btn:SetActiveText(location:GetName())
			btn:SetButtonStyle("ghost")
			btn:SetTall(Ss(40))
			btn:Dock(TOP)
			btn:DockMargin(0, 0, 0, Ss(6))
			btn.DoClick = function()
				ix.spaceFlights.RequestLocation(location:GetID())
				CloseMap()
			end
		end
	end

	chart.OnSelected = function(_, node)
		local planet = ix.spaceFlights.GetPlanet(node.nodeID)
		if (!planet) then return end

		self.selectedPlanet = planet:GetID()
		nameLbl:SetText(planet:GetName())
		nameLbl:SizeToContents()
		aurLbl:SetText(planet:GetSubtitle())
		aurLbl:SizeToContents()
		rslot:SetPlaceholder(planet:GetName())

		if (planet:IsCurrent()) then
			etaLbl:SetText(L("mapHere"))
			etaLbl:SetTextColor(GC.colors.red)
		else
			local eta = ix.spaceFlights.GetTravelTime(ix.spaceFlights.GetCurrentPlanet(), planet)
			etaLbl:SetText(L("mapEta", FmtTravelTime(eta)))
			etaLbl:SetTextColor(GC.colors.cyan)
		end
		etaLbl:SizeToContents()
		etaLbl:SetPos(Ss(486) - etaLbl:GetWide(), Ss(126))

		for i, statKey in ipairs(STAT_KEYS) do
			local value, accent = planet:GetStat(statKey)
			statVals[i]:SetText(value or "—")
			statVals[i]:SetTextColor(value and GC.Accent(accent).main or GC.colors.tx)
		end

		local from = ix.spaceFlights.GetCurrentPlanet()
		local here = planet:IsCurrent()

		if (statVals[1]) then
			if (here or !from) then
				statVals[1]:SetText("—")
				statVals[1]:SetTextColor(GC.colors.tx)
			else
				statVals[1]:SetText(L("mapDistanceUnit", ix.spaceFlights.GetDisplayDistance(from, planet)))
				statVals[1]:SetTextColor(GC.colors.cyan)
			end
		end

		if (statVals[4]) then
			if (here) then
				statVals[4]:SetText("—")
				statVals[4]:SetTextColor(GC.colors.tx)
			else
				local cost = ix.spaceFlights.GetFuelCost(from, planet)
				statVals[4]:SetText(tostring(cost))
				statVals[4]:SetTextColor(ix.spaceFlights.HasFuel(cost) and GC.colors.cyan or GC.colors.red)
			end
		end

		BuildLocations(planet)
	end

	local startNode = self.planetNodes[ix.spaceFlights.GetCurrentPlanetID()]
	if (!startNode) then
		startNode = select(2, next(self.planetNodes))
	end
	if (startNode) then
		chart:Select(startNode)
	end

	local route = panel:Add("ixGratuaButton")
	route:SetActiveText(L("mapPlotCourse"))
	route:SetButtonStyle("solid")
	route:SizeToContents()
	route:SetPos(Ss(34), panel:GetTall() - Ss(80))
	route.DoClick = function()
		if (!self.selectedPlanet) then return end

		ix.spaceFlights.RequestTravel(self.selectedPlanet)
	end

	local close = panel:Add("ixGratuaButton")
	close:SetActiveText(L("mapClose"))
	close:SetButtonStyle("solid")
	close:SizeToContents()
	close:SetPos(panel:GetWide() - Ss(34) - close:GetWide(), panel:GetTall() - Ss(80))
	close.DoClick = CloseMap
end

function PANEL:Refresh()
	if (!IsValid(self.chart)) then return end

	for id, node in pairs(self.planetNodes or {}) do
		local planet = ix.spaceFlights.GetPlanet(id)
		if (planet and IsValid(node)) then
			local state = planet:GetMapState()
			node:SetState(state)
			node:SetActiveText(planet:GetName()..(state == "here" and L("mapHereSuffix") or ""))
			node:SizeToContents()
		end
	end

	self.chart:ComputePath()
end

PANEL.curMul = 0
PANEL.wishMul = 3
PANEL.nextVarChange = 0

PANEL.vhsX = 0.001
PANEL.vhsY = 0.001
PANEL.videoGlitch = 0.001

function PANEL:PaintOver(w, h)
	local factor = (self:GetAlpha() / 255)

	render.DrawMercFisheye(-0.01 * factor)
	render.DrawMercChromaticAberration(0.04 * factor, true)
	render.DrawMercVHS1(self.vhsX * factor, self.vhsY * factor)
	render.DrawMercVideoGlitch(self.videoGlitch * factor)

	if (self.nextVarChange < CurTime()) then
		self.wishMul = math.random(1, 2)
		self.nextVarChange = CurTime() + 0.2
	end

	self.curMul = Lerp(FrameTime() * 3, self.curMul, self.wishMul)

	DrawBloom(0.65, self.curMul * factor, self.curMul * factor, self.curMul * factor, self.curMul, 1, 1, 1, 1)

	surface.SetDrawColor(0, 0, 0, 130 * factor)
	for y = 0, h, 6 do
		surface.DrawRect(0, y, w, 2)
	end

	render.DrawMercFilmGrain(3, 2, 0.09 * factor, 0, 0.7)
end

vgui.Register("ixGratuaGalaxyMap", PANEL, "EditablePanel")
