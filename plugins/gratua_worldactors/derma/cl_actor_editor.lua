local function Ss(px) return ix.gratua.Scale(px) end
local function Sw(px) return ix.gratua.ScaleW(px) end

local EDITOR_WIDE = 580

local COLLISION = {"solid", "debris", "none"}
local DEATH = {"ragdoll", "anim", "remove", "keep"}
local SPEECH_MODE = {"idle", "use", "manual"}
local USE_MODE = {"none", "dialogue", "vendor", "speech"}
local ITEM_TITLE_MAX = 48
local ITEM_TRANSFORMS = {"pos", "ang"}
local ITEM_AXES = {
	pos = {"actorBoneX", "actorBoneY", "actorBoneZ"},
	ang = {"actorBonePitch", "actorBoneYaw", "actorBoneRoll"}
}

local function EqualConfigValue(left, right)
	if (left == right) then return true end
	if (!istable(left) or !istable(right)) then return false end

	for key, value in pairs(left) do
		if (!EqualConfigValue(value, right[key])) then return false end
	end

	for key in pairs(right) do
		if (left[key] == nil) then return false end
	end

	return true
end

local function ReconcileReseed(cfg, before, after)
	local bDirty = false

	for key, value in pairs(after) do
		if (EqualConfigValue(value, before[key])) then continue end

		cfg[key] = value
		bDirty = true
	end

	for key in pairs(before) do
		if (after[key] != nil) then continue end

		cfg[key] = nil
		bDirty = true
	end

	return bDirty
end

local PANEL = {}

function PANEL:Init()
	local GC = ix.gratua

	self.tone = GC.Accent(ix.actor.ACCENT)

	self:SetSize(Sw(EDITOR_WIDE), ScrH())
	self:SetPos(ScrW(), 0)
	self:MoveTo(ScrW() - Sw(EDITOR_WIDE), 0, 0.15, 0, 0.6)
	self:MakePopup()

	self.issues = {}

	self.Paint = function(_, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {
			alpha = 250,
			border = self.tone.main,
			notch = GC.Notch(Ss(18), "tltr")
		})
	end

	self:BuildHeader()
	self:BuildFooter()

	self.form = self:Add("ixGratuaForm")
	self.form:Dock(FILL)
	self.form:SetAccent(ix.actor.ACCENT)
	self.form:SetMaxContentWidth(EDITOR_WIDE)
	self.form.OnChanged = function() self:MarkDirty() end
	GC.DockMargin(self.form, 0, 8, 0, 4)
end

function PANEL:BuildHeader()
	local GC = ix.gratua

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

		GC.DrawGlowText(L("actorEditor"):utf8upper(), GC.GetFont("disp", 24), GC.GetFont("disp", 24, 5),
			inset, h * 0.5 - Ss(10), self.tone.main, self.tone.dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		GC.DrawText(self:StatusLine():utf8upper(), GC.GetFont("sub", 11),
			inset, h * 0.5 + Ss(14), GC.WithAlpha(self.tone.main, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end

	local close = header:Add("ixGratuaButton")
	close:Dock(RIGHT)
	GC.DockMargin(close, 8, 16, 0, 16)
	close:SetButtonStyle("outline")
	close:SetWide(Ss(46))
	close:SetActiveText("X")
	close:SetAccent(GC.colors.red)
	close.DoClick = function() self:Remove() end
end

function PANEL:BuildFooter()
	local GC = ix.gratua

	local footer = self:Add("EditablePanel")
	footer:Dock(BOTTOM)
	footer:SetTall(Ss(58))
	GC.DockPadding(footer, 12, 8, 12, 10)
	footer.Paint = function(_, w, h)
		surface.SetDrawColor(GC.WithAlpha(self.tone.main, 22))
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(GC.WithAlpha(self.tone.main, 90))
		surface.DrawRect(0, 0, w, math.max(1, GC.Scale(1)))
	end

	local remove = footer:Add("ixGratuaButton")
	remove:Dock(RIGHT)
	remove:SetWide(Ss(56))
	remove:SetButtonStyle("outline")
	remove:SetAccent(GC.colors.redMid)
	remove:SetActiveText("X")
	remove.DoClick = function()
		ix.gratua.editor.Confirm(L("actorDeleteConfirm"), function()
			netstream.Start("ixActorDelete", self.index)
			self:Remove()
		end)
	end

	local toggle = footer:Add("ixGratuaButton")
	toggle:Dock(RIGHT)
	GC.DockMargin(toggle, 6, 0, 6, 0)
	toggle:SetWide(Ss(130))
	toggle:SetButtonStyle("outline")
	toggle.DoClick = function() self:Action("toggle") end
	self.toggleButton = toggle

	local apply = footer:Add("ixGratuaButton")
	apply:Dock(FILL)
	apply:SetButtonStyle("solid")
	apply:SetAccent(self.tone.main)
	apply.DoClick = function() self:Apply() end
	self.applyButton = apply

	self:RefreshFooter()
end

function PANEL:StatusLine()
	local cfg = self.cfg or {}
	local parts = {tostring(cfg.name or "—")}

	if (self.dead) then
		parts[#parts + 1] = L("actorDead")
	elseif (self.active == false) then
		parts[#parts + 1] = L("actorStateOff")
	end

	if (self.dirty) then
		parts[#parts + 1] = L("actorUnsaved")
	end

	return table.concat(parts, "  ·  ")
end

function PANEL:RefreshFooter()
	if (!IsValid(self.applyButton)) then return end

	self.applyButton:SetActiveText((self.dirty and L("actorApplyDirty") or L("actorApply")):utf8upper())
	self.toggleButton:SetActiveText((self.active and L("actorSwitchOff") or L("actorSwitchOn")):utf8upper())
end

function PANEL:MarkDirty()
	self.dirty = true
	self.editRevision = (self.editRevision or 0) + 1

	self:Relint()
	self:RefreshFooter()
end

function PANEL:SetPayload(index, payload, bDirty)
	self.index = index
	self.cfg = table.Copy(payload.cfg or {})
	self.active = payload.active
	self.dead = payload.dead
	self.health = payload.health
	self.bFixedUse = payload.bFixedUse
	self.presets = payload.presets or {}
	self.dialogues = payload.dialogues or {""}
	self.dirty = bDirty == true
	self.applyRequest = nil
	self.reseedDraft = nil
	self.bStale = false
	self.identity = payload.identity
	self.configRevision = payload.configRevision

	self:ClearItemGizmo()
	self:ReleaseItemPreview()

	local cfg = self.cfg

	cfg.tags = cfg.tags or {}
	cfg.speeches = cfg.speeches or {}
	cfg.sounds = cfg.sounds or {}
	cfg.idleGestures = cfg.idleGestures or {}
	cfg.bodygroups = cfg.bodygroups or {}
	cfg.subMaterials = cfg.subMaterials or {}
	cfg.items = istable(cfg.items) and cfg.items or {}
	cfg.bones = cfg.bones or {}
	cfg.poses = cfg.poses or {}
	cfg.color = istable(cfg.color) and cfg.color or {255, 255, 255, 255}
	cfg.idleEvery = cfg.idleEvery or {8, 16}
	cfg.speechEvery = cfg.speechEvery or {25, 60}

	for _, item in ipairs(cfg.items) do
		for _, kind in ipairs(ITEM_TRANSFORMS) do
			local values = istable(item[kind]) and item[kind] or {}
			item[kind] = {tonumber(values[1]) or 0, tonumber(values[2]) or 0, tonumber(values[3]) or 0}
		end

		item.scale = tonumber(item.scale) or 1
	end

	self:UpdateItemPreview()
	self:Relint()
	self:RefreshFooter()
	self:Rebuild()
end

function PANEL:Entity()
	return Entity(self.index or 0)
end

function PANEL:OwnedItemPreview()
	local entity = self.itemPreviewEntity
	local preview = IsValid(entity) and entity.ixItemPreview

	return preview and preview.owner == self and preview or nil
end

function PANEL:ReleaseItemPreview()
	if (self:OwnedItemPreview()) then
		self.itemPreviewEntity.ixItemPreview = nil
	end

	self.itemPreviewEntity = nil
end

function PANEL:UpdateItemPreview()
	local entity = self.identity != nil and self:Entity()
	if (!IsValid(entity) or entity:GetNetVar("ixActorEditIdentity") != self.identity) then
		entity = nil
	end

	if (self.itemPreviewEntity == entity) then return false end

	self:ClearItemGizmo()
	self:ReleaseItemPreview()

	if (entity) then
		self.itemPreviewEntity = entity
		entity.ixItemPreview = {owner = self, items = self.cfg.items}
	end

	return true
end

function PANEL:Think()
	if (self.cfg and self:UpdateItemPreview()) then
		self:Rebuild()
	end
end

function PANEL:ClearItemGizmo()
	local preview = self:OwnedItemPreview()

	if (preview) then
		preview.draft = nil
	end

	if (ix.actor.ITEM_GIZMOS[self.gizmoMode]) then
		self.gizmoMode = nil
	end

	self.gizmoItem = nil
end

function PANEL:Probe()
	local entity = self:Entity()
	local dialogues = {}

	for _, defID in ipairs(self.dialogues) do dialogues[defID] = true end

	return {
		HasSequence = IsValid(entity) and function(name)
			local id = entity:LookupSequence(name)

			return id != nil and id > 0
		end or nil,
		HasDialogue = function(defID) return dialogues[defID] == true end
	}
end

function PANEL:Relint()
	self.issues = ix.actor.Lint(self.cfg, self:Probe())
end

function PANEL:PresetIDs()
	local ids = {}

	for id in pairs(self.presets) do
		ids[#ids + 1] = id
	end

	table.sort(ids)

	local out = {{value = "", label = "—"}}

	for _, id in ipairs(ids) do
		out[#out + 1] = {value = id, label = self.presets[id].title or id}
	end

	return out
end

function PANEL:BeginEditRequest()
	ix.actor.editorRequestID = (ix.actor.editorRequestID or 0) + 1
	self.applyRequest = ix.actor.editorRequestID
	self.submittedRevision = self.editRevision

	return self.applyRequest
end

function PANEL:Apply()
	if (self.bStale or self.applyRequest) then return end

	local requestID = self:BeginEditRequest()
	netstream.Start("ixActorApply", self.index, self.cfg, requestID, self.identity, self.configRevision)
end

function PANEL:OnApplyAck(index, payload, requestID)
	if (!self.applyRequest or requestID != self.applyRequest) then return end
	if (payload.identity != self.identity) then return end

	self.applyRequest = nil
	self.configRevision = payload.configRevision

	if (self.reseedDraft) then
		self:AcceptReseed(index, payload)
		return
	end

	if (self.submittedRevision != self.editRevision) then return end

	self:SetPayload(index, payload)
end

function PANEL:AcceptReseed(index, payload)
	if (self.submittedRevision == self.editRevision) then
		self:SetPayload(index, payload)
		return
	end

	local merged = table.Copy(payload)
	local bDirty = ReconcileReseed(merged.cfg, self.reseedDraft, self.cfg)

	self:SetPayload(index, merged, bDirty)
end

function PANEL:OnApplyRejected(requestID)
	if (!self.applyRequest or requestID != self.applyRequest) then return end

	self.applyRequest = nil
	self.reseedDraft = nil
	self.bStale = true

	ix.util.Notify(L("actorEditStale"))
end

function PANEL:ConfirmDiscard(onDiscard)
	local cfg = self.cfg
	local revision = self.editRevision

	ix.gratua.editor.Confirm(L("actorDiscardUnsaved"), function()
		if (!IsValid(self) or self.cfg != cfg or self.editRevision != revision) then return end

		onDiscard()
	end)
end

function PANEL:OpenPayload(index, payload)
	self:MakePopup()
	self:MoveToFront()

	if (self.applyRequest) then return end
	local revision = payload.configRevision
	if (self.configRevision and revision and revision < self.configRevision) then return end

	if (!self.dirty) then
		self:SetPayload(index, payload)
		return
	end

	if (self.bStale or revision != self.configRevision) then
		self:ConfirmDiscard(function()
			self:SetPayload(index, payload)
		end)
	end
end

function PANEL:SendReseed()
	if (self.applyRequest or self.bStale or (self.cfg.preset or "") == "") then return end

	local requestID = self:BeginEditRequest()
	self.reseedDraft = table.Copy(self.cfg)

	netstream.Start("ixActorAction", self.index, "reseed", nil, self.identity, self.configRevision, requestID)
end

function PANEL:RequestReseed()
	if (self.applyRequest or self.bStale) then return end

	if (self.dirty) then
		self:ConfirmDiscard(function() self:SendReseed() end)
		return
	end

	self:SendReseed()
end

function PANEL:Action(action, value)
	if (self.reseedDraft) then return end

	netstream.Start("ixActorAction", self.index, action, value)
end

function PANEL:Section(title, aur, section, bOpen, badge)
	local head = self.form:AddSection(title:utf8upper(), aur, bOpen, section, badge)

	head:SetIssueSource(function()
		return ix.actor.WorstIssue(self.issues, section)
	end)

	for _, issue in ipairs(self.issues) do
		if (issue.section != section) then continue end

		local prefix = issue.severity == ix.actor.SEVERITY_ERROR and L("actorSeverityError")
			or L("actorSeverityWarn")
		local text = prefix..": "..L(issue.phrase, issue.arg)

		self.form:AddNote(function() return text end)
	end

	return head
end

function PANEL:AddRange(label, range, opts)
	local form = self.form

	form:AddNumber(label.." ↓", range[1], {
		min = opts.min,
		max = opts.max,
		decimals = opts.decimals,
		onSet = function(v) range[1] = v or opts.min end
	})
	form:AddNumber(label.." ↑", range[2], {
		min = opts.min,
		max = opts.max,
		decimals = opts.decimals,
		onSet = function(v) range[2] = v or opts.min end
	})
end

function PANEL:AddSequenceField(label, current, onSet)
	local form = self.form

	form:AddField(label, current, {onSet = onSet})

	if (!ix.cinematic or !ix.cinematic.AnimBrowser) then return end

	form:AddButton("… "..label, "outline", nil, function()
		ix.cinematic.AnimBrowser(self.cfg.model, current, function(sequence)
			onSet(sequence)
			self:MarkDirty()
			self:Rebuild()
		end)
	end)
end

function PANEL:BuildIdentity()
	local form = self.form
	local cfg = self.cfg

	self:Section(L("actorIdentity"), "IDENTITY", "identity", true)
	form:AddField(L("actorName"), cfg.name, {onSet = function(v) cfg.name = v end})
	form:AddField(L("actorPrefix"), cfg.prefix, {onSet = function(v) cfg.prefix = v end})
	form:AddField(L("actorLabel"), cfg.label, {onSet = function(v) cfg.label = v end})
	form:AddField(L("actorTags"), table.concat(cfg.tags, ", "), {
		onSet = function(v)
			cfg.tags = string.Explode(",", v or "")

			for i, tag in ipairs(cfg.tags) do cfg.tags[i] = string.Trim(tag) end
		end
	})
	form:AddPicker(L("actorPreset"), cfg.preset, self:PresetIDs(), function(v)
		cfg.preset = v
	end)
	form:AddToggle(L("actorEnabled"), cfg.enabled != false, function(st) cfg.enabled = st end)
	form:AddToggle(L("actorNameplate"), cfg.bNameplate != false, function(st) cfg.bNameplate = st end)
end

function PANEL:BuildBodygroups(entity)
	local form = self.form
	local cfg = self.cfg
	local shown = 0

	local skins = entity:SkinCount() or 1

	if (skins > 1) then
		form:AddNumber(L("actorSkin"), cfg.skin or 0, {
			min = 0,
			max = skins - 1,
			onSet = function(v) cfg.skin = v or 0 end
		})

		shown = shown + 1
	end

	for index = 0, (entity:GetNumBodyGroups() or 1) - 1 do
		local count = entity:GetBodygroupCount(index) or 1
		if (count < 2) then continue end

		local key = tostring(index)
		local name = entity:GetBodygroupName(index)

		if (!name or name == "") then
			name = L("actorBodygroup").." "..index
		end

		form:AddNumber(name, tonumber(cfg.bodygroups[key]) or 0, {
			min = 0,
			max = count - 1,
			onSet = function(v) cfg.bodygroups[key] = math.floor(v or 0) end
		})

		shown = shown + 1
	end

	if (shown == 0) then
		form:AddNote(function() return L("actorNoAppearanceOptions") end)
	end
end

function PANEL:BuildAppearance()
	local form = self.form
	local cfg = self.cfg

	self:Section(L("actorAppearance"), "APPEARANCE", "appearance")
	form:AddField(L("actorModel"), cfg.model, {onSet = function(v) cfg.model = v end})

	if (ix.cinematic and ix.cinematic.ModelBrowser) then
		form:AddButton("… "..L("actorModel"), "outline", nil, function()
			ix.cinematic.ModelBrowser(cfg.model, function(path)
				if (!IsValid(self) or self.cfg != cfg or cfg.model == path) then return end

				cfg.model = path
				self:MarkDirty()
				self:Rebuild()
			end)
		end)
	end

	form:AddNumber(L("actorScale"), cfg.scale or 1, {
		min = 0.1,
		max = 10,
		decimals = 2,
		step = 0.05,
		onSet = function(v) cfg.scale = v or 1 end
	})

	local entity = self:Entity()

	if (IsValid(entity)) then
		self:BuildBodygroups(entity)
	else
		form:AddNote(function() return L("actorAppearanceOutOfRange") end)
	end

	self:BuildColor()

	self:Section(L("actorMaterials"), "MATERIALS", "materials", false)
	self:BuildMaterials(entity)
end

function PANEL:BuildItems()
	local form = self.form
	local items = self.cfg.items
	local entity = self.itemPreviewEntity
	local bones = IsValid(entity) and ix.actor.BoneEntries(entity) or {}

	self.itemTransforms = {}
	self:Section(L("actorItems"), "ITEMS", "items", false, #items)
	form:AddNote(function() return L("actorItemsNote") end)

	if (#items >= ix.actor.MAX_ITEMS) then
		form:AddNote(function() return L("actorItemsLimit", ix.actor.MAX_ITEMS) end)
	else
		form:AddButton("+ "..L("actorAddItem"), "outline", nil, function()
			if (#items >= ix.actor.MAX_ITEMS) then return end

			items[#items + 1] = {
				model = "",
				bone = self:DefaultItemBone(bones),
				pos = {0, 0, 0},
				ang = {0, 0, 0},
				scale = 1
			}
			self:MarkDirty()
			self:Rebuild()
		end)
	end

	for index, item in ipairs(items) do
		self:BuildItem(index, item, bones)
	end
end

function PANEL:DefaultItemBone(bones)
	local fallback = ix.actor.DEFAULT_ITEM_BONE
	local right, left

	for _, bone in ipairs(bones) do
		if (bone.name == fallback) then return fallback end
		local name = bone.name:lower():gsub("[^a-z]", "")
		if (name:find("rhand$") or name:find("righthand$") or name:find("handr$")) then
			right = right or bone.name
		elseif (name:find("lhand$") or name:find("lefthand$") or name:find("handl$")) then
			left = left or bone.name
		end
	end

	return right or left or fallback
end

function PANEL:BuildItem(index, item, bones)
	local form = self.form
	local title = L("actorItemEntry", index)
	local filename = (item.model or ""):match("[^/]+$")

	if (filename) then
		title = title.." · "..ix.gratua.TrimText(filename, ITEM_TITLE_MAX)
	end

	form:AddSection(title, "ITEM "..index, item.model == "", "item"..index)
	form:AddField(L("actorItemModel"), item.model, {onSet = function(path) item.model = path end})

	if (ix.cinematic and ix.cinematic.ModelBrowser) then
		form:AddButton("… "..L("actorItemModel"), "outline", nil, function()
			ix.cinematic.ModelBrowser(item.model, function(path)
				if (!IsValid(self) or !self.itemTransforms[item]) then return end

				item.model = path
				self:MarkDirty()
				self:Rebuild()
			end)
		end)
	end

	self:BuildItemBone(item, bones)
	self:BuildItemTransform(item)
	self:BuildItemGizmos(item)
	form:AddButton("− "..L("actorRemoveEntry"), "outline", ix.gratua.colors.redMid, function()
		table.remove(self.cfg.items, index)

		if (self.gizmoItem == item) then
			self:ClearItemGizmo()
		end

		self:MarkDirty()
		self:Rebuild()
	end)
end

function PANEL:BuildItemBone(item, bones)
	local form = self.form
	local field = form:AddField(L("actorItemBone"), item.bone, {onSet = function(name) item.bone = name end})

	if (#bones == 0) then return end

	form:AddButton(L("actorPickItemBone"), "outline", nil, function(button)
		local options = {}

		for _, bone in ipairs(bones) do
			local name = bone.name
			options[#options + 1] = {
				text = name,
				fn = function()
					if (!IsValid(field)) then return end

					item.bone = name
					field:GetEntry():SetText(name)
					self:MarkDirty()
				end
			}
		end

		local x, y = button:LocalToScreen(0, button:GetTall())
		ix.gratua.editor.Menu(x, y, options)
	end)
end

function PANEL:BuildItemTransform(item)
	local form = self.form
	local controls = {pos = {}, ang = {}}

	self.itemTransforms[item] = controls

	for _, kind in ipairs(ITEM_TRANSFORMS) do
		local limit = kind == "pos" and ix.actor.ITEM_OFFSET_MAX or ix.actor.ITEM_ANGLE_MAX
		local decimals = kind == "pos" and 2 or 1

		for axis, phrase in ipairs(ITEM_AXES[kind]) do
			controls[kind][axis] = form:AddNumber(L(phrase), item[kind][axis], {
				min = -limit,
				max = limit,
				decimals = decimals,
				onSet = function(value) item[kind][axis] = value or 0 end
			})
		end
	end

	controls.scale = form:AddNumber(L("actorScale"), item.scale, {
		min = ix.actor.ITEM_SCALE_MIN,
		max = ix.actor.ITEM_SCALE_MAX,
		decimals = 2,
		onSet = function(value) item.scale = value or 1 end
	})
end

function PANEL:RefreshItemTransform(item)
	local controls = self.itemTransforms and self.itemTransforms[item]
	if (!controls) then return end

	for _, kind in ipairs(ITEM_TRANSFORMS) do
		for axis, slider in ipairs(controls[kind]) do
			if (IsValid(slider)) then
				slider:SetValue(item[kind][axis], true)
			end
		end
	end

	if (IsValid(controls.scale)) then
		controls.scale:SetValue(item.scale, true)
	end
end

function PANEL:BuildItemGizmos(item)
	for _, mode in ipairs(ix.actor.ITEM_GIZMO_MODES) do
		local bOn = self.gizmoItem == item and self.gizmoMode == mode
		self.form:AddButton(
			(bOn and "■ " or "□ ")..L("actorGizmo"..mode):utf8upper(),
			bOn and "solid" or "outline",
			bOn and self.tone.main or nil,
			function()
				self:ClearItemGizmo()
				self.gizmoItem = !bOn and item or nil
				self.gizmoMode = !bOn and mode or nil
				self.gizmoBone = nil
				self:Rebuild()
			end
		)
	end
end

function PANEL:BuildColor()
	local form = self.form
	local cfg = self.cfg
	local CHANNELS = {L("actorColorR"), L("actorColorG"), L("actorColorB"), L("actorColorA")}

	for index = 1, 4 do
		form:AddNumber(CHANNELS[index], cfg.color[index] or 255, {
			min = 0,
			max = 255,
			onSet = function(v) cfg.color[index] = v or 255 end
		})
	end

	form:AddButton("− "..L("actorColorReset"), "outline", nil, function()
		cfg.color = {255, 255, 255, 255}
		self:MarkDirty()
		self:Rebuild()
	end)
end

function PANEL:BuildMaterials(entity)
	local form = self.form
	local cfg = self.cfg

	form:AddField(L("actorMaterial"), cfg.material, {onSet = function(v) cfg.material = v end})

	local materials = IsValid(entity) and entity:GetMaterials() or nil

	if (!materials or #materials < 2) then return end

	for index = 0, #materials - 1 do
		local key = tostring(index)

		form:AddField(index..". "..ix.gratua.TrimText(materials[index + 1] or "", 44),
			cfg.subMaterials[key] or "", {
				onSet = function(v) cfg.subMaterials[key] = (v != "" and v) or nil end
			})
	end

	form:AddNote(function() return L("actorSubMaterialNote") end)
end

function PANEL:BuildPoses()
	local form = self.form
	local cfg = self.cfg
	local entity = self:Entity()
	local count = IsValid(entity) and entity:GetNumPoseParameters() or 0

	self:Section(L("actorPoses"), "POSES", "poses", false, table.Count(cfg.poses))

	if (count == 0) then
		form:AddNote(function() return L("actorNoPoses") end)

		return
	end

	for index = 0, count - 1 do
		local name = entity:GetPoseParameterName(index)

		if (ix.actor.SanitiseSequence(name) == "") then continue end

		local minimum, maximum = entity:GetPoseParameterRange(index)

		minimum = minimum or -180
		maximum = maximum or 180

		form:AddNumber(name, tonumber(cfg.poses[name]) or 0, {
			min = minimum,
			max = maximum,
			decimals = (maximum - minimum) <= 10 and 3 or 2,
			step = math.max(0.001, (maximum - minimum) / 100),
			onSet = function(v) cfg.poses[name] = v end
		})
	end

	form:AddNote(function() return L("actorPoseNote") end)
	form:AddButton("− "..L("actorPoseReset"), "outline", ix.gratua.colors.redMid, function()
		cfg.poses = {}
		self:MarkDirty()
		self:Rebuild()
	end)
end

function PANEL:BuildBehaviour()
	local form = self.form
	local cfg = self.cfg

	self:Section(L("actorBehaviour"), "BEHAVIOUR", "behaviour")
	self:AddSequenceField(L("actorSequence"), cfg.sequence, function(v) cfg.sequence = v end)

	form:AddToggle(L("actorLookAt"), cfg.lookAtPlayers == true, function(st)
		cfg.lookAtPlayers = st
		self:Rebuild()
	end)

	if (cfg.lookAtPlayers) then
		self:BuildLook()
	end

	self:AddRange(L("actorIdleEvery"), cfg.idleEvery, {min = 1, max = 3600, decimals = 1})

	for index, sequence in ipairs(cfg.idleGestures) do
		self:AddSequenceField(L("actorIdleGesture").." "..index, sequence, function(v)
			cfg.idleGestures[index] = v
		end)
		form:AddButton("− "..L("actorRemoveEntry"), "outline", ix.gratua.colors.redMid, function()
			table.remove(cfg.idleGestures, index)
			self:MarkDirty()
			self:Rebuild()
		end)
		form:AddSpacer(Ss(4))
	end

	form:AddButton("+ "..L("actorIdleGesture"), "outline", nil, function()
		cfg.idleGestures[#cfg.idleGestures + 1] = ""
		self:MarkDirty()
		self:Rebuild()
	end)
end

function PANEL:BuildLook()
	local form = self.form
	local cfg = self.cfg

	form:AddNumber(L("actorLookRadius"), cfg.lookRadius or 400, {
		min = 64,
		max = 8192,
		onSet = function(v) cfg.lookRadius = v or 400 end
	})
	form:AddNumber(L("actorLookYaw"), cfg.lookYaw or 0, {
		min = -180,
		max = 180,
		decimals = 1,
		onSet = function(v) cfg.lookYaw = v or 0 end
	})
	form:AddNumber(L("actorLookPitch"), cfg.lookPitch or 0, {
		min = -90,
		max = 90,
		decimals = 1,
		onSet = function(v) cfg.lookPitch = v or 0 end
	})
	form:AddNumber(L("actorLookYawLimit"), cfg.lookYawLimit or 90, {
		min = 0,
		max = 180,
		onSet = function(v) cfg.lookYawLimit = v or 90 end
	})
	form:AddNumber(L("actorLookPitchLimit"), cfg.lookPitchLimit or 45, {
		min = 0,
		max = 90,
		onSet = function(v) cfg.lookPitchLimit = v or 45 end
	})
	form:AddNumber(L("actorLookSpine"), cfg.lookSpine or 0, {
		min = 0,
		max = 1,
		decimals = 2,
		step = 0.05,
		onSet = function(v) cfg.lookSpine = v or 0 end
	})
	form:AddNumber(L("actorLookAim"), cfg.lookAim or 0, {
		min = 0,
		max = 1,
		decimals = 2,
		step = 0.05,
		onSet = function(v) cfg.lookAim = v or 0 end
	})
	form:AddNumber(L("actorLookRate"), cfg.lookRate or 180, {
		min = 5,
		max = 720,
		onSet = function(v) cfg.lookRate = v or 180 end
	})
	form:AddNumber(L("actorLookDeadband"), cfg.lookDeadband or 2, {
		min = 0,
		max = 30,
		decimals = 1,
		onSet = function(v) cfg.lookDeadband = v or 2 end
	})
	form:AddNumber(L("actorLookInterval"), cfg.lookInterval or 0.25, {
		min = 0.05,
		max = 5,
		decimals = 2,
		step = 0.05,
		onSet = function(v) cfg.lookInterval = v or 0.25 end
	})
	form:AddToggle(L("actorLookEyes"), cfg.lookEyes != false, function(st) cfg.lookEyes = st end)
	form:AddNote(function() return L("actorLookNote") end)
end

function PANEL:SpeechTitle(entry, index)
	local text = string.Trim(tostring(entry.text or ""))

	if (text == "" and entry.phrase and entry.phrase != "") then
		text = "@"..entry.phrase
	end

	if (text == "" and entry.sound and entry.sound != "") then
		text = entry.sound
	end

	if (text == "") then return L("actorSpeechText").." "..index end

	return index..". "..ix.gratua.TrimText(text, 70)
end

function PANEL:BuildSpeech()
	local form = self.form
	local cfg = self.cfg

	self:Section(L("actorSpeech"), "SPEECH", "speech", false, #cfg.speeches)
	form:AddPicker(L("actorSpeechMode"), cfg.speechMode or "idle", SPEECH_MODE, function(v)
		cfg.speechMode = v
		self:Rebuild()
	end, true)

	if (cfg.speechMode == "idle") then
		self:AddRange(L("actorSpeechEvery"), cfg.speechEvery, {min = 1, max = 3600, decimals = 1})
		form:AddNumber(L("actorSpeechRange"), cfg.speechRange or 512, {
			min = 64,
			max = 8192,
			onSet = function(v) cfg.speechRange = v or 512 end
		})
		form:AddNumber(L("actorSpeechChance"), cfg.speechChance or 1, {
			min = 0,
			max = 1,
			decimals = 2,
			step = 0.05,
			onSet = function(v) cfg.speechChance = v or 1 end
		})
	end

	form:AddButton("+ "..L("actorAddSpeech"), "outline", nil, function()
		cfg.speeches[#cfg.speeches + 1] = {
			text = "",
			phrase = "",
			sound = "",
			gesture = "",
			bSubtitle = true,
			level = 75,
			pitch = 100,
			volume = 1
		}
		self:MarkDirty()
		self:Rebuild()
	end)

	for index, entry in ipairs(cfg.speeches) do
		form:AddSection(self:SpeechTitle(entry, index), "LINE "..index, false, "speech"..index)

		form:AddField(L("actorSpeechText"), entry.text, {
			multiline = true,
			onSet = function(v) entry.text = v end
		})
		form:AddField(L("actorSpeechPhrase"), entry.phrase, {onSet = function(v) entry.phrase = v end})
		form:AddField(L("actorSpeechSound"), entry.sound, {onSet = function(v) entry.sound = v end})

		if (ix.cinematic and ix.cinematic.SoundBrowser) then
			form:AddButton("… "..L("actorSpeechSound"), "outline", nil, function()
				ix.cinematic.SoundBrowser(entry.sound, function(path)
					entry.sound = path
					self:MarkDirty()
					self:Rebuild()
				end)
			end)
		end

		self:AddSequenceField(L("actorSpeechGesture"), entry.gesture, function(v) entry.gesture = v end)

		form:AddToggle(L("actorSpeechSubtitled"), entry.bSubtitle != false, function(st)
			entry.bSubtitle = st
			self:Rebuild()
		end)
		form:AddNumber(L("actorLevel"), entry.level or 75, {
			min = 0,
			max = 180,
			onSet = function(v) entry.level = v or 75 end
		})
		form:AddNumber(L("actorPitch"), entry.pitch or 100, {
			min = 1,
			max = 255,
			onSet = function(v) entry.pitch = v or 100 end
		})
		form:AddNumber(L("actorVolume"), entry.volume or 1, {
			min = 0,
			max = 1,
			decimals = 2,
			step = 0.05,
			onSet = function(v) entry.volume = v or 1 end
		})

		form:AddButton("▶ "..L("actorSpeechTest"), "outline", nil, function()
			self:Action("speak", index)
		end)
		form:AddButton("− "..L("actorRemoveEntry"), "outline", ix.gratua.colors.redMid, function()
			table.remove(cfg.speeches, index)
			self:MarkDirty()
			self:Rebuild()
		end)
	end
end

function PANEL:BuildSounds()
	local form = self.form
	local cfg = self.cfg

	self:Section(L("actorSounds"), "SOUNDS", "sounds", false, #cfg.sounds)

	form:AddButton("+ "..L("actorAddSound"), "outline", nil, function()
		cfg.sounds[#cfg.sounds + 1] = {
			path = "",
			every = {20, 60},
			pitch = {95, 105},
			level = 75,
			volume = 1,
			chance = 1
		}
		self:MarkDirty()
		self:Rebuild()
	end)

	for index, entry in ipairs(cfg.sounds) do
		entry.every = istable(entry.every) and entry.every or {20, 60}
		entry.pitch = istable(entry.pitch) and entry.pitch or {95, 105}

		local title = entry.path != "" and ix.gratua.TrimText(entry.path, 70)
			or L("actorSoundPath").." "..index

		form:AddSection(title, "SFX "..index, false, "sound"..index)

		form:AddField(L("actorSoundPath"), entry.path, {onSet = function(v) entry.path = v end})

		if (ix.cinematic and ix.cinematic.SoundBrowser) then
			form:AddButton("… "..L("actorSoundPath"), "outline", nil, function()
				ix.cinematic.SoundBrowser(entry.path, function(path)
					entry.path = path
					self:MarkDirty()
					self:Rebuild()
				end)
			end)
		end

		self:AddRange(L("actorInterval"), entry.every, {min = 0.5, max = 3600, decimals = 1})
		self:AddRange(L("actorPitch"), entry.pitch, {min = 1, max = 255, decimals = 0})

		form:AddNumber(L("actorLevel"), entry.level or 75, {
			min = 0,
			max = 180,
			onSet = function(v) entry.level = v or 75 end
		})
		form:AddNumber(L("actorVolume"), entry.volume or 1, {
			min = 0,
			max = 1,
			decimals = 2,
			step = 0.05,
			onSet = function(v) entry.volume = v or 1 end
		})
		form:AddNumber(L("actorChance"), entry.chance or 1, {
			min = 0,
			max = 1,
			decimals = 2,
			step = 0.05,
			onSet = function(v) entry.chance = v or 1 end
		})

		form:AddButton("− "..L("actorRemoveEntry"), "outline", ix.gratua.colors.redMid, function()
			table.remove(cfg.sounds, index)
			self:MarkDirty()
			self:Rebuild()
		end)
	end
end

function PANEL:BuildLife()
	local form = self.form
	local cfg = self.cfg

	self:Section(L("actorLife"), "LIFE", "life")
	form:AddToggle(L("actorMortal"), cfg.mortal == true, function(st)
		cfg.mortal = st
		self:Rebuild()
	end)

	if (!cfg.mortal) then
		form:AddNote(function() return L("actorImmortalNote") end)

		return
	end

	form:AddNumber(L("actorHealth"), cfg.health or 100, {
		min = 1,
		max = 1000000,
		onSet = function(v) cfg.health = v or 100 end
	})

	if (self.health and self.health != cfg.health) then
		form:AddNote(function() return L("actorCurrentHealth", self.health) end)
	end

	form:AddPicker(L("actorDeathMode"), cfg.deathMode or "ragdoll", DEATH, function(v)
		cfg.deathMode = v
		self:Rebuild()
	end, true)

	if (cfg.deathMode == "ragdoll") then
		form:AddNumber(L("actorRagdollLife"), cfg.ragdollLife or 60, {
			min = 0,
			max = 3600,
			onSet = function(v) cfg.ragdollLife = v or 0 end
		})
	elseif (cfg.deathMode == "anim") then
		self:AddSequenceField(L("actorDeathSequence"), cfg.deathSequence, function(v)
			cfg.deathSequence = v
		end)
	end

	form:AddToggle(L("actorRespawn"), cfg.respawn == true, function(st)
		cfg.respawn = st
		self:Rebuild()
	end)

	if (cfg.respawn) then
		form:AddNumber(L("actorRespawnDelay"), cfg.respawnDelay or 60, {
			min = 1,
			max = 86400,
			onSet = function(v) cfg.respawnDelay = v or 60 end
		})
	end

	if (self.dead) then
		form:AddButton(L("actorRevive"):utf8upper(), "outline", ix.gratua.colors.green, function()
			self:Action("revive")
		end)
	else
		form:AddButton(L("actorKill"):utf8upper(), "outline", ix.gratua.colors.redMid, function()
			self:Action("kill")
		end)
	end
end

function PANEL:BuildWorld()
	local form = self.form
	local cfg = self.cfg

	self:Section(L("actorWorld"), "WORLD", "world")
	form:AddPicker(L("actorCollision"), cfg.collision or "solid", COLLISION, function(v)
		cfg.collision = v
		self:Rebuild()
	end, true)

	if (cfg.collision != "none") then
		form:AddNumber(L("actorHullWide"), cfg.hullWide or 0, {
			min = 0,
			max = 512,
			onSet = function(v) cfg.hullWide = v or 0 end
		})
		form:AddNumber(L("actorHullTall"), cfg.hullTall or 0, {
			min = 0,
			max = 1024,
			onSet = function(v) cfg.hullTall = v or 0 end
		})
		form:AddNote(function() return L("actorHullNote") end)
	end

	form:AddButton(L("actorMoveHere"):utf8upper(), "outline", nil, function()
		self:Action("moveHere")
	end)
	form:AddButton(L("actorFaceMe"):utf8upper(), "outline", nil, function()
		self:Action("faceMe")
	end)

	self:Section(L("actorGizmo"), "GIZMO", "gizmo")
	form:AddNote(function() return L("actorGizmoNote") end)

	for _, mode in ipairs(ix.actor.GIZMO_MODES) do
		local bOn = self.gizmoMode == mode

		form:AddButton(
			(bOn and "■ " or "□ ")..L("actorGizmo"..mode):utf8upper(),
			bOn and "solid" or "outline",
			bOn and self.tone.main or nil,
			function()
				self:ClearItemGizmo()
				self.gizmoMode = !bOn and mode or nil

				if (!ix.actor.BONE_GIZMO[self.gizmoMode]) then
					self.gizmoBone = nil
				end

				self:Rebuild()
			end
		)
	end

	if (ix.actor.BONE_GIZMO[self.gizmoMode]) then
		self:BuildBoneControls()
	end
end

function PANEL:PushBone(name, bone)
	local angles = Angle(bone.a[1], bone.a[2], bone.a[3])
	local pos = Vector(bone.p[1], bone.p[2], bone.p[3])
	local entity = self:Entity()
	local index = IsValid(entity) and entity:LookupBone(name)

	if (index) then
		entity:ManipulateBoneAngles(index, angles)
		entity:ManipulateBonePosition(index, pos)
	end

	ix.actor.QueueBone(self.index, name, angles, pos)
end

function PANEL:BuildBoneControls()
	local form = self.form
	local cfg = self.cfg
	local name = self.gizmoBone

	if (!name) then
		form:AddNote(function() return L("actorBonePickNote") end)

		if (next(cfg.bones) != nil) then
			self:AddBoneReset()
		end

		return
	end

	local bones = ix.cinematic and ix.cinematic.bones
	local label = bones and bones.ShortName(name) or name

	cfg.bones[name] = cfg.bones[name] or {}

	local bone = cfg.bones[name]

	bone.a = bone.a or {0, 0, 0}
	bone.p = bone.p or {0, 0, 0}

	form:AddNote(function() return label end)

	local ANGLES = {L("actorBonePitch"), L("actorBoneYaw"), L("actorBoneRoll")}

	for axis = 1, 3 do
		form:AddNumber(ANGLES[axis], bone.a[axis] or 0, {
			min = -180,
			max = 180,
			decimals = 1,
			onSet = function(v)
				bone.a[axis] = v or 0

				self:PushBone(name, bone)
			end
		})
	end

	local OFFSETS = {L("actorBoneX"), L("actorBoneY"), L("actorBoneZ")}

	for axis = 1, 3 do
		form:AddNumber(OFFSETS[axis], bone.p[axis] or 0, {
			min = -256,
			max = 256,
			decimals = 2,
			step = 0.25,
			onSet = function(v)
				bone.p[axis] = v or 0

				self:PushBone(name, bone)
			end
		})
	end

	form:AddNote(function() return L("actorBoneNote") end)
	form:AddButton("− "..L("actorBoneClear"), "outline", ix.gratua.colors.redMid, function()
		cfg.bones[name] = nil

		ix.actor.CommitBone(self.index, name, nil, nil)

		self.gizmoBone = nil
		self:Rebuild()
	end)

	self:AddBoneReset()
end

function PANEL:AddBoneReset()
	self.form:AddButton("− "..L("actorBoneClearAll"), "outline", ix.gratua.colors.redMid, function()
		self.cfg.bones = {}
		self.gizmoBone = nil

		self:Action("clearBones")
		self:Rebuild()
	end)
end

function PANEL:OnRemove()
	self:ReleaseItemPreview()

	if (ix.actor.editor == self) then
		ix.actor.editor = nil
	end
end

function PANEL:BuildUse()
	local form = self.form
	local cfg = self.cfg

	self:Section(L("actorUse"), "USE", "use")
	if (!self.bFixedUse) then
		form:AddPicker(
			L("actorUseMode"),
			cfg.useMode or "none",
			USE_MODE,
			function(value)
				cfg.useMode = value
				self:Rebuild()
			end,
			true
		)
	end

	if (cfg.useMode == "dialogue") then
		form:AddPicker(L("actorDialogue"), cfg.dialogueID, self.dialogues, function(v)
			cfg.dialogueID = v
		end)
	elseif (cfg.useMode == "vendor") then
		form:AddButton(L("actorVendorEdit"):utf8upper(), "outline", nil, function()
			self:Action("vendor")
		end)
		form:AddNote(function() return L("actorVendorNote") end)
	end
end

function PANEL:BuildPresets()
	local form = self.form

	self:Section(L("actorPresetSection"), "PRESETS", "presets")
	form:AddNote(function() return L("actorPresetNote") end)

	if ((self.cfg.preset or "") != "") then
		form:AddButton(L("actorReapply"):utf8upper(), "outline", nil, function()
			self:RequestReseed()
		end)
		form:AddNote(function() return L("actorReapplyNote") end)
	end
	form:AddButton(L("actorSavePreset"):utf8upper(), "outline", nil, function()
		ix.gratua.editor.Prompt(L("actorSavePreset"), self.cfg.preset or "", function(id)
			netstream.Start("ixActorPresetSave", id, self.cfg)
		end)
	end)
end

function PANEL:Rebuild()
	if (!IsValid(self.form)) then return end

	self.form:Clear()

	self:BuildIdentity()
	self:BuildAppearance()
	self:BuildItems()
	self:BuildPoses()
	self:BuildBehaviour()
	self:BuildSpeech()
	self:BuildSounds()
	self:BuildLife()
	self:BuildWorld()
	self:BuildUse()
	self:BuildPresets()
end

vgui.Register("ixActorEditor", PANEL, "EditablePanel")

netstream.Hook("ixActorEditOpen", function(index, payload, bApplied, requestID)
	if (!isnumber(index) or !istable(payload)) then return end

	local editor = ix.actor.editor
	local bSameActor = IsValid(editor) and editor.index == index and editor.identity == payload.identity

	if (bApplied) then
		if (bSameActor) then
			editor:OnApplyAck(index, payload, requestID)
		end

		return
	end

	if (bSameActor) then
		editor:OpenPayload(index, payload)
		return
	end

	local function OpenEditor()
		if (ix.actor.editor != editor) then return end

		if (IsValid(editor)) then
			editor:Remove()
		end

		ix.actor.editor = vgui.Create("ixActorEditor")
		ix.actor.editor:SetPayload(index, payload)
	end

	if (IsValid(editor) and editor.dirty) then
		editor:ConfirmDiscard(OpenEditor)
		return
	end

	OpenEditor()
end)

netstream.Hook("ixActorApplyRejected", function(index, requestID)
	local editor = ix.actor.editor
	if (!IsValid(editor) or editor.index != index) then return end

	editor:OnApplyRejected(requestID)
end)

netstream.Hook("ixActorState", function(index, state)
	local editor = ix.actor.editor

	if (!IsValid(editor) or editor.index != index or !istable(state)) then return end

	editor.active = state.active
	editor.dead = state.dead
	editor.health = state.health

	editor:RefreshFooter()
end)

netstream.Hook("ixActorAppearance", function(index, delta)
	local editor = ix.actor.editor

	if (!IsValid(editor) or editor.index != index or !istable(delta)) then return end

	for key, value in pairs(delta) do
		editor.cfg[key] = value
	end

	editor:Relint()
	editor:Rebuild()
end)

netstream.Hook("ixActorPresets", function(presets)
	if (!IsValid(ix.actor.editor)) then return end

	ix.actor.editor.presets = presets or {}
	ix.actor.editor:Rebuild()
end)
