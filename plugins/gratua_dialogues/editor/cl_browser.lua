local GC = ix.gratua
local ss = ix.dlgops.ss
local C, A = ix.dlgops.C, ix.dlgops.A
local Over, Tone = ix.dlgops.Over, ix.dlgops.Tone
local PALETTE, PANE = ix.dlgops.palette, ix.dlgops.PANE
local DrawTracked = ix.dlgops.DrawTracked

local PANEL = {}

PANEL.rowRef = 42

function PANEL:Init()
	self:SetSize(GC.Scale(720), GC.Scale(560))
	self:Center()
	self:MakePopup()
	self:SetKeyboardInputEnabled(true)

	self.items = {}
	self.filtered = {}

	self.search = ix.dlgops.FlatEntry(self, "val", 15, 10, function(_, w, h)
		surface.SetDrawColor(Over(PALETTE.red, 0.08, PANE))
		surface.DrawRect(0, 0, w, h)

		surface.SetDrawColor(self.search:HasFocus() and C.red or A("red", 70))
		surface.DrawOutlinedRect(0, 0, w, h, math.max(1, ss(1)))
	end)
	self.search:SetPlaceholderText(L("dlguBrowseSearch"))
	self.search.OnChange = function() self:Rebuild() end
	self.search.OnKeyCodeTyped = function(_, key)
		if (key == KEY_ESCAPE) then
			self:Remove()

			return true
		end

		if (key == KEY_ENTER and self.filtered[1]) then
			self:Pick(self.filtered[1].value)

			return true
		end
	end

	self.list = self:Add("ixGratuaScroll")

	self.preview = self:Add("ixDlgAssetPreview")
	self.preview:SetVisible(false)

	self.close = self:Add("ixDlgBtn")
	self.close:SetLabel(L("dlgbBrowseClose"))
	self.close:SetKeycap("ESC")
	self.close:SetSizeClass("sm")
	self.close.DoClick = function() self:Remove() end

	self.clear = self:Add("ixDlgBtn")
	self.clear:SetLabel(L("dlgbBrowseClear"))
	self.clear:SetSizeClass("sm")
	self.clear:SetVisible(false)
	self.clear.DoClick = function() self:Pick(nil) end
end

function PANEL:SetSpec(spec)
	self.spec = spec or {}
	self.title = tostring(self.spec.title or L("dlguBrowseSearch"))
	self.items = self.spec.items or {}
	self.current = self.spec.current

	self.clear:SetVisible(self.spec.clearable != false)
	self.preview:SetVisible(self.spec.preview != nil)
	self.preview:SetKind(self.spec.preview)
	self.preview:SetValue(self.current)

	if (self.spec.free) then
		self.freeRow = self:Add("EditablePanel")
		self.freeRow.Paint = function(_, w, h)
			DrawTracked(L("dlguBrowseFree"), GC.GetFont("sub", 10.5), 0, h * 0.5, C.txFaint, 0.13)
		end

		self.freeEntry = ix.dlgops.FlatEntry(self.freeRow, "val", 14, 8, function(_, w, h)
			surface.SetDrawColor(Over(PALETTE.red, 0.07, PANE))
			surface.DrawRect(0, 0, w, h)

			surface.SetDrawColor(A("red", 70))
			surface.DrawOutlinedRect(0, 0, w, h, math.max(1, ss(1)))
		end)
		self.freeEntry:SetText(tostring(self.current or ""))
		self.freeEntry:SetEnterAllowed(true)
		self.freeEntry.OnEnter = function(entry) self:Pick(string.Trim(entry:GetValue())) end
	end

	self:Rebuild()
	self:InvalidateLayout()
	self.search:RequestFocus()

	return self
end

function PANEL:Pick(value)
	if (self.spec and self.spec.onPick) then
		self.spec.onPick(value)
	end

	self:Remove()
end

function PANEL:Matches(item, filter)
	if (filter == "") then return true end

	local haystack = string.lower(tostring(item.label or item.value or "").." "
		..tostring(item.sub or "").." "..tostring(item.value or ""))

	return string.find(haystack, filter, 1, true) != nil
end

function PANEL:Rebuild()
	self.list:Clear()
	self.filtered = {}

	local filter = string.lower(string.Trim(self.search:GetValue() or ""))
	local group, index = nil, 0

	for _, item in ipairs(self.items) do
		if (self:Matches(item, filter)) then
			self.filtered[#self.filtered + 1] = item

			if (item.group and item.group != group) then
				group = item.group

				local caption = group

				local head = self.list:Add("EditablePanel")
				head:Dock(TOP)
				head:SetTall(ss(22))
				GC.DockMargin(head, 10, 8, 10, 2)
				head.Paint = function(_, w, h) ix.dlgops.DrawCaption(caption, 0, h * 0.5, w) end
			end

			local row = self.list:Add("ixDlgRow")
			row:Dock(TOP)
			GC.DockMargin(row, 4, 0, 4, 0)
			row:SetTall(ss(self.rowRef))
			row:SetRow(tostring(item.label or item.value), item.sub)
			row:SetSelected(item.value == self.current)
			row:SetEnterDelay(math.min(index, 14) * 0.012)

			if (item.tag) then
				row:SetRight(item.tag, item.state)
			end

			if (item.color) then
				row:SetLead("■", item.color)
			end

			row.DoClick = function() self:Pick(item.value) end
			row.OnCursorEntered = function(pnl)
				GC.PlayHover(pnl)
				if (self.spec.preview) then
					self.preview:SetValue(item.value)
				end
			end

			index = index + 1
		end
	end

	if (#self.filtered == 0) then
		local empty = self.list:Add("EditablePanel")
		empty:Dock(TOP)
		empty:SetTall(ss(60))
		empty.Paint = function(_, w, h)
			GC.DrawText(
				L("dlguBrowseEmpty"),
				GC.GetFont("label", 13),
				w * 0.5,
				h * 0.5,
				C.txFaint,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)
		end
	end
end

function PANEL:PerformLayout(w, h)
	local pad = ss(16)
	local headH = ss(52)
	local footH = ss(44)
	local freeH = self.freeRow and ss(38) or 0

	self.search:SetPos(pad, headH)
	local searchW = w - pad * 2
	local previewW = 0

	if (self.spec and self.spec.preview) then
		previewW = math.floor((w - pad * 3) * 0.38)
		searchW = w - pad * 3 - previewW
		self.preview:SetPos(w - pad - previewW, headH)
		self.preview:SetSize(previewW, h - headH - footH - pad)
	end

	self.search:SetSize(searchW, ss(32))
	self.list:SetPos(pad, headH + ss(38))
	self.list:SetSize(searchW, h - headH - ss(38) - footH - freeH - pad)

	if (self.freeRow) then
		self.freeRow:SetPos(pad, h - footH - freeH)
		self.freeRow:SetSize(searchW, freeH)
		self.freeEntry:SetPos(ss(96), ss(4))
		self.freeEntry:SetSize(searchW - ss(96), ss(26))
	end

	self.close:SizeToLabel()
	self.close:SetPos(w - pad - self.close:GetWide(), h - footH + ss(6))

	if (self.clear:IsVisible()) then
		self.clear:SizeToLabel()
		self.clear:SetPos(w - pad - self.close:GetWide() - ss(8) - self.clear:GetWide(), h - footH + ss(6))
	end
end

function PANEL:Paint(w, h)
	ix.dlgops.DrawPane(0, 0, w, h)

	surface.SetDrawColor(C.red)
	surface.DrawOutlinedRect(0, 0, w, h, math.max(1, ss(2)))

	DrawTracked(self.title:utf8upper(), GC.GetFont("label", 17), ss(16), ss(24), C.tx, 0.12)

	local sub = (self.spec and self.spec.subtitle) or L("dlguBrowseOf", #self.filtered, #self.items)
	GC.DrawText(
		sub,
		GC.GetFont("cond", 12),
		w - ss(16),
		ss(24),
		C.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)

	surface.SetDrawColor(A("red", 40))
	surface.DrawRect(ss(16), ss(40), w - ss(32), 1)
end

function PANEL:OnKeyCodePressed(key)
	if (key == KEY_ESCAPE) then
		self:Remove()

		return true
	end
end

vgui.Register("ixDlgBrowser", PANEL, "EditablePanel")

local PREVIEW = {}

function PREVIEW:Init()
	self.kind = nil
end

function PREVIEW:SetKind(kind)
	self.kind = kind

	if (kind == "model" and !IsValid(self.model)) then
		self.model = self:Add("ixGratuaModelPanel")

		if (!IsValid(self.model)) then
			self.model = self:Add("DModelPanel")
		end
	end

	return self
end

function PREVIEW:SetValue(value)
	if (self.value == value) then return end
	self.value = value

	if (self.kind == "model" and IsValid(self.model) and isstring(value) and value != "") then
		self.model:SetModel(value)
	end

	if (self.kind == "material") then
		self.material = (isstring(value) and value != "") and ix.util.GetMaterial(value) or nil
	end

	return self
end

function PREVIEW:PerformLayout(w, h)
	if (IsValid(self.model)) then
		self.model:SetPos(ss(6), ss(24))
		self.model:SetSize(w - ss(12), h - ss(30))
	end
end

function PREVIEW:Paint(w, h)
	surface.SetDrawColor(Over(PALETTE.ink, 1))
	surface.DrawRect(0, 0, w, h)

	surface.SetDrawColor(A("red", 50))
	surface.DrawOutlinedRect(0, 0, w, h, math.max(1, ss(1)))

	ix.dlgops.DrawCaption(L("dlguPreview"), ss(8), ss(12), w - ss(16))

	if (self.kind == "material") then
		if (self.material) then
			local aspect = 540 / 779
			local ph = h - ss(38)
			local pw = math.min(w - ss(16), ph * aspect)
			ph = pw / aspect

			surface.SetMaterial(self.material)
			surface.SetDrawColor(255, 255, 255, 255)
			surface.DrawTexturedRect((w - pw) * 0.5, ss(28) + (h - ss(38) - ph) * 0.5, pw, ph)
		else
			GC.DrawText(
				"—",
				GC.GetFont("label", 20),
				w * 0.5,
				h * 0.5,
				C.txFaint,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)
		end
	end

	if (isstring(self.value) and self.value != "") then
		GC.DrawText(
			ix.dlgops.Fit(self.value, GC.GetFont("cond", 11), w - ss(12)),
			GC.GetFont("cond", 11),
			ss(6),
			h - ss(10),
			C.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_BOTTOM
		)
	end
end

vgui.Register("ixDlgAssetPreview", PREVIEW, "EditablePanel")

function ix.dlgops.Browse(spec)
	spec = spec or {}

	local items = spec.items or {}

	if (!spec.modal and !spec.preview and !spec.free and #items <= 12) then
		local menu = {}

		for _, item in ipairs(items) do
			menu[#menu + 1] = {
				text = tostring(item.label or item.value),
				sub = item.sub,
				accent = item.color,
				fn = function()
					if (spec.onPick) then
						spec.onPick(item.value)
					end
				end
			}
		end

		if (spec.clearable != false) then
			menu[#menu + 1] = {
				text = L("dlgbBrowseClear"),
				accent = C.red,
				fn = function()
					if (spec.onPick) then
						spec.onPick(nil)
					end
				end
			}
		end

		return GC.editor.Menu(spec.x or gui.MouseX(), spec.y or gui.MouseY(), menu)
	end

	local browser = vgui.Create("ixDlgBrowser")
	if (!IsValid(browser)) then return end

	return browser:SetSpec(spec)
end
