local function GC() return ix.gratua end

local FALLBACK = {
	"models/props_c17/oildrum001.mdl",
	"models/hunter/blocks/cube025x025x025.mdl",
	"models/player/group01/male_07.mdl",
	"models/props_junk/wood_crate001a.mdl"
}

local cache
local building
local scanCo

local function StartScan()
	if (cache or scanCo) then return end
	local set = {}
	building = {}
	local stack = {"models/"}
	scanCo = coroutine.create(function()
		local n = 0
		while (#stack > 0) do
			local dir = stack[#stack]
			stack[#stack] = nil
			local files, folders = file.Find(dir.."*", "GAME")
			for _, f in ipairs(files or {}) do
				if (string.EndsWith(f, ".mdl")) then
					local p = string.lower(dir..f)
					if (!set[p]) then
						set[p] = true
						building[#building + 1] = p
					end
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

		if (#building == 0) then
			for _, p in ipairs(FALLBACK) do
				building[#building + 1] = string.lower(p)
			end
		end

		table.sort(building)
		cache = building
		scanCo = nil
	end)

	hook.Add("Think", "ixCineModelScan", function()
		if (!scanCo) then
			hook.Remove("Think", "ixCineModelScan")

			return
		end

		local ok, err = coroutine.resume(scanCo)
		if (!ok) then
			scanCo = nil
			hook.Remove("Think", "ixCineModelScan")
			ErrorNoHalt("[cine] model scan failed: "..tostring(err).."\n")
		end
	end)
end

local function ModelList()
	return cache or building or {}
end

local PANEL = {}

function PANEL:Init()
	local gc = GC()
	self:SetSize(gc.Scale(760), gc.Scale(520))
	self:Center()
	self:MakePopup()
	self:MoveToFront()
	self:SetDrawOnTop(true)

	self.selected = ""
	self.current = ""
	ix.cinematic.activePrompt = self

	self.search = self:Add("ixGratuaEntry")
	self.search:SetUpdateOnType(true)
	self.search:SetPlaceholderText("search models…")
	self.search.OnChange = function() self:Rebuild() end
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
	self.preview.LayoutEntity = function(_, ent)
		if (IsValid(ent)) then
			ent:SetAngles(Angle(0, RealTime() * 16 % 360, 0))
		end

		return ent
	end

	local BK = ix.cinematic.browser
	local c = gc.colors
	self.btnUse    = BK.Button(self, "USE MODEL", c.green, function() self:Confirm() end)
	self.btnType   = BK.Button(self, "TYPE PATH…", c.cyan, function() self:TypePath() end)
	self.btnCancel = BK.Button(self, "CANCEL", c.red, function() self:Remove() end)

	StartScan()
	self:Rebuild()
end

function PANEL:Think()
	if (scanCo) then
		self._wasScanning = true
		if (RealTime() - (self._lastRefresh or 0) > 0.3) then
			self._lastRefresh = RealTime()
			self:Rebuild()
		end
	elseif (self._wasScanning) then
		self._wasScanning = false
		self:Rebuild()
	end
end

function PANEL:Rebuild()
	if (!IsValid(self.scroll)) then return end
	local gc = GC()
	self.scroll:GetCanvas():Clear()

	local filter = string.lower(string.Trim(self.search and self.search:GetValue() or ""))

	local extras = {}
	if (self.current and self.current != "") then
		extras[#extras + 1] = self.current
	end

	local ed = ix.cinematic.editor
	local tl = IsValid(ed) and ed.timeline
	for _, e in ipairs((tl and tl.objects) or {}) do
		if (e.model and e.model != "") then
			extras[#extras + 1] = e.model
		end
	end

	local shown, count = {}, 0

	local function AddRow(path, pinned)
		local key = string.lower(path)
		if (shown[key]) then return end
		shown[key] = true
		if (filter != "" and !string.find(key, filter, 1, true)) then return end
		count = count + 1

		if (count > 250) then return end

		ix.cinematic.browser.Row(self, self.scroll, path, {
			text = string.GetFileFromFilename(path),
			pinned = pinned,
			onSelect = function(v) self:SetSelectedModel(v) end
		})
	end

	for _, p in ipairs(extras) do
		AddRow(p, true)
	end

	for _, p in ipairs(ModelList()) do
		AddRow(p, false)
	end

	self._count = count
end

function PANEL:SetSelectedModel(path)
	self.selected = path or ""
	if (!IsValid(self.preview) or self.selected == "") then return end

	self.preview:SetModel(self.selected)
	local ent = self.preview.GetEntity and self.preview:GetEntity() or self.preview.Entity
	if (IsValid(ent)) then
		local seq = ent:LookupSequence("idle_all_01")
		if (seq < 0) then
			seq = ent:LookupSequence("idle")
		end

		if (seq and seq >= 0) then
			ent:ResetSequence(seq)
		end

		local mn, mx = ent:GetRenderBounds()
		local center = LerpVector(0.5, mn, mx)
		local size = math.max(mx.x - mn.x, mx.y - mn.y, mx.z - mn.z, 16)
		self.preview:SetCamPos(center + Vector(size * 1.5, size * 1.1, size * 0.5))
		self.preview:SetLookAt(center)
	end
end

function PANEL:Confirm()
	if (!self.selected or self.selected == "") then
		surface.PlaySound("buttons/button10.wav")

		return
	end

	local cb, path = self.onConfirm, self.selected
	self:Remove()

	if (cb) then
		cb(path)
	end
end

function PANEL:TypePath()
	local default = (self.selected != "" and self.selected) or (self.current != "" and self.current) or "models/props_c17/oildrum001.mdl"
	local ed = ix.cinematic.editor
	if (IsValid(ed) and ed.Prompt) then
		ed:Prompt("Model path", default, function(p)
			p = string.Trim(p or "")
			if (p != "") then
				self:SetSelectedModel(p)
			end

			ix.cinematic.activePrompt = IsValid(self) and self or nil
		end)
	end
end

function PANEL:Paint(w, h)
	local gc = GC()
	if (!gc or !gc.colors) then return end
	local c = gc.colors

	ix.cinematic.browser.Chrome(w, h, "MODEL BROWSER")
	local count = (self._count or 0).." shown"
		..(scanCo and (" \xC2\xB7 scanning "..#ModelList().."\xE2\x80\xA6") or "")
	gc.DrawText(count, gc.GetFont("cond", 13), w - gc.Scale(18), gc.Scale(20), c.txFaint, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

	if (IsValid(self.preview)) then
		local px, py = self.preview:GetPos()
		local pw, ph = self.preview:GetSize()
		surface.SetDrawColor(c.redLine)
		surface.DrawOutlinedRect(px - 1, py - 1, pw + 2, ph + 2, 1)
		local label = (self.selected != "" and self.selected) or "select a model"
		gc.DrawText(label, gc.GetFont("cond", 12), px + pw * 0.5, py + ph + gc.Scale(6), c.txDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
	end
end

function PANEL:PerformLayout(w, h)
	local gc = GC()
	if (!gc) then return end
	local pad = gc.Scale(16)
	local top = gc.Scale(50)
	local botH = gc.Scale(46)
	local listW = gc.Scale(340)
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
end

function PANEL:OnRemove()
	if (ix.cinematic.activePrompt == self) then
		ix.cinematic.activePrompt = nil
	end
end

vgui.Register("ixCineModelBrowser", PANEL, "EditablePanel")

ix.cinematic = ix.cinematic or {}

function ix.cinematic.ScanModels()
	StartScan()
	return ModelList(), cache != nil
end

function ix.cinematic.ModelBrowser(current, onConfirm)
	local p = vgui.Create("ixCineModelBrowser")
	if (!IsValid(p)) then return end
	p.current = current or ""
	p.onConfirm = onConfirm
	if (current and current != "") then
		p:SetSelectedModel(current)
	end

	p:Rebuild()

	return p
end
