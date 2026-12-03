local function GC() return ix.gratua end

local EXT = {wav = true, mp3 = true, ogg = true}

local cache
local building
local scanCo

local function StartScan()
	if (cache or scanCo) then return end
	building = {}
	local stack = {"sound/"}
	scanCo = coroutine.create(function()
		local n = 0
		while (#stack > 0) do
			local dir = stack[#stack]
			stack[#stack] = nil
			local files, folders = file.Find(dir.."*", "GAME")
			for _, f in ipairs(files or {}) do
				local ext = string.lower(string.GetExtensionFromFilename(f) or "")
				if (EXT[ext]) then
					building[#building + 1] = string.lower(string.sub(dir, 7)..f)
				end
			end

			for _, sub in ipairs(folders or {}) do
				stack[#stack + 1] = dir..sub.."/"
			end

			n = n + 1

			if (n % 150 == 0) then
				coroutine.yield()
			end
		end
		table.sort(building)
		cache = building
		scanCo = nil
	end)

	hook.Add("Think", "ixCineSoundScan", function()
		if (!scanCo) then
			hook.Remove("Think", "ixCineSoundScan")

			return
		end

		local ok, err = coroutine.resume(scanCo)
		if (!ok) then
			scanCo = nil
			hook.Remove("Think", "ixCineSoundScan")
			ErrorNoHalt("[cine] sound scan failed: "..tostring(err).."\n")
		end
	end)
end

local function SoundList()
	return cache or building or {}
end

local MAX_ROWS = 400

local PANEL = {}

function PANEL:Init()
	local gc = GC()
	self:SetSize(gc.Scale(560), gc.Scale(560))
	self:Center()
	self:MakePopup()
	self:MoveToFront()
	self:SetDrawOnTop(true)

	self.selected = ""
	ix.cinematic.activePrompt = self

	self.search = self:Add("ixGratuaEntry")
	self.search:SetUpdateOnType(true)
	self.search:SetPlaceholderText("search sounds…")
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
	self.btnType   = BK.Button(self, "TYPE PATH", c.amber, function()
		local ed = ix.cinematic.editor
		if (!IsValid(ed)) then return end
		local cb = self.onConfirm
		self:Remove()
		ed:Prompt("sound path", self.current or "", function(s)
			if (cb and s != "") then
				cb(s)
			end
		end)
	end)
	self.btnCancel = BK.Button(self, "CANCEL", c.red, function() self:Remove() end)

	StartScan()
end

function PANEL:Audition(path, bToggle)
	if (IsValid(self.channel)) then
		local same = (self.playingPath == path)
		self.channel:Stop()
		self.channel = nil
		if (same and bToggle and self.bWasPlaying) then
			self.bWasPlaying = false

			return
		end
	end
	if (!path or path == "") then return end
	self.playingPath = path
	local full = path:find("^sound/") and path or ("sound/"..path)
	sound.PlayFile(full, "noblock", function(ch)
		if (!IsValid(ch)) then return end
		if (!IsValid(self) or self.playingPath != path) then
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
	local gc = GC()
	self.scroll:GetCanvas():Clear()

	local filter = string.lower(string.Trim(self.search and self.search:GetValue() or ""))
	local count, shown = 0, 0
	for _, name in ipairs(SoundList()) do
		if (self.filterPath and !self.filterPath(name)) then continue end

		if (filter == "" or string.find(name, filter, 1, true)) then
			count = count + 1
			if (shown < MAX_ROWS) then
				shown = shown + 1
				ix.cinematic.browser.Row(self, self.scroll, name, {
					onSelect = function(v)
						self.selected = v
						self:Audition(v)
					end,
					decorate = function(p, pw, ph)
						if (self.playingPath == p.value and IsValid(self.channel)) then
							local g = GC()
							g.DrawText(
								"\xE2\x99\xAA",
								g.GetFont("cond", 13),
								pw - g.Scale(10),
								ph * 0.5,
								g.colors.cyan,
								TEXT_ALIGN_RIGHT,
								TEXT_ALIGN_CENTER
							)
						end
					end
				})
			end
		end
	end
	self._count = count
	self._shown = shown
end

function PANEL:Think()
	if (!cache and (self._scanN or 0) != #SoundList() and (self._nextRefresh or 0) < RealTime()) then
		self._scanN = #SoundList()
		self._nextRefresh = RealTime() + 0.5
		self:Populate()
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

function PANEL:Paint(w, h)
	local gc = GC()
	if (!gc or !gc.colors) then return end
	local c = gc.colors

	ix.cinematic.browser.Chrome(w, h, "SOUND")

	local info = (self._count or 0).." found"
		..((self._count or 0) > (self._shown or 0) and " · "..(self._shown or 0).." shown (search to narrow)" or "")

	if (!cache) then
		info = "scanning…  "..info
	end

	gc.DrawText(
		info,
		gc.GetFont("cond", 13),
		w - gc.Scale(18),
		gc.Scale(20),
		c.txFaint,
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

	ix.cinematic.browser.LayoutButtons({self.btnCancel, self.btnUse, self.btnType, self.btnPlay}, w, h)
end

function PANEL:OnRemove()
	if (IsValid(self.channel)) then
		self.channel:Stop()
	end

	if (ix.cinematic.activePrompt == self) then
		ix.cinematic.activePrompt = nil
	end
end

vgui.Register("ixCineSoundBrowser", PANEL, "EditablePanel")

ix.cinematic = ix.cinematic or {}
function ix.cinematic.SoundBrowser(current, onConfirm, filterPath)
	local p = vgui.Create("ixCineSoundBrowser")
	if (!IsValid(p)) then return end
	p.current = current or ""
	p.onConfirm = onConfirm
	p.filterPath = filterPath
	if (current and current != "" and (!filterPath or filterPath(current))) then
		p.selected = current
	end

	p:Populate()

	return p
end
