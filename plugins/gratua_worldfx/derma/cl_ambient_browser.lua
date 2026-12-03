local function Ss(px) return ix.gratua.Scale(px) end

local RESORT_RATE = 0.75

function ix.ambient.AccentKey(kind)
	return kind == "particle" and "violet" or "cyan"
end

local ROW = {}

function ROW:Init()
	local GC = ix.gratua

	self:SetTall(Ss(52))

	self.actions = self:Add("EditablePanel")
	self.actions:Dock(RIGHT)
	self.actions:SetWide(Ss(190))
	GC.DockPadding(self.actions, 0, 9, 6, 9)

	self.toggle = self.actions:Add("ixGratuaButton")
	self.toggle:Dock(RIGHT)
	self.toggle:SetWide(Ss(52))
	self.toggle:SetButtonStyle("outline")
	self.toggle.DoClick = function()
		netstream.Start("ixAmbientToggleRequest", self.index)
	end

	self.edit = self.actions:Add("ixGratuaButton")
	self.edit:Dock(RIGHT)
	GC.DockMargin(self.edit, 5, 0, 5, 0)
	self.edit:SetWide(Ss(62))
	self.edit:SetButtonStyle("outline")
	self.edit:SetActiveText(L("ambientEditBtn"):utf8upper())
	self.edit.DoClick = function()
		netstream.Start("ixAmbientEditRequest", self.index)
	end

	self.teleport = self.actions:Add("ixGratuaButton")
	self.teleport:Dock(RIGHT)
	self.teleport:SetWide(Ss(56))
	self.teleport:SetButtonStyle("outline")
	self.teleport:SetActiveText(L("ambientTeleportBtn"):utf8upper())
	self.teleport.DoClick = function()
		netstream.Start("ixAmbientTeleport", self.index)
	end
end

function ROW:SetEmitter(index, state)
	local GC = ix.gratua

	self.index = index
	self.state = state
	self.tone = GC.Accent(ix.ambient.AccentKey(state.kind))

	self.teleport:SetAccent(self.tone.main)
	self.edit:SetAccent(self.tone.main)
end

function ROW:IsOn()
	return self.state != nil and IsValid(self.state.entity) and self.state.entity:GetActive()
end

function ROW:Distance()
	local client = LocalPlayer()

	if (!IsValid(client) or !self.state) then return 0 end

	return client:GetPos():Distance(self.state.pos)
end

function ROW:Think()
	if (!self.state) then return end

	local GC = ix.gratua
	local bOn = self:IsOn()

	self.toggle:SetActiveText(bOn and "ON" or "OFF")
	self.toggle:SetAccent(bOn and GC.colors.green or GC.colors.txFaint)
end

function ROW:Paint(w, h)
	local GC = ix.gratua
	local state = self.state
	if (!state) then return end

	local cfg = state.cfg or {}
	local bOn = self:IsOn()
	local tone = self.tone or GC.Accent("cyan")
	local rail = bOn and tone.main or GC.colors.txFaint
	local hovered = self:IsHovered()

	GC.DrawSurfacePanel(0, 0, w, h, {
		alpha = hovered and 150 or 96,
		border = false,
		notch = GC.Notch(Ss(10), "tlbr")
	})

	surface.SetDrawColor(rail.r, rail.g, rail.b, bOn and 255 or 110)
	surface.DrawRect(0, 0, Ss(3), h)

	local inset = Ss(16)

	GC.DrawText(tostring(cfg.name or "—"):utf8upper(), GC.GetFont("disp", 17), inset, h * 0.5 - Ss(8),
		bOn and GC.colors.tx or GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	local detail
	if (state.kind == "particle") then
		detail = (cfg.effect and cfg.effect != "") and cfg.effect or "—"
	else
		detail = cfg.role == "music" and ("music ×"..#(cfg.playlist or {}))
			or ("beds ×"..#(cfg.beds or {}))
	end

	local tags = table.concat(cfg.tags or {}, ", ")
	if (tags != "") then
		detail = detail.."  ·  "..tags
	end

	GC.DrawText(detail, GC.GetFont("sub", 12), inset, h * 0.5 + Ss(11),
		GC.colors.txFaint, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	GC.DrawText(math.Round(self:Distance()).."u", GC.GetFont("val", 14),
		w - Ss(206), h * 0.5, GC.WithAlpha(tone.main, bOn and 220 or 120),
		TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
end

vgui.Register("ixAmbientBrowserRow", ROW, "EditablePanel")

local PANEL = {}

local BROWSER_W = 660
local BROWSER_H = 580

function PANEL:Init()
	local GC = ix.gratua

	self.tone = GC.Accent("cyan")

	self:SetSize(Ss(BROWSER_W), Ss(BROWSER_H))
	self:Center()
	self:MakePopup()

	self.Paint = function(_, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {
			alpha = 250,
			border = self.tone.main,
			notch = GC.Notch(Ss(18), "tlbr")
		})
	end

	self.OnKeyCodePressed = function(_, key)
		if (key == KEY_ESCAPE) then
			self:Remove()

			return true
		end
	end

	local header = self:Add("EditablePanel")
	header:Dock(TOP)
	header:SetTall(Ss(66))
	GC.DockPadding(header, 20, 0, 12, 0)
	header.Paint = function(_, w, h)
		GC.DrawHeaderBand(0, 0, w, h, ix.ambient.AccentKey(self.kind), {
			border = self.tone.main,
			borderT = math.max(1, GC.Scale(3)),
			outline = true,
			notch = GC.Notch(Ss(18), "tltr")
		})

		local inset = Ss(20)

		GC.DrawGlowText(tostring(self.title or ""):utf8upper(), GC.GetFont("disp", 24),
			GC.GetFont("disp", 24, 5), inset, h * 0.5 - Ss(10),
			self.tone.main, self.tone.dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		GC.DrawAurText(self.kind == "particle" and "PARTICLE" or "SOUNDSCAPE",
			GC.GetFont("aur", 11), inset, h * 0.5 + Ss(14),
			GC.WithAlpha(self.tone.main, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

		GC.DrawText(L("ambientCount", self.count or 0):utf8upper(), GC.GetFont("val", 13),
			w - Ss(62), h * 0.5 - Ss(9), GC.WithAlpha(GC.colors.txDim, 230),
			TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		GC.DrawText(L("ambientLookHint"), GC.GetFont("sub", 11), w - Ss(62), h * 0.5 + Ss(10),
			GC.WithAlpha(self.ixLooking and self.tone.main or GC.colors.txFaint, 230),
			TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end

	self.close = header:Add("ixGratuaButton")
	self.close:Dock(RIGHT)
	GC.DockMargin(self.close, 8, 16, 0, 16)
	self.close:SetButtonStyle("outline")
	self.close:SetWide(Ss(46))
	self.close:SetActiveText("X")
	self.close:SetAccent(GC.colors.red)
	self.close.DoClick = function() self:Remove() end

	self.search = self:Add("ixGratuaEntry")
	self.search:Dock(TOP)
	GC.DockMargin(self.search, 16, 12, 16, 8)
	self.search:SetTall(Ss(34))
	self.search:SetPlaceholderText(L("ambientSearch"))
	self.search.OnChange = function()
		self:Rebuild()
	end

	self.list = self:Add("ixGratuaScroll")
	self.list:Dock(FILL)
	GC.DockMargin(self.list, 12, 0, 12, 14)

	ix.ambient.BindLookToggle(self)

	netstream.Start("ixAmbientEditing", true)

	self.rows = {}
	self.count = 0
	self.nextSort = 0
end

function PANEL:SetKind(kind)
	local GC = ix.gratua

	self.kind = kind == "particle" and "particle" or "sound"
	self.tone = GC.Accent(ix.ambient.AccentKey(self.kind))
	self.title = L(self.kind == "particle" and "viewParticlesTitle" or "viewSoundsTitle")

	if (IsValid(self.search)) then
		self.search:SetAccent(self.tone.main)
	end

	self:Rebuild()
end

function PANEL:Gather()
	local out = {}
	local filter = string.lower(string.Trim(IsValid(self.search) and self.search:GetValue() or ""))
	local client = LocalPlayer()
	local origin = IsValid(client) and client:GetPos() or vector_origin

	for index, state in pairs(ix.ambient.states) do
		if (state.kind != self.kind or !ix.ambient.IsEmitter(state.entity)) then continue end

		if (filter != "") then
			local cfg = state.cfg or {}
			local haystack = string.lower((cfg.name or "").." "..table.concat(cfg.tags or {}, " ")..
				" "..(cfg.effect or "").." "..(cfg.role or ""))

			if (!string.find(haystack, filter, 1, true)) then continue end
		end

		out[#out + 1] = {index = index, state = state, dist = origin:Distance(state.pos)}
	end

	table.sort(out, function(a, b) return a.dist < b.dist end)

	return out
end

function PANEL:Rebuild()
	if (!IsValid(self.list)) then return end

	self.list:Clear()
	self.rows = {}

	local entries = self:Gather()

	self.count = #entries
	self:FitHeight()

	for _, entry in ipairs(entries) do
		local row = self.list:Add("ixAmbientBrowserRow")
		row:Dock(TOP)
		ix.gratua.DockMargin(row, 4, 0, 4, 5)
		row:SetEmitter(entry.index, entry.state)

		self.rows[#self.rows + 1] = row
	end
end

function PANEL:FitHeight()
	local rows = math.max(self.count or 0, 1)
	local wanted = Ss(66 + 54 + 18) + rows * Ss(57) + Ss(18)
	local tall = math.Clamp(wanted, Ss(260), Ss(BROWSER_H))

	if (math.abs(self:GetTall() - tall) < 2) then return end

	self:SetTall(tall)
	self:Center()
end

function PANEL:Think()
	self:ThinkLook()

	local now = CurTime()
	if (now < self.nextSort) then return end

	self.nextSort = now + RESORT_RATE

	local live = 0

	for _, row in ipairs(self.rows) do
		if (IsValid(row) and row.state and IsValid(row.state.entity)) then
			live = live + 1
		end
	end

	if (live != #self.rows or live != self.count) then
		self:Rebuild()

		return
	end

	local order = {}

	for _, row in ipairs(self.rows) do
		if (IsValid(row)) then
			order[#order + 1] = row
		end
	end

	table.sort(order, function(a, b) return a:Distance() < b:Distance() end)

	for rank, row in ipairs(order) do
		row:SetZPos(rank)
	end
end

function PANEL:PaintOver(w, h)
	if ((self.count or 0) > 0) then return end

	local GC = ix.gratua
	local filtered = IsValid(self.search) and string.Trim(self.search:GetValue() or "") != ""

	GC.DrawText(L(filtered and "ambientNoMatch" or "ambientEmpty"), GC.GetFont("sub", 15),
		w * 0.5, h * 0.58, GC.colors.txFaint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

function PANEL:OnRemove()
	self:OnRemoveLook()
	netstream.Start("ixAmbientEditing", false)
end

vgui.Register("ixAmbientBrowser", PANEL, "EditablePanel")

netstream.Hook("ixAmbientBrowser", function(kind)
	if (IsValid(ix.ambient.browser)) then
		ix.ambient.browser:Remove()
	end

	ix.ambient.browser = vgui.Create("ixAmbientBrowser")
	ix.ambient.browser:SetKind(kind)
end)
