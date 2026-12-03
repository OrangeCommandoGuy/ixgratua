local function GC() return ix.gratua end

local function UI() return ix.quest.editorUI end

local PANEL = {}

function PANEL:Init()
	self.scroll = self:Add("ixGratuaScroll")
	self.scroll:Dock(FILL)
	self.scroll:DockMargin(GC().ScaleW(70), GC().Scale(16), GC().ScaleW(70), GC().Scale(22))
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(11, 9, 8, 255)
	surface.DrawRect(0, 0, w, h)
end

function PANEL:Def()
	return IsValid(self.editor) and self.editor.def or nil
end

function PANEL:Restart()
	local def = self:Def()
	self.state = def and ix.quest:SimStart(def) or nil
	self:Rebuild()
end

function PANEL:AddHeader(text, aur)
	local gc = GC()
	local head = self.scroll:Add("EditablePanel")
	head:Dock(TOP)
	head:DockMargin(0, gc.Scale(8), 0, gc.Scale(6))
	head:SetTall(gc.Scale(30))
	head.Paint = function(_, w, h)
		gc.DrawText(
			text,
			gc.GetFont("disp", 22),
			0,
			h * 0.5,
			gc.colors.red,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
		if (aur and aur != "") then
			gc.DrawAurText(
				aur,
				gc.GetFont("aur", 11),
				UI().TextWidth(gc.GetFont("disp", 22), text) + gc.Scale(12),
				h * 0.62,
				gc.colors.txFaint,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)
		end
	end
end

function PANEL:AddCurrentCard()
	local gc = GC()
	local ui = UI()
	local def, state = self:Def(), self.state
	local node = (def and state and !state.done) and def.nodes[state.node] or nil

	local card = self.scroll:Add("EditablePanel")
	card:Dock(TOP)
	card:DockMargin(0, gc.Scale(4), 0, gc.Scale(8))
	card:SetTall(gc.Scale(72))
	card.Paint = function(_, w, h)
		local notch = gc.Notch(gc.Scale(12), "tr")

		if (state and state.done) then
			local win = state.result == "complete"
			local col = state.result == "error" and gc.colors.amber or (win and gc.colors.green or gc.colors.red)
			gc.DrawNotchedRect(0, 0, w, h, gc.WithAlpha(gc.colors.surface, 235), notch)
			gc.DrawNotchedBorder(0, 0, w, h, col, gc.Scale(2), notch)

			local label = state.result == "error" and L("questErrorLoop") or (win and L("questQuestComplete") or L("questBeatFail"))
			gc.DrawText(
				label,
				gc.GetFont("disp", 24),
				gc.Scale(18),
				h * 0.40,
				col,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)

			gc.DrawText(
				L("questNodeSRestartToRepeat", tostring(state.node or "—")),
				gc.GetFont("cond", 14),
				gc.Scale(18),
				h * 0.72,
				gc.colors.txDim,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)

			return
		end

		if (!node) then
			gc.DrawNotchedRect(0, 0, w, h, gc.WithAlpha(gc.colors.surface, 235), notch)
			gc.DrawText(
				L("questNoActiveNode"),
				gc.GetFont("label", 18),
				gc.Scale(18),
				h * 0.5,
				gc.colors.txDim,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)

			return
		end

		local kind = node.type or "objective"
		local accent = ui.NodeColor(kind)
		gc.DrawNotchedRect(0, 0, w, h, gc.WithAlpha(gc.colors.surface, 235), notch)
		gc.DrawNotchedBorder(0, 0, w, h, gc.WithAlpha(accent, 210), gc.Scale(2), notch)

		surface.SetDrawColor(accent)
		surface.DrawRect(0, 0, gc.Scale(5), h)

		gc.DrawText(
			L("questCurrentNodeS", ui.NodeLabel(kind)),
			gc.GetFont("sub", 12),
			gc.Scale(18),
			h * 0.28,
			accent,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		gc.DrawText(
			ui.Ellipsize(tostring(node.title or state.node), gc.GetFont("label", 20), w - gc.Scale(40)),
			gc.GetFont("label", 20),
			gc.Scale(18),
			h * 0.62,
			gc.colors.tx,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	if (node and (node.type or "objective") == "objective") then
		local subs = ix.quest:GetObjectiveList(node)
		local schema = IsValid(self.editor) and self.editor.objectives or {}
		local questName = (IsValid(self.editor) and self.editor.def and self.editor.def.name) or ""

		for _, sub in ipairs(subs) do
			local name = (schema[sub.objective] and schema[sub.objective].name) or sub.objective or "—"

			local desc = sub.description
			if (desc and desc != "") then
				desc = ix.quest:FormatDescription(
					desc,
					0,
					tonumber(sub.args and sub.args.count) or 1,
					questName
				)
			end

			local row = self.scroll:Add("EditablePanel")
			row:Dock(TOP)
			row:DockMargin(gc.Scale(14), 0, 0, gc.Scale(2))
			row:SetTall(gc.Scale(22))
			row.Paint = function(_, w, h)
				gc.DrawText(
					"• "..name..(sub.optional and L("questOpt") or ""),
					gc.GetFont("cond", 15),
					0,
					h * 0.5,
					gc.colors.txDim,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_CENTER
				)
				if (desc and desc != "") then
					gc.DrawText(
						ui.Ellipsize(tostring(desc), gc.GetFont("cond", 14), w * 0.5),
						gc.GetFont("cond", 14),
						w,
						h * 0.5,
						gc.colors.txFaint,
						TEXT_ALIGN_RIGHT,
						TEXT_ALIGN_CENTER
					)
				end
			end
		end
	end
end

function PANEL:AddStateRow(label, valueText, accent, onClick)
	local gc = GC()
	local row = self.scroll:Add("EditablePanel")
	row:Dock(TOP)
	row:DockMargin(0, gc.Scale(2), 0, gc.Scale(2))
	row:SetTall(gc.Scale(30))
	row:SetCursor("hand")
	row.OnMousePressed = function() onClick() end
	row.Paint = function(pnl, w, h)
		local notch = gc.Notch(gc.Scale(7), "tr")
		gc.DrawNotchedRect(0, 0, w, h, gc.WithAlpha(gc.colors.surface, 220), notch)
		gc.DrawNotchedBorder(
			0,
			0,
			w,
			h,
			pnl:IsHovered() and gc.WithAlpha(accent, 200) or gc.WithAlpha(accent, 90),
			math.max(1, gc.Scale(1)),
			notch
		)

		gc.DrawText(
			UI().Ellipsize(tostring(label), gc.GetFont("cond", 15), w * 0.6),
			gc.GetFont("cond", 15),
			gc.Scale(10),
			h * 0.5,
			gc.colors.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		gc.DrawText(
			tostring(valueText),
			gc.GetFont("sub", 14),
			w - gc.Scale(12),
			h * 0.5,
			accent,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	end
end

function PANEL:EditVariable(spec)
	local gc = GC()
	local state = self.state
	if (!state) then return end

	local key = spec.key
	local cur = state.vars[key]

	if (spec.type == "bool") then
		state.vars[key] = !(cur == true)
		self:Rebuild()

		return
	end

	UI().Prompt(L("questSNewValue", key), tostring(cur == nil and "" or cur), function(v)
		if (!IsValid(self) or !self.state) then return end
		self.state.vars[key] = ix.quest:CoerceVariableValue(spec.type, v)
		self:Rebuild()
	end)
end

function PANEL:EditScalar(key)
	local state = self.state
	if (!state) then return end

	local spec = ix.quest.SIM_SCALARS[key] or {}
	state.world = istable(state.world) and state.world or {}
	local cur = state.world[key]

	UI().Prompt(L("questSNewValue", key), tostring(cur == nil and "" or cur), function(v)
		if (!IsValid(self) or !self.state) then return end
		local n = tonumber(v)
		if (n == nil) then return end
		if (spec.min) then
			n = math.max(spec.min, n)
		end

		if (spec.max) then
			n = math.min(spec.max, n)
		end

		self.state.world = istable(self.state.world) and self.state.world or {}
		self.state.world[key] = n
		self:Rebuild()
	end)
end

function PANEL:Rebuild()
	self.scroll:Clear()

	local gc = GC()
	local def = self:Def()
	if (!def) then
		self:AddHeader(L("questSimulator"), L("questNoQuest2"))

		return
	end

	if (!self.state) then
		self.state = ix.quest:SimStart(def)
	end

	local state = self.state

	local status = state.done
		and (state.result == "complete" and L("storyAdminOutcomeCompleted")
			or (state.result == "fail" and L("storyAdminOutcomeFailed") or L("dlguTagError")))
		or L("questInProgress")
	self:AddHeader(L("questSimulatorS", tostring(IsValid(self.editor) and self.editor.currentID or "")), status)

	local controls = self.scroll:Add("EditablePanel")
	controls:Dock(TOP)
	controls:DockMargin(0, gc.Scale(2), 0, gc.Scale(6))
	controls:SetTall(gc.Scale(46))

	local step = controls:Add("ixGratuaButton")
	step:Dock(LEFT)
	step:DockMargin(0, 0, gc.Scale(8), 0)
	step:SetWide(gc.ScaleW(220))
	step:SetButtonStyle(state.done and "outline" or "solid")
	step:SetAccent(state.done and gc.colors.txFaint or gc.colors.red)
	step:SetActiveText(state.done and L("questComplete") or L("questRunStage"))
	step.DoClick = function()
		if (!self.state or self.state.done) then return end
		ix.quest:SimAdvance(def, self.state)
		self:Rebuild()
	end

	local restart = controls:Add("ixGratuaButton")
	restart:Dock(LEFT)
	restart:DockMargin(0, 0, gc.Scale(8), 0)
	restart:SetWide(gc.ScaleW(150))
	restart:SetButtonStyle("outline")
	restart:SetAccent(gc.colors.redMid)
	restart:SetActiveText(L("questRestart"))
	restart.DoClick = function() self:Restart() end

	if (!state.done and ix.quest:SimNodeHasTimer(def, state.node)) then
		local tout = controls:Add("ixGratuaButton")
		tout:Dock(LEFT)
		tout:SetWide(gc.ScaleW(180))
		tout:SetButtonStyle("outline")
		tout:SetAccent(gc.colors.redMid)
		tout:SetActiveText(L("questTimeIsUp"))
		tout.DoClick = function()
			ix.quest:SimTimeout(def, self.state)
			self:Rebuild()
		end
	end

	local cov = ix.quest:SimCoverage(def)
	local covRow = self.scroll:Add("EditablePanel")
	covRow:Dock(TOP)
	covRow:DockMargin(0, 0, 0, gc.Scale(4))
	covRow:SetTall(gc.Scale(20))
	covRow.Paint = function(_, w, h)
		local txt = L(
			"questNodesCoverage",
			cov.reachable,
			cov.total,
			cov.complete,
			cov.fail,
			#cov.unreachable > 0 and L("questUnreachableS", table.concat(cov.unreachable, ", ")) or ""
		)
		gc.DrawText(
			UI().Ellipsize(txt, gc.GetFont("cond", 14), w),
			gc.GetFont("cond", 14),
			0,
			h * 0.5,
			#cov.unreachable > 0 and gc.colors.amber or gc.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	self:AddCurrentCard()

	if (istable(def.variables) and #def.variables > 0) then
		self:AddHeader(L("eventVariables"), L("questClickEdit"))

		for _, spec in ipairs(def.variables) do
			if (isstring(spec.key) and spec.key != "") then
				local val = state.vars[spec.key]
				local accent = (spec.type == "bool") and (val == true and gc.colors.green or gc.colors.redMid) or gc.colors.cyan
				self:AddStateRow(
					spec.key.." · "..(spec.type or "?"),
					val == nil and "—" or tostring(val),
					accent,
					function()
						self:EditVariable(spec)
					end
				)
			end
		end
	end

	local scalars = ix.quest:SimCollectScalars(def)
	if (#scalars > 0) then
		self:AddHeader(L("storyAdminSubState"), L("questOfflineValuesClickEdit"))

		for _, s in ipairs(scalars) do
			local val = state.world and state.world[s.key]
			self:AddStateRow(
				L(s.label).." · "..s.key,
				val == nil and "—" or tostring(val),
				gc.colors.amber,
				function()
					self:EditScalar(s.key)
				end
			)
		end
	end

	local assumptions = ix.quest:SimCollectAssumptions(def)
	if (#assumptions > 0) then
		self:AddHeader(L("questAssumptions"), L("questOfflineConditionsClickYesNo"))

		for _, a in ipairs(assumptions) do
			local yes = ix.quest:SimAssume(state, a.key)
			self:AddStateRow(
				L(a.label),
				yes and L("gcYes") or L("gcNo"),
				yes and gc.colors.green or gc.colors.redMid,
				function()
					state.assume[a.key] = !yes
					self:Rebuild()
				end
			)
		end
	end

	self:AddHeader(L("questTurn"), "TRACE")
	local logPanel = self.scroll:Add("EditablePanel")
	logPanel:Dock(TOP)
	logPanel:DockMargin(0, gc.Scale(2), 0, gc.Scale(10))
	local lines = istable(state.log) and state.log or {}
	local lineH = gc.Scale(20)
	logPanel:SetTall(math.max(lineH, lineH * #lines + gc.Scale(8)))
	logPanel.Paint = function(_, w, h)
		surface.SetDrawColor(gc.WithAlpha(gc.colors.surface, 200))
		surface.DrawRect(0, 0, w, h)

		local f = gc.GetFont("cond", 14)

		for i, line in ipairs(lines) do
			local indented = string.sub(line, 1, 2) == "  "
			gc.DrawText(
				UI().Ellipsize(line, f, w - gc.Scale(16)),
				f,
				gc.Scale(8),
				(i - 0.5) * lineH + gc.Scale(4),
				indented and gc.colors.txFaint or gc.colors.txDim,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)
		end
	end
end

vgui.Register("ixQuestSimulator", PANEL, "EditablePanel")
