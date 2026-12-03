local function Ss(px) return ix.gratua.Scale(px) end

local RESORT_RATE = 0.75
local REFRESH_RATE = 2

local ROW = {}

function ROW:Init()
	local GC = ix.gratua

	self:SetTall(Ss(52))
	self.tone = GC.Accent(ix.actor.ACCENT)

	self.actions = self:Add("EditablePanel")
	self.actions:Dock(RIGHT)
	self.actions:SetWide(Ss(190))
	GC.DockPadding(self.actions, 0, 9, 6, 9)

	self.toggle = self.actions:Add("ixGratuaButton")
	self.toggle:Dock(RIGHT)
	self.toggle:SetWide(Ss(52))
	self.toggle:SetButtonStyle("outline")
	self.toggle.DoClick = function()
		netstream.Start("ixActorAction", self.index, "toggle")
	end

	self.edit = self.actions:Add("ixGratuaButton")
	self.edit:Dock(RIGHT)
	GC.DockMargin(self.edit, 5, 0, 5, 0)
	self.edit:SetWide(Ss(62))
	self.edit:SetButtonStyle("outline")
	self.edit:SetActiveText(L("actorEditBtn"):utf8upper())
	self.edit:SetAccent(self.tone.main)
	self.edit.DoClick = function()
		netstream.Start("ixActorEditRequest", self.index)
	end

	self.teleport = self.actions:Add("ixGratuaButton")
	self.teleport:Dock(RIGHT)
	self.teleport:SetWide(Ss(56))
	self.teleport:SetButtonStyle("outline")
	self.teleport:SetActiveText(L("actorTeleportBtn"):utf8upper())
	self.teleport:SetAccent(self.tone.main)
	self.teleport.DoClick = function()
		netstream.Start("ixActorTeleport", self.index)
	end
end

function ROW:SetActor(entry)
	self.index = entry.index
	self.entry = entry
end

function ROW:Entity()
	local entity = Entity(self.index or 0)

	return ix.actor.IsActor(entity) and entity or nil
end

function ROW:IsOn()
	local entity = self:Entity()

	if (entity) then return entity:GetActive() and !entity:GetDead() end

	return self.entry != nil and self.entry.active and !self.entry.dead
end

function ROW:IsDead()
	local entity = self:Entity()

	if (entity) then return entity:GetDead() end

	return self.entry != nil and self.entry.dead == true
end

function ROW:Distance()
	local client = LocalPlayer()
	if (!IsValid(client) or !self.entry) then return 0 end

	local entity = self:Entity()

	return client:GetPos():Distance(entity and entity:GetPos() or self.entry.pos)
end

function ROW:Think()
	if (!self.entry) then return end

	local GC = ix.gratua
	local bOn = self:IsOn()

	self.toggle:SetActiveText(bOn and "ON" or "OFF")
	self.toggle:SetAccent(bOn and GC.colors.green or GC.colors.txFaint)
end

function ROW:Paint(w, h)
	local GC = ix.gratua
	local entry = self.entry
	if (!entry) then return end

	local bOn = self:IsOn()
	local bDead = self:IsDead()
	local tone = self.tone or GC.Accent(ix.actor.ACCENT)
	local rail = bDead and GC.colors.red or (bOn and tone.main or GC.colors.txFaint)
	local hovered = self:IsHovered()

	GC.DrawSurfacePanel(0, 0, w, h, {
		alpha = hovered and 150 or 96,
		border = false,
		notch = GC.Notch(Ss(10), "tlbr")
	})

	surface.SetDrawColor(rail.r, rail.g, rail.b, bOn and 255 or 110)
	surface.DrawRect(0, 0, Ss(3), h)

	local inset = Ss(16)
	local title = entry.label != "" and entry.label or entry.name

	GC.DrawText(tostring(title):utf8upper(), GC.GetFont("disp", 17), inset, h * 0.5 - Ss(8),
		bOn and GC.colors.tx or GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	local detail = entry.name

	if (bDead) then
		detail = detail.."  ·  "..L("actorDead")
	end

	if (entry.lines > 0) then
		detail = detail.."  ·  "..L("actorLineCount", entry.lines)
	end

	if (entry.useMode != "none") then
		detail = detail.."  ·  "..entry.useMode
	end

	local tags = table.concat(entry.tags or {}, ", ")
	if (tags != "") then
		detail = detail.."  ·  "..tags
	end

	GC.DrawText(detail, GC.GetFont("sub", 12), inset, h * 0.5 + Ss(11),
		GC.colors.txFaint, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	GC.DrawText(math.Round(self:Distance()).."u", GC.GetFont("val", 14),
		w - Ss(206), h * 0.5, GC.WithAlpha(tone.main, bOn and 220 or 120),
		TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
end

vgui.Register("ixActorBrowserRow", ROW, "EditablePanel")

local PANEL = {}

local BROWSER_W = 660
local BROWSER_H = 580

function PANEL:Init()
	local GC = ix.gratua

	self.tone = GC.Accent(ix.actor.ACCENT)
	self.entries = {}
	self.rows = {}
	self.count = 0
	self.nextSort = 0
	self.nextRefresh = 0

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
		GC.DrawHeaderBand(0, 0, w, h, ix.actor.ACCENT, {
			border = self.tone.main,
			borderT = math.max(1, GC.Scale(3)),
			outline = true,
			notch = GC.Notch(Ss(18), "tltr")
		})

		local inset = Ss(20)

		GC.DrawGlowText(L("viewActorsTitle"):utf8upper(), GC.GetFont("disp", 24),
			GC.GetFont("disp", 24, 5), inset, h * 0.5 - Ss(10),
			self.tone.main, self.tone.dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		GC.DrawAurText("WORLD ACTORS", GC.GetFont("aur", 11),
			inset, h * 0.5 + Ss(14), GC.WithAlpha(self.tone.main, 200),
			TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

		GC.DrawText(L("actorCount", self.count or 0):utf8upper(), GC.GetFont("val", 13),
			w - Ss(62), h * 0.5, GC.WithAlpha(GC.colors.txDim, 230),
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
	self.search:SetAccent(self.tone.main)
	self.search:SetPlaceholderText(L("actorSearch"))
	self.search.OnChange = function()
		self:Rebuild()
	end

	self.list = self:Add("ixGratuaScroll")
	self.list:Dock(FILL)
	GC.DockMargin(self.list, 12, 0, 12, 14)

	ix.actor.viewing = true
end

function PANEL:OnRemove()
	ix.actor.viewing = false
end

function PANEL:SetEntries(entries)
	self.entries = entries or {}

	self:Rebuild()
end

function PANEL:Gather()
	local filter = string.lower(string.Trim(IsValid(self.search) and self.search:GetValue() or ""))
	local client = LocalPlayer()
	local origin = IsValid(client) and client:GetPos() or vector_origin
	local out = {}

	for _, entry in ipairs(self.entries) do
		if (filter != "") then
			local haystack = string.lower(entry.name.." "..entry.label.." "..
				table.concat(entry.tags or {}, " ").." "..entry.useMode)

			if (!string.find(haystack, filter, 1, true)) then continue end
		end

		out[#out + 1] = {entry = entry, dist = origin:Distance(entry.pos)}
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

	for _, item in ipairs(entries) do
		local row = self.list:Add("ixActorBrowserRow")
		row:Dock(TOP)
		ix.gratua.DockMargin(row, 4, 0, 4, 5)
		row:SetActor(item.entry)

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
	local now = CurTime()

	if (now >= self.nextRefresh) then
		self.nextRefresh = now + REFRESH_RATE

		netstream.Start("ixActorBrowseRequest")
	end

	if (now < self.nextSort) then return end
	self.nextSort = now + RESORT_RATE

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

	GC.DrawText(L(filtered and "actorNoMatch" or "actorNone"), GC.GetFont("sub", 15),
		w * 0.5, h * 0.58, GC.colors.txFaint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

vgui.Register("ixActorBrowser", PANEL, "EditablePanel")

netstream.Hook("ixActorBrowser", function(entries)
	if (IsValid(ix.actor.browser)) then
		ix.actor.browser:SetEntries(entries)

		return
	end

	ix.actor.browser = vgui.Create("ixActorBrowser")
	ix.actor.browser:SetEntries(entries)
end)
