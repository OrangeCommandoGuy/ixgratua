local GC = ix.gratua
local ss = ix.storyops.ss
local PALETTE = ix.storyops.palette
local C, A = ix.storyops.C, ix.storyops.A
local Over = ix.storyops.Over
local DrawTracked, TrackedWidth = ix.storyops.DrawTracked, ix.storyops.TrackedWidth
local Hover, Press, Enter = ix.storyops.Hover, ix.storyops.Press, ix.storyops.Enter
local Clamp = ix.storyops.Clamp

local PANEL = ix.storyops.PANEL
local SUBTABS = ix.storyops.SUBTABS
local PHASE_PHRASE = ix.storyops.PHASE_PHRASE
local OUTCOME_PHRASE = ix.storyops.OUTCOME_PHRASE
local clockText = ix.storyops.ClockText
local dateText = ix.storyops.DateText

local FIELD_LABEL = {
	name = "storyAdminFieldName",
	description = "storyAdminFieldDescription",
	model = "storyAdminFieldModel",
	money = "storyAdminFieldMoney",
	faction = "storyAdminFieldFaction"
}

local function Send(...)
	netstream.Start(...)
end

function PANEL:RebuildDetail(bTransition)
	if (!IsValid(self.colL)) then
		return
	end

	local offsetL = IsValid(self.colL:GetVBar()) and self.colL:GetVBar().Scroll or 0
	local offsetR = IsValid(self.colR:GetVBar()) and self.colR:GetVBar().Scroll or 0

	self.detailHead:Clear()
	self.colL:Clear()
	self.colR:Clear()
	self.headTall = ss(12)

	local key = self.selection[self.tab]

	if (!key) then
		self:HeadTitle(L("storyAdminNoSelection"), nil)
		self:SizeHead()
		return
	end

	if (self.tab == "players") then
		self:DetailPlayer()
	elseif (self.tab == "crews") then
		self:DetailCrew(tostring(key):sub(6))
	elseif (self.tab == "dialogues") then
		self:DetailDialogue(tostring(key):sub(5))
	else
		self:DetailRecord(key)
	end

	if (offsetL > 0) then
		self.colL:InvalidateLayout(true)
		self.colL:GetVBar():SetScroll(offsetL)
	end

	if (offsetR > 0) then
		self.colR:InvalidateLayout(true)
		self.colR:GetVBar():SetScroll(offsetR)
	end

	if (bTransition) then
		self:TransitionDetail()
	end
end

function PANEL:TransitionDetail()
	self.transitionAt = SysTime()

	for _, part in ipairs({self.detailHead, self.colL, self.colR}) do
		if (IsValid(part)) then
			part:SetAlpha(0)
			part:AlphaTo(255, 0.17, 0)
		end
	end
end

function PANEL:ThinkTransition()
	local at = self.transitionAt

	if (!at) then
		return
	end

	local frac = Clamp((SysTime() - at) / 0.17, 0, 1)
	local slide = math.Round(ss(20) * (1 - frac) ^ 2)

	GC.DockMargin(self.colL, slide, 0, 22, 0)
	GC.DockMargin(self.colR, slide, 0, 0, 0)
	GC.DockPadding(self.detailHead, 18 + slide, 12, 18, 0)

	if (frac >= 1) then
		self.transitionAt = nil
	end
end

function PANEL:HeadTitle(title, meta)
	local row = self.detailHead:Add("EditablePanel")
	row:Dock(TOP)
	row:SetTall(ss(32))
	self:HeadAdd(ss(32))

	row.Paint = function(_, w, h)
		local font = GC.GetFont("disp", 31)

		GC.DrawGlowText(tostring(title):utf8upper(), font, GC.GetFont("disp", 31, 6),
			0, h * 0.5, C.redHot, A("redHot", 77), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		if (meta) then
			surface.SetFont(font)
			DrawTracked(tostring(meta):utf8upper(), GC.GetFont("sub", 12),
				surface.GetTextSize(tostring(title):utf8upper()) + ss(14),
				h * 0.5 + ss(6), C.txFaint, 0.1)
		end
	end

	return row
end

function PANEL:HeadChips(account)
	if (#(account.characters or {}) < 1) then
		return
	end

	local strip = self.detailHead:Add("EditablePanel")
	strip:Dock(TOP)
	strip:SetTall(ss(26))
	self:HeadAdd(ss(26), ss(9))
	GC.DockMargin(strip, 0, 9, 0, 0)

	local current = Clamp(self.charIndex[self.selection.players] or 1, 1, #account.characters)

	for index, entry in ipairs(account.characters) do
		local chip = strip:Add("ixStoryBtn")
		chip:Dock(LEFT)
		chip:SetTall(ss(26))
		chip:SetLabel(entry.name)
		chip:SetVariant(index == current and "pri" or "")
		chip:SizeToLabel(12)
		GC.DockMargin(chip, 0, 0, 6, 0)
		chip.DoClick = function()
			self.charIndex[self.selection.players] = index
			self:RebuildDetail()
		end
	end
end

function PANEL:HeadTabs()
	local phrases = SUBTABS[self.tab]

	if (!phrases) then
		return
	end

	local strip = self.detailHead:Add("EditablePanel")
	strip:Dock(TOP)
	strip:SetTall(ss(34))
	self:HeadAdd(ss(34), ss(10))
	GC.DockMargin(strip, 0, 10, 0, 0)

	local current = self.sub[self.tab] or 1

	for index, phrase in ipairs(phrases) do
		local tab = strip:Add("EditablePanel")
		tab:Dock(LEFT)
		tab:SetMouseInputEnabled(true)
		tab:SetCursor("hand")

		local label = L(phrase):utf8upper()
		local badge = self:SubBadge(index)
		local font = GC.GetFont("label", 14)
		local labelW = TrackedWidth(label, font, 0.12)
		local wide = labelW + ss(20) * 2

		if (badge) then
			surface.SetFont(GC.GetFont("val", 11))
			wide = wide + ss(8) + surface.GetTextSize(badge.text)
		end

		tab:SetWide(math.Round(wide))

		tab.Paint = function(pnl, w, h)
			local on = index == current
			local hf = Hover(pnl)

			local sf = GC.Anim(pnl, "on", on and 1 or 0, GC.HOVER_SPEED_FAST)
			local tone = on and C.redHot or (hf > 0.5 and C.txDim or C.txFaint)

			if (hf > 0.01 and !on) then
				surface.SetDrawColor(A("red", 20 * hf))
				surface.DrawRect(0, 0, w, h)
			end

			DrawTracked(label, font, ss(20), h * 0.5 - ss(1), tone, 0.12)

			if (badge) then
				GC.DrawText(badge.text, GC.GetFont("val", 11), ss(20) + labelW + ss(8), h * 0.5,
					badge.warn and C.amber or C.txFaint, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			end

			if (sf > 0.01) then
				surface.SetDrawColor(C.redHot)
				surface.DrawRect(w * 0.5 * (1 - sf), h - ss(2), w * sf, ss(2))
			end
		end

		tab.OnCursorEntered = function(pnl) GC.PlayHover(pnl) end
		tab.OnMousePressed = function(pnl)
			GC.PlayPress(pnl)
			ix.storyops.Punch(pnl)
			self.sub[self.tab] = index
			self:RebuildDetail()
		end
	end

	self:SizeHead()
end

function PANEL:HeadAdd(tall, gap)
	self.headTall = (self.headTall or ss(12)) + tall + (gap or 0)
	self:SizeHead()
end

function PANEL:SizeHead()
	local bare = SUBTABS[self.tab] == nil
	self.detailHead:SetTall((self.headTall or ss(12)) + (bare and ss(13) or 0) + 1)
end

function PANEL:SubBadge(index)
	if (self.tab == "players") then
		local entry = self:CurrentCharacter()

		if (!entry) then
			return nil
		end

		if (index == 2) then
			return {text = #(entry.quests or {}).."/"..(entry.finished or 0)}
		elseif (index == 3) then
			local codex = entry.codex or {}
			local total = #(codex.granted or {}) + #(codex.revoked or {})

			return total > 0 and {text = tostring(total)} or nil
		elseif (index == 5) then
			local bad = 0

			for _, issue in ipairs(entry.issues or {}) do
				if (issue.severity >= ix.storyadmin.SEVERITY.warn) then
					bad = bad + 1
				end
			end

			return bad > 0 and {text = tostring(bad), warn = true} or nil
		end
	elseif (self.tab == "crews" and index == 3) then
		local crew = self:FindCrew(tostring(self.selection.crews or ""):sub(6))
		local bad = 0

		for _, issue in ipairs(crew and crew.issues or {}) do
			if (issue.severity >= ix.storyadmin.SEVERITY.warn) then
				bad = bad + 1
			end
		end

		return bad > 0 and {text = tostring(bad), warn = true} or nil
	end

	return nil
end

function PANEL:DetailPlayer()
	local entry, account = self:CurrentCharacter()

	if (!account) then
		self:HeadTitle(L("storyAdminNoSelection"))
		return self:SizeHead()
	end

	if (!entry) then
		self:HeadTitle(account.nick or account.steamID)
		self:SizeHead()
		return self:Line(self.colL, L("storyOpsNoCharacters"), C.txFaint)
	end

	local bits = {}
	if (account.nick) then
		bits[#bits + 1] = L("storyAdminNick").." "..account.nick
	end

	if (entry.faction) then
		bits[#bits + 1] = L(entry.faction)
	end

	if (entry.crewName) then
		bits[#bits + 1] = entry.crewName..(entry.crewRank and (" · "..entry.crewRank) or "")
	end

	bits[#bits + 1] = "ID "..tostring(entry.charID)

	self:HeadTitle(entry.name, table.concat(bits, "  ·  "))
	self:HeadChips(account)
	self:HeadTabs()

	local page = self.sub.players or 1

	if (page == 1) then
		self:PlayerProfile(entry, account)
	elseif (page == 2) then
		self:PlayerQuests(entry)
	elseif (page == 3) then
		self:PlayerCodex(entry)
	elseif (page == 4) then
		self:PlayerState(entry)
	else
		self:Section(self.colL, "storyAdminSubChecks")
		self:Issues(self.colL, entry.issues)
	end

	self:PlayerCards(entry, account)
end

function PANEL:PlayerProfile(entry, account)
	self:Section(self.colL, "storyOpsDossier", L("storyOpsEditHint"))

	local grid = self:FieldGrid(self.colL)

	for _, field in ipairs((self.registry or {}).charFields or {}) do
		local phrase = FIELD_LABEL[field.key]
		local label = phrase and L(phrase) or field.key
		local value = entry[field.key]

		if (field.kind == "faction") then
			local row = grid:AddField(label, value and L(value) or "-")

			row:SetCursor("hand")
			row.editable = false
			row.OnMousePressed = function()
				local items = {}

				for _, faction in ipairs((self.registry or {}).factions or {}) do
					items[#items + 1] = {
						text = L(faction.name),
						fn = function()
						Send("ixStoryAdminCharSet", entry.charID, field.key, faction.index)
						self:Toast(L("storyOpsTagEdit"), label)
					end
					}
				end

				if (#items > 0) then
					GC.editor.Menu(gui.MouseX(), gui.MouseY(), items)
				end
			end
		else
			grid:AddField(label, value != nil and tostring(value) or "-", function(_, text)
				Send("ixStoryAdminCharSet", entry.charID, field.key, text)
				self:Toast(L("storyOpsTagEdit"), label)
			end, field.key == "model")
		end
	end

	local function Copyable(field, value)
		field:SetCopyable(true)
		field.OnCopy = function()
			self:Toast(L("storyOpsTagCopy"), tostring(value))
		end
	end

	Copyable(grid:AddField("ID", entry.charID), entry.charID)

	if (entry.steamID) then
		Copyable(grid:AddField("STEAM", entry.steamID, nil, true), entry.steamID)
	end

	if (entry.createTime) then
		grid:AddField(L("storyAdminCreated"), os.date("%Y-%m-%d %H:%M", entry.createTime))
	end

	if (account.lastJoin) then
		grid:AddField(L("storyOpsLastJoin"), os.date("%Y-%m-%d %H:%M", account.lastJoin))
	end

	self:Section(self.colL, "storyAdminManage")
	self:Buttons(self.colL, {
		{
			text = L("storyAdminStartQuest"),
			primary = true,
			fn = function() self:QuestMenu(entry) end
		},
		{text = L("storyAdminStartDialogue"), fn = function() self:DialogueMenu(entry) end},
		{
			text = L("storyAdminGoto"),
			disabled = entry.offline,
			fn = function()
			Send("ixStoryAdminGoto", entry.charID)
			self:Toast(L("storyOpsTagGm"), entry.name)
		end
		}
	})

	self:DangerZone(entry)
end

function PANEL:DangerZone(entry)
	self:Section(self.colL, "storyAdminDanger")

	local box = self.colL:Add("EditablePanel")
	box:Dock(TOP)
	GC.DockMargin(box, 0, 0, 0, 12)
	GC.DockPadding(box, 16, 14, 16, 14)
	box.Paint = function(s, w, h)
		surface.SetDrawColor(0, 0, 0, 165)
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(Over(PALETTE.red, 0.04, {4, 3, 3}))
		surface.DrawRect(0, 0, w, h)
		GC.DrawDiagonalHatch(0, 0, w, h, A("red", 30), ss(18))

		ix.util.DrawBlur(s, 3)

		surface.SetDrawColor(GC.WithAlpha(C.ink, 75))
		surface.DrawRect(0, 0, w, h)

		surface.SetDrawColor(C.red)
		surface.DrawOutlinedRect(0, 0, w, h, math.max(1, ss(1)))
	end

	local hint = box:Add("EditablePanel")
	hint:Dock(TOP)
	hint:SetTall(ss(36))
	GC.DockMargin(hint, 0, 0, 0, 10)
	hint.Paint = function(_, w, h)
		local font = GC.GetFont("cond", 12.5)

		GC.DrawText(L("storyOpsDeleteHint"), font, 0, ss(9), C.txFaint,
			TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		GC.DrawText(L("storyOpsWipeHint"), font, 0, ss(27), A("amber", 190),
			TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	local row = box:Add("EditablePanel")
	row:Dock(TOP)

	local confirm = ix.storyops.FlatEntry(row, "val", 13, 9, function(_, w, h)
		surface.SetDrawColor(0, 0, 0, 115)
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(C.red)
		surface.DrawOutlinedRect(0, 0, w, h, math.max(1, ss(1)))
	end)

	confirm:SetPlaceholderText(entry.name)
	confirm:SetUpdateOnType(true)

	local made = {}

	local function Act(phrase, onClick)
		local button = row:Add("ixStoryBtn")
		button:SetSizeClass("lg")
		button:SetLabel(L(phrase))
		button:SetKeycap(L("storyOpsHold"))
		button:SetVariant("dgr")
		button:SetEnabled2(false)
		button:SizeToLabel()
		button.DoClick = onClick

		made[#made + 1] = button
		return button
	end

	Act("storyAdminDeleteChar", function()
		Send("ixStoryAdminCharDelete", {entry.charID})
		self:Toast(L("storyOpsTagDelete"), entry.name)

		self:Forget("char", entry.charID)
	end)

	local account = self:AccountOf(entry.charID)

	if (account) then
		Act("storyOpsWipeAccount", function()
			Send("ixStoryAdminWipeAccount", tostring(account.steamID))
			self:Toast(L("storyOpsTagDelete"), account.nick or account.steamID)

			self:Forget("account", account.steamID)
		end)
	end

	local wipeWord = account and (account.nick or account.steamID) or entry.name

	confirm.OnValueChange = function(pnl)
		local typed = string.lower(string.Trim(pnl:GetValue() or ""))

		made[1]:SetEnabled2(typed == string.lower(entry.name))

		if (made[2]) then
			made[2]:SetEnabled2(typed == string.lower(tostring(wipeWord)))
		end
	end

	row.PerformLayout = function(pnl, w)
		local tall, gap = ss(34), ss(8)
		local x, y = 0, 0
		local wide = 0

		for _, button in ipairs(made) do
			wide = wide + button:GetWide() + gap
		end

		local entryW = Clamp(w - wide, ss(150), ss(260))

		confirm:SetPos(0, 0)
		confirm:SetWide(entryW)
		confirm:SetTall(tall)

		x = entryW + gap

		for _, button in ipairs(made) do
			if (x > entryW + gap and x + button:GetWide() > w) then
				x = 0
				y = y + tall + gap
			end

			button:SetPos(x, y)
			button:SetTall(tall)
			x = x + button:GetWide() + gap
		end

		pnl:SetTall(y + tall)
	end

	box.PerformLayout = function(pnl, w, h)
		pnl:SetTall(ss(14) * 2 + hint:GetTall() + ss(10) + row:GetTall())
	end
end

function PANEL:QuestName(id)
	for _, quest in ipairs((self.registry or {}).quests or {}) do
		if (quest.id == id) then
			return quest.name
		end
	end

	return tostring(id)
end

function PANEL:PlayerQuests(entry)
	self:PlayerActiveQuests(entry)
	self:PlayerQuestHistory(entry)
end

function PANEL:PlayerQuestHistory(entry)
	local finished = entry.finishedList or {}
	local abandoned = entry.abandoned or {}

	self:Section(self.colL, "storyAdminFinishedCount", #finished > 0 and tostring(#finished) or nil)

	if (#finished == 0) then
		self:Line(self.colL, L("storyOpsNoneFinished"), C.txFaint)
	else
		self:Hint(self.colL, L("storyOpsFinishedHint"))

		local clears = {}

		for _, questID in ipairs(finished) do
			clears[#clears + 1] = {
				text = self:QuestName(questID),
				fn = function()
					self:QuestAction(entry, questID, "clearFinished")
				end
			}
		end

		self:Buttons(self.colL, clears)
	end

	if (#abandoned > 0) then
		self:Section(self.colL, "storyOpsAbandonedList", tostring(#abandoned))
		self:Hint(self.colL, L("storyOpsAbandonedHint"))

		local clears = {}

		for _, questID in ipairs(abandoned) do
			clears[#clears + 1] = {
				text = self:QuestName(questID),
				fn = function()
					self:QuestAction(entry, questID, "clearFinished")
				end
			}
		end

		self:Buttons(self.colL, clears)
	end
end

function PANEL:PlayerActiveQuests(entry)
	if (#(entry.quests or {}) == 0) then
		self:Section(self.colL, "storyAdminSubQuests")
		self:Line(self.colL, L("storyAdminNoQuests"), C.txFaint)

		return
	end

	for _, view in ipairs(entry.quests) do
		local tags = {}
		if (view.crewQuest) then
			tags[#tags + 1] = L("storyAdminCrewQuestTag")
		end

		if (entry.pinned == view.id) then
			tags[#tags + 1] = L("storyAdminPinned")
		end

		self:Section(self.colL, "storyAdminSubQuests", #tags > 0 and table.concat(tags, " · ") or nil)
		self:Meter(self.colL, view.name, (view.percent or 0) / 100, view.percent >= 100)

		if (tonumber(view.stageCount) and view.stageCount > 1) then
			self:StepBar(self.colL, (tonumber(view.stageIndex) or 1) - 1, view.stageCount)
		end

		if (view.nodeType == "missing") then
			self:Line(self.colL, L("storyAdminMissingDef"), C.amber)
		else
			self:Field(self.colL, L("storyAdminNode"), tostring(view.node).."   ("..tostring(view.nodeType)..")")

			if (view.stageTitle) then
				self:Field(self.colL, L("storyAdminStage"), tostring(view.stageIndex or "?").."/"..
					tostring(view.stageCount or "?").."   "..view.stageTitle)
			end
		end

		if (#(view.objectives or {}) > 0) then
			self:Section(self.colL, "storyOpsObjective")

			for _, objective in ipairs(view.objectives) do
				local tag, tone

				if (objective.failed) then
					tag, tone = L("storyAdminObjFailed"), C.redHot
				elseif (objective.complete) then
					tag, tone = L("storyOpsCheckOk"), C.green
				elseif (objective.optional) then
					tag = L("storyAdminOptional")
				elseif (objective.passive) then
					tag = L("storyAdminPassive")
				end

				self:Objective(self.colL,
					objective.description or objective.name or objective.objective,
					objective.cur.."/"..objective.max, tag, tone)
			end
		end

		for _, entryVar in ipairs(view.vars or {}) do
			self:Field(self.colL, entryVar.key, entryVar.value, function(_, text)
				Send("ixStoryAdminSetVar", entry.charID, view.id, entryVar.key, text)
				self:Toast(L("storyOpsTagEdit"), entryVar.key)
			end)
		end

		if (#(view.trail or {}) > 0) then
			self:Line(self.colL, L("storyAdminTrail")..":  "..table.concat(view.trail, " → "),
				C.txFaint, 12)
		end

		do
			local actions = {
				{
					text = L("storyAdminTrack"),
					disabled = entry.pinned == view.id,
					fn = function()
						self:QuestAction(entry, view.id, "pin")
					end
				},
				{
					text = L("storyAdminAdvance"),
					fn = function() self:QuestAction(entry, view.id, "advance") end
				},
				{
					text = L("storyAdminAddProgress"),
					fn = function()
						self:QuestAction(entry, view.id, "addProgress", 1)
					end
				},
				{
					text = L("storyAdminJumpNode"),
					fn = function()
						GC.editor.Prompt(L("storyAdminJumpNode"), view.node or "", function(value)
							self:QuestAction(entry, view.id, "jumpToNode", value)
						end)
					end
				},
				{
					text = L("storyAdminForceComplete"),
					danger = true,
					key = L("storyOpsHold"),
					fn = function()
						self:QuestAction(entry, view.id, "complete")
					end
				},
				{
					text = L("storyAdminForceFail"),
					danger = true,
					key = L("storyOpsHold"),
					fn = function()
						self:QuestAction(entry, view.id, "fail")
					end
				},
				{
					text = L("storyAdminForceAbandon"),
					danger = true,
					key = L("storyOpsHold"),
					fn = function()
						self:QuestAction(entry, view.id, "abandon")
					end
				}
			}

			for index, objective in ipairs(view.objectives or {}) do
				if (!objective.complete) then
					table.insert(actions, 4, {
						text = L("storyAdminCompleteObjective", index),
						fn = function()
							self:QuestAction(entry, view.id, "completeObjective", index)
						end
					})
				end
			end

			table.insert(actions, {
				text = L("storyAdminClearFinished"),
				fn = function()
					self:QuestAction(entry, view.id, "clearFinished")
				end
			})

			self:Buttons(self.colL, actions)
		end
	end
end

function PANEL:PlayerState(entry)
	self:Section(self.colL, "storyAdminFlags")

	if (#(entry.flags or {}) == 0) then
		self:Line(self.colL, L("storyAdminNoFlags"), C.txFaint)
	else
		for _, flag in ipairs(entry.flags) do
			self:RemovableField(self.colL, flag.key, flag.value, function(_, text)
				Send("ixStoryAdminSetFlag", entry.charID, flag.key, text)
				self:Toast(L("storyOpsTagEdit"), flag.key)
			end, function()
				Send("ixStoryAdminSetFlag", entry.charID, flag.key, "")
				self:Toast(L("storyOpsTagDelete"), flag.key)
			end)
		end
	end

	self:Buttons(self.colL, {
		{
			text = L("storyAdminSetFlag"),
			fn = function()
			GC.editor.Prompt(L("storyAdminSetFlagKey"), "", function(key)
				GC.editor.Prompt(L("storyAdminSetFlagValue"), "", function(value)
					Send("ixStoryAdminSetFlag", entry.charID, key, value)
					self:Toast(L("storyOpsTagEdit"), key)
				end)
			end)
		end
		}
	})

	self:Section(self.colL, "storyOpsDataKeys", L("storyOpsEditHint"))
	self:Hint(self.colL, L("storyAdminCharDataHint"))

	if (#(entry.data or {}) == 0) then
		self:Line(self.colL, L("storyOpsNoData"), C.txFaint)
	else
		for _, item in ipairs(entry.data) do
			self:Field(self.colL, item.key, item.value, !item.structured and function(_, text)
				Send("ixStoryAdminCharData", entry.charID, item.key, text)
				self:Toast(L("storyOpsTagEdit"), item.key)
			end or nil, item.structured)
		end
	end

	self:Buttons(self.colL, {
		{
			text = L("storyAdminSetData"),
			fn = function()
			GC.editor.Prompt(L("storyAdminSetDataKey"), "", function(key)
				GC.editor.Prompt(L("storyAdminSetDataValue"), "", function(value)
					Send("ixStoryAdminCharData", entry.charID, key, value)
					self:Toast(L("storyOpsTagEdit"), key)
				end)
			end)
		end
		},
		{
			text = L("storyAdminResetAll"),
			danger = true,
			key = L("storyOpsHold"),
			fn = function()
			Send("ixStoryAdminQuestAction", entry.charID, "", "resetAll")
			self:Toast(L("storyOpsTagReset"), entry.name)
		end
		}
	})
end

function PANEL:PlayerCards(entry, account)
	local presence = self:Card(self.colR, L(entry.offline and "storyOpsCardOffline" or "storyOpsCardOnline"),
		entry.offline and "" or "live")
	presence:AddKV(L("storyAdminNick"), account.nick or "-", "dim")
	presence:AddKV(L("storyOpsLastJoin"), dateText(account.lastJoin or entry.lastJoin), "dim")
	presence:AddKV(L("storyAdminFinishedCount"), entry.finished or 0)
	presence:Finish()

	if (entry.crewName) then
		local crewCard = self:Card(self.colR, L("storyAdminCrew"))
		crewCard:AddKV(L("storyAdminCrew"), entry.crewName)
		crewCard:AddKV(L("storyOpsRank"), entry.crewRank or "-", "dim")
		crewCard:Finish()

		local jump = self.colR:Add("ixStoryBtn")
		jump:Dock(TOP)
		GC.DockMargin(jump, 0, -4, 0, 12)
		jump:SetLabel(L("storyAdminOpenCrew"))
		jump.DoClick = function() self:GoTo("crews", "crew:"..tostring(entry.crewID)) end
	end

	if (#(entry.sessions or {}) > 0) then
		local card = self:Card(self.colR, L("storyAdminTabDialogues"), "warn")

		for _, session in ipairs(entry.sessions) do
			card:AddKV(session.id, tostring(session.node))
		end

		card:Finish()
	end

	local accountCard = self:Card(self.colR, L("storyOpsCardAccount"))
	accountCard:AddKV(L("storyOpsCharacters"), #(account.characters or {}))
	accountCard:AddKV("STEAM", account.steamID or "-", "dim")
	accountCard:Finish()
end

function PANEL:DetailCrew(id)
	local crew = self:FindCrew(id)

	if (!crew) then
		self:HeadTitle(L("storyAdminNoSelection"))
		return self:SizeHead()
	end

	local bits = {"ID "..tostring(crew.id)}
	if (crew.level) then
		bits[#bits + 1] = L("storyAdminCrewLevel").." "..crew.level
	end
	bits[#bits + 1] = #(crew.members or {}).." "..L("storyAdminMembers")

	self:HeadTitle(crew.name, table.concat(bits, "  ·  "))
	self:HeadTabs()

	local page = self.sub.crews or 1

	if (page == 1) then
		self:CrewQuests(crew)
	elseif (page == 2) then
		self:CrewMembers(crew)
	else
		self:Section(self.colL, "storyAdminSubChecks")
		self:Issues(self.colL, crew.issues, L("storyAdminSyncMembers"), function()
			Send("ixStoryAdminCrewAction", crew.id, "sync")
			self:Toast(L("storyOpsTagCrew"), crew.name)
		end)
	end

	local card = self:Card(self.colR, L("storyAdminCrewQuest"),
		crew.questID and "live" or "")
	card:AddKV(L("storyAdminCrewQuest"), crew.questName or "-", crew.questID and "on" or "dim")
	card:AddKV(L("storyAdminFinishedCount"), #(crew.finishedList or {}))
	card:AddKV(L("storyAdminMembers"), #(crew.members or {}))
	card:Finish()
end

function PANEL:CrewQuests(crew)
	self:Section(self.colL, "storyAdminCrewQuest")

	if (crew.questID) then
		self:Field(self.colL, crew.questName or crew.questID, crew.questID)
	else
		self:Line(self.colL, L("storyAdminNoCrewQuest"), C.txFaint)
	end

	self:Buttons(self.colL, {
		{
			text = L("storyAdminSetCrewQuest"),
			primary = true,
			fn = function()
			local items = {}

			for _, quest in ipairs((self.registry or {}).quests or {}) do
				items[#items + 1] = {
					text = quest.name,
					fn = function()
					Send("ixStoryAdminCrewAction", crew.id, "setQuest", quest.id)
					self:Toast(L("storyOpsTagCrew"), quest.name)
				end
				}
			end

			if (#items > 0) then
				GC.editor.Menu(gui.MouseX(), gui.MouseY(), items)
			end
		end
		},
		{
			text = L("storyAdminClearCrewQuest"),
			disabled = !crew.questID,
			fn = function()
			Send("ixStoryAdminCrewAction", crew.id, "clearQuest")
			self:Toast(L("storyOpsTagCrew"), crew.name)
		end
		},
		{
			text = L("storyAdminSyncMembers"),
			key = "S",
			fn = function()
			Send("ixStoryAdminCrewAction", crew.id, "sync")
			self:Toast(L("storyOpsTagCrew"), crew.name)
		end
		}
	})

	self:Section(self.colL, "storyAdminFinishedCount")

	if (#(crew.finishedList or {}) == 0) then
		return self:Line(self.colL, L("storyAdminNoQuests"), C.txFaint)
	end

	self:Hint(self.colL, L("storyAdminClearFinishedHint"))

	local clears = {}

	for _, questID in ipairs(crew.finishedList) do
		clears[#clears + 1] = {
			text = questID,
			fn = function()
			Send("ixStoryAdminCrewAction", crew.id, "clearFinishedOne", questID)
			self:Toast(L("storyOpsTagCrew"), questID)
		end
		}
	end

	self:Buttons(self.colL, clears)
	self:Buttons(self.colL, {
		{
			text = L("storyAdminClearFinishedAll"),
			danger = true,
			key = L("storyOpsHold"),
			fn = function()
			Send("ixStoryAdminCrewAction", crew.id, "clearFinished")
			self:Toast(L("storyOpsTagCrew"), crew.name)
		end
		}
	})
end

function PANEL:CrewMembers(crew)
	self:Section(self.colL, "storyAdminMembers")

	if (#(crew.members or {}) == 0) then
		return self:Line(self.colL, L("storyAdminIssueNoMembers"), C.txFaint)
	end

	local ordered = table.Copy(crew.members)

	table.sort(ordered, function(a, b)
		if ((a.rank == "leader") != (b.rank == "leader")) then
			return a.rank == "leader"
		end

		if (a.online != b.online) then
			return a.online == true
		end

		return tostring(a.name or "") < tostring(b.name or "")
	end)

	for _, member in ipairs(ordered) do
		local label = member.name or ("#"..tostring(member.charID))
		local rank = tostring(member.rank or "-")
		local status = member.online and L("storyAdminOnlineTag") or L("storyAdminOfflineTag")

		local fold = self:Fold(self.colL, "member:"..tostring(crew.id)..":"..tostring(member.charID),
			label, rank, member.online and "on" or "off", status)

		local body = fold:Body()

		self:Field(body, L("storyOpsRank"), rank)
		self:Field(body, L("storyAdminNode"), member.node or "-")

		if (member.stageTitle) then
			self:Field(body, L("storyAdminStage"), member.stageTitle)
		end

		if (member.percent) then
			self:Meter(body, (member.node or "")..
				(member.tracking and "" or ("   "..L("storyAdminNotTracking"))), (member.percent or 0) / 100)
		end

		self:Buttons(body, {
			{
				text = L("storyAdminPromote"),
				disabled = member.rank == "leader",
				fn = function()
				Send("ixStoryAdminCrewMember", crew.id, member.charID, "setLeader")
				self:Toast(L("storyOpsTagCrew"), label)
			end
			},
			{
				text = L("storyAdminSetRank"),
				fn = function()
				local items = {}

				for _, entry in ipairs((self.registry or {}).ranks or {}) do
					items[#items + 1] = {
						text = entry.name,
						fn = function()
						Send("ixStoryAdminCrewMember", crew.id, member.charID, "setRank", entry.id)
						self:Toast(L("storyOpsTagCrew"), label)
					end
					}
				end

				if (#items > 0) then
					GC.editor.Menu(gui.MouseX(), gui.MouseY(), items)
				end
			end
			},
			{
				text = L("storyAdminOpenMember"),
				fn = function()
				local account = self:AccountOf(member.charID)

				if (account) then
					self:GoTo("players", "acct:"..tostring(account.steamID))
				end
			end
			},
			{
				text = L("storyAdminKick"),
				danger = true,
				key = L("storyOpsHold"),
				fn = function()
				Send("ixStoryAdminCrewMember", crew.id, member.charID, "kick")
				self:Toast(L("storyOpsTagCrew"), label)
			end
			}
		})
	end
end

function PANEL:Steps(column, steps)
	if (#(steps or {}) == 0) then
		return self:Line(column, L("storyAdminNoSteps"), C.txFaint)
	end

	for index, step in ipairs(steps) do
		local prefix = index..". "..tostring(step.node or "?")

		local speaker = ix.storyadmin.LocText(step.speaker)

		if (speaker != "") then
			prefix = prefix.."  ("..speaker..")"
		end

		self:Line(column, prefix, C.txFaint, 12)

		local text = ix.storyadmin.LocText(step.text)

		if (text != "") then
			self:Line(column, "  → "..text, C.tx)
		end

		if (step.check) then
			self:Line(column, "     ["..tostring(step.check).."] "..tostring(step.roll or "?").." · "..
				L(step.ok and "storyAdminPass" or "storyAdminFail").." · "..(step.byName or step.by or "?"),
				step.ok and C.green or C.redHot, 12)
		elseif (step.byName) then
			self:Line(column, "     "..step.byName, C.txFaint, 12)
		end
	end
end

function PANEL:DetailDialogue(uid)
	local session

	for _, entry in ipairs(self.data.dialogues or {}) do
		if (tostring(entry.uid) == uid) then
			session = entry
			break
		end
	end

	if (!session) then
		self:HeadTitle(L("storyAdminNoSelection"))
		return self:SizeHead()
	end

	local phrase = PHASE_PHRASE[session.phase or "line"]
	self:HeadTitle(session.id, (phrase and L(phrase) or session.phase).."  ·  "..tostring(session.node))
	self:HeadTabs()
	self:SizeHead()

	if (session.text) then
		local speaker = ix.storyadmin.LocText(session.speaker)

		self:Line(self.colL, (speaker != "" and (speaker..": ") or "")
			..ix.storyadmin.LocText(session.text), C.tx)
	end

	self:Section(self.colL, "storyAdminSteps")
	self:Steps(self.colL, session.steps)

	self:Section(self.colL, "storyAdminActions")
	self:Buttons(self.colL, {
		{
			text = L("storyAdminAbort"),
			danger = true,
			key = L("storyOpsHold"),
			fn = function()
			Send("ixStoryAdminDialogueAbort", session.uid)
			self:Toast(L("storyOpsTagDialogue"), session.id)
		end
		}
	})

	local card = self:Card(self.colR, L("storyAdminParticipants"), "live")

	for _, participant in ipairs(session.participants or {}) do
		card:AddKV(participant.name, participant.floor and L("storyAdminFloor") or (participant.role or "-"),
			participant.floor and "on" or "dim")
	end

	card:Finish()

	local info = self:Card(self.colR, L("storyAdminTabDialogues"))
	info:AddKV(L("storyAdminRegard"), math.floor(session.regard or 50))
	info:AddKV(L("storyAdminGroup"), session.group and L("storyAdminGroup") or L("storyAdminSolo"), "dim")

	if (session.entity) then
		info:AddKV(L("storyAdminAnchor"), session.entity, "dim")
	end

	info:Finish()
end

function PANEL:DetailRecord(serial)
	local record = self.records[serial]

	if (!record) then
		if (!self.pendingRecords[serial]) then
			self.pendingRecords[serial] = true
			Send("ixStoryAdminRecord", serial)
		end

		self:HeadTitle("...")
		return self:SizeHead()
	end

	local phrase = OUTCOME_PHRASE[record.outcome]
	self:HeadTitle(record.name or record.id,
		(phrase and L(phrase) or record.outcome).."  ·  "..clockText(record.at))
	self:HeadTabs()
	self:SizeHead()

	if (record.kind == "quest") then
		self:Section(self.colL, "storyAdminTrail")
		self:Line(self.colL, table.concat(record.trail or {}, " → "), C.txFaint)
	else
		self:Section(self.colL, "storyAdminSteps")
		self:Steps(self.colL, record.steps)
	end

	local card = self:Card(self.colR, L("storyAdminOutcomeEnded"),
		(record.outcome == "failed" or record.outcome == "aborted") and "warn" or "")
	card:AddKV("ID", record.id, "dim")

	if (record.kind == "quest") then
		card:AddKV(L("storyAdminChar"), record.char and record.char.name or "?")

		if (record.crew) then
			card:AddKV(L("storyAdminCrew"), record.crew.name)
		end

		if (record.rewardSum) then
			card:AddKV(L("storyAdminRewards"), record.rewardSum, "on")
		end
	else
		local checks = record.checks or {}
		card:AddKV(L("storyAdminChecks"), L("storyAdminCheckTally", checks.passed or 0, checks.failed or 0))
		card:AddKV(L("storyAdminDuration"), record.duration and
			string.format("%d:%02d", math.floor(record.duration / 60), record.duration % 60) or "-", "dim")
	end

	card:Finish()
end

function PANEL:QuestAction(entry, questID, action, value)
	Send("ixStoryAdminQuestAction", entry.charID, questID, action, value)
	self:Toast(L("storyOpsTagQuest"), questID)
end

function PANEL:QuestMenu(entry)
	local items = {}

	for _, quest in ipairs((self.registry or {}).quests or {}) do
		local label = quest.name

		if (quest.crewQuest) then
			label = label.."  ["..L("storyAdminCrewQuestTag").."]"
		end

		items[#items + 1] = {
			text = label,
			fn = function()
			Send("ixStoryAdminQuestAction", entry.charID, quest.id, "start")
			self:Toast(L("storyOpsTagQuest"), quest.name)
		end
		}
	end

	if (#items > 0) then
		GC.editor.Menu(gui.MouseX(), gui.MouseY(), items)
	end
end

function PANEL:DialogueMenu(entry)
	local items = {}

	for _, id in ipairs((self.registry or {}).dialogues or {}) do
		items[#items + 1] = {
			text = id,
			fn = function()
			Send("ixStoryAdminDialogueStart", entry.charID, id)
			self:Toast(L("storyOpsTagDialogue"), id)
		end
		}
	end

	if (#items > 0) then
		GC.editor.Menu(gui.MouseX(), gui.MouseY(), items)
	end
end

local CODEX_STATE_PHRASE = {
	grant = "storyOpsCodexGranted",
	revoke = "storyOpsCodexRevoked",
	["default"] = "storyOpsCodexDefault"
}

function PANEL:FactionName(index)
	for _, faction in ipairs((self.registry or {}).factions or {}) do
		if (faction.index == index) then
			return L(faction.name)
		end
	end

	return tostring(index)
end

function PANEL:CodexStateOf(entry, entryID)
	local codex = entry.codex or {}

	for _, id in ipairs(codex.granted or {}) do
		if (id == entryID) then
			return "grant"
		end
	end

	for _, id in ipairs(codex.revoked or {}) do
		if (id == entryID) then
			return "revoke"
		end
	end

	return "default"
end

function PANEL:IsCodexStale(entry, def)
	return !def.draft and self:CodexStateOf(entry, def.id) == "default"
end

function PANEL:CodexSync(entry, kind, value, label)
	Send("ixStoryAdminCodexSync", entry.charID, kind, value)
	self:Toast(L("storyOpsTagCodex"), label)
end

function PANEL:CodexAction(entry, entryID, state)
	Send("ixStoryAdminCodex", entry.charID, entryID, state)
	self:Toast(L("storyOpsTagCodex"), L(CODEX_STATE_PHRASE[state]).." · "..entryID)
end

function PANEL:PlayerCodex(entry)
	local list = (self.registry or {}).codex or {}

	self:Section(self.colL, "storyAdminSubCodex", tostring(#list))

	if (#list == 0) then
		return self:Line(self.colL, L("storyOpsCodexEmpty"), C.txFaint)
	end

	self:Hint(self.colL, L("storyOpsCodexHint"))

	self:Buttons(self.colL, {
		{
			text = L("storyOpsCodexSync"),
			primary = true,
			fn = function()
			self:CodexSync(entry, nil, nil, L("storyOpsCodexSynced"))
		end
		},
		{
			text = L("storyOpsCodexClear"),
			danger = true,
			key = L("storyOpsHold"),
			fn = function()
			Send("ixStoryAdminCodexClear", entry.charID)
			self:Toast(L("storyOpsTagCodex"), L("storyOpsCodexCleared"))
		end
		}
	})

	local grouped, order = {}, {}

	for _, def in ipairs(list) do
		local category = tostring(def.category or "misc")

		if (!grouped[category]) then
			grouped[category] = {}
			order[#order + 1] = category
		end

		grouped[category][#grouped[category] + 1] = def
	end

	for _, category in ipairs(order) do
		local defs = grouped[category]
		local exceptions = 0

		for _, def in ipairs(defs) do
			if (self:CodexStateOf(entry, def.id) != "default") then
				exceptions = exceptions + 1
			end
		end

		local stale = 0

		for _, def in ipairs(defs) do
			if (self:IsCodexStale(entry, def)) then
				stale = stale + 1
			end
		end

		local fold = self:Fold(self.colL, "codex:"..category, category:utf8upper(),
			L("storyOpsCodexFoldSub", #defs, exceptions))

		if (stale > 0) then
			self:Buttons(fold.body, {
				{
					text = L("storyOpsCodexSyncCategory", stale),
					primary = true,
					fn = function()
					self:CodexSync(entry, "category", category,
						L("storyOpsCodexSyncedOne", category))
				end
				}
			})
		end

		for _, def in ipairs(defs) do
			local state = self:CodexStateOf(entry, def.id)
			local tags = {}

			if (def.draft) then
				tags[#tags + 1] = L("storyOpsCodexDraft")
			end

			if (def.faction) then
				tags[#tags + 1] = self:FactionName(def.faction)
			end

			self:Line(fold.body, def.title..(#tags > 0 and ("   "..table.concat(tags, " · ")) or ""),
				state == "revoke" and C.txFaint or C.tx)

			local actions = {}

			if (self:IsCodexStale(entry, def)) then
				actions[#actions + 1] = {
					text = L("storyOpsCodexSyncOne"),
					primary = true,
					fn = function()
						self:CodexSync(entry, "entry", def.id, def.title)
					end
				}
			end

			actions[#actions + 1] = {
				text = L("storyOpsCodexGrant"),
				disabled = state == "grant",
				fn = function()
					self:CodexAction(entry, def.id, "grant")
				end
			}
			actions[#actions + 1] = {
				text = L("storyOpsCodexRevoke"),
				disabled = state == "revoke",
				fn = function()
					self:CodexAction(entry, def.id, "revoke")
				end
			}
			actions[#actions + 1] = {
				text = L("storyOpsCodexReset"),
				disabled = state == "default",
				fn = function()
					self:CodexAction(entry, def.id, "default")
				end
			}

			self:Buttons(fold.body, actions)
		end
	end
end
