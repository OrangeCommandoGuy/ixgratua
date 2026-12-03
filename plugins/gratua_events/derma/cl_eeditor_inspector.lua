local gc = ix.gratua
local function UI() return ix.event.editorUI end

local function EmptyToNil(v)
	v = string.Trim(tostring(v or ""))

	return v != "" and v or nil
end

local NONE = "\1none"
local function Denil(v) return v != NONE and v or nil end

local function ToXYZ(p)
	if (!istable(p)) then return {x = 0, y = 0, z = 0} end

	return {
		x = tonumber(p.x or p[1]) or 0,
		y = tonumber(p.y or p[2]) or 0,
		z = tonumber(p.z or p[3]) or 0
	}
end

local function ToPYR(a)
	if (!istable(a)) then return {p = 0, y = 0, r = 0} end

	return {
		p = tonumber(a.p or a[1]) or 0,
		y = tonumber(a.y or a[2]) or 0,
		r = tonumber(a.r or a[3]) or 0
	}
end

local PANEL = {}

function PANEL:OnChanged()
	if (IsValid(self.editor)) then
		self.editor:RefreshScene()
		self.editor:MarkDirty()
	end
end

function PANEL:OnRebuild()
	if (self.mode == "entity" and self.entityID) then
		self:SetEntity(self.eventDef, self.entityID)
	elseif (self.mode == "node" and self.nodeID) then
		self:SetNode(self.def, self.nodeID)
	elseif (self.mode == "area") then
		self:SetArea(self.eventDef)
	else
		self:ShowDefinition()
	end
end

function PANEL:AddWidget(class)
	local p = self:GetCanvas():Add(class)
	p:Dock(TOP)
	p:DockMargin(gc.Scale(12), gc.Scale(5), gc.Scale(12), gc.Scale(7))

	return p
end

function PANEL:AddScrub(label, value, opts)
	local s = self:AddWidget("ixEventScrub")
	s:SetLabel(label)
	s:Setup(value, opts)

	return s
end

function PANEL:AddChips(label, current, values, onPick, accent)
	return self:AddWidget("ixEventChips"):Setup(label, current, values, onPick, accent)
end

function PANEL:AddCToggle(label, state, onSet, onText, offText)
	return self:AddWidget("ixEventToggle"):Setup(label, state, onSet, onText, offText)
end

function PANEL:AddField(label, value, opts)
	return self:AddWidget("ixEventField"):Setup(label, value, opts)
end

function PANEL:AddButton(text, style, accent, onClick)
	local b = self:AddWidget("ixEventBtn")
	b:SetButtonStyle(style or "outline")
	b:SetActiveText(text)

	if (accent) then
		b:SetAccent(accent)
	end

	b:SetTextSizeRef(14)
	b:SetTall(gc.Scale(38))
	b.DoClick = onClick

	return b
end

function PANEL:NodeIDList(includeNone)
	local out = {}

	if (includeNone) then
		out[#out + 1] = {value = NONE, label = L("eventNoneEnd")}
	end

	if (self.def and self.def.nodes) then
		for _, id in ipairs(UI().SortedKeys(self.def.nodes)) do
			if (ix.event.NodeKind(self.def.nodes[id]) != "onStop") then
				out[#out + 1] = {value = id, label = id}
			end
		end
	end

	return out
end

function PANEL:AddSignalPicker(label, current, onSet)
	local items, has = {{value = NONE, label = L("dlguNone")}}, false

	for _, sig in ipairs(self:GatherSignals()) do
		items[#items + 1] = {value = sig, label = "◇ "..sig}

		if (sig == current) then
			has = true
		end
	end

	if (current and current != "" and !has) then
		items[#items + 1] = {value = current, label = "◇ "..current}
	end

	return self:AddPicker(label, current, items, function(v) onSet(Denil(v)) end)
end

function PANEL:AddVarField(label, current, onSet)
	local ev = self.editor and self.editor.eventDef
	local declared = {}

	for _, v in ipairs((ev and istable(ev.variables) and ev.variables) or {}) do
		if (v.key and v.key != "") then
			declared[#declared + 1] = v.key
		end
	end

	if (#declared > 0) then
		local items, has = {{value = NONE, label = "—"}}, false

		for _, key in ipairs(declared) do
			items[#items + 1] = {value = key, label = key}

			if (key == current) then
				has = true
			end
		end

		if (current and current != "" and !has) then
			items[#items + 1] = {value = current, label = current}
		end

		self:AddPicker(label, current, items, function(v) onSet(Denil(v)) end)
		self:AddField(L("eventSManual", label), current, {onSet = function(v) onSet(EmptyToNil(v)) end})
	else
		self:AddField(label, current, {onSet = function(v) onSet(EmptyToNil(v)) end})
	end
end

function PANEL:ShowEmpty()
	self.mode = "empty"
	self.nodeID, self.entityID = nil, nil
	self:Clear()

	local e = self:AddWidget("EditablePanel")
	e:SetTall(gc.Scale(150))
	e.Paint = function(_, w, h)
		local cx = w * 0.5
		local ds = gc.Scale(40)
		draw.NoTexture()
		surface.SetDrawColor(gc.colors.redLine)
		for i = 0, 3 do
			local a = math.rad(45 + i * 90)
			local b = math.rad(45 + (i + 1) * 90)
			gc.DrawBevel(
				cx + math.cos(a) * ds * 0.7,
				gc.Scale(34) + math.sin(a) * ds * 0.7,
				cx + math.cos(b) * ds * 0.7,
				gc.Scale(34) + math.sin(b) * ds * 0.7,
				math.max(1, gc.Scale(2)),
				cx,
				gc.Scale(34),
				gc.colors.redLine
			)
		end

		gc.DrawText(
			"◇",
			gc.GetFont("disp", 20),
			cx,
			gc.Scale(34),
			gc.colors.redDim,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)

		gc.DrawText(
			L("eventNothingSelected"),
			gc.GetFont("disp", 20),
			cx,
			gc.Scale(84),
			gc.colors.txDim,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)

		gc.DrawText(
			L("eventPlaceEAddAnObject"),
			gc.GetFont("cond", 13),
			cx,
			gc.Scale(112),
			gc.colors.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)

		gc.DrawText(
			L("eventZoneTDrawAZone"),
			gc.GetFont("cond", 13),
			cx,
			gc.Scale(130),
			gc.colors.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end
end

function PANEL:ShowDefinition()
	self.mode = "def"
	self.nodeID, self.entityID = nil, nil
	self:Clear()

	local ev = self.eventDef
	if (!ev) then
		self:AddNote(function() return L("eventSelectOrCreateAnEvent") end)

		return
	end

	self:AddSection(L("gcLogColText"), ev.id or ""):SetAuthoredAurebesh(true)
	self:AddField(L("dlgfContactName"), ev.name, {
		onSet = function(v)
			ev.name = tostring(v or "")

			if (IsValid(self.editor)) then
				self.editor:RefreshScene()
			end
		end
	})
	self:AddField(L("eventMapEmptyAny"), ev.map, {
		onSet = function(v) ev.map = string.Trim(tostring(v or "")) end
	})
	self:AddCToggle(
		L("eventOnDisable"),
		ev.suspend,
		function(st) ev.suspend = st or nil end,
		L("eventPause"),
		L("gcDelete")
	)

	self:AddSection(L("eventLifecycle"), "LIFECYCLE")
	self:AddCToggle(L("eventOnce"), ev.oneShot, function(st) ev.oneShot = st or nil end, L("gcYes"), L("gcNo"))
	self:AddScrub(L("eventAutoResetS0Off"), tonumber(ev.autoReset) or 0, {
		min = 0,
		decimals = 0,
		unbounded = true,
		onSet = function(v) ev.autoReset = (v and v > 0) and v or nil end
	})
	self:AddScrub(L("eventCooldownS0Off"), tonumber(ev.cooldown) or 0, {
		min = 0,
		decimals = 0,
		unbounded = true,
		onSet = function(v) ev.cooldown = (v and v > 0) and v or nil end
	})

	self:AddSection(L("eventFadeOnSpawn"), "SPAWN COVER · LOS")
	ev.losFade = istable(ev.losFade) and ev.losFade or {}
	local lf = ev.losFade
	self:AddCToggle(L("eventEnabled"), lf.enabled, function(st) lf.enabled = st or nil end)
	self:AddField(L("eventColourRGB"), lf.color, {
		placeholder = "0 0 0",
		onSet = function(v) lf.color = EmptyToNil(v) end
	})
	self:AddScrub(L("eventOpacity0255"), tonumber(lf.alpha) or 255, {
		min = 0,
		max = 255,
		decimals = 0,
		onSet = function(v) lf.alpha = v != 255 and v or nil end
	})
	self:AddScrub(L("eventFadeSBeforeSpawn"), tonumber(lf.fadeIn) or 0.75, {
		min = 0.05,
		max = 10,
		decimals = 2,
		step = 0.05,
		onSet = function(v) lf.fadeIn = v != 0.75 and v or nil end
	})
	self:AddScrub(L("eventHoldS"), tonumber(lf.fadeOut) or 1, {
		min = 0.05,
		max = 10,
		decimals = 2,
		step = 0.05,
		onSet = function(v) lf.fadeOut = v != 1 and v or nil end
	})
	self:AddScrub(L("eventRange"), tonumber(lf.range) or 2500, {
		min = 128,
		max = 16384,
		decimals = 0,
		onSet = function(v) lf.range = v != 2500 and v or nil end
	})
	self:AddScrub(L("eventViewCone0Wide0"), tonumber(lf.cone) or 0.4, {
		min = 0,
		max = 0.95,
		decimals = 2,
		step = 0.05,
		onSet = function(v) lf.cone = v != 0.4 and v or nil end
	})

	self:AddSection(L("eventVariables"), "VARIABLES · SETVAR / BRANCH")
	ev.variables = istable(ev.variables) and ev.variables or {}

	if (#ev.variables == 0) then
		self:AddNote(function() return L("eventNoVariables") end)
	end

	for i, v in ipairs(ev.variables) do
		self:AddField(L("eventSKey", i), v.key, {onSet = function(s) v.key = EmptyToNil(s) end})
		self:AddChips(
			L("dlgfNodeType"),
			v.type or "number",
			{"number", "bool", "string"},
			function(t) v.type = t end
		)
		self:AddField(L("eventDefault"), v.default != nil and tostring(v.default) or "", {
			onSet = function(s) v.default = EmptyToNil(s) end
		})

		self:AddButton(L("eventRemoveVariable"), "outline", gc.colors.red, function()
			table.remove(ev.variables, i)

			if (IsValid(self.editor)) then
				self.editor:MarkDirty(true)
			end

			self:ShowDefinition()
		end)
	end

	self:AddButton(L("eventVariable"), "outline", gc.colors.green, function()
		ev.variables[#ev.variables + 1] = {key = "var_"..(#ev.variables + 1), type = "number", default = 0}

		if (IsValid(self.editor)) then
			self.editor:MarkDirty(true)
		end

		self:ShowDefinition()
	end)

	self:AddSection(L("eventScene"), "SCENE")
	self:AddNote(function()
		local n = (ev.placedEntities and #ev.placedEntities) or 0

		return L("eventEntitiesSZonesS", n, #ix.event.NormalizeZones(ev))
	end)
	self:AddButton(L("eventPlaceProp"), "outline", gc.colors.txDim, function()
		self.editor:BeginPlace("prop", "prop_physics")
	end)
	self:AddButton(L("eventDrawZone"), "outline", UI().hot, function() self.editor:SetTool("area") end)

	self:AddSection(L("eventRoles"), "ROLES · CASTING")
	ev.roles = ev.roles or {}

	if (#ev.roles == 0) then
		self:AddNote(function() return L("eventNoRoles") end)
	end

	for i, role in ipairs(ev.roles) do
		role.id = role.id or ("role_"..i)
		self:AddField(L("eventSRoleName", i), role.name, {onSet = function(v) role.name = EmptyToNil(v) end})
		self:AddCToggle(
			L("eventRequired"),
			role.required,
			function(st) role.required = st or nil end,
			L("gcYes"),
			L("gcNo")
		)
		local items = {{value = NONE, label = "—"}}

		for _, e in ipairs(ev.placedEntities or {}) do
			items[#items + 1] = {value = e.id, label = (e.name or e.id).." · "..(e.class or e.kind or "")}
		end

		self:AddPicker(L("eventEntity"), role.ref, items, function(v) role.ref = Denil(v) end)
		self:AddChips(L("eventFill"), role.fill or "spawn", {
			{value = "spawn", label = L("eventSpawn")},
			{value = "nearest", label = L("eventNearestInWorld")}
		}, function(v)
			role.fill = v != "spawn" and v or nil
			self:ShowDefinition()
		end)

		if (role.fill == "nearest") then
			self:AddScrub(L("eventSearchRadius"), tonumber(role.radius) or 1024, {
				min = 64,
				max = 8192,
				decimals = 0,
				onSet = function(v) role.radius = v end
			})
		end

		self:AddButton(L("eventRemoveRole"), "outline", gc.colors.red, function()
			table.remove(ev.roles, i)

			if (IsValid(self.editor)) then
				self.editor:MarkDirty(true)
			end

			self:ShowDefinition()
		end)
	end

	self:AddButton(L("eventRole"), "outline", gc.colors.green, function()
		local taken = {}

		for _, r in ipairs(ev.roles) do
			taken[r.id] = true
		end

		local id = "role_"..(#ev.roles + 1)

		while (taken[id]) do
			id = "role_"..math.random(1000, 9999)
		end

		ev.roles[#ev.roles + 1] = {id = id, name = L("eventRoleS", (#ev.roles + 1))}

		if (IsValid(self.editor)) then
			self.editor:MarkDirty(true)
		end

		self:ShowDefinition()
	end)
end

local BROWSERS = {
	sound = {fn = "SoundBrowser", label = "eventBrowseSounds"},
	particle = {fn = "ParticleBrowser", label = "eventBrowseParticles"},
	composition = {fn = "CompositionBrowser", label = "eventBrowseCompositions"}
}

function PANEL:AddBrowseField(node, key, browser)
	self:AddField(key, node[key], {onSet = function(v) node[key] = EmptyToNil(v) end})

	local open = ix.cinematic and ix.cinematic[browser.fn]
	if (!open) then return end

	self:AddButton(L(browser.label), "outline", gc.colors.cyan, function()
		open(node[key], function(path)
			node[key] = path
			self:SetNode(self.def, self.nodeID)
		end)
	end)
end

function PANEL:AddActorField(node, key)
	local ev = self.eventDef
	local items = {{value = NONE, label = L("eventPointInWorld")}}

	for _, e in ipairs((ev and ev.placedEntities) or {}) do
		items[#items + 1] = {value = e.id, label = (e.name or e.id).." · "..(e.class or e.kind or "")}
	end

	for _, r in ipairs((ev and ev.roles) or {}) do
		items[#items + 1] = {value = r.id, label = L("eventRoleS2", (r.name or r.id))}
	end

	self:AddPicker(key, node[key], items, function(v)
		node[key] = Denil(v)
		self:SetNode(self.def, self.nodeID)
	end)
end

function PANEL:AddVectorField(node, key)
	self:AddButton(L("eventPointFromWorld"), "outline", gc.colors.cyan, function()
		if (!IsValid(self.editor)) then return end

		self.editor:StartPosPick(function(p)
			node[key] = {x = math.Round(p.x), y = math.Round(p.y), z = math.Round(p.z)}
			self:SetNode(self.def, self.nodeID)
		end)
	end)
	self:AddNote(function()
		local p = node[key]

		return istable(p) and (L("eventPointSSS", math.floor(p.x or 0), math.floor(p.y or 0), math.floor(p.z or 0)))
			or L("eventPointNotSet")
	end)
end

function PANEL:BuildArgField(node, arg)
	local key = arg.key
	local val = node[key]
	local browser = BROWSERS[arg.type]

	if (arg.type == "event") then
		local editor = self.editor
		local events = editor.events or {}
		local map = game.GetMap()
		local items = {{value = NONE, label = L("eventNotSet")}}

		for _, id in ipairs(UI().SortedKeys(events)) do
			if (id == editor.currentID) then continue end
			local target = events[id]
			if (target.map and target.map != "" and target.map != map) then continue end

			local label = id
			if (isstring(target.name) and target.name != "" and target.name != id) then
				label = target.name.." ["..id.."]"
			end

			items[#items + 1] = {value = id, label = label}
		end

		self:AddPicker(L(arg.label), val or NONE, items, function(v) node[key] = Denil(v) end)
	elseif (arg.type == "escortTag") then
		local items = {{value = NONE, label = L("eventNotSet")}}
		local tags = self.editor.escortTags or {}
		local found = false
		for _, tag in ipairs(tags) do
			items[#items + 1] = {value = tag, label = tag}
			found = found or tag == val
		end

		if (!found and ix.event.IsEscortTag(val)) then
			items[#items + 1] = {value = val, label = L("eventEscortUnavailable", val)}
		end

		self:AddPicker(L(arg.label), ix.event.IsEscortTag(val) and val or NONE, items, function(v)
			node[key] = Denil(v)
		end)
		if (#tags == 0) then self:AddNote(function() return L("eventEscortNoRoutes") end) end
	elseif (arg.type == "choice") then
		local items = {}
		for _, choice in ipairs(arg.choices) do
			items[#items + 1] = {value = choice.value, label = L(choice.label)}
		end

		local current = val == nil and arg.default or val
		if (!UI().ChoiceLabel(arg, current)) then
			current = L("eventControlInvalid")
		end

		self:AddPicker(L(arg.label), current, items, function(v) node[key] = v end)
	elseif (arg.type == "number") then
		self:AddScrub(key, tonumber(val), {
			min = arg.min or 0,
			max = arg.max or 1000,
			decimals = arg.decimals or 0,
			unbounded = arg.max == nil,
			allowEmpty = true,
			onSet = function(v) node[key] = v end
		})
	elseif (arg.type == "bool") then
		self:AddCToggle(key, val and true or false, function(st) node[key] = st or nil end)
	elseif (arg.type == "signal") then
		self:AddSignalPicker(key, val, function(v) node[key] = v end)
	elseif (arg.type == "actor") then
		self:AddActorField(node, key)
	elseif (arg.type == "vector") then
		local hidden = arg.hideIf and node[arg.hideIf] != nil and node[arg.hideIf] != ""
		if (!hidden) then
			self:AddVectorField(node, key)
		end
	elseif (browser) then
		self:AddBrowseField(node, key, browser)
	elseif (key == "var") then
		self:AddVarField(key, val, function(v) node[key] = v end)
	elseif (key == "targetName" and self.editor and istable(self.editor.doorTargets)
		and #self.editor.doorTargets > 0) then
		local items = {{value = NONE, label = "—"}}

		for _, name in ipairs(self.editor.doorTargets) do
			items[#items + 1] = {value = name, label = name}
		end

		self:AddPicker(key, val, items, function(v) node[key] = Denil(v) end)
		self:AddField(L("eventSManual", key), val, {onSet = function(v) node[key] = EmptyToNil(v) end})
	else
		self:AddField(key, val, {onSet = function(v) node[key] = EmptyToNil(v) end})
	end
end

function PANEL:SetNode(def, id)
	self.mode = "node"
	self.def = def
	self.nodeID = id
	self.entityID = nil
	self:Clear()

	local node = id and def and def.nodes and def.nodes[id]
	if (!node) then
		self:ShowDefinition()

		return
	end

	local kind = node.kind or node.type
	self:AddWidget("ixEventKindBar"):Setup(
		UI().NodeColor(kind),
		nil,
		UI().NodeLabelEN(kind),
		UI().KindTitle(kind),
		id
	)
	self:AddSection(L("gcFieldDesc"), "NODE")
	self:AddField(L("eventDescription"), node.desc, {
		multiline = true,
		onSet = function(v) node.desc = EmptyToNil(v) end
	})

	local schema = ix.event.clientNodeSchema and ix.event.clientNodeSchema[kind]
	if (schema and istable(schema.arguments) and #schema.arguments > 0) then
		self:AddSection(L("eventParameters"), "TYPE FIELDS")

		for _, arg in ipairs(schema.arguments) do
			self:BuildArgField(node, arg)
		end
	end

	local canAddRefs = (kind == "spawnEntities" or kind == "despawn" or kind == "wave" or kind == "waitForCleared")
	if (canAddRefs or (istable(node.refs) and #node.refs > 0)) then
		self:AddSection(
			L("eventEntities"),
			canAddRefs and L("eventSpawnTargetsRmbToRemove") or "REFERENCES · CLICK TO LOCATE"
		)
		node.refs = node.refs or {}

		if (#node.refs == 0) then
			self:AddNote(function() return L("eventEmptyAddEntitiesBelow") end)
		end

		for _, rid in ipairs(node.refs) do
			local ent = self.editor and self.editor:FindEntity(rid)
			local rp = self:AddWidget("ixEventRefpick")
			rp:Setup(
				UI().NodeColor(kind),
				(ent and ent.num and tostring(ent.num)) or "?",
				rid,
				ent and ent.class,
				L("eventInWorld"),
				function() self.editor:SelectEntity(rid) end,
				!ent
			)
			rp.onRemove = function() self:RemoveNodeRef(node, rid) end
		end

		if (canAddRefs) then
			self:AddButton(L("eventAddEntity"), "outline", gc.colors.green, function()
				self:AddNodeRefMenu(node)
			end)
		end
	end

	if (UI().IsBranching(kind)) then
		self:AddSection(L("eventConditions"), "ALL MUST PASS · AND")
		node.conditions = node.conditions or {}

		if (#node.conditions == 0) then
			node.conditions[1] = {type = "areaCount", op = ">", value = 0}
		end

		for i, cond in ipairs(node.conditions) do
			self:AddChips(L("eventSType", i), cond.type, {
				{value = "areaCount", label = L("eventPlayersInZone")},
				{value = "playerCount", label = L("eventPlayersOnServer")},
				{value = "spawnedAlive", label = L("eventAliveFromSpawn")},
				{value = "var", label = L("eventVariable2")},
				{value = "flag", label = L("eventFlag")},
				{value = "randomChance", label = L("eventChance")}
			}, function(v)
				cond.type = v
				self:SetNode(self.def, self.nodeID)
			end)

			if (cond.type == "var") then
				self:AddVarField(L("eventVariable2"), cond.var, function(v) cond.var = v end)
			elseif (cond.type == "flag") then
				self:AddField(L("eventFlag"), cond.flag, {onSet = function(v) cond.flag = EmptyToNil(v) end})
			elseif (cond.type == "spawnedAlive") then
				self:AddField(L("eventFilterIdKindEmptyAll"), cond.selection, {
					onSet = function(v) cond.selection = EmptyToNil(v) end
				})
			end

			if (cond.type != "flag") then
				self:AddChips(
					L("eventOperator"),
					cond.op or ">",
					{">", ">=", "<", "<=", "==", "~="},
					function(v) cond.op = v end
				)
				self:AddField(L("eventValue"), cond.value, {onSet = function(v) cond.value = EmptyToNil(v) end})
			end

			if (#node.conditions > 1) then
				self:AddButton(L("eventRemoveConditionS", i), "outline", gc.colors.red, function()
					table.remove(node.conditions, i)
					self:SetNode(self.def, self.nodeID)
				end)
			end
		end

		self:AddButton(L("eventConditionAnd"), "outline", gc.colors.green, function()
			node.conditions[#node.conditions + 1] = {type = "var", op = "==", value = ""}
			self:SetNode(self.def, self.nodeID)
		end)

		self:AddSection(L("dlggFlow"), "BRANCH")
		node.branch = node.branch or {}
		self:AddPicker(L("eventYes"), node.branch.t, self:NodeIDList(true), function(v) node.branch.t = Denil(v) end)
		self:AddPicker(L("eventNo"), node.branch.f, self:NodeIDList(true), function(v) node.branch.f = Denil(v) end)
	elseif (!UI().IsTerminal(kind)) then
		self:AddSection(L("dlggFlow"), "FLOW")
		self:AddPicker(L("eventNext"), node.next, self:NodeIDList(true), function(v) node.next = Denil(v) end)
	end
end

local function KVText(p, skip)
	local keys = {}

	for k in pairs(p) do
		if (isstring(k) and k != skip) then
			keys[#keys + 1] = k
		end
	end

	table.sort(keys)
	local lines = {}

	for _, k in ipairs(keys) do
		lines[#lines + 1] = k.."="..tostring(p[k])
	end

	return table.concat(lines, "\n")
end

local function ParseKV(p, text, skip)
	local keep = skip and p[skip]

	for k in pairs(p) do
		if (isstring(k)) then
			p[k] = nil
		end
	end

	if (skip and keep != nil) then
		p[skip] = keep
	end

	for line in string.gmatch(tostring(text or ""), "[^\r\n]+") do
		local k, v = string.match(line, "^%s*([%w_%$%.]+)%s*=%s*(.-)%s*$")
		if (k and k != skip and v and v != "") then
			p[k] = v
		end
	end
end

local ENTITY_PARAMS = {
	nextbot = function(self, p, def)
		self:AddField(L("dlgfContactName"), p.name, {onSet = function(v) p.name = EmptyToNil(v) end})

		local units = {}
		local map = IsValid(self.editor) and self.editor.nbModels
		local entry = map and def and map[def.class]
		if (entry and istable(entry.units)) then
			for uname in pairs(entry.units) do
				units[#units + 1] = uname
			end

			table.sort(units)
		end

		if (#units == 0) then
			units = {"medic", "trooper", "heavy", "recon"}
		end

		self:AddChips(L("eventUnitClass"), p.unitClass, units, function(v) p.unitClass = v end, gc.colors.green)

		local factions = (IsValid(self.editor) and self.editor.factions) or {}
		self:AddChips(
			L("eventFaction"),
			p.faction,
			#factions > 0 and factions or {"friendly", "hostile", "neutral"},
			function(v) p.faction = v end,
			gc.colors.green
		)
		self:AddScrub(L("eventHealth"), tonumber(p.health), {
			min = 1,
			max = 5000,
			onSet = function(v) p.health = v end
		})

		p.post = p.post or "hold"
		self:AddChips(
			L("eventBehaviour"),
			p.post,
			{"hold", "defend", "patrol", "free"},
			function(v)
				p.post = v
				self:SetEntity(self.eventDef, self.entityID)
			end,
			gc.colors.green
		)

		if (p.post == "defend") then
			self:AddScrub(L("eventDefenceRadius"), tonumber(p.postRadius) or 400, {
				min = 64,
				max = 4096,
				decimals = 0,
				onSet = function(v) p.postRadius = v end
			})
		end
	end,
	prop = function(self, p)
		self:AddField(L("dlgfContactModel"), p.model, {
			onSet = function(v)
				p.model = EmptyToNil(v)
				self:PreviewResync()
			end
		})
		self:AddModelBrowse(p.model, function(path)
			p.model = path
			self:PreviewResync()
			self:RebuildEntity()
		end)
		self:AddScrub(L("eventSkin"), tonumber(p.skin), {
			min = 0,
			max = 64,
			onSet = function(v) p.skin = v end
		})
		self:AddCToggle(L("eventFrozen"), p.frozen, function(st) p.frozen = st or nil end, "YES", "NO")
	end,
	maplogic = function(self, p)
		self:AddField("targetname", p.targetname, {onSet = function(v) p.targetname = EmptyToNil(v) end})
		self:AddField(L("eventKeyvaluesKVPerLine"), KVText(p, "targetname"), {
			multiline = true,
			onSet = function(v) ParseKV(p, v, "targetname") end
		})
	end,
	sent = function(self, p)
		self:AddField(L("eventKeyvaluesKVPerLine"), KVText(p), {
			multiline = true,
			onSet = function(v) ParseKV(p, v) end
		})
	end,
	npc = function(self, p)
		self:AddField(L("dlgfContactModel"), p.model, {
			onSet = function(v)
				p.model = EmptyToNil(v)
				self:PreviewResync()
			end
		})
		self:AddModelBrowse(p.model, function(path)
			p.model = path
			self:PreviewResync()
			self:RebuildEntity()
		end)
		self:AddField(L("eventWeapon"), p.weapon, {onSet = function(v) p.weapon = EmptyToNil(v) end})
		self:AddScrub(L("eventHealth"), tonumber(p.health), {
			min = 1,
			max = 5000,
			onSet = function(v) p.health = v end
		})
	end,
	marker = function(self, p)
		p.slotType = p.slotType or "guard"
		self:AddChips(
			L("eventSlot"),
			p.slotType,
			{"sit", "lean", "work", "guard"},
			function(v) p.slotType = v end,
			UI().hot
		)
		self:AddNote(function() return L("eventNpcsWillTakeThisPost") end)
	end
}

function PANEL:PreviewResync()
	if (IsValid(self.editor)) then
		self.editor:MarkDirty()

		if (IsValid(self.editor.viewport)) then
			self.editor.viewport:SyncPreviews()
		end
	end
end

function PANEL:RebuildEntity()
	if (self.entityID) then
		self:SetEntity(self.eventDef, self.entityID)
	end
end

function PANEL:AddModelBrowse(current, onPick)
	if (!(ix.cinematic and ix.cinematic.ModelBrowser)) then return end
	self:AddButton(L("eventBrowseModels"), "outline", gc.colors.cyan, function()
		ix.cinematic.ModelBrowser(current, onPick)
	end)
end

function PANEL:SetEntity(eventDef, id)
	self.mode = "entity"
	self.eventDef = eventDef
	self.entityID = id
	self.nodeID = nil
	self:Clear()

	local def
	for _, e in ipairs((eventDef and eventDef.placedEntities) or {}) do
		if (e.id == id) then
			def = e
			break
		end
	end

	if (!def) then
		self:ShowDefinition()

		return
	end

	local kindLabel = (UI().entKindLabel[def.kind] and L(UI().entKindLabel[def.kind]) or string.upper(def.kind or "?"))
	local accent = UI().EntKindColor(def.kind)
	self:AddWidget("ixEventKindBar"):Setup(
		accent,
		def.num and tostring(def.num),
		kindLabel,
		def.name or def.id,
		def.class or ""
	)

	local function SetClass(v)
		def.class = string.Trim(tostring(v or ""))
		self:PreviewResync()

		if (IsValid(self.editor)) then
			self.editor:RefreshScene()
		end

		self:SetEntity(self.eventDef, self.entityID)
	end

	if (def.kind == "nextbot" and IsValid(self.editor) and istable(self.editor.nextbotClasses)
		and #self.editor.nextbotClasses > 0) then
		local items = {}

		for _, c in ipairs(self.editor.nextbotClasses) do
			items[#items + 1] = {value = c, label = c}
		end

		self:AddPicker(L("gcClass"), def.class, items, SetClass)
	else
		self:AddField(L("gcClass"), def.class, {onSet = SetClass})
	end

	self:AddCToggle(
		L("eventHideInEditor"),
		def.hidden,
		function(st)
			def.hidden = st or nil

			if (IsValid(self.editor)) then
				self.editor:RefreshScene()

				if (IsValid(self.editor.viewport)) then
					self.editor.viewport:SyncPreviews()
				end
			end
		end,
		L("eventHidden"),
		L("eventVisible")
	)

	self:AddCToggle(
		L("eventExcludeFromLos"),
		def.losHidden,
		function(st) def.losHidden = st or nil end,
		L("gcYes"),
		L("gcNo")
	)

	def.spawnChance = tonumber(def.spawnChance) or 0
	self:AddScrub(L("eventSpawnChance0Always"), def.spawnChance, {
		min = 0,
		max = 100,
		decimals = 0,
		onSet = function(v) def.spawnChance = (v and v > 0) and v or nil end
	})

	self:AddSection(L("eventTransform"), "WORLD TRANSFORM")
	def.pos = ToXYZ(def.pos)
	def.ang = ToPYR(def.ang)
	def.scale = tonumber(def.scale) or 1

	local onXf = function()
		if (IsValid(self.editor)) then
			self.editor:MarkDirty()
		end
	end

	self:AddWidget("ixEventXform"):SetCells(
		{
			{
				label = "X",
				color = gc.colors.red,
				value = def.pos.x,
				onSet = function(v) def.pos.x = v end
			},
			{
				label = "Y",
				color = gc.colors.green,
				value = def.pos.y,
				onSet = function(v) def.pos.y = v end
			},
			{
				label = "Z",
				color = gc.colors.cyan,
				value = def.pos.z,
				onSet = function(v) def.pos.z = v end
			}
		},
		onXf
	)
	self:AddScrub(L("eventRotationYaw"), def.ang.y, {
		min = -180,
		max = 180,
		decimals = 0,
		onSet = function(v) def.ang.y = v end
	})
	self:AddScrub(L("codexImageScale"), def.scale, {
		min = 0.1,
		max = 20,
		decimals = 2,
		step = 0.1,
		onSet = function(v)
			def.scale = v
			self:PreviewResync()
		end
	})
	self:AddButton(L("eventResetAngles000"), "outline", gc.colors.txDim, function()
		def.ang = {p = 0, y = 0, r = 0}

		if (IsValid(self.editor)) then
			self.editor:MarkDirty(true)
		end

		self:SetEntity(self.eventDef, self.entityID)
	end)

	self:AddButton(L("eventPositionFromWorld"), "outline", gc.colors.cyan, function()
		if (IsValid(self.editor)) then
			self.editor:StartPosPick(function(p)
				def.pos = {x = math.Round(p.x), y = math.Round(p.y), z = math.Round(p.z)}
			end)
		end
	end)

	def.params = def.params or {}
	local builder = ENTITY_PARAMS[def.kind]
	if (builder) then
		self:AddSection(L("eventParameters"), string.upper(def.kind))
		builder(self, def.params, def)
	end

	self:AddSection(L("eventTriggers"), "EMIT SIGNAL ON EVENT")
	def.triggers = istable(def.triggers) and def.triggers or {}

	for _, t in ipairs({
		{key = "onSpawn", label = L("eventOnSpawn")},
		{key = "onDeath", label = L("eventOnDeath")},
		{key = "onUse", label = L("eventOnUse")},
		{key = "onDamaged", label = L("eventOnDamage")}
	}) do
		local key = t.key
		self:AddSignalPicker(t.label, def.triggers[key], function(v) def.triggers[key] = v end)
	end

	self:AddSection(L("eventLinks"), "USED BY NODES")
	local used = self:NodesRefEntity(id)
	if (#used == 0) then
		self:AddNote(function() return L("eventUnboundDecorativeEntity") end)
	else
		for _, nid in ipairs(used) do
			local nd = self.def and self.def.nodes and self.def.nodes[nid]
			local kk = nd and (nd.kind or nd.type)
			self:AddWidget("ixEventRefpick"):Setup(
				kk and UI().NodeColor(kk) or gc.colors.cyan,
				"◆",
				nid,
				kk and UI().KindTitle(kk),
				L("eventNode"),
				function() self.editor:FocusNode(nid) end
			)
		end
	end

	self:AddSection("", "")
	self:AddButton(L("eventDeleteEntity"), "outline", gc.colors.red, function() self.editor:DeleteEntity(id) end)
end

function PANEL:AddNodeRefMenu(node)
	local ev = self.eventDef
	if (!istable(ev and ev.placedEntities)) then return end
	node.refs = node.refs or {}

	local have = {}

	for _, r in ipairs(node.refs) do
		have[r] = true
	end

	local items = {}
	for _, e in ipairs(ev.placedEntities) do
		if (!have[e.id]) then
			items[#items + 1] = {
				text = (e.name or e.id).." · "..(e.class or ""),
				fn = function()
					node.refs[#node.refs + 1] = e.id
					self:CommitNodeRefs()
				end
			}
		end
	end

	if (#items == 0) then
		items[#items + 1] = {text = L("eventNoFreeEntities"), fn = function() end}
	end

	UI().Menu(gui.MouseX(), gui.MouseY(), items)
end

function PANEL:RemoveNodeRef(node, rid)
	if (!istable(node.refs)) then return end
	for i = #node.refs, 1, -1 do
		if (node.refs[i] == rid) then
			table.remove(node.refs, i)
		end
	end

	self:CommitNodeRefs()
end

function PANEL:CommitNodeRefs()
	if (IsValid(self.editor)) then
		self.editor:MarkDirty(true)
		self.editor:RefreshScene()
	end

	self:SetNode(self.def, self.nodeID)
end

function PANEL:GatherSignals()
	local out, seen = {}, {}
	local graph = IsValid(self.editor) and self.editor.def
	if (graph and istable(graph.nodes)) then
		for _, n in pairs(graph.nodes) do
			local sig = ((n.kind or n.type) == "waitForSignal") and n.signal
			if (sig and sig != "" and !seen[sig]) then
				seen[sig] = true
				out[#out + 1] = sig
			end
		end
	end

	table.sort(out)

	return out
end

function PANEL:NodesRefEntity(id)
	local out = {}
	local graph = IsValid(self.editor) and self.editor.def
	if (graph and graph.nodes) then
		for _, nid in ipairs(UI().SortedKeys(graph.nodes)) do
			local n = graph.nodes[nid]
			if (istable(n.refs) and table.HasValue(n.refs, id)) then
				out[#out + 1] = nid
			end
		end
	end

	return out
end

function PANEL:SetArea(eventDef, zoneId)
	self.mode = "area"
	self.eventDef = eventDef
	self.zoneID = zoneId
	self.nodeID, self.entityID = nil, nil
	self:Clear()

	local zones = ix.event.NormalizeZones(eventDef)
	local a, ord
	for i, z in ipairs(zones) do
		if (z.id == zoneId) then
			a, ord = z, i
			break
		end
	end

	if (!a) then
		a, ord = zones[1], 1
	end

	if (!a) then
		self:ShowDefinition()

		return
	end
	self.zoneID = a.id

	local verts0 = a.regionVerts
	self:AddWidget("ixEventKindBar"):Setup(
		UI().hot,
		tostring(ord),
		L("eventZoneS", ord),
		a.name or (L("eventZoneS2", ord)),
		L("eventPolygonSPoints", (istable(verts0) and #verts0 or 0))
	)

	self:AddSection(L("trColZone"), "POLYGON · Z-BAND")
	self:AddField(L("eventZoneName"), a.name, {
		onSet = function(v)
			a.name = EmptyToNil(v)

			if (IsValid(self.editor)) then
				self.editor:RefreshScene()
			end
		end
	})
	self:AddNote(function()
		local verts = a.regionVerts

		return L("eventPolygonS", istable(verts) and L("eventSPoints", #verts) or L("eventNotSet"))
	end)
	self:AddScrub("Z min", tonumber(a.zMin), {
		min = -8192,
		max = 8192,
		unbounded = true,
		decimals = 0,
		onSet = function(v) a.zMin = v end
	})
	self:AddScrub("Z max", tonumber(a.zMax), {
		min = -8192,
		max = 8192,
		unbounded = true,
		decimals = 0,
		onSet = function(v) a.zMax = v end
	})
	self:AddButton(L("eventRedrawZone"), "outline", UI().hot, function() self.editor:StartAreaRedraw(a.id) end)
	self:AddButton(L("eventNewZone"), "outline", gc.colors.green, function() self.editor:SetTool("area") end)

	self:AddSection(L("eventBehaviour2"), "AREA BEHAVIOURS")
	self:AddCToggle(L("eventEjectOnEnter"), a.kickOnEnter, function(st)
		a.kickOnEnter = st or nil
		self:SetArea(self.eventDef, a.id)
	end)

	if (a.kickOnEnter) then
		a.kickCinematic = a.kickCinematic or {}
		self:AddButton(L("eventExitPointFromWorld"), "outline", gc.colors.cyan, function()
			if (IsValid(self.editor)) then
				self.editor:StartPosPick(function(p)
					a.exitPoint = {x = math.Round(p.x), y = math.Round(p.y), z = math.Round(p.z)}
					self:SetArea(self.eventDef, a.id)
				end)
			end
		end)
		self:AddNote(function()
			local p = a.exitPoint

			return istable(p) and (L("eventExitSSS", math.floor(p.x or 0), math.floor(p.y or 0), math.floor(p.z or 0)))
				or L("eventExitPointNotSetEject")
		end)
		local ang = istable(a.exitAng) and a.exitAng or nil
		self:AddScrub(L("eventExitFacingYaw"), (ang and tonumber(ang.y)) or 0, {
			min = -180,
			max = 180,
			decimals = 0,
			onSet = function(v) a.exitAng = {p = 0, y = v, r = 0} end
		})
		self:AddScrub(L("eventFadeS"), tonumber(a.kickCinematic.fadeTime) or 0.5, {
			min = 0.1,
			max = 5,
			decimals = 2,
			step = 0.05,
			onSet = function(v) a.kickCinematic.fadeTime = v end
		})
		self:AddScrub(L("eventBlackScreenS"), tonumber(a.kickCinematic.holdTime) or 2, {
			min = 0,
			max = 10,
			decimals = 1,
			step = 0.1,
			onSet = function(v) a.kickCinematic.holdTime = v end
		})
		self:AddField(L("eventCinematicCaption"), a.kickCinematic.text, {
			multiline = true,
			onSet = function(v) a.kickCinematic.text = EmptyToNil(v) end
		})
	end

	self:AddSection(L("eventDangerZone"), "HAZARD · DPS ON TICK")
	self:AddCToggle(L("eventDamageInZone"), istable(a.hazard), function(st)
		a.hazard = st and (istable(a.hazard) and a.hazard or {dps = 10, type = "burn"}) or nil
		self:SetArea(self.eventDef, a.id)
	end)

	if (istable(a.hazard)) then
		self:AddScrub(L("eventDamagePerSecond"), tonumber(a.hazard.dps) or 10, {
			min = 1,
			max = 1000,
			decimals = 0,
			onSet = function(v) a.hazard.dps = v end
		})
		self:AddChips(
			L("eventDamageType"),
			a.hazard.type or "burn",
			{"burn", "shock", "poison", "radiation", "generic"},
			function(v) a.hazard.type = v end,
			UI().hot
		)
	end

	self:AddSection(L("eventZoneSignals"), "ZONE TRIGGERS")
	self:AddSignalPicker(L("eventOnEnter"), a.onEnter, function(v) a.onEnter = v end)
	self:AddSignalPicker(L("eventOnExit"), a.onLeave, function(v) a.onLeave = v end)

	self:AddSection(L("eventDeletion"), "DANGER ZONE")
	self:AddButton(L("eventDeleteZone"), "outline", gc.colors.red, function() self.editor:DeleteZone(a.id) end)
end

vgui.Register("ixEventInspector", PANEL, "ixGratuaForm")
