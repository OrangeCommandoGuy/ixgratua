local function GC() return ix.gratua end

local PANEL = {}

function PANEL:Init()
	local gc = GC()
	self:SetSize(gc.Scale(760), gc.Scale(520))
	self:Center()
	self:MakePopup()
	self:MoveToFront()
	self:SetDrawOnTop(true)

	self.selected = ""
	self.model = ""
	self.seqs = {}
	self._needBuild = true
	ix.cinematic.activePrompt = self

	self.search = self:Add("ixGratuaEntry")
	self.search:SetUpdateOnType(true)
	self.search:SetPlaceholderText("search animations…")
	self.search.OnChange = function() self:Populate() end
	self.search.OnEnter = function() self:Confirm() end

	local entry = self.search
	timer.Simple(0, function()
		if (IsValid(entry)) then
			entry:RequestFocus()
		end
	end)

	self.scroll = self:Add("ixGratuaScroll")

	self.preview = self:Add("DModelPanel")
	self.preview:SetModel("models/error.mdl")
	self.preview.LayoutEntity = function(p, ent)
		if (!IsValid(ent)) then return ent end
		if (self.curSeq and ent:GetSequence() != self.curSeq) then
			ent:ResetSequence(self.curSeq)
			ent:SetCycle(0)
		end

		ent:SetPlaybackRate(1)
		p:RunAnimation()
		if (ent:GetCycle() >= 0.995) then
			ent:SetCycle(0)
		end

		return ent
	end

	local BK = ix.cinematic.browser
	local c = gc.colors
	self.btnUse    = BK.Button(self, "USE", c.green, function() self:Confirm() end)
	self.btnType   = BK.Button(self, "TYPE NAME…", c.cyan, function() self:TypeName() end)
	self.btnCancel = BK.Button(self, "CANCEL", c.red, function() self:Remove() end)

	self.btnMale = BK.Button(self, "MALE", c.red, function() self:AssignGender("male") end)
	self.btnFemale = BK.Button(self, "FEMALE", c.red, function() self:AssignGender("female") end)
	self.btnAuto = BK.Button(self, "AUTO", c.red, function() self:AssignGender(nil) end)
end

function PANEL:AssignGender(gender)
	if (self.model == "") then return end

	local A = ix.cinematic.anim
	A.SetGender(self.model, gender)
	netstream.Start("ixCineAnimGenderSet", self.model, gender)

	self:Populate()
end

function PANEL:SetModelPath(model)
	self.model = model or ""
	if (IsValid(self.preview) and self.model != "") then
		self.preview:SetModel(self.model)
		local ent = self.preview.GetEntity and self.preview:GetEntity() or self.preview.Entity
		if (IsValid(ent)) then
			local mn, mx = ent:GetRenderBounds()
			local center = LerpVector(0.5, mn, mx)
			local size = math.max(mx.x - mn.x, mx.y - mn.y, mx.z - mn.z, 16)
			self.preview:SetCamPos(center + Vector(size * 1.4, size * 1.0, size * 0.5))
			self.preview:SetLookAt(center)
		end
	end
	self._needBuild = true
end

function PANEL:PreviewEntity()
	return IsValid(self.preview) and (self.preview.GetEntity and self.preview:GetEntity() or self.preview.Entity) or nil
end

function PANEL:Enumerate()
	local ent = self:PreviewEntity()
	if (!IsValid(ent) or !ent.GetSequenceCount) then return false end
	local n = ent:GetSequenceCount()
	if (n <= 0) then return false end
	self.seqs = {}
	for i = 0, n - 1 do
		local nm = ent:GetSequenceName(i)
		if (nm and nm != "") then
			self.seqs[#self.seqs + 1] = nm
		end
	end
	table.sort(self.seqs)

	return true
end

function PANEL:Populate()
	if (!IsValid(self.scroll)) then return end
	local gc = GC()
	self.scroll:GetCanvas():Clear()

	local filter = string.lower(string.Trim(self.search and self.search:GetValue() or ""))
	local count = 0
	for _, name in ipairs(self.seqs) do
		if (filter == "" or string.find(string.lower(name), filter, 1, true)) then
			count = count + 1
			ix.cinematic.browser.Row(self, self.scroll, name, {onSelect = function(v) self:SetSelectedSeq(v) end})
		end
	end
	self._count = count
end

function PANEL:SetSelectedSeq(name)
	self.selected = name or ""
	local ent = self:PreviewEntity()
	if (IsValid(ent) and ent.LookupSequence) then
		local seq = ent:LookupSequence(self.selected)
		self.curSeq = (seq and seq >= 0) and seq or self.curSeq
	end
end

function PANEL:Confirm()
	if (!self.selected or self.selected == "") then
		surface.PlaySound("buttons/button10.wav")

		return
	end

	local cb, name = self.onConfirm, self.selected
	self:Remove()

	if (cb) then
		cb(name)
	end
end

function PANEL:TypeName()
	local ed = ix.cinematic.editor
	if (IsValid(ed) and ed.Prompt) then
		ed:Prompt("Animation name", (self.selected != "" and self.selected) or "", function(nm)
			nm = string.Trim(nm or "")
			if (nm != "") then
				self:SetSelectedSeq(nm)
			end

			ix.cinematic.activePrompt = IsValid(self) and self or nil
		end)
	end
end

function PANEL:Think()
	if (self._needBuild and self:Enumerate()) then
		self._needBuild = false
		self:Populate()
		self:SetSelectedSeq((self.selected != "" and self.selected) or self.seqs[1])
	end
end

function PANEL:Paint(w, h)
	local gc = GC()
	if (!gc or !gc.colors) then return end
	local c = gc.colors

	ix.cinematic.browser.Chrome(w, h, "ANIMATION")
	gc.DrawText(
		(self._count or 0).." shown",
		gc.GetFont("cond", 13),
		w - gc.Scale(18),
		gc.Scale(20),
		c.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)

	if (IsValid(self.preview)) then
		local px, py = self.preview:GetPos()
		local pw, ph = self.preview:GetSize()
		surface.SetDrawColor(c.redLine)
		surface.DrawOutlinedRect(px - 1, py - 1, pw + 2, ph + 2, 1)
		gc.DrawText(
			(self.selected != "" and self.selected) or "select an animation",
			gc.GetFont("cond", 12),
			px + pw * 0.5,
			py + ph + gc.Scale(6),
			c.txDim,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_TOP
		)
	end

	local A = ix.cinematic.anim
	local assigned = A and A.AssignedGender(self.model)
	local suggested = A and A.SuggestGender(self.model) or "unknown"
	local label = assigned and ("ANIMATION SET: "..string.upper(assigned))
		or ("ANIMATION SET: UNSET   (suggested: "..string.upper(suggested)..")")

	gc.DrawText(
		label,
		gc.GetFont("cond", 12),
		gc.Scale(16),
		h - gc.Scale(46) - gc.Scale(18),
		assigned and c.tx or c.txFaint,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
end

function PANEL:PerformLayout(w, h)
	local gc = GC()
	if (!gc) then return end
	local pad = gc.Scale(16)
	local top = gc.Scale(50)
	local botH = gc.Scale(46)
	local listW = gc.Scale(300)
	local searchH = gc.Scale(40)

	if (IsValid(self.search)) then
		self.search:SetPos(pad, top)
		self.search:SetSize(listW, searchH)
	end

	local listY = top + searchH + gc.Scale(10)
	if (IsValid(self.scroll)) then
		self.scroll:SetPos(pad, listY)
		self.scroll:SetSize(listW, h - listY - botH - pad)
	end

	if (IsValid(self.preview)) then
		local px = pad + listW + gc.Scale(14)
		self.preview:SetPos(px, top)
		self.preview:SetSize(w - px - pad, h - top - botH - gc.Scale(18) - pad)
	end
	ix.cinematic.browser.LayoutButtons({self.btnCancel, self.btnUse, self.btnType}, w, h)

	local by = h - gc.Scale(46) - gc.Scale(4)
	local bx = pad
	for _, btn in ipairs({self.btnMale, self.btnFemale, self.btnAuto}) do
		if (IsValid(btn)) then
			btn:SetSize(gc.Scale(74), gc.Scale(26))
			btn:SetPos(bx, by)
			bx = bx + gc.Scale(78)
		end
	end
end

function PANEL:OnRemove()
	if (ix.cinematic.activePrompt == self) then
		ix.cinematic.activePrompt = nil
	end
end

vgui.Register("ixCineAnimBrowser", PANEL, "EditablePanel")

ix.cinematic = ix.cinematic or {}
function ix.cinematic.AnimBrowser(model, current, onConfirm)
	local p = vgui.Create("ixCineAnimBrowser")
	if (!IsValid(p)) then return end
	p.onConfirm = onConfirm
	if (current and current != "") then
		p.selected = current
	end

	p:SetModelPath(model)

	return p
end
