local GC = ix.gratua
local OPS = ix.dlgops

local C, A = OPS.C, OPS.A
local UI = ix.dialogues.editorUI

local HEAD_H, OPT_ROW = 128, 30

local function OptBand(h, count)
	local total = HEAD_H + math.max(1, count) * OPT_ROW
	local scale = h / total

	return HEAD_H * scale, OPT_ROW * scale, scale
end

local NODE = {}

function NODE:IsDecision()
	local n = self:GetNode()

	return n != nil and istable(n.options) and #n.options > 0
end

function NODE:PortAtCursor()
	local mx, my = self:CursorPos()
	local w, h = self:GetSize()
	if (mx < w - GC.Scale(18)) then return nil end

	local n = self:GetNode()
	if (!n) then return nil end

	if (istable(n.options) and #n.options > 0) then
		local top, rowH = OptBand(h, #n.options)

		for i = 1, #n.options do
			if (math.abs(my - (top + (i - 0.5) * rowH)) <= rowH * 0.5) then return i end
		end

		return nil
	end

	if (math.abs(my - h * 0.5) <= h * 0.22) then return "line" end

	return nil
end

function NODE:GetContextItems()
	local ed = self.graph.editor
	if (!IsValid(ed)) then return end

	local id = self.nodeID
	local n = self:GetNode()
	local items = {}

	if (ed.def.start != id) then
		items[#items + 1] = {
			text = L("dlgbMakeStart"),
			accent = C.green,
			fn = function() ed:SetStartNode(id) end
		}
	end

	items[#items + 1] = {text = L("dlgbDuplicate"), fn = function() ed:DuplicateNode(id) end}
	if (istable(n.options)) then
		items[#items + 1] = {
			text = L("dlgbAddAnswer"),
			accent = C.amber,
			fn = function() ed:AddOptionTo(id) end
		}
	end

	items[#items + 1] = {
		text = L("dlgbDeleteNode"),
		accent = C.red,
		fn = function() ed:DeleteNode(id) end
	}

	return items
end

function NODE:Dangles(target)
	local nodes = self.graph.def and self.graph.def.nodes

	return target and target != "" and !target:find(":", 1, true) and !(nodes and nodes[target])
end

function NODE:HasIssue(n, dec)
	if (dec) then
		for _, o in ipairs(n.options) do
			if (self:Dangles(o.next)) then return true end
			if (istable(o.check) and istable(o.check.to)
				and (self:Dangles(o.check.to.ok) or self:Dangles(o.check.to.fail))) then return true end
		end

		return false
	end

	return self:Dangles(n.next)
end

function NODE:PaintCard(w, h)
	local n = self:GetNode()
	if (!n) then return end

	local dec = self:IsDecision()
	local isStart = self.graph.def.start == self.nodeID
	local accent = dec and C.amber or C.cyan
	local issue = self:HasIssue(n, dec)

	if (self:IsCompact()) then
		self:PaintCompactCard(w, h, accent, self.nodeID, issue, dec and #n.options or 0)

		return
	end

	local base = OptBand(h, dec and #n.options or 0)

	self:PaintCardShell(w, h, {
		accent = accent,
		issue = issue,
		notch = GC.Notch(math.max(2, h * 0.04), "trbl"),
		headerH = base * 0.20
	})

	local pad = w * 0.05

	local spCol = UI.NamedColor(n.speakerColor)
	local dot = base * 0.055

	surface.SetDrawColor(spCol)
	surface.DrawRect(pad, base * 0.115 - dot * 0.5, dot, dot)

	local spFont = GC.GetFontExact("label", base * 0.108)
	local spX = pad + dot + w * 0.022
	local kindFont = GC.GetFontExact("sub", base * 0.072)
	local kindText = dec and L("dlguAnswersShort", #n.options) or L("dlguKindLine")
	local kindW = GC.editor.TextWidth(kindFont, kindText) + w * 0.03

	GC.DrawText(
		OPS.Fit(
			(ix.dialogues:LocValue(n.speaker) != "" and ix.dialogues:LocValue(n.speaker) or L("dlgpYou")),
			spFont,
			w - spX - pad - kindW
		),
		spFont,
		spX,
		base * 0.115,
		spCol,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	GC.DrawText(
		kindText,
		kindFont,
		w - pad,
		base * 0.115,
		A("txFaint", 200),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)

	local idFont = GC.GetFontExact("cond", base * 0.076)
	local markW = 0

	if (isStart) then
		local mark = "● "..L("dlguTagStart")
		GC.DrawText(mark, idFont, w - pad, base * 0.215, C.green, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		markW = GC.editor.TextWidth(idFont, mark) + w * 0.03
	elseif (n.endNode) then
		local mark = "● "..L("dlguTagFinal")
		GC.DrawText(mark, idFont, w - pad, base * 0.215, C.red, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		markW = GC.editor.TextWidth(idFont, mark) + w * 0.03
	end

	GC.DrawText(
		OPS.Fit(self.nodeID, idFont, w - pad * 2 - markW),
		idFont,
		pad,
		base * 0.215,
		A("txFaint", 220),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	surface.SetDrawColor(A("red", 40))
	surface.DrawRect(pad, base * 0.285, w - pad * 2, math.max(1, h * 0.004))

	local bodyFont = GC.GetFontExact("body", base * 0.082)
	local body = string.Trim(ix.dialogues.StripMarkup(ix.dialogues:LocValue(n.text)))

	if (body == "") then
		GC.DrawText(
			L("dlguEmptyLine"),
			bodyFont,
			pad,
			base * 0.34,
			A("txFaint", 160),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
	else
		for i, line in ipairs(GC.editor.TruncLines(body, bodyFont, w - pad * 2, 3)) do
			GC.DrawText(
				line,
				bodyFont,
				pad,
				base * (0.34 + (i - 1) * 0.093),
				C.txDim,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)
		end
	end

	local tags = {}
	if (n.sound and n.sound != "") then
		tags[#tags + 1] = L("dlguCarryVO")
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

	if (n.gesture and n.gesture != "") then
		tags[#tags + 1] = L("dlguCarryGesture")
	end

	if (n.speakerPortrait and n.speakerPortrait != "") then
		tags[#tags + 1] = L("dlguCarryPortrait")
	end

	if ((n.onEnter and n.onEnter != "") or (n.onExit and n.onExit != "")) then
		tags[#tags + 1] = L("dlguCarryLua")
	end

	if (n.notes and n.notes != "") then
		tags[#tags + 1] = L("dlguCarryNotes")
	end

	if (#tags > 0) then
		local tagFont = GC.GetFontExact("sub", base * 0.062)
		GC.DrawText(
			OPS.Fit(table.concat(tags, " · "), tagFont, w - pad * 2),
			tagFont,
			pad,
			base * 0.66,
			A("txFaint", 210),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	if (dec) then
		local top, rowH = OptBand(h, #n.options)
		local optFont = GC.GetFontExact("cond", rowH * 0.46)
		local optX = pad + w * 0.03
		local optMax = w - optX - w * 0.05

		for i, opt in ipairs(n.options) do
			local y = top + (i - 1) * rowH
			local isCheck = istable(opt.check)
			local to = isCheck and istable(opt.check.to) and opt.check.to or nil
			local wired = opt.next or (to and (to.ok or to.fail))

			if (i % 2 == 0) then
				surface.SetDrawColor(A("red", 10))
				surface.DrawRect(pad, y, w - pad * 2, rowH)
			end

			surface.SetDrawColor(UI.AlignColor(opt.align))
			surface.DrawRect(pad, y + rowH * 0.22, math.max(1, w * 0.009), rowH * 0.56)

			local label = string.Trim(ix.dialogues.StripMarkup(ix.dialogues:LocValue(opt.text)))
			if (label == "") then
				label = L("dlguEmptyLine")
			end

			if (isCheck) then
				label = "⚄ "..label
			end

			GC.DrawText(
				OPS.Fit(i..". "..label, optFont, optMax),
				optFont,
				optX,
				y + rowH * 0.5,
				wired and C.tx or A("txFaint", 200),
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)

			if (isCheck) then
				GC.DrawPort(
					w,
					y + rowH * 0.32,
					GC.Scale(5),
					(to and to.ok) and C.green or A("txFaint", 200),
					(to and to.ok) and "out" or "in"
				)

				GC.DrawPort(
					w,
					y + rowH * 0.68,
					GC.Scale(5),
					(to and to.fail) and C.red or A("txFaint", 200),
					(to and to.fail) and "out" or "in"
				)
			else
				GC.DrawPort(
					w,
					y + rowH * 0.5,
					GC.Scale(5),
					opt.next and C.amber or A("txFaint", 200),
					opt.next and "out" or "in"
				)
			end
		end
	else
		GC.DrawPort(w, h * 0.5, GC.Scale(5), n.next and C.cyan or A("txFaint", 200), n.next and "out" or "in")
	end

	self:PaintInPort(w, h, C.tx)
end

vgui.Register("ixDlgCard", NODE, "ixGratuaGraphNode")

local PANEL = {}

PANEL.nodeClass = "ixDlgCard"
PANEL.nodeW = 320
PANEL.inPortFrac = 0.115

function PANEL:NodeHeight(n)
	if (istable(n.options) and #n.options > 0) then
		return HEAD_H + #n.options * OPT_ROW
	end

	return HEAD_H
end

function PANEL:EmptyText() return L("dlguCanvasEmpty") end

function PANEL:HintText() return L("dlguCanvasHint") end

function PANEL:GetOutPorts(id, n, ax, ay, aw, ah)
	local ports = {}

	if (istable(n.options) and #n.options > 0) then
		local top, rowH = OptBand(ah, #n.options)

		for i, opt in ipairs(n.options) do
			if (istable(opt.check)) then
				local to = istable(opt.check.to) and opt.check.to or {}
				local ry = ay + top + (i - 1) * rowH
				ports[#ports + 1] = {
					x = ax + aw,
					y = ry + rowH * 0.32,
					opt = i,
					target = to.ok,
					color = C.green
				}
				ports[#ports + 1] = {
					x = ax + aw,
					y = ry + rowH * 0.68,
					opt = -i,
					target = to.fail,
					color = C.red
				}
			else
				ports[#ports + 1] = {
					x = ax + aw,
					y = ay + top + (i - 0.5) * rowH,
					opt = i,
					target = opt.next,
					color = C.amber
				}
			end
		end
	else
		ports[#ports + 1] = {x = ax + aw, y = ay + ah * 0.5, opt = nil, target = n.next, color = C.cyan}
	end

	return ports
end

function PANEL:ApplyConnect(fromId, optIndex, targetId)
	if (!fromId or fromId == targetId or !self.def or !self.def.nodes[fromId]) then return end
	if (targetId and !self.def.nodes[targetId]) then return end

	local n = self.def.nodes[fromId]

	if (optIndex) then
		local opt = n.options and n.options[math.abs(optIndex)]

		if (opt) then
			if (istable(opt.check)) then
				opt.check.to = istable(opt.check.to) and opt.check.to or {}
				if (optIndex < 0) then
					opt.check.to.fail = targetId
				else
					opt.check.to.ok = targetId
				end
			else
				opt.next = targetId
			end
		end
	else
		n.next = targetId
	end

	if (IsValid(self.editor)) then
		self.editor:MarkDirty(true)
		if (self.selected == fromId) then
			self.editor.inspector:SetNode(self.def, fromId)
		end
	end
end

vgui.Register("ixDlgCanvas", PANEL, "ixGratuaGraph")
