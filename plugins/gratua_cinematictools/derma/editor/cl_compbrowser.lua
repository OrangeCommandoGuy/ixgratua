local function GC() return ix.gratua end

local function CompList()
	local out = {}
	for id in pairs((ix.music and ix.music.compositions) or {}) do
		out[#out + 1] = id
	end
	table.sort(out)

	return out
end

local PANEL = {}

function PANEL:Init()
	local gc = GC()
	self:SetSize(gc.Scale(520), gc.Scale(540))
	self:Center()
	self:MakePopup()
	self:MoveToFront()
	self:SetDrawOnTop(true)

	self.selected = ""
	ix.cinematic.activePrompt = self

	self.search = self:Add("ixGratuaEntry")
	self.search:SetUpdateOnType(true)
	self.search:SetPlaceholderText("search compositions…")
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
	self.btnPlay   = BK.Button(self, "\xE2\x96\xB6 PLAY", c.cyan, function() self:Audition(self.selected, true) end)
	self.btnUse    = BK.Button(self, "USE", c.green, function() self:Confirm() end)
	self.btnCancel = BK.Button(self, "CANCEL", c.red, function() self:Remove() end)
end

function PANEL:Audition(id, bToggle)
	if (IsValid(self.channel)) then
		local same = (self.playingId == id)
		self.channel:Stop()
		self.channel = nil
		if (same and bToggle and self.bWasPlaying) then
			self.bWasPlaying = false

			return
		end
	end

	local comp = id and id != "" and ix.music and ix.music.compositions and ix.music.compositions[id]
	local lead = comp and comp.layers and comp.layers[1]
	if (!lead or !lead.path) then return end

	self.playingId = id
	local full = lead.path:find("^sound/") and lead.path or ("sound/"..lead.path)
	sound.PlayFile(full, "noblock", function(ch)
		if (!IsValid(ch)) then return end
		if (!IsValid(self) or self.playingId != id) then
			ch:Stop()

			return
		end

		self.channel = ch
		self.bWasPlaying = true
		ch:Play()
	end)
end

function PANEL:Populate()
	if (!IsValid(self.scroll)) then return end
	self.scroll:GetCanvas():Clear()

	local filter = string.lower(string.Trim(self.search and self.search:GetValue() or ""))
	local count = 0

	for _, id in ipairs(CompList()) do
		if (filter == "" or string.find(string.lower(id), filter, 1, true)) then
			count = count + 1

			local comp = ix.music.compositions[id]
			local nLayers = (comp.layers and #comp.layers) or 0
			local nSecs = 0

			for _ in pairs(comp.sections or {}) do
				nSecs = nSecs + 1
			end

			local sub = nLayers..(nLayers == 1 and " stem" or " stems")
				..(nSecs > 0 and (" · "..nSecs.." sections") or "")
				..(comp.bpm and (" · "..comp.bpm.." BPM") or "")

			ix.cinematic.browser.Row(self, self.scroll, id, {
				onSelect = function(v)
					self.selected = v
					self:Audition(v)
				end,
				decorate = function(p, pw, ph)
					local g = GC()
					g.DrawText(
						sub,
						g.GetFont("cond", 12),
						pw - g.Scale(10),
						ph * 0.5,
						g.colors.txFaint,
						TEXT_ALIGN_RIGHT,
						TEXT_ALIGN_CENTER
					)
				end
			})
		end
	end

	self._count = count
end

function PANEL:Confirm()
	if (!self.selected or self.selected == "") then
		surface.PlaySound("buttons/button10.wav")

		return
	end

	local cb, id = self.onConfirm, self.selected
	self:Remove()

	if (cb) then
		cb(id)
	end
end

function PANEL:Paint(w, h)
	local gc = GC()
	if (!gc or !gc.colors) then return end
	local c = gc.colors

	ix.cinematic.browser.Chrome(w, h, "MUSIC")

	gc.DrawText(
		(self._count or 0).." compositions",
		gc.GetFont("cond", 13),
		w - gc.Scale(18),
		gc.Scale(20),
		c.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)

	if ((self._count or 0) == 0) then
		gc.DrawText(
			"no compositions registered (gratua_music)",
			gc.GetFont("cond", 14),
			w * 0.5,
			h * 0.5,
			c.txDim,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end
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

	ix.cinematic.browser.LayoutButtons({self.btnCancel, self.btnUse, self.btnPlay}, w, h)
end

function PANEL:OnRemove()
	if (IsValid(self.channel)) then
		self.channel:Stop()
	end

	if (ix.cinematic.activePrompt == self) then
		ix.cinematic.activePrompt = nil
	end
end

vgui.Register("ixCineCompBrowser", PANEL, "EditablePanel")

ix.cinematic = ix.cinematic or {}
function ix.cinematic.CompositionBrowser(current, onConfirm)
	local p = vgui.Create("ixCineCompBrowser")
	if (!IsValid(p)) then return end
	p.current = current or ""
	p.onConfirm = onConfirm
	if (current and current != "") then
		p.selected = current
	end

	p:Populate()

	return p
end
