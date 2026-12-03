local gc = ix.gratua
local function UI() return ix.event.editorUI end

local function KindOf(n) return ix.event.NodeKind(n) or "start" end

local F_IN, F_OUT, F_BT, F_BF = 0.16, 0.5, 0.16, 0.86

local NODE = {}

function NODE:HasIssue()
	local n = self:GetNode()
	if (!n) then return false end

	local nodes = self.graph.def.nodes
	local kind = KindOf(n)

	if (UI().IsBranching(kind)) then
		local br = n.branch or {}
		return (br.t and !nodes[br.t]) or (br.f and !nodes[br.f]) or (!br.t and !br.f)
	elseif (!UI().IsTerminal(kind)) then
		return n.next != nil and !nodes[n.next]
	end

	return false
end

function NODE:RefHeight()
	local n = self:GetNode()
	if (!n or !IsValid(self.graph)) then return 120 end
	return self.graph:NodeHeight(n)
end

function NODE:Tags(n, kind)
	local t = {}

	if (UI().IsBranching(kind)) then
		t[#t + 1] = {text = "ƒ cond", accent = UI().violet}
	end

	return t
end

function NODE:NumBadge(n)
	if (n.num) then return tostring(n.num) end
	if (n._badgeNum) then return tostring(n._badgeNum) end
	return "·"
end

function NODE:PortAtCursor()
	local mx, my = self:CursorPos()
	local w, h = self:GetSize()
	if (mx < w - gc.Scale(16)) then return nil end

	local n = self:GetNode()
	if (!n) then return nil end
	local kind = KindOf(n)
	if (UI().IsTerminal(kind)) then return nil end

	if (UI().IsBranching(kind)) then
		if (math.abs(my - h * F_BT) <= h * 0.14) then return "t" end
		if (math.abs(my - h * F_BF) <= h * 0.14) then return "f" end
		return nil
	end

	if (math.abs(my - h * F_OUT) <= h * 0.3) then return "single" end
	return nil
end

function NODE:GetContextItems()
	local ed = self.graph.editor
	if (!IsValid(ed)) then return end
	local id = self.nodeID
	local items = {}
	local isStop = KindOf(self:GetNode()) == "onStop"

	if (ed.def.start != id and !isStop) then
		items[#items + 1] = {
			text = L("eventMakeStartNode"),
			accent = gc.colors.green,
			fn = function() ed:SetStartNode(id) end
		}
	end

	items[#items + 1] = {
		text = L("eventTestEvent"),
		accent = gc.colors.green,
		fn = function() ed:PlayTest() end
	}
	if (!isStop) then
		items[#items + 1] = {
			text = L("eventDuplicate"),
			fn = function() ed:DuplicateNode(id) end
		}
	end

	items[#items + 1] = {
		text = L("eventDeleteNode"),
		accent = gc.colors.red,
		fn = function() ed:DeleteNode(id) end
	}

	return items
end

function NODE:PaintCard(w, h)
	local n = self:GetNode()
	if (!n) then return end

	local kind = KindOf(n)
	local accent = UI().NodeColor(kind)
	local accDim = UI().CatColorDim(UI().CategoryOf(kind))
	local issue = self:HasIssue()
	local s = h / self:RefHeight()
	local function S(px) return px * s end

	if (kind == "start" or kind == "onStop") then
		self.selFrac = gc.Approach(self.selFrac, self.graph.selected == self.nodeID and 1 or 0, gc.PRESS_SPEED)
		gc.DrawStartChevron(0, 0, w - S(10), h, UI().KindTitle(kind))
		self:PaintPorts(w, h, n, kind, gc.colors.green)

		return
	end

	self:PaintCardShell(w, h, {
		accent = accent,
		border = accDim,
		issue = issue,
		notch = gc.Notch(S(14), "trbl")
	})

	local headH = S(40)
	surface.SetDrawColor(accDim.r, accDim.g, accDim.b, accDim.a or 255)
	surface.DrawRect(0, headH, w, 1)

	local catTxt = UI().NodeLabelEN(kind)
	local catFont = gc.GetFontExact("label", S(11))
	surface.SetFont(catFont)
	local ctw = surface.GetTextSize(catTxt)
	local badgeW = ctw + S(14)
	gc.DrawNotchedRect(S(11), S(11), badgeW, S(18), accent, gc.Notch(S(4), "bl"))
	gc.DrawText(
		catTxt,
		catFont,
		S(11) + badgeW * 0.5,
		S(20),
		gc.colors.ink,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	gc.DrawText(
		UI().Ellipsize(self.nodeID, gc.GetFontExact("cond", S(12)), w - S(24) - badgeW - S(30)),
		gc.GetFontExact("cond", S(12)),
		S(11) + badgeW + S(8),
		S(20),
		gc.colors.tx,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	local nb = self:NumBadge(n)
	local nbX, nbY, nbS = w - S(28), S(9), S(22)
	gc.DrawNotchedBorder(nbX, nbY, nbS, nbS, accDim, math.max(1, S(1)), gc.Notch(S(6), "all"))
	gc.DrawText(
		nb,
		gc.GetFontExact("disp", S(12)),
		nbX + nbS * 0.5,
		nbY + nbS * 0.5,
		accent,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	local pad = S(14)
	local y = headH + S(9)
	gc.DrawText(
		UI().KindTitle(kind),
		gc.GetFontExact("disp", S(18)),
		pad,
		y,
		gc.colors.tx,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	y = y + S(24)

	if (n.desc and n.desc != "") then
		local dfont = gc.GetFontExact("cond", S(12))
		local lines = ix.gratua.editor.TruncLines(n.desc, dfont, w - pad * 2, 2)
		for _, line in ipairs(lines) do
			gc.DrawText(line, dfont, pad, y, gc.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
			y = y + S(14)
		end

		y = y + S(2)
	else
		y = y + S(6)
	end

	local ffont = gc.GetFontExact("cond", S(11))
	local vfont = gc.GetFontExact("cond", S(12))

	for _, f in ipairs(UI().NodeFields(n, kind, 3)) do
		gc.DrawText(
			string.upper(f.k),
			ffont,
			pad,
			y + S(2),
			gc.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)

		local vv = UI().Ellipsize(f.v, vfont, w * 0.42)
		gc.DrawText(vv, vfont, w - pad, y + S(1), gc.colors.tx, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

		surface.SetDrawColor(accent.r, accent.g, accent.b, 55)
		local dotStep = math.max(2, S(4))
		for dx = pad + S(64), w - pad - w * 0.30, dotStep do
			surface.DrawRect(dx, y + S(8), math.max(1, S(1.5)), 1)
		end

		y = y + S(17)
	end

	if (istable(n.refs) and #n.refs > 0) then
		local ed = self.graph.editor
		local x = pad
		for _, rid in ipairs(n.refs) do
			local ent = (IsValid(ed) and ed.FindEntity) and ed:FindEntity(rid) or nil
			local miss = !ent
			local chipCol = miss and gc.colors.red or accent
			local label = rid
			local numTxt = tostring((ent and (ent.num or ent._badgeNum)) or "!")

			local rf = gc.GetFontExact("cond", S(11))
			surface.SetFont(rf)
			local bs = S(14)
			local rw = surface.GetTextSize(label) + bs + S(14)
			gc.DrawNotchedBorder(
				x,
				y,
				rw,
				S(16),
				gc.WithAlpha(chipCol, miss and 200 or 120),
				1,
				gc.Notch(S(3), "tr")
			)
			gc.DrawNotchedRect(x + S(1), y + S(1), bs, S(14), chipCol, gc.Notch(S(3), "tr"))
			gc.DrawText(
				numTxt,
				gc.GetFontExact("disp", S(9)),
				x + S(1) + bs * 0.5,
				y + S(8),
				gc.colors.ink,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)
			gc.DrawText(label, rf, x + bs + S(7), y + S(8), chipCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

			x = x + rw + S(5)
			if (x > w - pad) then break end
		end

		y = y + S(24)
	end

	local tags = self:Tags(n, kind)
	if (tags[1]) then
		local x = pad
		local tf = gc.GetFontExact("cond", S(10))
		for _, tag in ipairs(tags) do
			surface.SetFont(tf)
			local tw = surface.GetTextSize(tag.text) + S(10)
			gc.DrawNotchedBorder(x, y, tw, S(15), gc.WithAlpha(tag.accent, 110), 1, nil)
			gc.DrawText(
				tag.text,
				tf,
				x + tw * 0.5,
				y + S(8),
				tag.accent,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)
			x = x + tw + S(5)
		end
	end

	self:PaintPorts(w, h, n, kind, accent)
end

function NODE:PaintPorts(w, h, n, kind, accent)
	local r = gc.Scale(6)
	local sel = self.selFrac or 0

	if (self.graph.def.start != self.nodeID and kind != "onStop") then
		gc.DrawPort(0, h * F_IN, r, accent, "in")
	end

	if (UI().IsTerminal(kind)) then
		gc.DrawPort(w, h * F_OUT, r, nil, "term")

		return
	end

	if (UI().IsBranching(kind)) then
		local br = n.branch or {}
		gc.DrawPort(w, h * F_BT, r, gc.colors.green, br.t and "out" or "in", br.t and sel or 0)
		gc.DrawPort(w, h * F_BF, r, gc.colors.red, br.f and "out" or "in", br.f and sel or 0)

		local lf = gc.GetFontExact("cond", math.max(9, h * 0.075))
		gc.DrawText(
			L("gcYes"),
			lf,
			w - gc.Scale(12),
			h * F_BT,
			br.t and gc.colors.green or gc.colors.txFaint,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)

		gc.DrawText(
			L("gcNo"),
			lf,
			w - gc.Scale(12),
			h * F_BF,
			br.f and gc.colors.red or gc.colors.txFaint,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	else
		gc.DrawPort(
			w,
			h * F_OUT,
			r,
			n.next and accent or gc.colors.txFaint,
			n.next and "out" or "in",
			n.next and sel or 0
		)
	end
end

vgui.Register("ixEventNode", NODE, "ixGratuaGraphNode")

local PANEL = {}

PANEL.nodeClass = "ixEventNode"
PANEL.nodeW = 246
PANEL.inPortFrac = F_IN
PANEL.noStartMarker = true

function PANEL:NodeHeight(n)
	local kind = KindOf(n)
	if (kind == "start" or kind == "onStop") then return 52 end

	local h = 40 + 26
	h = h + (n.desc and n.desc != "" and 30 or 8)

	local fields = UI().NodeFields(n, kind, 3)
	h = h + #fields * 17

	if (istable(n.refs) and #n.refs > 0) then
		h = h + 24
	end

	if (UI().IsBranching(kind)) then
		h = h + 18 + 24
	end

	return math.max(112, h + 12)
end

function PANEL:KeyFor() return nil end

function PANEL:EmptyText() return L("eventNoEvent") end

function PANEL:HintText()
	return L("eventLmbPanShiftBoxSelect")
end

function PANEL:PaintGrid(w, h)
	local step = 44 * self.scale
	if (step < 14) then return end
	local c = gc.colors.red
	surface.SetDrawColor(c.r, c.g, c.b, 12)

	for x = self.tx % step, w, step do
		surface.DrawLine(x, 0, x, h)
	end

	for y = self.ty % step, h, step do
		surface.DrawLine(0, y, w, y)
	end
end

function PANEL:GetOutPorts(id, n, ax, ay, aw, ah)
	local kind = KindOf(n)
	if (UI().IsTerminal(kind)) then return {} end

	local accent = (kind == "start" or kind == "onStop") and gc.colors.green or UI().NodeColor(kind)

	if (UI().IsBranching(kind)) then
		local br = n.branch or {}

		return {
			{
				x = ax + aw,
				y = ay + ah * F_BT,
				opt = "t",
				target = br.t,
				color = gc.colors.green
			},
			{
				x = ax + aw,
				y = ay + ah * F_BF,
				opt = "f",
				target = br.f,
				color = gc.WithAlpha(gc.colors.red, 200)
			}
		}
	end

	return {
		{
			x = ax + aw,
			y = ay + ah * F_OUT,
			opt = nil,
			target = n.next,
			color = accent
		}
	}
end

function PANEL:OpenCanvasMenu()
	local ed = self.editor
	if (IsValid(ed)) then
		ed:OpenAddMenu()
	end
end

function PANEL:ApplyConnect(fromId, opt, targetId)
	if (!fromId or fromId == targetId or !self.def or !self.def.nodes[fromId]) then return end

	local target = self.def.nodes[targetId]
	if (targetId and (!target or KindOf(target) == "onStop")) then return end

	local n = self.def.nodes[fromId]
	if (opt == "t" or opt == "f") then
		n.branch = n.branch or {}
		n.branch[opt] = targetId
	else
		n.next = targetId
	end

	if (IsValid(self.editor)) then
		self.editor:MarkDirty(true)
		self.editor:RefreshScene()

		if (self.selected == fromId) then
			self.editor.inspector:SetNode(self.def, fromId)
		end
	end
end

vgui.Register("ixEventGraph", PANEL, "ixGratuaGraph")
