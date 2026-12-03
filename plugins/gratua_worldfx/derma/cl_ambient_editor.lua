local function Ss(px) return ix.gratua.Scale(px) end
local function Sw(px) return ix.gratua.ScaleW(px) end

local EDITOR_WIDE = 560

local function Opts(list)
	local out = {}

	for _, entry in ipairs(list) do
		out[#out + 1] = {value = entry[1], label = L(entry[2])}
	end

	return out
end

local function Roles() return Opts({{"ambient", "ambientRoleAmbient"}, {"music", "ambientRoleMusic"}}) end
local function Spatial() return Opts({{"3d", "ambientSpatial3D"}, {"2d", "ambientSpatial2D"}}) end
local function Order() return Opts({{"strict", "ambientOrderStrict"}, {"random", "ambientOrderRandom"}}) end
local function Attach()
	return Opts({
		{"world", "ambientAttachWorld"},
		{"entity", "ambientAttachEntity"},
		{"bone", "ambientAttachBone"}
	})
end
local function CPModes()
	return Opts({
		{"offset", "ambientCPOffset"},
		{"pos", "ambientCPWorld"},
		{"ref", "ambientCPRef"}
	})
end

local PANEL = {}

function PANEL:Init()
	local GC = ix.gratua

	self:SetSize(Sw(EDITOR_WIDE), ScrH())
	self:SetPos(ScrW(), 0)
	self:MoveTo(ScrW() - Sw(EDITOR_WIDE), 0, 0.15, 0, 0.6)
	self:MakePopup()

	self.tone = GC.Accent("cyan")

	self.Paint = function(_, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {
			alpha = 250,
			border = self.tone.main,
			notch = GC.Notch(Ss(18), "tltr")
		})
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
		local cfg = self.cfg or {}

		GC.DrawGlowText(tostring(cfg.name or "—"):utf8upper(), GC.GetFont("disp", 24),
			GC.GetFont("disp", 24, 5), inset, h * 0.5 - Ss(10),
			self.tone.main, self.tone.dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		GC.DrawAurText(self.kind == "particle" and "PARTICLE" or "SOUNDSCAPE",
			GC.GetFont("aur", 11), inset, h * 0.5 + Ss(14),
			GC.WithAlpha(self.tone.main, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

		GC.DrawText(L("ambientLookHint"), GC.GetFont("sub", 11), w - Ss(62), h * 0.5,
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

	netstream.Start("ixAmbientEditing", true)

	ix.ambient.BindLookToggle(self)

	self.form = self:Add("ixGratuaForm")
	self.form:Dock(FILL)
	GC.DockMargin(self.form, 0, 8, 0, 0)
end

function PANEL:SetPayload(index, payload)
	self.index = index
	self.kind = payload.kind
	self.active = payload.active
	self.presets = payload.presets or {}

	self.cfg = ix.ambient.Sanitise(self.kind, payload.cfg or {})
	self.tone = ix.gratua.Accent(ix.ambient.AccentKey(self.kind))

	if (IsValid(self.form)) then
		self.form:SetAccent(ix.ambient.AccentKey(self.kind))
	end

	self:Rebuild()
end

function PANEL:Emitter()
	return Entity(self.index)
end

function PANEL:EmitterPos()
	local entity = self:Emitter()

	return IsValid(entity) and entity:GetPos() or vector_origin
end

function PANEL:AimPos()
	local client = LocalPlayer()

	if (!IsValid(client)) then return vector_origin end

	local trace = client:GetEyeTrace()

	return trace.HitPos or vector_origin
end

function PANEL:AddVector(label, get, set)
	local form = self.form

	for _, axis in ipairs({"x", "y", "z"}) do
		form:AddNumber(label.." · "..string.upper(axis), get()[axis], {
			min = -32768,
			max = 32768,
			decimals = 1,
			unbounded = true,
			onSet = function(v)
				local vec = get()

				vec[axis] = v or 0
				set(vec)
			end
		})
	end
end

function PANEL:AddAngle(label, get, set)
	local form = self.form
	local axes = {{"p", "PITCH"}, {"y", "YAW"}, {"r", "ROLL"}}

	for _, axis in ipairs(axes) do
		form:AddNumber(label.." · "..axis[2], get()[ axis[1] ], {
			min = -180,
			max = 180,
			decimals = 1,
			onSet = function(v)
				local ang = get()

				ang[ axis[1] ] = v or 0
				set(ang)
			end
		})
	end
end

function PANEL:PresetIDs()
	local out = {""}

	for id, preset in pairs(self.presets) do
		if (preset.kind == self.kind) then
			out[#out + 1] = id
		end
	end

	table.sort(out)

	return out
end

function PANEL:Apply()
	netstream.Start("ixAmbientApply", self.index, self.cfg)
end

function PANEL:BuildIdentity()
	local form = self.form
	local cfg = self.cfg

	form:AddSection(L("ambientIdentity"):utf8upper(), "IDENTITY", true)
	form:AddField(L("ambientName"), cfg.name, {onSet = function(v) cfg.name = v end})
	form:AddField(L("ambientTags"), table.concat(cfg.tags, ", "), {
		onSet = function(v)
			cfg.tags = string.Explode(",", v or "")

			for i, tag in ipairs(cfg.tags) do cfg.tags[i] = string.Trim(tag) end
		end
	})
	form:AddPicker(L("ambientPreset"), cfg.preset, self:PresetIDs(), function(v)
		cfg.preset = v
	end)
	form:AddToggle(L("ambientEnabled"), cfg.enabled != false, function(st) cfg.enabled = st end)
end

function PANEL:BuildAudibility()
	local form = self.form
	local cfg = self.cfg

	form:AddSection(L("ambientAudibility"):utf8upper(), "AUDIBILITY", true)
	form:AddNumber(L("ambientInner"), cfg.falloff.inner or 256, {
		min = 0,
		max = 8192,
		onSet = function(v) cfg.falloff.inner = v or 0 end
	})
	form:AddNumber(L("ambientOuter"), cfg.falloff.outer or 1024, {
		min = 1,
		max = 16384,
		onSet = function(v) cfg.falloff.outer = v or 1 end
	})
	form:AddField(L("ambientRegion"), cfg.region, {onSet = function(v) cfg.region = v end})

	form:AddSection(L("ambientOcclusion"):utf8upper(), "OCCLUSION")
	form:AddToggle(L("ambientOcclusion"), cfg.occlude.enabled == true, function(st)
		cfg.occlude.enabled = st
	end)
	form:AddNumber(L("ambientOcclusionFactor"), cfg.occlude.factor or 0.35, {
		min = 0,
		max = 1,
		decimals = 2,
		step = 0.05,
		onSet = function(v) cfg.occlude.factor = v or 0.35 end
	})
	form:AddNumber(L("ambientOcclusionSmooth"), cfg.occlude.smooth or 0.25, {
		min = 0,
		max = 5,
		decimals = 2,
		step = 0.05,
		onSet = function(v) cfg.occlude.smooth = v or 0.25 end
	})
	form:AddNote(function() return L("ambientOcclusionNote") end)
end

function PANEL:BuildSoundList(key, label, defaults)
	local form = self.form
	local cfg = self.cfg

	cfg[key] = cfg[key] or {}

	local list = cfg[key]

	form:AddSection(label:utf8upper(), string.upper(key), false, nil, #list)

	for index, entry in ipairs(list) do
		local field = form:AddField(L("ambientPath").." "..index, entry.path, {
			onSet = function(v) entry.path = v end
		})

		if (IsValid(field) and ix.cinematic and ix.cinematic.SoundBrowser) then
			local browse = form:AddButton("… "..L("ambientPath"), "outline", nil, function()
				ix.cinematic.SoundBrowser(entry.path, function(path)
					entry.path = path
					self:Rebuild()
				end)
			end)
			browse:SetTall(Ss(28))
		end

		if (key != "scatter") then
			form:AddNumber(L("ambientVolume"), entry.volume or 1, {
				min = 0,
				max = 1,
				decimals = 2,
				step = 0.05,
				onSet = function(v) entry.volume = v or 1 end
			})
			form:AddNumber(L("ambientPitch"), entry.pitch or 100, {
				min = 1,
				max = 255,
				onSet = function(v) entry.pitch = v or 100 end
			})
			form:AddNumber(L("ambientFadeIn"), entry.fadeIn or 0, {
				min = 0,
				max = 60,
				decimals = 2,
				step = 0.25,
				onSet = function(v) entry.fadeIn = v or 0 end
			})
		else
			entry.every = entry.every or {8, 25}
			entry.volume = istable(entry.volume) and entry.volume or {0.4, 0.8}

			form:AddNumber(L("ambientInterval").." · "..L("ambientMin"), entry.every[1] or 8, {
				min = 0.05,
				max = 3600,
				decimals = 2,
				onSet = function(v) entry.every[1] = v or 8 end
			})
			form:AddNumber(L("ambientInterval").." · "..L("ambientMax"), entry.every[2] or 25, {
				min = 0.05,
				max = 3600,
				decimals = 2,
				onSet = function(v) entry.every[2] = v or 25 end
			})
			form:AddNumber(L("ambientVolume").." · "..L("ambientMin"), entry.volume[1] or 0.4, {
				min = 0,
				max = 1,
				decimals = 2,
				step = 0.05,
				onSet = function(v) entry.volume[1] = v or 0.4 end
			})
			form:AddNumber(L("ambientVolume").." · "..L("ambientMax"), entry.volume[2] or 0.8, {
				min = 0,
				max = 1,
				decimals = 2,
				step = 0.05,
				onSet = function(v) entry.volume[2] = v or 0.8 end
			})
			form:AddNumber(L("ambientSpread"), entry.spread or 0, {
				min = 0,
				max = 8192,
				onSet = function(v) entry.spread = v or 0 end
			})
			form:AddNumber(L("ambientChance"), entry.chance or 1, {
				min = 0,
				max = 1,
				decimals = 2,
				step = 0.05,
				onSet = function(v) entry.chance = v or 1 end
			})
		end

		form:AddButton("− "..L("ambientRemoveEntry"), "outline", ix.gratua.colors.redMid, function()
			table.remove(list, index)
			self:Rebuild()
		end)
		form:AddSpacer(Ss(6))
	end

	form:AddButton("+ "..L("ambientAddEntry"), "outline", nil, function()
		list[#list + 1] = table.Copy(defaults)
		self:Rebuild()
	end)
end

function PANEL:BuildDuck()
	local form = self.form
	local cfg = self.cfg

	cfg.duck = cfg.duck or {}

	local duck = cfg.duck

	form:AddSection(L("ambientDuck"):utf8upper(), "DUCK", false)
	form:AddToggle(L("ambientDuckEnabled"), duck.enabled == true, function(st)
		duck.enabled = st
		self:Rebuild()
	end)
	form:AddNote(function() return L("ambientDuckNote") end)

	if (!duck.enabled) then return end

	form:AddNumber(L("ambientDuckAmount"), duck.amount or 0.6, {
		min = 0,
		max = 1,
		decimals = 2,
		step = 0.05,
		onSet = function(v) duck.amount = v or 0.6 end
	})
	form:AddField(L("ambientDuckStream"), duck.stream or "", {
		onSet = function(v) duck.stream = v end
	})
end

function PANEL:BuildQueueOptions()
	local form = self.form
	local cfg = self.cfg

	form:AddPicker(L("ambientOrder"), cfg.order or "strict", Order(), function(v)
		cfg.order = v
		self:Rebuild()
	end, true)
	form:AddNote(function()
		return L(cfg.order == "random" and "ambientOrderRandomNote" or "ambientOrderStrictNote")
	end)
	form:AddToggle(L("ambientLoop"), cfg.loop != false, function(st) cfg.loop = st end)
	form:AddNumber(L("ambientCrossfade"), cfg.crossfade or 2, {
		min = 0,
		max = 30,
		decimals = 1,
		onSet = function(v) cfg.crossfade = v or 0 end
	})
end

function PANEL:BuildSound()
	local form = self.form
	local cfg = self.cfg

	form:AddSection(L("ambientPlayback"):utf8upper(), "PLAYBACK", true)
	form:AddPicker(L("ambientRole"), cfg.role or "ambient", Roles(), function(v)
		cfg.role = v
		self:Rebuild()
	end, true)
	form:AddPicker(L("ambientSpatial"), cfg.spatial or "3d", Spatial(), function(v)
		cfg.spatial = v
		self:Rebuild()
	end, true)
	form:AddNumber(L("ambientVolume"), cfg.volume or 1, {
		min = 0,
		max = 1,
		decimals = 2,
		step = 0.05,
		onSet = function(v) cfg.volume = v or 1 end
	})

	self:BuildDuck()

	if (cfg.role == "music") then
		form:AddSection(L("ambientPlaylist"):utf8upper(), "PLAYLIST", false, nil, #cfg.playlist)

		for index, path in ipairs(cfg.playlist) do
			form:AddField(index.."", path, {onSet = function(v) cfg.playlist[index] = v end})
			form:AddButton("− "..L("ambientRemoveEntry"), "outline", ix.gratua.colors.redMid, function()
				table.remove(cfg.playlist, index)
				self:Rebuild()
			end)
		end

		form:AddButton("+ "..L("ambientAddEntry"), "outline", nil, function()
			cfg.playlist[#cfg.playlist + 1] = ""
			self:Rebuild()
		end)

		self:BuildQueueOptions()
	end

	self:BuildSoundList("beds", L("ambientBeds"), {path = "", volume = 1, pitch = 100, fadeIn = 0})
	form:AddNote(function() return L("ambientBedsNote") end)

	if (cfg.role != "music") then
		self:BuildSoundList("queue", L("ambientQueue"), {path = "", volume = 1, pitch = 100, fadeIn = 0})
		form:AddNote(function() return L("ambientQueueNote") end)

		self:BuildQueueOptions()
	end

	self:BuildSoundList("scatter", L("ambientScatter"), {
		path = "",
		every = {8, 25},
		volume = {0.4, 0.8},
		pitch = {95, 105},
		spread = 0,
		chance = 1
	})
end

function PANEL:BuildParticle()
	local form = self.form
	local cfg = self.cfg

	form:AddSection(L("ambientPlayback"):utf8upper(), "PARTICLE", true)

	form:AddField(L("ambientEffect"), cfg.effect, {
		onSet = function(v) cfg.effect = v end,
		validate = function(value)
			value = string.Trim(value or "")

			if (value == "") then return true end

			local known = ix.ambient.IsKnownEffect(value)

			if (known == nil) then return true end
			if (known) then return true end

			return false, L("ambientEffectUnknown")
		end
	})

	form:AddButton("… "..L("ambientEffect"):utf8upper(), "outline", self.tone.main, function()
		ix.ambient.OpenParticleBrowser(cfg.effect, function(name)
			cfg.effect = name

			self:Apply()
			self:Rebuild()
		end)
	end)

	local info = ix.ambient.GetEffectInfo(cfg.effect)

	if (info) then
		form:AddNote(function()
			return info.group..(info.culled and ("  ·  "..L("ambientEffectCulled")) or "")
		end)
	elseif (ix.ambient.HasParticleDB() and cfg.effect != "") then
		form:AddNote(function() return L("ambientEffectUnknown") end)
	end

	form:AddPicker(L("ambientAttach"), cfg.attach or "world", Attach(), function(v)
		cfg.attach = v
		self:Rebuild()
	end, true)

	if (cfg.attach != "world") then
		form:AddField(L("ambientTarget"), cfg.target, {onSet = function(v) cfg.target = v end})
	end

	if (cfg.attach == "bone") then
		form:AddField(L("ambientBone"), cfg.bone, {onSet = function(v) cfg.bone = v end})
	end

	form:AddToggle(L("ambientLoop"), cfg.loop != false, function(st)
		cfg.loop = st
		self:Rebuild()
	end)

	if (cfg.loop == false) then
		form:AddNumber(L("ambientRestart"), cfg.restartInterval or 0, {
			min = 0,
			max = 3600,
			decimals = 1,
			onSet = function(v) cfg.restartInterval = v or 0 end
		})
	end

	form:AddNumber(L("ambientMaxDistance"), cfg.maxDistance or 3000, {
		min = 64,
		max = 32768,
		onSet = function(v) cfg.maxDistance = v or 3000 end
	})

	self:BuildOrientation()
	self:BuildScale()
	self:BuildControlPoints()
end

function PANEL:BuildOrientation()
	local form = self.form
	local cfg = self.cfg

	form:AddSection(L("ambientOrientation"):utf8upper(), "ORIENTATION", true)

	self:AddAngle(L("ambientAngles"), function() return cfg.angles end, function(ang)
		cfg.angles = ang
	end)

	form:AddButton(L("ambientFaceAim"):utf8upper(), "outline", self.tone.main, function()
		local delta = self:AimPos() - self:EmitterPos()

		if (delta:LengthSqr() < 1) then return end

		cfg.angles = delta:Angle()
		self:Rebuild()
	end)

	form:AddButton(L("ambientCopyMyAngles"):utf8upper(), "outline", nil, function()
		local client = LocalPlayer()

		if (!IsValid(client)) then return end

		cfg.angles = client:EyeAngles()
		self:Rebuild()
	end)

	form:AddButton(L("ambientResetAngles"):utf8upper(), "outline", nil, function()
		cfg.angles = Angle(0, 0, 0)
		self:Rebuild()
	end)
end

function PANEL:BuildScale()
	local form = self.form
	local cfg = self.cfg
	local slots = {{value = 0, label = L("ambientScaleOff")}}

	for index = 1, ix.ambient.MAX_CONTROL_POINTS do
		slots[#slots + 1] = {value = index, label = "CP"..index}
	end

	form:AddSection(L("ambientScale"):utf8upper(), "SCALE")
	form:AddNumber(L("ambientScale"), cfg.scale or 1, {
		min = 0.01,
		max = 100,
		decimals = 2,
		step = 0.05,
		onSet = function(v) cfg.scale = v or 1 end
	})
	form:AddPicker(L("ambientScaleCP"), cfg.scaleCP or 0, slots, function(v)
		cfg.scaleCP = tonumber(v) or 0
	end)
	form:AddNote(function() return L("ambientScaleNote") end)
end

function PANEL:BuildControlPoints()
	local form = self.form
	local cfg = self.cfg
	local GC = ix.gratua

	form:AddSection(L("ambientControlPoints"):utf8upper(), "CONTROL POINTS", false, nil,
		table.Count(cfg.controlPoints or {}))

	local used = {}

	for index = 1, ix.ambient.MAX_CONTROL_POINTS do
		local point = cfg.controlPoints[index]
		if (!point) then continue end

		used[index] = true

		form:AddPicker("CP"..index.." · "..L("ambientCPMode"), point.mode,
			CPModes(), function(v)
				point.mode = v

				if (v == "ref") then
					point.ref = point.ref or ""
				else
					point.pos = point.pos or Vector(0, 0, 0)
				end

				self:Rebuild()
			end, true)

		if (point.mode == "ref") then
			form:AddField("CP"..index.." · "..L("ambientTarget"), point.ref, {
				onSet = function(v) point.ref = v end
			})
		else
			self:AddVector("CP"..index, function()
				point.pos = point.pos or Vector(0, 0, 0)

				return point.pos
			end, function(vec) point.pos = vec end)

			form:AddButton("CP"..index.." · "..L("ambientSetFromAim"):utf8upper(), "outline", nil, function()
				local hit = self:AimPos()

				if (point.mode == "offset") then
					point.pos = WorldToLocal(hit, angle_zero, self:EmitterPos(), cfg.angles)
				else
					point.pos = hit
				end

				self:Rebuild()
			end)
		end

		form:AddToggle("CP"..index.." · "..L("ambientOrientation"), point.ang != nil, function(st)
			point.ang = st and (point.ang or Angle(0, 0, 0)) or nil
			self:Rebuild()
		end)

		if (point.ang) then
			self:AddAngle("CP"..index, function() return point.ang end, function(ang)
				point.ang = ang
			end)
		end

		form:AddButton("− CP"..index, "outline", GC.colors.redMid, function()
			cfg.controlPoints[index] = nil
			self:Rebuild()
		end)
		form:AddSpacer(Ss(6))
	end

	local free = {}

	for index = 1, ix.ambient.MAX_CONTROL_POINTS do
		if (!used[index]) then
			free[#free + 1] = index
		end
	end

	if (#free > 0) then
		form:AddPicker("+ "..L("ambientAddEntry"), "—", free, function(v)
			local index = tonumber(v)

			if (!index) then return end

			cfg.controlPoints[index] = {mode = "offset", pos = Vector(0, 0, 0)}
			self:Rebuild()
		end)
	end
end

function PANEL:BuildActions()
	local form = self.form
	local GC = ix.gratua

	form:AddSection(L("ambientActions"):utf8upper(), "ACTIONS", true)
	form:AddButton(L("ambientApply"):utf8upper(), "solid", self.tone.main, function()
		self:Apply()
	end)
	form:AddButton(L("ambientToggle"):utf8upper(), "outline", nil, function()
		netstream.Start("ixAmbientToggleRequest", self.index)
	end)
	form:AddButton(L("ambientMoveHere"):utf8upper(), "outline", nil, function()
		netstream.Start("ixAmbientMove", self.index)
	end)
	form:AddButton(L("ambientSavePreset"):utf8upper(), "outline", nil, function()
		Derma_StringRequest(L("ambientSavePreset"), L("ambientPreset"), self.cfg.preset or "",
			function(id)
				netstream.Start("ixAmbientPresetSave", id, self.kind, self.cfg)
			end)
	end)
	form:AddButton(L("ambientDelete"):utf8upper(), "outline", GC.colors.redMid, function()
		netstream.Start("ixAmbientDelete", self.index)
		self:Remove()
	end)
end

function PANEL:Rebuild()
	if (!IsValid(self.form)) then return end

	self.form:Clear()

	self:BuildIdentity()
	self:BuildAudibility()

	if (self.kind == "particle") then
		self:BuildParticle()
	else
		self:BuildSound()
	end

	self:BuildActions()
end

function PANEL:Think()
	self:ThinkLook()
end

function PANEL:OnRemove()
	self:OnRemoveLook()
	netstream.Start("ixAmbientEditing", false)
end

vgui.Register("ixAmbientEditor", PANEL, "EditablePanel")

local drag = nil

local function GizmoTargets(editor)
	local out = {}
	local entity = Entity(editor.index or 0)

	if (!IsValid(entity)) then return out end

	local cfg = editor.cfg
	local origin = entity:GetPos()
	local angles = cfg.angles or angle_zero

	out[#out + 1] = {id = "origin", pos = origin}

	for index, point in pairs(cfg.controlPoints or {}) do
		if (point.mode == "ref") then continue end

		out[#out + 1] = {
			id = "cp"..index,
			index = index,
			point = point,
			pos = ix.ambient.particle.ResolvePoint(point, origin, angles)
		}
	end

	return out
end

local function ApplyDrag(editor, target, worldPos)
	local entity = Entity(editor.index or 0)
	if (!IsValid(entity)) then return end

	if (target.id == "origin") then
		netstream.Start("ixAmbientSetPos", editor.index, worldPos)

		return
	end

	local cfg = editor.cfg
	local point = target.point

	if (point.mode == "offset") then
		point.pos = WorldToLocal(worldPos, angle_zero, entity:GetPos(), cfg.angles or angle_zero)
	else
		point.pos = worldPos
	end
end

hook.Add("VGUIMousePressed", "ixAmbientEditorGizmo", function(panel, code)
	if (code != MOUSE_LEFT) then return end

	local editor = ix.ambient.editor

	if (IsValid(editor) and editor.kind == "particle") then
		editor.ixGizmoPress = true
	end
end)

hook.Add("HUDPaint", "ixAmbientEditorGizmo", function()
	local editor = ix.ambient.editor

	if (!IsValid(editor) or editor.kind != "particle" or !editor.cfg) then return end
	if (editor.ixLooking) then return end

	local gizmo = ix.cinematic and ix.cinematic.gizmo
	if (!gizmo) then return end

	local eye = EyePos()
	local mx, my = gui.MousePos()
	local targets = GizmoTargets(editor)
	local bDown = input.IsMouseDown(MOUSE_LEFT)

	local bOverWorld = true
	local ex, ey = editor:LocalToScreen(0, 0)

	if (mx >= ex and my >= ey and mx <= ex + editor:GetWide() and my <= ey + editor:GetTall()) then
		bOverWorld = false
	end

	if (drag and editor.ixGizmoPress) then
		drag = nil
		editor.ixGizmoPress = nil
	end

	if (drag) then
		local rayDir = gui.ScreenToVector(mx, my)
		local param = gizmo.AxisParam(drag.origin, drag.dir, eye, rayDir)
		local worldPos = drag.origin + drag.dir * (param - drag.start)

		for _, target in ipairs(targets) do
			if (target.id == drag.target) then
				ApplyDrag(editor, target, worldPos)
				break
			end
		end
	end

	for _, target in ipairs(targets) do
		local hovered = gizmo.HitAxis(target.pos, mx, my, eye)
		local hotId = drag and drag.target == target.id and drag.axis or (hovered and hovered.id)

		gizmo.DrawAxes(target.pos, eye, hotId)

		if (!drag and (bDown or editor.ixGizmoPress) and bOverWorld and hovered) then
			local rayDir = gui.ScreenToVector(mx, my)

			drag = {
				target = target.id,
				axis = hovered.id,
				dir = hovered.dir,
				origin = target.pos,
				start = gizmo.AxisParam(target.pos, hovered.dir, eye, rayDir)
			}
		end

		local screen = target.pos:ToScreen()

		if (screen.visible and target.id != "origin") then
			ix.gratua.DrawText(string.upper(target.id), ix.gratua.GetFont("sub", 11),
				screen.x, screen.y - ix.gratua.Scale(14),
				ix.gratua.Accent("violet").main, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
	end

	editor.ixGizmoPress = nil
end)
