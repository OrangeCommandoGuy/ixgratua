local GC = ix.gratua
local OPS = ix.dlgops
local CAT = ix.dlgcat

local ss = OPS.ss
local C, A = OPS.C, OPS.A
local Over = OPS.Over
local PALETTE, PANE = OPS.palette, OPS.PANE
local DrawTracked = OPS.DrawTracked
local UI = ix.dialogues.editorUI

local function EmptyToNil(v)
	if (v == nil) then return nil end
	if (istable(v)) then return v end
	v = string.Trim(tostring(v))

	return v != "" and v or nil
end

local function Dangles(def, target)
	if (!isstring(target) or target == "") then return false end
	if (target:find(":", 1, true)) then return false end

	return !(istable(def.nodes) and def.nodes[target])
end

local function HookBroken(code)
	if (!isstring(code) or string.Trim(code) == "") then return false end

	return isstring(CompileString("return function(...)\n"..code.."\nend", "dlg_hook_check", false))
end

local function MarkupBroken(text)
	return isstring(text) and text != "" and #ix.dialogues.MarkupIssues(text) > 0
end

local REQUIRES = {
	{"reqFlag", "flag"},
	{"reqNoFlag", "noflag"},
	{"reqItem", "item", "item"},
	{"reqCredits", "credits", "number"},
	{"reqQuest", "quest", "quest"}
}

local GIVES = {
	{"giveItem", "item", "item"},
	{"giveItemAmount", "itemAmount", "number"},
	{"giveCredits", "credits", "number"},
	{"takeCredits", "takeCredits", "number"},
	{"giveFlag", "flag"},
	{"giveQuest", "quest", "quest"},
	{"giveActorGroup", "actorGroup"},
	{"giveActorScope", "actorScope"},
	{"giveActorState", "actorState"}
}

local PANEL = {}

function PANEL:Init()
	self.collapsed = {}
	self.grids = {}

	self.scroll = self:Add("ixGratuaScroll")
	self.scroll:Dock(FILL)
	GC.DockMargin(self.scroll, 14, 40, 10, 12)
end

function PANEL:Paint(w, h)
	OPS.DrawPane(0, 0, w, h)

	surface.SetDrawColor(A("red", 60))
	surface.DrawRect(0, 0, math.max(1, ss(1)), h)

	local title = L(self.mode == "definition" and "dlguDialogue" or "dlguNode")
	DrawTracked(title, GC.GetFont("label", 12), ss(14), ss(20), C.txFaint, 0.16)

	local sub = self.headline or "—"
	GC.DrawText(
		OPS.Fit(sub, GC.GetFont("val", 14), w - ss(90)),
		GC.GetFont("val", 14),
		ss(74),
		ss(20),
		C.tx,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	surface.SetDrawColor(A("red", 40))
	surface.DrawRect(ss(14), ss(32), w - ss(24), 1)
end

function PANEL:Changed()
	if (IsValid(self.editor)) then
		self.editor:MarkDirty()
	end
end

function PANEL:ScrollOffset()
	local bar = isfunction(self.scroll.GetVBar) and self.scroll:GetVBar()

	return (bar and isfunction(bar.GetScroll)) and bar:GetScroll() or 0
end

function PANEL:SetScrollOffset(value)
	local bar = isfunction(self.scroll.GetVBar) and self.scroll:GetVBar()

	if (bar and isfunction(bar.SetScroll)) then
		bar:SetScroll(math.max(0, value or 0))
	end
end

function PANEL:FindGrid(key)
	for _, grid in ipairs(self.grids or {}) do
		if (IsValid(grid) and grid.stateKey == key) then return grid end
	end
end

function PANEL:RestoreScroll()
	local pending = self.pendingScroll
	if (!pending) then return end

	self.pendingScroll = nil

	local grid = pending.key and self:FindGrid(pending.key)

	if (IsValid(grid) and isfunction(self.scroll.ScrollToChild)) then
		self.scroll:ScrollToChild(grid)

		return
	end

	self.scroll:InvalidateLayout(true)
	self:SetScrollOffset(pending.offset)
end

function PANEL:Rebuild()
	self:Changed()

	self.pendingScroll = {key = self.anchorKey, offset = self:ScrollOffset()}

	if (self.mode == "definition") then
		self:ShowDefinition(self.def, self.defID)
	else
		self:SetNode(self.def, self.nodeID)
	end

	timer.Simple(0, function()
		if (IsValid(self)) then
			self:RestoreScroll()
		end
	end)
end

function PANEL:Clear()
	self.scroll:Clear()
	self.grids = {}
end

function PANEL:Grid(title, key)
	local grid = self.scroll:Add("ixDlgGrid")
	grid:Dock(TOP)
	GC.DockMargin(grid, 0, 0, 4, 0)
	grid:SetTitle(title)

	local stateKey = key or title
	grid.stateKey = stateKey
	grid:SetCollapsed(self.collapsed[stateKey] == true)
	grid.OnToggled = function(_, bCollapsed)
		self.collapsed[stateKey] = bCollapsed
		self.anchorKey = stateKey
	end
	grid.OnChanged = function() self:Changed() end
	grid.OnInteracted = function(_, anchor) self.anchorKey = anchor or stateKey end

	self.grids[#self.grids + 1] = grid

	return grid
end

function PANEL:SetNode(def, id)
	if (self.nodeID != id or self.def != def) then
		self.pendingScroll, self.anchorKey = nil, nil
		self:SetScrollOffset(0)
	end

	self.def, self.defID, self.nodeID = def, nil, id
	self.mode = "node"
	self:Clear()

	if (!def or !id or !istable(def.nodes) or !def.nodes[id]) then
		self.headline = "—"
		self:Empty(L("dlguPickCard"), L("dlguPickCardSub"))

		return
	end

	local n = def.nodes[id]
	local dec = istable(n.options) and #n.options > 0
	self.headline = id

	self:NodeHeader(n, id, dec)
	self:LineGrid(def, n, id)
	self:PortraitGrid(def, n, id)
	self:DeliveryGrid(def, n, id)
	self:FlowGrid(def, n, id, dec)
	self:OptionsGrid(def, n, id)
	self:VoicesGrid(def, n, id)
	self:FactGrid(def, n, id)
	self:MusicGrid(def, n, id)
	self:HooksGrid(def, n, id)
	self:NodeActions(def, n, id)

	self:Tail()
end

function PANEL:Empty(title, sub)
	local panel = self.scroll:Add("EditablePanel")
	panel:Dock(TOP)
	panel:SetTall(ss(120))
	panel.Paint = function(_, w, h)
		GC.DrawText(
			title,
			GC.GetFont("label", 14),
			w * 0.5,
			h * 0.42,
			C.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)

		local font = GC.GetFont("cond", 11.5)

		for i, line in ipairs(OPS.WrapLines(sub, font, w - ss(20))) do
			GC.DrawText(
				line,
				font,
				w * 0.5,
				h * 0.58 + (i - 1) * ss(14),
				A("txFaint", 160),
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)
		end
	end
end

function PANEL:Tail()
	local spacer = self.scroll:Add("Panel")
	spacer:Dock(TOP)
	spacer:SetTall(ss(40))
	spacer.Paint = function() end
end

function PANEL:NodeHeader(n, id, dec)
	local bar = self.scroll:Add("EditablePanel")
	bar:Dock(TOP)
	bar:SetTall(ss(40))
	GC.DockMargin(bar, 0, 0, 4, 6)
	bar.Paint = function(_, w, h)
		local accent = dec and C.amber or C.cyan

		surface.SetDrawColor(Over(dec and PALETTE.amber or PALETTE.cyan, 0.1, PANE))
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(accent)
		surface.DrawRect(0, 0, math.max(1, ss(2)), h)

		DrawTracked(
			L(dec and "dlguKindDecision" or "dlguKindLine"),
			GC.GetFont("label", 12.5),
			ss(10),
			h * 0.34,
			accent,
			0.14
		)

		local tags = {}
		if (dec) then
			tags[#tags + 1] = L("dlguAnswersShort", #n.options)
		end

		if (istable(n.voices) and #n.voices > 0) then
			tags[#tags + 1] = L("dlguVoicesShort", #n.voices)
		end

		if (istable(n.fact)) then
			tags[#tags + 1] = L("dlguCarryFact")
		end

		if (istable(n.music)) then
			tags[#tags + 1] = L("dlguCarryMusic")
		end

		if (n.endNode) then
			tags[#tags + 1] = L("dlguTagFinal")
		end

		GC.DrawText(
			OPS.Fit(table.concat(tags, " · "), GC.GetFont("cond", 11), w * 0.5),
			GC.GetFont("cond", 11),
			w - ss(8),
			h * 0.34,
			C.txFaint,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)

		GC.DrawText(
			OPS.Fit(id, GC.GetFont("cond", 12), w - ss(18)),
			GC.GetFont("cond", 12),
			ss(10),
			h * 0.72,
			A("txFaint", 220),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end
end

function PANEL:LineGrid(def, n, id)
	local grid = self:Grid(L("dlggLine"), "Line")
	grid:SetIssueSource(function() if (MarkupBroken(ix.dialogues:LocValue(n.text))) then return "warn" end end)

	grid:Field({
		key = "id",
		kind = "text",
		clearable = false,
		get = function() return id end,
		set = function(v)
			if (IsValid(self.editor)) then
				self.editor:RenameNode(id, v or id)
			end
		end,
		mono = true
	})

	grid:Field({
		key = "speaker",
		lang = true,
		kind = "text",
		placeholder = L("dlgpYou"),
		get = function() return n.speaker end,
		set = function(v) n.speaker = v end
	})

	grid:Field({
		key = "speakerColor",
		kind = "swatch",
		choices = CAT.Colors,
		placeholder = "blue",
		get = function() return n.speakerColor or "blue" end,
		set = function(v) n.speakerColor = v end
	})

	grid:Field({
		key = "textColor",
		kind = "swatch",
		choices = CAT.Colors,
		placeholder = "white",
		get = function() return n.textColor or "white" end,
		set = function(v) n.textColor = v end
	})

	local body = grid:Body({
		key = "text",
		lang = true,
		rows = 3,
		get = function() return n.text end,
		set = function(v) n.text = v end
	})

	local preview = grid:Custom("ixDlgMarkupPreview")
	if (IsValid(preview)) then
		preview:SetSource(function() return IsValid(body) and body:GetValue() or n.text end)
	end

	grid:Field({
		key = "nodeType",
		kind = "pick",
		choices = CAT.NodeTypes,
		free = true,
		placeholder = L("dlguNone"),
		get = function() return n.type end,
		set = function(v) n.type = EmptyToNil(v) end
	})

	grid:Field({
		key = "regard",
		kind = "number",
		min = 0,
		max = 100,
		suffix = "%",
		get = function() return n.regard end,
		set = function(v) n.regard = v end
	})

	grid:Body({
		key = "notes",
		rows = 2,
		markup = false,
		get = function() return n.notes end,
		set = function(v) n.notes = EmptyToNil(v) end
	})
end

function PANEL:PortraitGrid(def, n, id)
	local grid = self:Grid(L("dlggPortrait"), "Portrait")

	grid:Field({
		key = "portrait",
		kind = "browse",
		choices = CAT.Portraits,
		free = true,
		browseTitle = L("dlguBrowsePortrait"),
		preview = "material",
		placeholder = L("dlguNone"),
		display = function(v) return UI.PortraitName(v) end,
		get = function() return n.speakerPortrait end,
		set = function(v) n.speakerPortrait = EmptyToNil(v) end
	})

	local plate = grid:Custom("ixDlgPortraitPreview")
	if (IsValid(plate)) then
		plate:SetSource(function()
			return {
				path = n.speakerPortrait,
				zoom = n.portraitZoom,
				x = n.portraitX,
				y = n.portraitY,
				fit = n.portraitFit
			}
		end)
	end

	grid:Field({
		key = "portraitFit",
		kind = "swatch",
		choices = CAT.Fits,
		placeholder = "cover",
		get = function() return n.portraitFit or "cover" end,
		set = function(v) n.portraitFit = (v == "stretch") and "stretch" or nil end
	})

	grid:Field({
		key = "portraitZoom",
		kind = "number",
		min = 0.25,
		max = 4,
		decimals = 2,
		step = 0.05,
		get = function() return n.portraitZoom or 1 end,
		set = function(v) n.portraitZoom = (v and v != 1) and v or nil end
	})

	grid:Field({
		key = "portraitX",
		kind = "number",
		min = -1,
		max = 1,
		decimals = 2,
		step = 0.05,
		get = function() return n.portraitX or 0 end,
		set = function(v) n.portraitX = (v and v != 0) and v or nil end
	})

	grid:Field({
		key = "portraitY",
		kind = "number",
		min = -1,
		max = 1,
		decimals = 2,
		step = 0.05,
		get = function() return n.portraitY or 0 end,
		set = function(v) n.portraitY = (v and v != 0) and v or nil end
	})

	grid:Note(L("dlgnPortraitFrame"))

	grid:Field({
		key = "speakerModel",
		kind = "browse",
		browseTitle = L("dlguBrowseModel"),
		choices = function() return {} end,
		free = true,
		preview = "model",
		placeholder = L("dlguNone"),
		get = function() return n.speakerModel end,
		set = function(v) n.speakerModel = EmptyToNil(v) end
	})
end

function PANEL:DeliveryGrid(def, n, id)
	local grid = self:Grid(L("dlggDelivery"), "Delivery")

	grid:Field({
		key = "sound",
		kind = "browse",
		browseTitle = L("dlguBrowseSound"),
		choices = function() return {} end,
		free = true,
		placeholder = L("dlguNone"),
		get = function() return n.sound end,
		set = function(v) n.sound = EmptyToNil(v) end
	})

	grid:Field({
		key = "soundDuration",
		kind = "number",
		min = 0,
		max = 60,
		decimals = 1,
		suffix = L("dlguUnitSeconds"),
		get = function() return n.soundDuration end,
		set = function(v) n.soundDuration = v end
	})

	grid:Field({
		key = "typewriter",
		kind = "pick",
		clearable = true,
		placeholder = L("dlguAuto"),
		choices = {
			{value = "on", label = L("dlgvTypeOn"), sub = L("dlgvTypeOnSub")},
			{value = "off", label = L("dlgvTypeOff"), sub = L("dlgvTypeOffSub")}
		},
		get = function()
			if (n.typewriter == nil) then return nil end
			return n.typewriter and "on" or "off"
		end,
		set = function(v)
			if (v == "on") then
				n.typewriter = true
			elseif (v == "off") then
				n.typewriter = false
			else
				n.typewriter = nil
			end

			self:Rebuild()
		end
	})

	grid:Note(L(ix.dialogues:IsNodeInstant(n) and "dlgnTypingInstant" or "dlgnTypingNormal"))

	grid:Field({
		key = "typeSound",
		kind = "browse",
		browseTitle = L("dlguBrowseTypeSound"),
		choices = CAT.TypeSounds,
		free = true,
		placeholder = L("dlguDefault"),
		display = function(v) return (v:match("([^/]+)$") or v):gsub("%.wav$", "") end,
		get = function() return n.typeSound end,
		set = function(v) n.typeSound = EmptyToNil(v) end
	})

	grid:Field({
		key = "gesture",
		kind = "browse",
		browseTitle = L("dlguBrowseGesture"),
		choices = CAT.Gestures,
		free = true,
		placeholder = L("dlguNone"),
		get = function() return n.gesture end,
		set = function(v) n.gesture = EmptyToNil(v) end
	})

	grid:Field({
		key = "gestureSpeed",
		kind = "number",
		min = 0.1,
		max = 3,
		decimals = 2,
		step = 0.05,
		get = function() return n.gestureSpeed end,
		set = function(v) n.gestureSpeed = v end
	})

	grid:Field({
		key = "gestureLoop",
		kind = "toggle",
		get = function() return n.gestureLoop end,
		set = function(v) n.gestureLoop = v or nil end
	})
end

function PANEL:FlowGrid(def, n, id, dec)
	local grid = self:Grid(L("dlggFlow"), "Flow")
	grid:SetIssueSource(function()
		if (Dangles(def, n.next)) then return "bad" end
		if (!dec and !n.next and !n.endNode) then return "warn" end
	end)

	if (!dec) then
		grid:Field({
			key = "next",
			kind = "browse",
			browseTitle = L("dlguBrowseNext"),
			placeholder = L("dlguNone"),
			free = true,
			choices = function()
				local items = CAT.Nodes(def, true, id)

				for _, item in ipairs(CAT.CrossJumps(
					IsValid(self.editor) and self.editor.defs or {},
					IsValid(self.editor) and self.editor.currentID or nil
				)) do
					items[#items + 1] = item
				end

				return items
			end,
			state = Dangles(def, n.next) and "bad" or nil,
			get = function() return n.next end,
			set = function(v) n.next = EmptyToNil(v) end
		})
	end

	grid:Field({
		key = "skippable",
		kind = "toggle",
		hint = L("dlgfSkippableD"),
		get = function() return n.skippable != false end,
		set = function(v) n.skippable = v end
	})

	grid:Field({
		key = "endNode",
		kind = "toggle",
		hint = L("dlgfEndNodeD"),
		get = function() return n.endNode end,
		set = function(v) n.endNode = v or nil end
	})

	if (def.start != id) then
		grid:Action(L("dlgbMakeStart"), "", function()
			if (IsValid(self.editor)) then
				self.editor:SetStartNode(id)
			end

			self:Rebuild()
		end)
	end
end

function PANEL:OptionsGrid(def, n, id)
	local count = istable(n.options) and #n.options or 0
	local grid = self:Grid(L("dlggAnswers"), "Answers")
	grid:SetCount(count)
	grid:SetIssueSource(function()
		if (!istable(n.options)) then return end
		if (#n.options == 0) then return "bad" end

		for _, opt in ipairs(n.options) do
			local to = istable(opt.check) and istable(opt.check.to) and opt.check.to or nil
			if (Dangles(def, opt.next) or (to and (Dangles(def, to.ok) or Dangles(def, to.fail)))) then return "bad" end
		end
	end)

	grid:Action(L("dlgbAddAnswer"), "pri", function()
		n.options = n.options or {}
		n.options[#n.options + 1] = {text = L("dlgxNewAnswer")}
		self:Rebuild()
	end, "answer"..(count + 1))

	if (count == 0) then
		grid:Note(L("dlgnNoAnswers"))

		return
	end

	for i, opt in ipairs(n.options) do
		self:OptionGrid(def, n, id, opt, i)
	end
end

function PANEL:OptionGrid(def, n, id, opt, i)
	local preview = string.Trim(ix.dialogues.StripMarkup(ix.dialogues:LocValue(opt.text)))
	local head, tail = ix.dialogues.SplitAtGlyph(preview, 28)
	if (tail != "") then
		preview = head.."…"
	end

	local grid = self:Grid(L("dlggAnswerN", i, preview != "" and preview or L("dlguTagEmpty")), "answer"..i)
	grid:SetIssueSource(function()
		local to = istable(opt.check) and istable(opt.check.to) and opt.check.to or nil

		if (Dangles(def, opt.next) or (to and (Dangles(def, to.ok) or Dangles(def, to.fail)))) then return "bad" end
		if (HookBroken(opt.condition) or HookBroken(opt.effect)) then return "bad" end
		if (!opt.next and !to) then return "warn" end
		if (MarkupBroken(ix.dialogues:LocValue(opt.text))) then return "warn" end
	end)

	grid:Body({
		key = "optionText",
		lang = true,
		rows = 2,
		get = function() return opt.text end,
		set = function(v) opt.text = v end
	})

	grid:Field({
		key = "align",
		kind = "swatch",
		choices = CAT.Aligns,
		placeholder = L("dlguNone"),
		get = function() return opt.align end,
		set = function(v) opt.align = v end
	})

	grid:Field({
		key = "optionNext",
		kind = "browse",
		browseTitle = L("dlguBrowseAnswerTarget"),
		placeholder = L("dlguNone"),
		free = true,
		choices = function()
			local items = CAT.Nodes(def)

			for _, item in ipairs(CAT.CrossJumps(
				IsValid(self.editor) and self.editor.defs or {},
				IsValid(self.editor) and self.editor.currentID or nil
			)) do
				items[#items + 1] = item
			end

			return items
		end,
		state = Dangles(def, opt.next) and "bad" or nil,
		get = function() return opt.next end,
		set = function(v) opt.next = EmptyToNil(v) end
	})

	grid:Field({
		key = "textColor",
		kind = "swatch",
		choices = CAT.Colors,
		placeholder = "white",
		get = function() return opt.textColor or "white" end,
		set = function(v) opt.textColor = v end
	})

	grid:Field({
		key = "speakerColor",
		kind = "swatch",
		choices = CAT.Colors,
		placeholder = "blue",
		get = function() return opt.speakerColor or "blue" end,
		set = function(v) opt.speakerColor = v end
	})

	grid:Field({
		key = "role",
		kind = "text",
		get = function() return opt.role end,
		set = function(v) opt.role = EmptyToNil(v) end
	})

	grid:Field({
		key = "class",
		kind = "browse",
		browseTitle = L("dlguBrowseClass"),
		choices = CAT.Classes,
		free = true,
		get = function() return opt.class end,
		set = function(v) opt.class = EmptyToNil(v) end
	})

	grid:Field({
		key = "faction",
		kind = "browse",
		browseTitle = L("dlguBrowseFaction"),
		choices = CAT.Factions,
		free = true,
		get = function() return opt.faction end,
		set = function(v) opt.faction = EmptyToNil(v) end
	})

	self:NestedFields(grid, opt, "requires", REQUIRES)
	self:NestedFields(grid, opt, "gives", GIVES)

	grid:Field({
		key = "vendor",
		kind = "toggle",
		hint = L("dlgnVendor"),
		get = function() return istable(opt.gives) and opt.gives.vendor == true end,
		set = function(v)
			opt.gives = istable(opt.gives) and opt.gives or {}
			opt.gives.vendor = v or nil
		end
	})

	grid:Field({
		key = "check",
		kind = "toggle",
		get = function() return istable(opt.check) end,
		set = function(v)
			opt.check = v and (istable(opt.check) and opt.check or {target = 10, to = {}}) or nil
			self:Rebuild()
		end
	})

	if (istable(opt.check)) then
		local ch = opt.check
		ch.to = istable(ch.to) and ch.to or {}

		grid:Field({
			key = "checkSkill",
			kind = "browse",
			browseTitle = L("dlguBrowseCheckSkill"),
			choices = CAT.Skills,
			free = true,
			display = function(v)
				local skill = ix.skill and ix.skill.Get and ix.skill.Get(v)

				return skill and skill:GetName() or v
			end,
			get = function() return ch.skill end,
			set = function(v) ch.skill = EmptyToNil(v) end
		})

		grid:Field({
			key = "checkTarget",
			kind = "number",
			min = 2,
			max = 18,
			get = function() return ch.target or 10 end,
			set = function(v) ch.target = v or 10 end
		})

		grid:Field({
			key = "checkBase",
			kind = "number",
			min = -6,
			max = 12,
			get = function() return ch.base end,
			set = function(v) ch.base = v end
		})

		grid:Field({
			key = "checkAssists",
			kind = "toggle",
			get = function() return ch.assists end,
			set = function(v) ch.assists = v or nil end
		})

		grid:Field({
			key = "checkOk",
			kind = "browse",
			browseTitle = L("dlguBrowseOk"),
			choices = function() return CAT.Nodes(def) end,
			free = true,
			state = Dangles(def, ch.to.ok) and "bad" or "ok",
			get = function() return ch.to.ok end,
			set = function(v) ch.to.ok = EmptyToNil(v) end
		})

		grid:Field({
			key = "checkFail",
			kind = "browse",
			browseTitle = L("dlguBrowseFail"),
			choices = function() return CAT.Nodes(def) end,
			free = true,
			state = Dangles(def, ch.to.fail) and "bad" or nil,
			get = function() return ch.to.fail end,
			set = function(v) ch.to.fail = EmptyToNil(v) end
		})

		grid:Field({
			key = "ovrAttr",
			kind = "pick",
			choices = CAT.Attributes,
			get = function() return ch.attr end,
			set = function(v) ch.attr = EmptyToNil(v) end
		})
		grid:Field({
			key = "ovrName",
			kind = "text",
			get = function() return ch.sk end,
			set = function(v) ch.sk = EmptyToNil(v) end
		})
		grid:Field({
			key = "ovrAur",
			kind = "text",
			get = function() return ch.aur end,
			set = function(v) ch.aur = EmptyToNil(v) end
		})
		grid:Field({
			key = "ovrDiff",
			kind = "text",
			get = function() return ch.diff end,
			set = function(v) ch.diff = EmptyToNil(v) end
		})
		grid:Field({
			key = "ovrColor",
			kind = "swatch",
			choices = CAT.Colors,
			get = function() return ch.color end,
			set = function(v) ch.color = v end
		})
	end

	grid:Body({
		key = "condition",
		rows = 2,
		markup = false,
		get = function() return opt.condition end,
		set = function(v) opt.condition = EmptyToNil(v) end
	})
	grid:Body({
		key = "effect",
		rows = 2,
		markup = false,
		get = function() return opt.effect end,
		set = function(v) opt.effect = EmptyToNil(v) end
	})

	if (i > 1) then
		grid:Action(L("dlgbMoveUp"), "", function()
			n.options[i], n.options[i - 1] = n.options[i - 1], n.options[i]
			self:Rebuild()
		end)
	end

	if (i < #n.options) then
		grid:Action(L("dlgbMoveDown"), "", function()
			n.options[i], n.options[i + 1] = n.options[i + 1], n.options[i]
			self:Rebuild()
		end)
	end

	grid:Action(L("dlgbRemoveAnswer", i), "dgr", function()
		table.remove(n.options, i)
		if (#n.options == 0) then
			n.options = nil
		end

		self:Rebuild()
	end)
end

function PANEL:NestedFields(grid, owner, sub, specs)
	for _, spec in ipairs(specs) do
		local fieldKey, key, kind = spec[1], spec[2], spec[3]

		local field = {
			key = fieldKey,
			get = function() return istable(owner[sub]) and owner[sub][key] or nil end,
			set = function(v)
				owner[sub] = istable(owner[sub]) and owner[sub] or {}
				owner[sub][key] = (kind == "number") and v or EmptyToNil(v)

				if (next(owner[sub]) == nil) then
					owner[sub] = nil
				end
			end
		}

		if (kind == "number") then
			field.kind = "number"
			field.min, field.max, field.unbounded = 0, 100000, true
		elseif (kind == "item") then
			field.kind, field.choices, field.free, field.browseTitle = "browse", CAT.Items, true, L("dlguBrowseItem")
		elseif (kind == "quest") then
			field.kind, field.choices, field.free, field.browseTitle = "browse", CAT.Quests, true, L("dlguBrowseQuest")
		else
			field.kind = "text"
		end

		grid:Field(field)
	end
end

function PANEL:VoicesGrid(def, n, id)
	local count = istable(n.voices) and #n.voices or 0
	local grid = self:Grid(L("dlggVoices"), "Voices")
	grid:SetCount(count)

	grid:Action(L("dlgbAddVoice"), "", function()
		n.voices = n.voices or {}
		n.voices[#n.voices + 1] = {tx = ""}
		self:Rebuild()
	end, "voice"..(count + 1))

	if (count == 0) then
		grid:Note(L("dlgnVoices"))

		return
	end

	for vi, voice in ipairs(n.voices) do
		local skill = voice.skill and ix.skill and ix.skill.Get and ix.skill.Get(voice.skill)
		local title = L("dlggVoiceN", vi)..(skill and (" · "..skill:GetName()) or (voice.skill and (" · "..voice.skill) or ""))

		local vg = self:Grid(title, "voice"..vi)
		vg:SetIssueSource(function()
			if (MarkupBroken(ix.dialogues:LocValue(voice.tx)) or MarkupBroken(ix.dialogues:LocValue(voice.txFail))) then return "warn" end
			if (!voice.skill) then return "warn" end
		end)

		vg:Field({
			key = "voiceSkill",
			kind = "browse",
			browseTitle = L("dlguBrowseSkill"),
			choices = CAT.Skills,
			free = true,
			display = function(v)
				local s = ix.skill and ix.skill.Get and ix.skill.Get(v)

				return s and s:GetName() or v
			end,
			get = function() return voice.skill end,
			set = function(v)
				voice.skill = EmptyToNil(v)
				self:Rebuild()
			end
		})

		vg:Field({
			key = "voiceRes",
			kind = "swatch",
			choices = CAT.VoiceResults,
			placeholder = L("dlguAuto"),
			get = function() return voice.res end,
			set = function(v)
				voice.res = EmptyToNil(v)
				self:Rebuild()
			end
		})

		if (voice.res == "both") then
			vg:Body({
				key = "voiceTextOk",
				lang = true,
				rows = 2,
				get = function() return voice.tx end,
				set = function(v) voice.tx = v end
			})
			vg:Body({
				key = "voiceTextFail",
				lang = true,
				rows = 2,
				get = function() return voice.txFail end,
				set = function(v) voice.txFail = EmptyToNil(v) end
			})
			vg:Note(L("dlgnVoiceBoth"))
		else
			vg:Body({
				key = "voiceText",
				lang = true,
				rows = 2,
				get = function() return voice.tx end,
				set = function(v) voice.tx = v end
			})
		end

		vg:Field({
			key = "ovrName",
			kind = "text",
			get = function() return voice.sk end,
			set = function(v) voice.sk = EmptyToNil(v) end
		})
		vg:Field({
			key = "ovrAur",
			kind = "text",
			get = function() return voice.aur end,
			set = function(v) voice.aur = EmptyToNil(v) end
		})
		vg:Field({
			key = "ovrAttr",
			kind = "pick",
			choices = CAT.Attributes,
			get = function() return voice.attr end,
			set = function(v) voice.attr = EmptyToNil(v) end
		})

		vg:Field({
			key = "voiceDC",
			kind = "number",
			min = 0,
			max = 30,
			get = function() return voice.dc end,
			set = function(v) voice.dc = v end
		})

		vg:Field({
			key = "voiceLevel",
			kind = "number",
			min = 0,
			max = 6,
			get = function() return voice.require and voice.require.level end,
			set = function(v) voice.require = (v and voice.skill) and {skill = voice.skill, level = v} or nil end
		})

		vg:Note(L(voice.dc and "dlgnVoiceRoll" or "dlgnVoiceAlways"))

		vg:Action(L("dlgbRemoveVoice", vi), "dgr", function()
			table.remove(n.voices, vi)
			if (#n.voices == 0) then
				n.voices = nil
			end

			self:Rebuild()
		end)
	end
end

function PANEL:FactGrid(def, n, id)
	local rows = istable(n.fact) and istable(n.fact.rows) and #n.fact.rows or 0
	local grid = self:Grid(L("dlggFact"), "Fact")
	grid:SetCount(rows)

	grid:Field({
		key = "fact",
		kind = "toggle",
		get = function() return istable(n.fact) end,
		set = function(v)
			n.fact = v and (istable(n.fact) and n.fact or {title = "", rows = {}}) or nil
			self:Rebuild()
		end
	})

	if (!istable(n.fact)) then
		grid:Note(L("dlgnFact"))

		return
	end

	local fact = n.fact
	fact.rows = istable(fact.rows) and fact.rows or {}

	grid:Field({
		key = "factTitle",
		lang = true,
		kind = "text",
		get = function() return fact.title end,
		set = function(v) fact.title = v or "" end
	})
	grid:Field({
		key = "factAur",
		kind = "text",
		get = function() return fact.aur end,
		set = function(v) fact.aur = EmptyToNil(v) end
	})

	for ri, row in ipairs(fact.rows) do
		row[1], row[2] = row[1] or "", row[2] or ""

		grid:Field({
			label = L("dlgfFactKey", ri),
			lang = true,
			kind = "text",
			get = function() return row[1] end,
			set = function(v) row[1] = v or "" end
		})
		grid:Field({
			label = L("dlgfFactValue", ri),
			lang = true,
			kind = "text",
			get = function() return row[2] end,
			set = function(v) row[2] = v or "" end
		})
		grid:Action(L("dlgbRemoveFactRow", ri), "", function()
			table.remove(fact.rows, ri)
			self:Rebuild()
		end)
	end

	grid:Action(L("dlgbAddFactRow"), "", function()
		fact.rows[#fact.rows + 1] = {"", ""}
		self:Rebuild()
	end)
end

function PANEL:MusicGrid(def, n, id)
	local grid = self:Grid(L("dlggMusic"), "Music")
	local m = n.music

	grid:Field({
		key = "musicOp",
		kind = "pick",
		choices = CAT.MusicOps,
		placeholder = L("dlguNone"),
		get = function() return m and m.op end,
		set = function(v)
			if (!v or v == "") then
				n.music = nil
			else
				n.music = istable(n.music) and n.music or {volume = 1, loop = true}
				n.music.op = v
			end

			self:Rebuild()
		end
	})

	if (!(m and m.op)) then
		grid:Note(L("dlgnMusic"))

		return
	end

	local function Comp()
		grid:Field({
			key = "musicComp",
			kind = "browse",
			browseTitle = L("dlguBrowseComposition"),
			choices = CAT.Compositions,
			free = true,
			get = function() return m.comp end,
			set = function(v)
				m.comp = EmptyToNil(v)
				self:Rebuild()
			end
		})
	end

	local function Volume()
		grid:Field({
			key = "musicVolume",
			kind = "number",
			min = 0,
			max = 2,
			decimals = 2,
			step = 0.05,
			get = function() return m.volume or 1 end,
			set = function(v) m.volume = v end
		})
	end

	local function Fade(dflt)
		grid:Field({
			key = "musicFade",
			kind = "number",
			min = 0,
			max = 20,
			decimals = 1,
			suffix = L("dlguUnitSeconds"),
			get = function() return m.fade or dflt end,
			set = function(v) m.fade = v end
		})
	end

	local function Beats()
		grid:Field({
			key = "musicOnBeat",
			kind = "toggle",
			get = function() return m.onBeat end,
			set = function(v) m.onBeat = v or nil end
		})
		grid:Field({
			key = "musicOnBar",
			kind = "toggle",
			get = function() return m.onBar end,
			set = function(v) m.onBar = v or nil end
		})
	end

	local function Section()
		grid:Field({
			key = "musicSection",
			kind = "browse",
			browseTitle = L("dlguBrowseSection"),
			free = true,
			choices = function() return CAT.MusicSections(m.comp) end,
			get = function() return m.section end,
			set = function(v) m.section = EmptyToNil(v) end
		})
	end

	local op = m.op

	if (op == "play" or op == "blend") then
		Comp()
		Section()
		Volume()
		Fade(op == "blend" and 2 or 0)
		grid:Field({
			key = "musicLoop",
			kind = "toggle",
			get = function() return m.loop != false end,
			set = function(v) m.loop = v end
		})
		if (op == "blend") then
			Beats()
		end
	elseif (op == "section") then
		Comp()
		Section()
		Fade(0)
		Beats()
	elseif (op == "layer") then
		Comp()
		grid:Field({
			key = "musicLayer",
			kind = "browse",
			browseTitle = L("dlguBrowseLayer"),
			free = true,
			choices = function() return CAT.MusicLayers(m.comp) end,
			get = function() return m.layer end,
			set = function(v) m.layer = EmptyToNil(v) end
		})
		Volume()
		Fade(0)
	elseif (op == "stop") then
		Fade(0)
	end
end

function PANEL:HooksGrid(def, n, id)
	local grid = self:Grid(L("dlggLua"), "Lua")
	grid:SetIssueSource(function()
		if (HookBroken(n.onEnter) or HookBroken(n.onExit)) then return "bad" end
	end)

	grid:Note(L("dlgnLua"))
	grid:Body({
		key = "onEnter",
		rows = 3,
		markup = false,
		get = function() return n.onEnter end,
		set = function(v) n.onEnter = EmptyToNil(v) end
	})
	grid:Body({
		key = "onExit",
		rows = 3,
		markup = false,
		get = function() return n.onExit end,
		set = function(v) n.onExit = EmptyToNil(v) end
	})
end

function PANEL:NodeActions(def, n, id)
	local grid = self:Grid(L("dlggNodeActions"), "NodeActions")

	grid:Action(L("dlgbDuplicate"), "", function()
		if (IsValid(self.editor)) then
			self.editor:DuplicateNode(id)
		end
	end)
	grid:Action(L("dlgbDeleteNode"), "dgr", function()
		if (IsValid(self.editor)) then
			self.editor:DeleteNode(id)
		end
	end)
end

function PANEL:ShowDefinition(def, id)
	self.def, self.defID, self.nodeID = def, id, nil
	self.mode = "definition"
	self:Clear()

	if (!def) then
		self.headline = "—"
		self:Empty(L("dlguNoDialogue"), L("dlguNoDialogueSub"))

		return
	end

	self.headline = id or "—"

	local grid = self:Grid(L("dlggDefinition"), "Definition")
	grid:SetIssueSource(function()
		if (!istable(def.nodes) or !def.nodes[def.start]) then return "bad" end
	end)

	grid:Field({key = "id", kind = "static", mono = true, get = function() return id end})

	grid:Field({
		key = "defStart",
		kind = "browse",
		browseTitle = L("dlguBrowseStart"),
		choices = function() return CAT.Nodes(def) end,
		clearable = false,
		state = (!istable(def.nodes) or !def.nodes[def.start]) and "bad" or "on",
		get = function() return def.start end,
		set = function(v) def.start = EmptyToNil(v) end
	})

	grid:Field({
		key = "skippable",
		kind = "toggle",
		hint = L("dlgfDefSkippableD"),
		get = function() return def.skippable != false end,
		set = function(v) def.skippable = v end
	})

	grid:Field({
		key = "lockMovement",
		kind = "toggle",
		hint = L("dlgfLockMovementD"),
		get = function() return def.lockMovement != false end,
		set = function(v) def.lockMovement = v end
	})

	grid:Field({
		key = "presentation",
		kind = "pick",
		choices = CAT.Presentations,
		clearable = false,
		get = function() return def.presentation or "parley" end,
		set = function(v)
			def.presentation = (v == "comlink") and "comlink" or nil
			self:Rebuild()
		end
	})

	grid:Field({
		key = "accent",
		kind = "swatch",
		choices = CAT.Colors,
		placeholder = "purple",
		get = function() return def.accent or "purple" end,
		set = function(v) def.accent = v end
	})

	grid:Field({
		key = "defRegard",
		kind = "number",
		min = 0,
		max = 100,
		suffix = "%",
		get = function() return def.regard end,
		set = function(v) def.regard = v end
	})

	local portraits = self:Grid(L("dlggPortraitDefaults"), "PortraitDefaults")
	portraits:Field({
		key = "portraitFit",
		kind = "swatch",
		choices = CAT.Fits,
		placeholder = "cover",
		get = function() return def.portraitFit or "cover" end,
		set = function(v) def.portraitFit = (v == "stretch") and "stretch" or nil end
	})
	portraits:Field({
		key = "portraitZoom",
		kind = "number",
		min = 0.25,
		max = 4,
		decimals = 2,
		step = 0.05,
		get = function() return def.portraitZoom or 1 end,
		set = function(v) def.portraitZoom = (v and v != 1) and v or nil end
	})
	portraits:Field({
		key = "portraitX",
		kind = "number",
		min = -1,
		max = 1,
		decimals = 2,
		step = 0.05,
		get = function() return def.portraitX or 0 end,
		set = function(v) def.portraitX = (v and v != 0) and v or nil end
	})
	portraits:Field({
		key = "portraitY",
		kind = "number",
		min = -1,
		max = 1,
		decimals = 2,
		step = 0.05,
		get = function() return def.portraitY or 0 end,
		set = function(v) def.portraitY = (v and v != 0) and v or nil end
	})
	portraits:Note(L("dlgnPortraitDefault"))

	if (def.presentation == "comlink") then
		self:ContactGrid(def)
	end

	self:GroupGrid(def)

	local actions = self:Grid(L("dlggActions"), "Actions")
	actions:Action(L("dlgbExport"), "", function()
		if (IsValid(self.editor)) then
			self.editor:Export()
		end
	end)
	actions:Action(L("dlgbDeleteDialogue"), "dgr", function()
		if (IsValid(self.editor)) then
			self.editor:DeleteDialogue()
		end
	end)

	self:Tail()
end

function PANEL:ContactGrid(def)
	local grid = self:Grid(L("dlggContact"), "Contact")

	grid:Field({
		key = "contactOwn",
		kind = "toggle",
		get = function() return istable(def.contact) end,
		set = function(v)
			def.contact = v and (istable(def.contact) and def.contact or {}) or nil
			self:Rebuild()
		end
	})

	if (!istable(def.contact)) then
		grid:Note(L("dlgnContactAuto"))

		return
	end

	local contact = def.contact

	grid:Field({
		key = "contactName",
		lang = true,
		kind = "text",
		get = function() return contact.name end,
		set = function(v) contact.name = EmptyToNil(v) end
	})
	grid:Field({
		key = "contactRole",
		lang = true,
		kind = "text",
		get = function() return contact.role end,
		set = function(v) contact.role = EmptyToNil(v) end
	})
	grid:Field({
		key = "factAur",
		kind = "text",
		get = function() return contact.aur end,
		set = function(v) contact.aur = EmptyToNil(v) end
	})
	grid:Field({
		key = "contactFreq",
		kind = "text",
		get = function() return contact.freq end,
		set = function(v) contact.freq = EmptyToNil(v) end
	})
	grid:Field({
		key = "contactChannel",
		kind = "text",
		get = function() return contact.channel end,
		set = function(v) contact.channel = EmptyToNil(v) end
	})

	grid:Field({
		key = "contactModel",
		kind = "browse",
		browseTitle = L("dlguBrowseContactModel"),
		choices = function() return {} end,
		free = true,
		preview = "model",
		get = function() return contact.model end,
		set = function(v) contact.model = EmptyToNil(v) end
	})

	grid:Field({
		key = "contactSeq",
		kind = "browse",
		browseTitle = L("dlguBrowseAnim"),
		choices = function() return {} end,
		free = true,
		get = function() return contact.sequence end,
		set = function(v) contact.sequence = EmptyToNil(v) end
	})

	grid:Field({
		key = "typeSound",
		kind = "browse",
		browseTitle = L("dlguBrowseTypeSound"),
		choices = CAT.TypeSounds,
		free = true,
		display = function(v) return (v:match("([^/]+)$") or v):gsub("%.wav$", "") end,
		get = function() return contact.typeSound end,
		set = function(v) contact.typeSound = EmptyToNil(v) end
	})

	grid:Field({
		key = "camFov",
		kind = "number",
		min = 5,
		max = 90,
		get = function() return contact.fov end,
		set = function(v) contact.fov = v end
	})
	grid:Field({
		key = "camDist",
		kind = "number",
		min = 0.2,
		max = 4,
		decimals = 2,
		step = 0.05,
		get = function() return contact.camDist end,
		set = function(v) contact.camDist = v end
	})
	grid:Field({
		key = "camHeight",
		kind = "number",
		min = 0,
		max = 1,
		decimals = 2,
		step = 0.02,
		get = function() return contact.camHeight end,
		set = function(v) contact.camHeight = v end
	})
	grid:Field({
		key = "camYaw",
		kind = "number",
		min = -180,
		max = 180,
		get = function() return contact.camYaw end,
		set = function(v) contact.camYaw = v end
	})
	grid:Field({
		key = "camPitch",
		kind = "number",
		min = -60,
		max = 60,
		get = function() return contact.camPitch end,
		set = function(v) contact.camPitch = v end
	})

	grid:Note(L("dlgnCameraAuto"))
end

function PANEL:GroupGrid(def)
	local grid = self:Grid(L("dlggGroup"), "Group")

	grid:Field({
		key = "groupMode",
		kind = "toggle",
		get = function() return istable(def.group) end,
		set = function(v)
			def.group = v and (istable(def.group) and def.group or {
				radius = 256,
				maxParticipants = 4,
				decisionTime = 20,
				lineTime = 6,
				resolveTime = 3,
				checkTime = 25,
				rollMin = 1,
				rollMax = 100
			}) or nil
			self:Rebuild()
		end
	})

	if (!istable(def.group)) then
		grid:Note(L("dlgnSolo"))

		return
	end

	local g = def.group

	local function Num(fieldKey, key, min, max, suffix)
		grid:Field({
			key = fieldKey,
			kind = "number",
			min = min,
			max = max,
			suffix = suffix,
			allowEmpty = false,
			get = function() return g[key] != nil and g[key] or min end,
			set = function(v) g[key] = v or min end
		})
	end

	Num("groupRadius", "radius", 0, 1024)
	Num("groupMax", "maxParticipants", 1, 16)
	Num("groupDecision", "decisionTime", 0, 120, L("dlguUnitSeconds"))
	Num("groupCheck", "checkTime", 0, 120, L("dlguUnitSeconds"))
	Num("groupLine", "lineTime", 0, 60, L("dlguUnitSeconds"))
	Num("groupResolve", "resolveTime", 0, 30, L("dlguUnitSeconds"))
	Num("groupRollMin", "rollMin", 1, 100)
	Num("groupRollMax", "rollMax", 1, 100)

	grid:Field({
		key = "restrictCrew",
		kind = "toggle",
		get = function() return g.restrictToCrew end,
		set = function(v) g.restrictToCrew = v or nil end
	})
end

vgui.Register("ixDlgInspector", PANEL, "EditablePanel")
