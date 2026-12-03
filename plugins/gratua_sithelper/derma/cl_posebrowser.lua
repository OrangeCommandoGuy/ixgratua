local PREVIEW_FOV = 32
local PREVIEW_MARGIN = 1.12
local PREVIEW_LIFT = 0.06
local FLAT = Angle(0, 0, 0)
local CULL_MARGIN = 64
local PREVIEW_DROP = 4

local CARD_W = 176
local CARD_H = 214
local CARD_GAP = 12
local CARD_FOOT = 40
local SCROLL_ROOM = 20

local PANEL = {}

function PANEL:Init()
	self:SetCursor("none")
	self:SetMouseInputEnabled(false)
	self:SetFOV(PREVIEW_FOV)
	self:SetAmbientLight(Color(70, 62, 58))
	self:SetDirectionalLight(BOX_TOP, Color(190, 170, 162))
	self:SetDirectionalLight(BOX_FRONT, Color(150, 132, 126))

	self.sequence = nil
end

function PANEL:SetPose(model, sequenceName)
	self:SetModel(model)

	local entity = self:GetEntity()
	if (!IsValid(entity)) then
		return
	end

	ix.pose.DressLikePlayer(entity, LocalPlayer())
	entity:SetIK(false)
	entity:SetAngles(FLAT)

	local sequence = entity:LookupSequence(sequenceName or "")

	self.sequence = (sequence and sequence > 0) and sequence or nil

	if (self.sequence) then
		entity:ResetSequence(self.sequence)
		entity:SetCycle(0)
	end

	self:FrameEntity()
end

function PANEL:GetSubjectBounds(entity)
	if (self.sequence and entity.GetSequenceInfo) then
		local info = entity:GetSequenceInfo(self.sequence)

		if (istable(info) and isvector(info.bbmin) and isvector(info.bbmax)) then
			local size = info.bbmax - info.bbmin

			if (size.x > 1 and size.y > 1 and size.z > 1) then
				return info.bbmin, info.bbmax
			end
		end
	end

	return entity:GetModelBounds()
end

function PANEL:FrameEntity()
	local entity = self:GetEntity()
	if (!IsValid(entity)) then
		return
	end

	local mins, maxs = self:GetSubjectBounds(entity)
	local center = LerpVector(0.5, mins, maxs)
	local size = math.max(maxs.x - mins.x, maxs.y - mins.y, maxs.z - mins.z, 16)

	local distance = (size * 0.5) / math.tan(math.rad(PREVIEW_FOV * 0.5)) * PREVIEW_MARGIN

	self:SetCamPos(center + Angle(0, ix.pose.VIEW_YAW, 0):Forward() * distance + Vector(0, 0, size * PREVIEW_LIFT))
	self:SetLookAt(center)
end

function PANEL:LayoutEntity(entity)
	if (!IsValid(entity)) then
		return
	end

	if (self.sequence and entity:GetSequence() != self.sequence) then
		entity:ResetSequence(self.sequence)
		entity:SetCycle(0)
		self:FrameEntity()
	end

	entity:SetAngles(FLAT)
	entity:SetPlaybackRate(1)
	self:RunAnimation()

	if (entity:GetCycle() >= 0.995) then
		entity:SetCycle(0)
	end
end

vgui.Register("ixPosePreview", PANEL, "DModelPanel")

PANEL = {}

function PANEL:Init()
	self.hover = 0
	self:SetCursor("hand")
	self:SetMouseInputEnabled(true)
end

function PANEL:SetEntry(entry, scroll)
	self.entry = entry
	self.scroll = scroll
	self.label = ix.pose.EntryLabel(entry)
end

function PANEL:EnsurePreview()
	if (IsValid(self.preview) or !self.entry) then
		return
	end

	local client = LocalPlayer()
	if (!IsValid(client)) then
		return
	end

	local GC = ix.gratua
	local preview = self:Add("ixPosePreview")

	preview:SetPos(GC.Scale(4), GC.Scale(4))
	preview:SetSize(self:GetWide() - GC.Scale(8), self:GetTall() - GC.Scale(CARD_FOOT + 4))
	preview:SetPose(client:GetModel(), self.entry.sequence)

	self.preview = preview
end

function PANEL:IsInViewport()
	local scroll = self.scroll
	if (!IsValid(scroll)) then
		return true
	end

	local _, top = scroll:LocalToScreen(0, 0)
	local _, mine = self:LocalToScreen(0, 0)

	return mine + self:GetTall() > top - CULL_MARGIN and mine < top + scroll:GetTall() + CULL_MARGIN
end

function PANEL:Think()
	local bVisible = self:IsInViewport()

	if (bVisible) then
		self.hiddenAt = nil
		self:EnsurePreview()
	elseif (IsValid(self.preview)) then
		self.hiddenAt = self.hiddenAt or RealTime()

		if (RealTime() - self.hiddenAt > PREVIEW_DROP) then
			self.preview:Remove()
			self.preview = nil
		end
	end

	if (IsValid(self.preview)) then
		self.preview:SetVisible(bVisible)
	end
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors

	self.hover = GC.Approach(self.hover, self:IsHovered() and 1 or 0)

	local notch = GC.Notch(GC.Scale(14), "tr bl")
	local border = GC.LerpColor(self.hover, c.lineRest, c.red)

	GC.DrawNotchedRect(0, 0, w, h, c.well, notch)

	if (self.hover > 0.01) then
		GC.DrawNotchedGradient(0, 0, w, h, GC.WithAlpha(c.red, 26 * self.hover), notch, true)
	end

	local footY = h - GC.Scale(CARD_FOOT)

	surface.SetDrawColor(GC.WithAlpha(c.red, Lerp(self.hover, 60, 150)))
	surface.DrawRect(GC.Scale(4), footY, w - GC.Scale(8), math.max(1, GC.Scale(1)))

	GC.DrawText(
		tostring(self.label):utf8upper(),
		GC.GetFont("cond", 15),
		w * 0.5,
		footY + GC.Scale(13),
		GC.LerpColor(self.hover, c.txDim, c.tx),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	if (self.entry and self.entry.count > 1) then
		GC.DrawText(
			self.entry.variant.."/"..self.entry.count,
			GC.GetFont("cond", 13),
			w - GC.Scale(10),
			GC.Scale(10),
			GC.WithAlpha(c.red, 170),
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_TOP
		)
	end

	GC.DrawChamferOutline(0, 0, w, h, border, math.max(1, GC.Scale(1)), notch)
end

function PANEL:OnCursorEntered()
	ix.gratua.PlayHover()
end

function PANEL:OnMousePressed(code)
	if (code == MOUSE_RIGHT) then
		ix.gratua.PlayPress()

		if (self.DoRightClick) then
			self:DoRightClick(self)
		end

		return
	end

	if (code != MOUSE_LEFT) then
		return
	end

	ix.gratua.PlayPress()

	if (self.DoClick) then
		self:DoClick(self)
	end
end

vgui.Register("ixPoseCard", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	local GC = ix.gratua

	self:SetSize(GC.Scale(1020), GC.Scale(700))
	self:Center()
	self:MakePopup()
	self:SetTitle(L("poseTitle"), "POSTURE", "")
	self:SetAccent("red")

	self.cards = {}
	self.categories = ix.pose.Build(ix.pose.ModelClass() or "")

	self.rail = self:Add("ixGratuaScroll")

	self.search = self:Add("ixGratuaEntry")
	self.search:SetUpdateOnType(true)
	self.search:SetPlaceholderText(L("poseSearch"))
	self.search.OnChange = function()
		self:Populate()
	end

	self.search.OnKeyCodeTyped = function(_, key)
		if (key == KEY_ESCAPE) then
			self:Close()

			return true
		end

		if (key == KEY_ENTER and self.cards[1]) then
			self.cards[1]:DoClick()

			return true
		end
	end

	self.scroll = self:Add("ixGratuaScroll")

	self:BuildRail()
end

function PANEL:BuildRail()
	local GC = ix.gratua

	self.rail:GetCanvas():Clear()
	self.railItems = {}

	for i = 1, #self.categories do
		local category = self.categories[i]
		local item = self.rail:Add("ixGratuaNavItem")

		item:SetActiveText(L(category.name))
		item:SetTextSizeRef(26)
		item:SetAccent(GC.colors.red)
		item:Dock(TOP)
		item:SetTall(GC.Scale(38))
		item:DockMargin(0, 0, 0, GC.Scale(4))
		item.DoClick = function()
			if (IsValid(self.search)) then
				self.search:SetValue("")
			end

			self:SetCategory(category.id)
		end

		self.railItems[category.id] = item
	end
end

function PANEL:SetCategory(categoryID)
	self.category = categoryID or (self.categories[1] and self.categories[1].id)

	for id, item in pairs(self.railItems or {}) do
		item:SetActive(id == self.category)
	end

	self:Populate()
end

function PANEL:GetVisibleEntries()
	local filter = string.lower(string.Trim(IsValid(self.search) and self.search:GetValue() or ""))
	local out = {}

	for i = 1, #self.categories do
		local category = self.categories[i]

		if (filter != "" or category.id == self.category) then
			for j = 1, #category.entries do
				local entry = category.entries[j]
				local haystack = string.lower(ix.pose.EntryLabel(entry).." "..entry.act)

				if (filter == "" or string.find(haystack, filter, 1, true)) then
					out[#out + 1] = entry
				end
			end
		end
	end

	return out
end

function PANEL:Populate()
	if (!IsValid(self.scroll)) then
		return
	end

	self.scroll:GetCanvas():Clear()
	self.cards = {}

	local rows = self:GetVisibleEntries()

	for i = 1, #rows do
		local entry = rows[i]
		local card = self.scroll:GetCanvas():Add("ixPoseCard")

		card:SetEntry(entry, self.scroll)
		card.DoClick = function()
			self:Choose(entry)
		end

		card.DoRightClick = function()
			self:Choose(entry, true)
		end

		self.cards[#self.cards + 1] = card
	end

	self:SetTitle(L("poseTitle"), "POSTURE", L("poseCount", #rows))
	self:LayoutCards()
end

function PANEL:Choose(entry, bInstant)
	if (self.closing) then return end

	ix.pose.Request(entry.act, entry.variant, bInstant)
	self:Close()
end

function PANEL:LayoutCards()
	if (!IsValid(self.scroll)) then
		return
	end

	local GC = ix.gratua
	local gap = GC.Scale(CARD_GAP)
	local cardW, cardH = GC.Scale(CARD_W), GC.Scale(CARD_H)
	local avail = self.scroll:GetWide() - GC.Scale(SCROLL_ROOM)
	local columns = math.max(1, math.floor((avail + gap) / (cardW + gap)))
	local x, y, column = 0, 0, 0

	for i = 1, #self.cards do
		local card = self.cards[i]

		card:SetSize(cardW, cardH)
		card:SetPos(x, y)

		column = column + 1

		if (column >= columns) then
			column, x, y = 0, 0, y + cardH + gap
		else
			x = x + cardW + gap
		end
	end

	self.scroll:GetCanvas():InvalidateLayout()
end

function PANEL:PaintOver(w, h)
	local base = vgui.GetControlTable("ixGratuaFrame")

	if (base and base.PaintOver) then
		base.PaintOver(self, w, h)
	end

	local GC = ix.gratua

	if (#self.categories == 0) then
		GC.DrawText(
			L("poseNoActs"),
			GC.GetFont("cond", 18),
			w * 0.5,
			h * 0.5,
			GC.colors.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end
end

function PANEL:PerformLayout(w, h)
	local GC = ix.gratua
	local pad = GC.Scale(24)
	local top = self:GetTabHeight() + GC.Scale(22)
	local foot = self:GetFooterHeight()
	local railW = GC.Scale(214)
	local searchH = GC.Scale(40)

	if (IsValid(self.rail)) then
		self.rail:SetPos(pad, top)
		self.rail:SetSize(railW, h - top - foot - pad)
	end

	local listX = pad + railW + GC.Scale(20)
	local listW = w - listX - pad

	if (IsValid(self.search)) then
		self.search:SetPos(listX, top)
		self.search:SetSize(listW, searchH)
	end

	if (IsValid(self.scroll)) then
		local listY = top + searchH + GC.Scale(12)

		self.scroll:SetPos(listX, listY)
		self.scroll:SetSize(listW, h - listY - foot - pad)
	end

	self:LayoutCards()
end

function PANEL:Think()
	if (gui.IsGameUIVisible()) then
		gui.HideGameUI()
		self:Close()
	end
end

function PANEL:OnRemove()
	if (ix.pose.browser == self) then
		ix.pose.browser = nil
	end
end

vgui.Register("ixPoseBrowser", PANEL, "ixGratuaFrame")
