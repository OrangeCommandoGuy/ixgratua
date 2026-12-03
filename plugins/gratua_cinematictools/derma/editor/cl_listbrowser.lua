local function GC() return ix.gratua end

local PANEL = {}

function PANEL:Init()
	local gc = GC()
	self:SetSize(gc.Scale(420), gc.Scale(520))
	self:Center()
	self:MakePopup()
	self:MoveToFront()
	self:SetDrawOnTop(true)

	self.items = {}
	self.selected = ""
	ix.cinematic.activePrompt = self

	self.search = self:Add("ixGratuaEntry")
	self.search:SetUpdateOnType(true)
	self.search:SetPlaceholderText("search…")
	self.search.OnChange = function() self:Populate() end
	self.search.OnEnter = function() self:Confirm() end

	local entry = self.search
	timer.Simple(0, function()
		if (IsValid(entry)) then
			entry:RequestFocus()
		end
	end)

	self.scroll = self:Add("ixGratuaScroll")

	local BK = ix.cinematic.browser
	local c = gc.colors
	self.btnUse    = BK.Button(self, "USE", c.green, function() self:Confirm() end)
	self.btnCancel = BK.Button(self, "CANCEL", c.red, function() self:Remove() end)
end

function PANEL:SetItems(items)
	self.items = items or {}
	self:Populate()
end

function PANEL:Populate()
	if (!IsValid(self.scroll)) then return end

	self.scroll:GetCanvas():Clear()

	local filter = string.lower(string.Trim(self.search and self.search:GetValue() or ""))
	local count = 0

	for _, value in ipairs(self.items) do
		local label = self.labelFor and self.labelFor(value) or value
		if (filter == "" or string.find(string.lower(label), filter, 1, true)) then
			count = count + 1
			ix.cinematic.browser.Row(self, self.scroll, value, {
				text = label,
				onSelect = function(selected) self.selected = selected end
			})
		end
	end

	self._count = count
end

function PANEL:Confirm()
	local name = self.selected
	if ((!name or name == "") and self.allowCustom) then
		name = string.Trim(IsValid(self.search) and self.search:GetValue() or "")
	end
	if (!name or name == "") then
		surface.PlaySound("buttons/button10.wav")

		return
	end
	local cb = self.onConfirm
	self:Remove()

	if (cb) then
		cb(name)
	end
end

function PANEL:Paint(w, h)
	local gc = GC()
	if (!gc or !gc.colors) then return end
	ix.cinematic.browser.Chrome(w, h, self.title or "SELECT")
	gc.DrawText(
		(self._count or 0).." shown",
		gc.GetFont("cond", 13),
		w - gc.Scale(18),
		gc.Scale(20),
		gc.colors.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)
end

function PANEL:PerformLayout(w, h)
	local gc = GC()
	if (!gc) then return end
	local pad, top, botH, searchH = gc.Scale(16), gc.Scale(50), gc.Scale(46), gc.Scale(40)
	if (IsValid(self.search)) then
		self.search:SetPos(pad, top)
		self.search:SetSize(w - pad * 2, searchH)
	end
	local listY = top + searchH + gc.Scale(10)
	if (IsValid(self.scroll)) then
		self.scroll:SetPos(pad, listY)
		self.scroll:SetSize(w - pad * 2, h - listY - botH - pad)
	end
	ix.cinematic.browser.LayoutButtons({self.btnCancel, self.btnUse}, w, h)
end

function PANEL:OnRemove()
	if (ix.cinematic.activePrompt == self) then
		ix.cinematic.activePrompt = nil
	end
end

vgui.Register("ixCineListBrowser", PANEL, "EditablePanel")

ix.cinematic = ix.cinematic or {}
function ix.cinematic.ListBrowser(title, items, current, onConfirm, opts)
	local p = vgui.Create("ixCineListBrowser")
	if (!IsValid(p)) then return end
	p.title = title or "SELECT"
	p.onConfirm = onConfirm
	p.allowCustom = opts and opts.allowCustom or false
	p.labelFor = opts and opts.labelFor
	if (current and current != "") then
		p.selected = current
	end

	p:SetItems(items)
	return p
end
