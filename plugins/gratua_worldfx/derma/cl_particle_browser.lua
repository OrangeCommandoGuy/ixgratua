local function Ss(px) return ix.gratua.Scale(px) end

local ROW = {}

function ROW:Init()
	self:SetTall(Ss(30))
	self:SetCursor("hand")
end

function ROW:SetEntry(entry, bSelected, bCurrent)
	self.entry = entry
	self.bSelected = bSelected
	self.bCurrent = bCurrent
end

function ROW:Paint(w, h)
	local GC = ix.gratua
	local entry = self.entry
	if (!entry) then return end

	local tone = GC.Accent("violet")
	local hovered = self:IsHovered()

	if (hovered or self.bSelected) then
		surface.SetDrawColor(tone.main.r, tone.main.g, tone.main.b, self.bSelected and 52 or 26)
		surface.DrawRect(0, 0, w, h)
	end

	if (self.bSelected) then
		surface.SetDrawColor(tone.main.r, tone.main.g, tone.main.b, 255)
		surface.DrawRect(0, 0, Ss(3), h)
	elseif (self.bCurrent) then
		surface.SetDrawColor(GC.colors.green.r, GC.colors.green.g, GC.colors.green.b, 200)
		surface.DrawRect(0, 0, Ss(3), h)
	end

	local color = entry.culled and GC.colors.txFaint or (self.bSelected and tone.main or GC.colors.tx)

	GC.DrawText(entry.name, GC.GetFont("cond", 15), Ss(12), h * 0.5, color,
		TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	if (entry.culled) then
		GC.DrawText(L("ambientEffectCulled"), GC.GetFont("sub", 11), w - Ss(10), h * 0.5,
			GC.colors.redMid, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	else
		GC.DrawText(entry.group, GC.GetFont("sub", 11), w - Ss(10), h * 0.5,
			GC.colors.txFaint, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end
end

function ROW:OnMousePressed()
	if (self.OnPicked) then
		self:OnPicked(self.entry)
	end
end

vgui.Register("ixAmbientEffectRow", ROW, "EditablePanel")

local RT_SIZE = 512
local rt, rtMat

local function EnsureRT()
	if (rt) then return end

	rt = GetRenderTarget("ixAmbientEffectPreviewRT", RT_SIZE, RT_SIZE)
	rtMat = CreateMaterial("ixAmbientEffectPreviewMat", "UnlitGeneric", {
		["$basetexture"] = rt:GetName(),
		["$translucent"] = "1",
		["$vertexalpha"] = "1",
		["$vertexcolor"] = "1",
		["$nolod"] = "1"
	})
end

local PREVIEW = {}

function PREVIEW:Init()
	self.yaw = 0
	self.dist = 110
end

function PREVIEW:SetEffect(name)
	self:Clear()

	self.effect = name

	if (!name or name == "") then return end

	PrecacheParticleSystem(name)

	local client = LocalPlayer()
	if (!IsValid(client)) then return end

	self.anchor = client:GetPos() + Vector(0, 0, 40)

	local system = CreateParticleSystem(client, name, PATTACH_CUSTOMORIGIN)
	if (!IsValid(system)) then return end

	for index = 0, 8 do
		if (isfunction(system.SetControlPoint)) then
			system:SetControlPoint(index, self.anchor)
		end
	end

	if (isfunction(system.SetControlPointOrientation)) then
		system:SetControlPointOrientation(0, Vector(1, 0, 0), Vector(0, -1, 0), Vector(0, 0, 1))
	end

	if (isfunction(system.SetShouldDraw)) then
		system:SetShouldDraw(false)
	end

	if (isfunction(system.StartEmission)) then
		system:StartEmission()
	end

	self.system = system
	self.born = CurTime()
end

function PREVIEW:Clear()
	local system = self.system

	self.system = nil

	if (system and IsValid(system) and isfunction(system.StopEmission)) then
		system:StopEmission()
	end
end

function PREVIEW:OnRemove()
	self:Clear()
end

function PREVIEW:CamPos()
	local anchor = self.anchor or vector_origin
	local ang = Angle(12, self.yaw, 0)

	return anchor - ang:Forward() * self.dist + Vector(0, 0, 16), ang
end

function PREVIEW:Think()
	local system = self.system
	if (!system or !IsValid(system)) then return end

	local age = CurTime() - (self.born or 0)

	if ((isfunction(system.IsFinished) and system:IsFinished()) or age > 4) then
		self:SetEffect(self.effect)
	end
end

function PREVIEW:Paint(w, h)
	local GC = ix.gratua

	GC.DrawSurfacePanel(0, 0, w, h, {alpha = 220, border = false, notch = GC.Notch(Ss(10), "tlbr")})

	self.yaw = (self.yaw + FrameTime() * 18) % 360

	if (self.system and IsValid(self.system) and rt and rtMat) then
		surface.SetDrawColor(255, 255, 255, 255)
		surface.SetMaterial(rtMat)

		local size = math.min(w, h) - Ss(28)
		surface.DrawTexturedRect((w - size) * 0.5, Ss(8), size, size)
	elseif (!self.effect or self.effect == "") then
		GC.DrawText(L("ambientPreviewNone"), GC.GetFont("sub", 12), w * 0.5, h * 0.5,
			GC.colors.txFaint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	else
		GC.DrawText(L("ambientPreviewFailed"), GC.GetFont("sub", 12), w * 0.5, h * 0.5,
			GC.colors.txFaint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	GC.DrawText(self.effect or "", GC.GetFont("cond", 13), w * 0.5, h - Ss(14),
		GC.colors.txDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

function PREVIEW:OnMouseWheeled(delta)
	self.dist = math.Clamp(self.dist - delta * 14, 24, 500)

	return true
end

vgui.Register("ixAmbientEffectPreview", PREVIEW, "EditablePanel")

local lastFrame = -1

hook.Add("PostDrawTranslucentRenderables", "ixAmbientEffectPreview", function()
	local panel = ix.ambient.effectBrowser
	if (!IsValid(panel)) then return end

	local preview = panel.preview
	if (!IsValid(preview)) then return end

	local system = preview.system
	if (!system or !IsValid(system)) then return end

	local frame = FrameNumber()
	if (frame == lastFrame) then return end

	lastFrame = frame

	EnsureRT()

	local pos, ang = preview:CamPos()

	render.PushRenderTarget(rt)
		render.Clear(0, 0, 0, 0, true, true)

		cam.Start3D(pos, ang, 55, 0, 0, RT_SIZE, RT_SIZE)
			system:Render()
		cam.End3D()
	render.PopRenderTarget()
end)

local PANEL = {}

local LIMIT = 250

function PANEL:Init()
	local GC = ix.gratua

	self.tone = GC.Accent("violet")
	self.group = ""

	self:SetSize(Ss(980), Ss(640))
	self:Center()
	self:MakePopup()

	ix.ambient.BindLookToggle(self)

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
		GC.DrawHeaderBand(0, 0, w, h, "violet", {
			border = self.tone.main,
			borderT = math.max(1, GC.Scale(3)),
			outline = true,
			notch = GC.Notch(Ss(18), "tltr")
		})

		local inset = Ss(20)

		GC.DrawGlowText(L("ambientEffect"):utf8upper(), GC.GetFont("disp", 24),
			GC.GetFont("disp", 24, 5), inset, h * 0.5 - Ss(10),
			self.tone.main, self.tone.dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		GC.DrawAurText(tostring(self.current or "—"):utf8upper(), GC.GetFont("aur", 11),
			inset, h * 0.5 + Ss(14), GC.WithAlpha(self.tone.main, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP,
			self.current != nil and self.current != "")

		GC.DrawText(self.countText or "", GC.GetFont("val", 13), w - Ss(62), h * 0.5 - Ss(9),
			GC.WithAlpha(GC.colors.txDim, 230), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		GC.DrawText(L("ambientLookHint"), GC.GetFont("sub", 11), w - Ss(62), h * 0.5 + Ss(10),
			GC.WithAlpha(self.ixLooking and self.tone.main or GC.colors.txFaint, 230),
			TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end

	local close = header:Add("ixGratuaButton")
	close:Dock(RIGHT)
	GC.DockMargin(close, 8, 16, 0, 16)
	close:SetButtonStyle("outline")
	close:SetWide(Ss(46))
	close:SetActiveText("X")
	close:SetAccent(GC.colors.red)
	close.DoClick = function() self:Remove() end

	local footer = self:Add("EditablePanel")
	footer:Dock(BOTTOM)
	footer:SetTall(Ss(52))
	GC.DockPadding(footer, 12, 8, 12, 10)

	self.confirm = footer:Add("ixGratuaButton")
	self.confirm:Dock(RIGHT)
	self.confirm:SetWide(Ss(220))
	self.confirm:SetButtonStyle("solid")
	self.confirm:SetAccent(self.tone.main)
	self.confirm:SetActiveText(L("ambientEffectUse"):utf8upper())
	self.confirm.DoClick = function() self:Confirm() end

	self.cancel = footer:Add("ixGratuaButton")
	self.cancel:Dock(RIGHT)
	GC.DockMargin(self.cancel, 0, 0, 8, 0)
	self.cancel:SetWide(Ss(120))
	self.cancel:SetButtonStyle("outline")
	self.cancel:SetActiveText(L("ambientEffectCancel"):utf8upper())
	self.cancel.DoClick = function() self:Remove() end

	self.search = self:Add("ixGratuaEntry")
	self.search:Dock(TOP)
	GC.DockMargin(self.search, 16, 12, 16, 8)
	self.search:SetTall(Ss(34))
	self.search:SetAccent(self.tone.main)
	self.search:SetPlaceholderText(L("ambientEffectSearch"))
	self.search.OnChange = function() self:Refresh() end

	local body = self:Add("EditablePanel")
	body:Dock(FILL)
	GC.DockMargin(body, 12, 0, 12, 6)

	self.groupList = body:Add("ixGratuaScroll")
	self.groupList:Dock(LEFT)
	self.groupList:SetWide(Ss(190))
	GC.DockMargin(self.groupList, 0, 0, 8, 0)

	self.preview = body:Add("ixAmbientEffectPreview")
	self.preview:Dock(RIGHT)
	self.preview:SetWide(Ss(250))
	GC.DockMargin(self.preview, 8, 0, 0, 0)

	self.list = body:Add("ixGratuaScroll")
	self.list:Dock(FILL)

	self:BuildGroups()
	self:Refresh()
end

function PANEL:Confirm()
	if (!self.selected or self.selected == "") then return end

	if (self.onPick) then
		self.onPick(self.selected)
	end

	self:Remove()
end

function PANEL:UpdateConfirm()
	if (!IsValid(self.confirm)) then return end

	local GC = ix.gratua
	local bReady = self.selected != nil and self.selected != ""

	self.confirm:SetAccent(bReady and self.tone.main or GC.colors.txFaint)
	self.confirm:SetActiveText(bReady and (L("ambientEffectUse")..": "..self.selected):utf8upper()
		or L("ambientEffectPickFirst"):utf8upper())
end

function PANEL:BuildGroups()
	local GC = ix.gratua
	local db = ix.ambient.BuildParticleDB()

	self.groupList:Clear()

	if (!db) then return end

	local function Fit(text)
		local length = utf8.len(text)

		if (length and length > 14) then return utf8.sub(text, 1, 13).."…" end

		return text
	end

	local function Add(label, value, count)
		local btn = self.groupList:Add("ixGratuaButton")
		btn:Dock(TOP)
		GC.DockMargin(btn, 2, 0, 2, 3)
		btn:SetTall(Ss(28))
		btn:SetButtonStyle("outline")
		btn:SetAccent(self.group == value and self.tone.main or GC.colors.txFaint)
		btn:SetActiveText(Fit(label).." ("..count..")")
		btn.DoClick = function()
			self.group = value
			self:BuildGroups()
			self:Refresh()
		end
	end

	local total = 0
	for _, g in ipairs(db.groups) do total = total + g.count end

	Add(L("ambientEffectAll"), "", total)

	for _, g in ipairs(db.groups) do
		Add(g.name, g.name, g.count)
	end
end

function PANEL:Refresh()
	local GC = ix.gratua

	self.list:Clear()
	self:UpdateConfirm()

	if (!ix.ambient.HasParticleDB()) then
		self.countText = ""

		local note = self.list:Add("EditablePanel")
		note:Dock(TOP)
		note:SetTall(Ss(80))
		note.Paint = function(_, w, h)
			GC.DrawText(L("ambientNoParticleDB"), GC.GetFont("sub", 14), w * 0.5, h * 0.5,
				GC.colors.txFaint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end

		return
	end

	local query = IsValid(self.search) and self.search:GetValue() or ""
	local results, total = ix.ambient.SearchEffects(query, self.group, true, LIMIT)

	self.countText = (#results < total) and string.format("%d / %d", #results, total) or tostring(total)

	for _, entry in ipairs(results) do
		local row = self.list:Add("ixAmbientEffectRow")
		row:Dock(TOP)
		GC.DockMargin(row, 2, 0, 2, 1)
		row:SetEntry(entry, entry.name == self.selected, entry.name == self.current)
		row.OnPicked = function(_, picked)
			self.selected = picked.name

			if (IsValid(self.preview)) then
				self.preview:SetEffect(picked.name)
			end

			self:Refresh()
		end
	end
end

function PANEL:OnRemove()
	self:OnRemoveLook()
end

vgui.Register("ixAmbientParticleBrowser", PANEL, "EditablePanel")

function ix.ambient.OpenParticleBrowser(current, onPick)
	if (IsValid(ix.ambient.effectBrowser)) then
		ix.ambient.effectBrowser:Remove()
	end

	local panel = vgui.Create("ixAmbientParticleBrowser")

	panel.current = current
	panel.selected = current
	panel.onPick = onPick

	if (IsValid(panel.preview)) then
		panel.preview:SetEffect(current)
	end

	panel:Refresh()

	ix.ambient.effectBrowser = panel

	return panel
end
