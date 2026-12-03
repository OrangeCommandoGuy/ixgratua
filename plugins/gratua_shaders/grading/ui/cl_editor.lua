local GC = ix.gratua
local UI = ix.colorgrade.ui
local C = UI.colors
local DATA_ROOT = "gratua_colorgrade"
local MAX_IMPORT_BYTES = ix.colorgrade.MAX_CUBE_BYTES
local MAX_LOCAL_FILES = 64
local MAX_ACTIVITY = 64
local NOTICE_SECONDS = 12
local PRESET_PAGE_SIZE = 6
local INSPECTOR_WIDTH = 438
local HEADER_HEIGHT = 74
local TOOLBAR_HEIGHT = 48
local FOOTER_HEIGHT = 34
local BOTTOM_HEIGHT = 296
local TAB_COLUMNS = 4
local TABS = {
	{key = "basic", label = "gradeBasic"},
	{key = "primaries", label = "gradePrimaries"},
	{key = "curves", label = "gradeCurves"},
	{key = "wheels", label = "gradeWheels"},
	{key = "mixer", label = "gradeMixer"},
	{key = "finishing", label = "gradeFinishing"},
	{key = "lut", label = "gradeLUT"},
	{key = "history", label = "gradeHistory"}
}
local MIXER_BANDS = ix.colorgrade.MIXER_BANDS
local CURVE_CHANNELS = ix.colorgrade.CURVE_CHANNELS
local CURVE_LABELS = {"gradeCurveMaster", "gradeCurveRed", "gradeCurveGreen", "gradeCurveBlue"}
local SHORTCUTS = {KEY_Z, KEY_Y, KEY_S, KEY_ESCAPE}

local function DockTop(panel, height, gap)
	panel:Dock(TOP)
	panel.gradeHeightRef = height
	panel.gradeGapRef = gap or 0
	panel.gradeMarginRef = {0, 0, 0, gap or 0}
	UI.ApplyMetrics(panel)

	return panel
end

local function SafeName(name)
	local text = string.lower(tostring(name or ""))
	text = text:gsub("[^a-z0-9_-]", "_"):gsub("_+", "_"):sub(1, 48)
	text = text:gsub("^_+", ""):gsub("_+$", "")

	return text != "" and text or "grade"
end

local function ExportPath(directory, name, extension)
	local stem = SafeName(game.GetMap()).."_"..SafeName(name).."_"..os.date("%Y%m%d_%H%M%S")

	for index = 1, MAX_LOCAL_FILES do
		local suffix = index == 1 and "" or "_"..index
		local path = directory..stem..suffix..extension

		if (file.Size(path, "DATA") < 0) then return path end
	end
end

local PANEL = {}

function PANEL:Init()
	self.rows = {}
	self.wheels = {}
	self.activity = {}
	self.activeGroup = "basic"
	self.mixerIndex = 1
	self.curveChannel = "master"
	self.presetPage = 1
	self.keyState = {}
	self.query = ""
	self.notice = nil
	self.layoutScale = GC.Scale(1)
	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)
	self:SetMouseInputEnabled(true)
	self:SetKeyboardInputEnabled(true)
	self:MakePopup()
	self:SetDrawOnTop(true)
	self:BuildHeader()
	self:BuildToolbar()
	self:BuildInspector()
	self:BuildBottom()
	self.preview = self:Add("ixColorGradePreview")
	self.footer = self:Add("EditablePanel")
	self.footer.Paint = function(_, w, h) self:PaintFooter(w, h) end
	UI.ClearTooltips(self)
end

function PANEL:BuildHeader()
	self.header = self:Add("EditablePanel")
	self.header.Paint = function(_, w, h)
		UI.Fill(0, 0, w, h, C.panel)
		UI.Line(0, h - 1, w, h - 1, C.line)
		UI.Text(L("gradeTitle"), UI.Scale(18), h * 0.35, UI.Scale(310), 25, C.text)

		local mapName = ix.colorgrade.mapName or game.GetMap()
		local state = self:GetStatePhrase()
		local text = L("gradeMapState", mapName, L(state))
		UI.Text(
			text,
			UI.Scale(18),
			h * 0.75,
			UI.Scale(600),
			18,
			((self.session and self.session.conflict) or ix.colorgrade.statusError) and C.warning or C.muted
		)
	end

	self.nameEntry = UI.Entry(self.header)
	self.nameEntry:SetPlaceholderText(L("gradeNamePlaceholder"))

	self.nameEntry.OnEnter = function(entry)
		if (!self.session) then return end

		self:Action("gradeRename", function() self.session:SetName(entry:GetValue()) end)
		entry:KillFocus()
	end
	self.nameEntry.OnLoseFocus = function(entry)
		if (!self.session or self.syncing) then return end

		local text = entry:GetValue()

		if (text != self.session:GetDocument().name) then
			self:Action("gradeRename", function() self.session:SetName(text) end)
		end
	end

	self.publishButton = UI.Button(self.header, "gradePublish", function() self:Publish() end, true)

	self.closeButton = self.header:Add("ixGratuaFrameClose")
	self.closeButton.accent = C.muted
	self.closeButton.DoClick = function() self:TryClose() end
end

function PANEL:BuildToolbar()
	self.toolbar = self:Add("EditablePanel")
	self.toolbar.Paint = function(_, w, h)
		UI.Fill(0, 0, w, h, C.panel)
		UI.Line(0, h - 1, w, h - 1, C.line)
	end
	self.toolbarButtons = {}

	local function Add(key, phrase, width, callback)
		local button = UI.Button(self.toolbar, phrase, callback)
		button.widthRef = width
		self.toolbarButtons[#self.toolbarButtons + 1] = button
		self[key] = button

		return button
	end

	Add(
		"undoButton",
		"gradeUndo",
		78,
		function() self:Action("gradeUndo", function() self.session:Undo() end) end
	)
	Add(
		"redoButton",
		"gradeRedo",
		78,
		function() self:Action("gradeRedo", function() self.session:Redo() end) end
	)
	Add("resetButton", "gradeReset", 88, function() self:ConfirmReset() end)
	Add(
		"enabledButton",
		"gradeEnabled",
		110,
		function()
			self:Action("gradeToggleEnabled", function()
				self.session:SetEnabled(!self.session:GetDocument().enabled)
			end)
		end
	)
	Add(
		"previewButton",
		"gradePrivatePreview",
		144,
		function()
			self.session.preview = !self.session.preview
			self:Refresh()
		end
	)

	for _, mode in ipairs({"graded", "original", "split"}) do
		local phrase = mode == "graded" and "gradeGraded" or (mode == "original" and "gradeOriginal" or "gradeSplit")
		Add(mode.."Button", phrase, 102, function()
			self.session.compare = mode
			self:Refresh()
		end)
	end

	Add(
		"freezeButton",
		"gradeFreeze",
		112,
		function()
			self.session.freeze = !self.session.freeze

			if (!self.session.freeze and ix.colorgrade.RequestCapture) then
				ix.colorgrade.RequestCapture()
			end

			self:Refresh()
		end
	)
	Add("filesButton", "gradeFiles", 96, function() self:SetGroup("lut") end)
	Add("helpButton", "gradeHelp", 72, function() self:ShowHelp() end)
end

function PANEL:BuildInspector()
	self.inspector = self:Add("EditablePanel")
	self.inspector.Paint = function(_, w, h)
		UI.Fill(0, 0, w, h, C.panel)
		UI.Line(0, 0, 0, h, C.line)
	end
	self.tabs = {}

	for _, tab in ipairs(TABS) do
		local button = UI.Button(self.inspector, tab.label, function() self:SetGroup(tab.key) end)
		self.tabs[tab.key] = button
	end

	self.search = UI.Entry(self.inspector)
	self.search:SetPlaceholderText(L("gradeSearch"))
	self.search:SetUpdateOnType(true)
	self.search.OnValueChange = function(entry)
		self.query = string.Trim(entry:GetValue() or ""):utf8lower()
		self:ApplyFilter()
	end
	self.resetGroup = UI.Button(self.inspector, "gradeResetGroup", function()
		if (!self.session or self.query != "") then return end

		if (self.activeGroup == "curves") then
			self:Action("gradeResetCurve", function()
				self.session:SetCurve(self.curveChannel, {{0, 0}, {1, 1}}, true)
			end)
		elseif (self.activeGroup == "mixer") then
			self:Action("gradeResetMixer", function()
				self.session:SetMixer(self.mixerIndex, {hue = 0, saturation = 0, luminance = 0}, true)
			end)
		else
			self:Action("gradeResetGroup", function() self.session:Reset(self.activeGroup) end)
		end
	end)

	self.scroll = self.inspector:Add("ixGratuaScroll")
	self.pages = {}

	for _, tab in ipairs(TABS) do
		local page = self.scroll:Add("EditablePanel")
		page:Dock(TOP)
		page.gradeMarginRef = {14, 4, 14, 12}
		UI.ApplyMetrics(page)
		page:SetVisible(false)
		page.childrenHeight = 0
		self.pages[tab.key] = page
	end

	self.emptySearch = UI.Label(self.scroll, L("gradeSearchEmpty"), 20, true)
	DockTop(self.emptySearch, 52)
	self.emptySearch:SetVisible(false)
end

function PANEL:AddPageChild(page, child, height, gap)
	DockTop(child, height, gap)
	child.gradePageChild = true
	page.gradeAutoHeight = true
	page.childrenHeight = (page.childrenHeight or 0) + UI.Scale(height) + UI.Scale(gap or 0)
	page:SetTall(page.childrenHeight)

	return child
end

function PANEL:AddCopy(page, phrase, height, size)
	local label = UI.Label(page, L(phrase), size or 19, true)
	label:SetWrap(true)

	return self:AddPageChild(page, label, height, 8)
end

function PANEL:AddParameter(page, definition)
	local row = page:Add("ixColorGradeParameter")
	row:SetDefinition(definition)
	row.OnCancelEdit = function() self.keyState[KEY_ESCAPE] = true end
	row.OnValueChanged = function(_, value, final)
		if (!self.session or self.syncing) then return end

		self.session:SetParameter(definition.key, value, false)

		if (final) then
			self.session:Commit()
			self:AddActivity(L(definition.label))
		end
	end
	self.rows[definition.key] = row
	self:AddPageChild(page, row, 42, 0)

	return row
end

function PANEL:BuildPages()
	for _, definition in ipairs(ix.colorgrade.PARAMETERS) do
		local page = self.pages[definition.group]

		if (page and definition.group != "wheels" and definition.key != "lutStrength") then
			self:AddParameter(page, definition)
		end
	end

	self:BuildCurves()
	self:BuildWheels()
	self:BuildMixer()
	self:BuildLUT()
	self:BuildHistory()
end

function PANEL:BuildCurves()
	local page = self.pages.curves
	local channels = self:AddPageChild(page, page:Add("EditablePanel"), 38, 6)
	self.channelButtons = {}

	for index, channel in ipairs(CURVE_CHANNELS) do
		local button = UI.Button(channels, CURVE_LABELS[index], function()
			self.curveChannel = channel
			self.curve:SetChannel(channel)
			self:Refresh()
		end)
		self.channelButtons[channel] = button
	end

	channels.PerformLayout = function(_, w, h)
		local gap = UI.Scale(4)
		local width = (w - gap * (#CURVE_CHANNELS - 1)) / #CURVE_CHANNELS

		for index, channel in ipairs(CURVE_CHANNELS) do
			self.channelButtons[channel]:SetPos((index - 1) * (width + gap), 0)
			self.channelButtons[channel]:SetSize(width, h)
		end
	end

	self.curve = self:AddPageChild(page, page:Add("ixColorGradeCurve"), 280, 6)
	self.curve:SetSession(self.session)
	self.curve:SetChannel(self.curveChannel)
	self.curve.OnCommitted = function(control)
		self:AddActivity(L("gradeCurves").." / "..self.channelButtons[control.channel]:GetActiveText())
	end
	self:AddCopy(page, "gradeCurveHint", 64)
end

function PANEL:BuildWheels()
	local page = self.pages.wheels

	for _, wheel in ipairs({
		{prefix = "shadow", label = "gradeShadows"},
		{prefix = "mid", label = "gradeMidtones"},
		{prefix = "high", label = "gradeHighlights"}
	}) do
		local head = UI.Label(page, L(wheel.label), 22)
		self:AddPageChild(page, head, 30, 0)
		local band = self:AddPageChild(page, page:Add("EditablePanel"), 150, 10)
		local control = band:Add("ixColorGradeWheel")
		control:SetSession(self.session, wheel.prefix)
		control.OnBeforeEdit = function() return self:CommitInputs() end
		control.OnCommitted = function()
			self:AddActivity(L("gradeWheels").." / "..L(wheel.label))
		end
		self.wheels[#self.wheels + 1] = control
		local values = band:Add("EditablePanel")

		for _, suffix in ipairs({"Hue", "Sat", "Lum"}) do
			local definition = ix.colorgrade.PARAMETER_BY_KEY[wheel.prefix..suffix]
			local row = self:AddParameter(values, definition)
			row:DockMargin(0, 0, 0, 0)
		end

		band.PerformLayout = function(_, w, h)
			local wheelW = math.min(h, w * 0.38)
			control:SetPos(0, (h - wheelW) * 0.5)
			control:SetSize(wheelW, wheelW)
			values:SetPos(wheelW + UI.Scale(12), 0)
			values:SetSize(math.max(1, w - wheelW - UI.Scale(12)), h)
		end
	end

	for _, key in ipairs({"balance", "blending"}) do
		self:AddParameter(page, ix.colorgrade.PARAMETER_BY_KEY[key])
	end

	self:AddCopy(page, "gradeWheelHint", 58)
end

function PANEL:BuildMixer()
	local page = self.pages.mixer
	local selectors = self:AddPageChild(page, page:Add("EditablePanel"), 52, 12)
	self.mixerButtons = {}

	for index, band in ipairs(MIXER_BANDS) do
		local button = UI.Button(selectors, band.label, function()
			if (!self:CommitInputs()) then return end

			self.mixerIndex = index
			self:Refresh()
		end)
		button:SetActiveText("")
		button.mixerColor = HSVToColor(band.center, 0.65, 0.8)
		button.Paint = function(control, w, h)
			UI.Fill(UI.Scale(3), UI.Scale(8), w - UI.Scale(6), h - UI.Scale(16), control.mixerColor)

			if (self.mixerIndex == index) then
				GC.DrawNotchedBorder(
					0,
					UI.Scale(3),
					w,
					h - UI.Scale(6),
					C.text,
					math.max(1, UI.Scale(2))
				)
			end
		end
		self.mixerButtons[index] = button
	end

	selectors.PerformLayout = function(_, w, h)
		local width = w / #self.mixerButtons

		for index, button in ipairs(self.mixerButtons) do
			button:SetPos((index - 1) * width, 0)
			button:SetSize(width, h)
		end
	end

	self.mixerTitle = UI.Label(page, L(MIXER_BANDS[1].label), 22)
	self:AddPageChild(page, self.mixerTitle, 34, 4)
	self.mixerRows = {}

	for _, definition in ipairs({
		{
			key = "hue",
			label = "gradeHue",
			min = -180,
			max = 180,
			default = 0,
			decimals = 1
		},
		{
			key = "saturation",
			label = "gradeSaturation",
			min = -100,
			max = 100,
			default = 0,
			decimals = 1
		},
		{
			key = "luminance",
			label = "gradeLuminance",
			min = -100,
			max = 100,
			default = 0,
			decimals = 1
		}
	}) do
		local row = page:Add("ixColorGradeParameter")
		row:SetDefinition(definition)
		row.OnCancelEdit = function() self.keyState[KEY_ESCAPE] = true end
		row.OnValueChanged = function(_, value, final)
			if (self.syncing) then return end

			local values = table.Copy(self.session:GetDocument().mixer[self.mixerIndex])
			values[definition.key] = value
			self.session:SetMixer(self.mixerIndex, values, false)

			if (final) then
				self.session:Commit()
				self:AddActivity(L(MIXER_BANDS[self.mixerIndex].label).." / "..L(definition.label))
			end
		end
		self.mixerRows[definition.key] = row
		row.gradePage = page
		self:AddPageChild(page, row, 48, 2)
	end

	self:AddCopy(page, "gradeMixerHint", 90)
end

function PANEL:BuildLUT()
	local page = self.pages.lut
	self.lutInfo = UI.Label(page, "", 20)
	self.lutInfo:SetWrap(true)
	self:AddPageChild(page, self.lutInfo, 68, 6)
	local strength = self:AddParameter(page, ix.colorgrade.PARAMETER_BY_KEY.lutStrength)
	strength.gradePage = page
	self:AddPageChild(page, UI.Button(page, "gradeBrowseLUT", function() self:BrowseFiles("lut") end), 42, 8)
	self:AddPageChild(page, UI.Button(page, "gradePasteLUT", function() self:PasteImport("lut") end), 42, 8)
	self:AddPageChild(page, UI.Button(page, "gradeClearLUT", function()
		self:Action("gradeClearLUT", function() self.session:ClearLUT() end)
	end), 42, 12)
	self:AddCopy(page, "gradeLUTPath", 72, 18)
	self:AddPageChild(page, UI.Button(page, "gradeExportCube", function() self:ConfirmCubeExport() end), 42, 8)
	self:AddPageChild(page, UI.Button(page, "gradeExportProfile", function() self:ExportProfile() end), 42, 8)
	self:AddPageChild(page, UI.Button(page, "gradeImportProfile", function() self:BrowseFiles("profile") end), 42, 8)
	self:AddPageChild(page, UI.Button(page, "gradePasteProfile", function() self:PasteImport("profile") end), 42, 12)
	self:AddCopy(page, "gradeProfilePath", 72, 18)
	self:AddCopy(page, "gradeLocalOnly", 70, 19)
end

function PANEL:BuildHistory()
	local page = self.pages.history
	local band = self:AddPageChild(page, page:Add("EditablePanel"), 44, 10)
	local undo = UI.Button(band, "gradeUndo", function()
		self:Action("gradeUndo", function() self.session:Undo() end)
	end)
	local redo = UI.Button(band, "gradeRedo", function()
		self:Action("gradeRedo", function() self.session:Redo() end)
	end)
	band.PerformLayout = function(_, w, h)
		undo:SetPos(0, 0)
		undo:SetSize(w * 0.5 - UI.Scale(4), h)
		redo:SetPos(w * 0.5 + UI.Scale(4), 0)
		redo:SetSize(w * 0.5 - UI.Scale(4), h)
	end
	self.historyUndo = undo
	self.historyRedo = redo
	self:AddCopy(page, "gradeHistoryHint", 72)
	self.historyList = page:Add("EditablePanel")
	self.historyList:Dock(TOP)
	self.historyList.Paint = function(_, w, h)
		for index = #self.activity, 1, -1 do
			local item = self.activity[index]
			local y = (#self.activity - index) * UI.Scale(34) + UI.Scale(17)
			UI.Text(item.label, UI.Scale(4), y, w - UI.Scale(64), 19, C.text)
			UI.Text(item.time, w - UI.Scale(4), y, UI.Scale(58), 17, C.muted, TEXT_ALIGN_RIGHT)
			UI.Line(0, y + UI.Scale(16), w, y + UI.Scale(16), C.grid)
		end
	end
	self.revertButton = UI.Button(page, "gradeRevert", function() self:ConfirmRevert() end)
	self.revertButton:Dock(BOTTOM)
	self.revertButton.gradeHeightRef = 44
	self.revertButton.gradeMarginRef = {0, 16, 0, 0}
	UI.ApplyMetrics(self.revertButton)
end

function PANEL:BuildBottom()
	self.bottom = self:Add("EditablePanel")
	self.bottom.Paint = function(_, w, h)
		UI.Fill(0, 0, w, h, C.panel)
		UI.Line(0, 0, w, 0, C.line)
	end
	self.scopes = {}

	for _, kind in ipairs({"histogram", "waveform", "vectorscope"}) do
		local scope = self.bottom:Add("ixColorGradeScope")
		scope:SetKind(kind)
		self.scopes[#self.scopes + 1] = scope
	end

	self.lookLabel = UI.Label(self.bottom, L("gradeLooks"), 18, true)
	self.previousLooks = UI.Button(self.bottom, "gradePrevious", function()
		self.presetPage = math.max(1, self.presetPage - 1)
		self:RefreshPresets()
	end)
	self.nextLooks = UI.Button(self.bottom, "gradeNext", function()
		self.presetPage = self.presetPage + 1
		self:RefreshPresets()
	end)
	self.presetButtons = {}

	for index = 1, PRESET_PAGE_SIZE do
		local button = self.bottom:Add("ixGratuaButton")
		button:SetActiveText("")
		button.DoClick = function(control)
			if (!control.preset or !self.session) then return end

			self:Action(control.preset.label, function() self.session:ApplyPreset(control.preset.id) end)
		end
		button.Paint = function(control, w, h)
			UI.Fill(0, 0, w, h, C.background)

			if (!control.preset) then return end

			local labelHeight = UI.Scale(27)
			local drawn, graded = false, false

			if (ix.colorgrade.DrawPreview and control.document) then
				drawn, graded = ix.colorgrade.DrawPreview(
					0,
					0,
					w,
					math.max(1, h - labelHeight),
					"graded",
					nil,
					control.document
				)
			end

			if (!drawn or !graded) then
				UI.Text(
					L("gradePreviewWarming"),
					w * 0.5,
					(h - labelHeight) * 0.5,
					w - UI.Scale(8),
					16,
					C.muted,
					TEXT_ALIGN_CENTER
				)
			end

			UI.Fill(0, h - labelHeight, w, labelHeight, control:IsHovered() and C.hover or C.raised)
			UI.Text(
				L(control.preset.label),
				UI.Scale(7),
				h - labelHeight * 0.5,
				w - UI.Scale(14),
				18,
				C.text
			)
		end
		self.presetButtons[index] = button
	end
end

function PANEL:SetSession(session)
	if (self.session == session) then
		self:Refresh()

		return
	end

	if (self.session) then
		if (self.session.OnChanged == self.sessionChanged) then
			self.session.OnChanged = self.previousOnChanged
		end

		self.session:Close()
		self.rows = {}
		self.wheels = {}
		self.activity = {}

		for _, page in pairs(self.pages) do
			page:Clear()
			page.childrenHeight = 0
			page:SetTall(0)
		end
	end

	self.session = session
	self.previousOnChanged = session.OnChanged
	self.sessionChanged = function(owner)
		if (self.previousOnChanged) then
			self.previousOnChanged(owner)
		end
		if (!IsValid(self)) then return end

		self:Refresh()
	end
	session.OnChanged = self.sessionChanged
	self.preview:SetSession(session)
	self:BuildPages()
	self:RefreshPresets()
	self:AddActivity(L("gradeOpened"))
	self:SetGroup("basic")
	self:Refresh()

	if (ix.colorgrade.RequestCapture) then
		ix.colorgrade.RequestCapture()
	end
end

function PANEL:GetStatePhrase()
	if (!self.session) then return "gradeConnecting" end
	if (self.session.pending) then return "gradePending" end
	if (self.session.conflict) then return "gradeConflictState" end
	if (self.session.error) then return "gradeErrorState" end
	if (ix.colorgrade.statusError) then return "gradeStorageWarningState" end
	if (self.session:IsDirty()) then return "gradeDraftState" end

	return "gradePublishedState"
end

function PANEL:Action(label, callback)
	if (!self.session) then return end
	if (IsValid(self.overlay) and !self.overlayAction) then return end
	if (!self:CommitInputs()) then return end

	self.session:Commit()
	local generation = self.session.generation
	callback()

	if (self.session.generation != generation) then
		self:AddActivity(L(label))
	end

	self:Refresh()
end

function PANEL:AddActivity(label)
	self.activity[#self.activity + 1] = {label = label, time = os.date("%H:%M")}

	if (#self.activity > MAX_ACTIVITY) then
		table.remove(self.activity, 1)
	end

	self:UpdateHistoryHeight()
end

function PANEL:UpdateHistoryHeight()
	if (IsValid(self.historyList)) then
		local height = #self.activity * UI.Scale(34)
		self.historyList:SetTall(height)
		self.pages.history:SetTall(self.pages.history.childrenHeight + height + UI.Scale(66))
	end
end

function PANEL:SetGroup(group)
	self.activeGroup = group
	self.search:SetText("")
	self.query = ""
	self:ApplyFilter()

	if (self.scroll.GetVBar) then
		self.scroll:GetVBar():SetScroll(0)
	end
end

function PANEL:ApplyFilter()
	local count = 0
	local searching = self.query != ""

	for group, page in pairs(self.pages) do
		page:SetVisible(!searching and group == self.activeGroup)
	end

	for _, collection in ipairs({self.rows, self.mixerRows or {}}) do
		for _, row in pairs(collection) do
			local matches = !searching or row.caption:utf8lower():find(self.query, 1, true) != nil
			row:SetVisible(matches)

			if (searching and matches) then
				count = count + 1
				local page = row.gradePage or self.pages[row.definition.group]
				page:SetVisible(true)
			end
		end
	end

	self.emptySearch:SetVisible(searching and count == 0)
	self.scroll:InvalidateLayout(true)
	self:RefreshTabSelection()
end

function PANEL:RefreshTabSelection()
	for group, button in pairs(self.tabs) do
		button.selected = group == self.activeGroup and self.query == ""
	end

	self.resetGroup:SetEnabled(
		self.session != nil and self.query == ""
		and self.activeGroup != "lut" and self.activeGroup != "history"
	)
end

function PANEL:Refresh()
	if (!self.session or self.syncing) then return end

	self.syncing = true
	local doc = self.session:GetDocument()

	if (!self.nameEntry:HasFocus()) then
		self.nameEntry:SetText(doc.name or "")
	end

	for key, row in pairs(self.rows) do
		row:SetValue(doc.params[key])
	end
	for _, wheel in ipairs(self.wheels) do
		wheel:Refresh()
	end

	if (IsValid(self.curve)) then
		self.curve:Refresh()
	end

	for channel, button in pairs(self.channelButtons or {}) do
		button.selected = channel == self.curveChannel
	end

	for key, row in pairs(self.mixerRows or {}) do
		row:SetValue(doc.mixer[self.mixerIndex][key])
	end

	if (IsValid(self.mixerTitle)) then
		self.mixerTitle:SetText(L(MIXER_BANDS[self.mixerIndex].label))
	end

	self.enabledButton.selected = doc.enabled
	self.enabledButton:SetActiveText(L(doc.enabled and "gradeEnabled" or "gradeBypassed"))
	self.previewButton.selected = self.session.preview
	self.freezeButton.selected = self.session.freeze
	self.freezeButton:SetActiveText(L(self.session.freeze and "gradeUnfreeze" or "gradeFreeze"))

	for _, mode in ipairs({"graded", "original", "split"}) do
		self[mode.."Button"].selected = self.session.compare == mode
	end

	self.undoButton:SetEnabled(self.session:CanUndo())
	self.redoButton:SetEnabled(self.session:CanRedo())
	self.historyUndo:SetEnabled(self.session:CanUndo())
	self.historyRedo:SetEnabled(self.session:CanRedo())
	self.publishButton:SetEnabled(!self.session.pending and !self.session.conflict and self.session:IsDirty())
	self.publishButton:SetActiveText(L(self.session.pending and "gradePublishing" or "gradePublish"))
	local lutInfo = doc:GetLUTInfo()
	self.lutInfo:SetText(lutInfo and L("gradeLUTLoaded", lutInfo.title or "", lutInfo.size) or L("gradeLUTEmpty"))
	self.revertButton:SetEnabled(!self.session.pending)
	self:RefreshTabSelection()
	self.syncing = false

	if (IsValid(self.overlay)) then
		self:BlockBackground(self)
	end
end

function PANEL:RefreshPresets()
	local presets = ix.colorgrade.PRESETS
	local pageCount = math.max(1, math.ceil(#presets / PRESET_PAGE_SIZE))
	self.presetPage = math.Clamp(self.presetPage, 1, pageCount)

	for index, button in ipairs(self.presetButtons) do
		local preset = presets[(self.presetPage - 1) * PRESET_PAGE_SIZE + index]
		button.preset = preset
		button.document = preset and ix.colorgrade.Preset(preset.id) or nil
		button:SetVisible(preset != nil)
	end

	self.previousLooks:SetEnabled(self.presetPage > 1)
	self.nextLooks:SetEnabled(self.presetPage < pageCount)
end

function PANEL:Publish()
	if (IsValid(self.overlay)) then return end
	if (!self.session or self.session.pending or self.session.conflict) then return end
	if (!self:CommitInputs()) then return end

	self.session:Commit()
	self.session:Publish()
	self:Refresh()
end

function PANEL:CommitInputs()
	if (!self.session) then return false end

	for _, collection in ipairs({self.rows, self.mixerRows or {}}) do
		for _, row in pairs(collection) do
			local success, errorKey, target = row:TryCommitInput()

			if (!success) then
				self:ShowNotice(errorKey)
				if (IsValid(target)) then
					target:RequestFocus()
				end

				return false
			end
		end
	end

	local name = self.nameEntry:GetValue()

	if (name != self.session:GetDocument().name) then
		if (!self.session:SetName(name)) then
			self:ShowNotice("gradeInvalidName")
			self.nameEntry:RequestFocus()

			return false
		end

		self:AddActivity(L("gradeRename"))
	end

	self.nameEntry:KillFocus()

	return true
end

function PANEL:ShowNotice(phrase, argument)
	self.notice = argument and L(phrase, argument) or L(phrase)
	self.noticeUntil = RealTime() + NOTICE_SECONDS
end

function PANEL:BlockBackground(parent)
	for _, child in ipairs(parent:GetChildren()) do
		if (child == self.overlay) then continue end

		if (!self.modalInputs[child]) then
			self.modalInputs[child] = {
				enabled = child:IsEnabled(),
				focusable = child.ixFocusable
			}
		end

		self:BlockBackground(child)
		child.ixFocusable = false
		child:SetEnabled(false)
	end
end

function PANEL:RestoreBackground(parent)
	for _, child in ipairs(parent:GetChildren()) do
		if (!IsValid(child)) then continue end

		local state = self.modalInputs[child]

		if (state) then
			child.ixFocusable = state.focusable
			child:SetEnabled(state.enabled)
		end

		self:RestoreBackground(child)
	end
end

function PANEL:OpenOverlay(title, message, height)
	if (IsValid(self.overlay)) then
		self.overlay:Remove()
	end

	local overlay = self:Add("EditablePanel")
	local previousFocus = vgui.GetKeyboardFocus()
	overlay:SetZPos(100)
	overlay:SetMouseInputEnabled(true)
	overlay:SetKeyboardInputEnabled(true)
	overlay.Paint = function(_, w, h) UI.Fill(0, 0, w, h, C.scrim) end
	local body = overlay:Add("EditablePanel")
	body.Paint = function(_, w, h)
		UI.Fill(0, 0, w, h, C.panel)
		GC.DrawNotchedBorder(0, 0, w, h, C.line, math.max(1, UI.Scale(1)))
	end
	body.gradePaddingRef = {22, 18, 22, 18}
	UI.ApplyMetrics(body)
	local heading = UI.Label(body, L(title), 26)
	DockTop(heading, 38, 8)
	local description = UI.Label(body, message, 20, true)
	description:SetWrap(true)
	DockTop(description, 108, 12)
	local actions = body:Add("EditablePanel")
	actions:Dock(BOTTOM)
	actions.gradeHeightRef = 42
	UI.ApplyMetrics(actions)
	local content = body:Add("EditablePanel")
	content:Dock(FILL)
	overlay.PerformLayout = function(_, w, h)
		local width = math.min(w - UI.Scale(80), UI.Scale(900))
		local bodyHeight = math.min(h - UI.Scale(50), UI.Scale(height or 410))
		body:SetPos((w - width) * 0.5, (h - bodyHeight) * 0.5)
		body:SetSize(width, bodyHeight)
	end
	self.overlay = overlay
	self.modalInputs = {}
	self:BlockBackground(self)
	overlay.OnRemove = function(owner)
		if (self.overlay != owner) then return end

		self.overlay = nil

		self:RestoreBackground(self)
		self.modalInputs = nil

		if (!IsValid(self)) then return end

		self:Refresh()

		if (IsValid(previousFocus) and previousFocus:IsEnabled()) then
			previousFocus:RequestFocus()
		end
	end
	overlay:RequestFocus()
	overlay:SetSize(self:GetSize())
	overlay:InvalidateLayout(true)

	return content, actions, description
end

function PANEL:OverlayActions(actions, definitions)
	local buttons = {}
	local overlay = self.overlay

	for _, definition in ipairs(definitions) do
		local button = UI.Button(actions, definition.label, function()
			if (self.overlay != overlay) then return end

			self.overlayAction = true
			local success, keep = true, nil

			if (definition.callback) then
				success, keep = pcall(definition.callback)
			end

			self.overlayAction = nil

			if (!success) then
				error(keep)
			end

			if (!keep and IsValid(overlay) and self.overlay == overlay) then
				overlay:Remove()
			end
		end, definition.primary)
		buttons[#buttons + 1] = button
	end

	if (IsValid(buttons[1])) then
		buttons[1]:RequestFocus()
	end

	actions.PerformLayout = function(_, w, h)
		local gap = UI.Scale(10)
		local width = (w - gap * (#buttons - 1)) / #buttons

		for index, button in ipairs(buttons) do
			button:SetPos((index - 1) * (width + gap), 0)
			button:SetSize(width, h)
		end
	end
end

function PANEL:ConfirmReset()
	local _, actions = self:OpenOverlay("gradeReset", L("gradeResetConfirm"), 286)
	self:OverlayActions(actions, {
		{label = "gradeCancel"},
		{
			label = "gradeReset",
			callback = function()
				self:Action("gradeReset", function() self.session:Reset() end)
			end
		}
	})
end

function PANEL:ConfirmRevert()
	local _, actions = self:OpenOverlay("gradeRevert", L("gradeRevertConfirm"), 286)
	self:OverlayActions(actions, {
		{label = "gradeCancel"},
		{
			label = "gradeRevert",
			callback = function()
				self:Action("gradeRevert", function() self.session:Revert() end)
			end
		}
	})
end

function PANEL:ShowHelp()
	local _, actions, description = self:OpenOverlay("gradeHelp", L("gradeHelpText"), 448)
	DockTop(description, 260, 12)
	self:OverlayActions(actions, {{label = "gradeClose"}})
end

function PANEL:PasteImport(kind)
	local profile = kind == "profile"
	local content, actions, description = self:OpenOverlay(
		profile and "gradePasteProfile" or "gradePasteLUT",
		L(profile and "gradePasteProfileHint" or "gradePasteLUTHint"),
		680
	)
	DockTop(description, 78, 12)
	local entry = UI.Entry(content, true)
	entry:Dock(FILL)
	entry:SetPlaceholderText(L(profile and "gradeJSONPlaceholder" or "gradeCubePlaceholder"))
	entry:SetTabbingDisabled(true)
	self:OverlayActions(actions, {
		{label = "gradeCancel"},
		{
			label = "gradeImport",
			callback = function()
				local success, errorKey = self:ImportText(kind, entry:GetText())

				if (!success) then
					description:SetText(L(errorKey or "gradeInvalidDocument"))
					description:SetTextColor(C.warning)

					return true
				end
			end
		}
	})
	entry:RequestFocus()
end

function PANEL:BrowseFiles(kind)
	local profile = kind == "profile"
	local directory = DATA_ROOT..(profile and "/profiles/" or "/luts/")
	local extension = profile and ".json" or ".cube"
	local files = file.Find(directory.."*"..extension, "DATA") or {}

	if (!profile) then
		for _, name in ipairs(file.Find(directory.."*.cube.txt", "DATA") or {}) do
			files[#files + 1] = name
		end
	end

	table.sort(files)
	local content, actions, description = self:OpenOverlay(
		profile and "gradeImportProfile" or "gradeBrowseLUT",
		L("gradeBrowserHint", "data/"..directory),
		650
	)
	DockTop(description, 82, 12)
	local scroll = content:Add("ixGratuaScroll")
	scroll:Dock(FILL)
	local offered = 0

	for _, name in ipairs(files) do
		local valid = isstring(name) and name != "" and !name:find("[/\\:%c]")
			and !name:find("..", 1, true)

		if (valid and offered < MAX_LOCAL_FILES) then
			offered = offered + 1
			local button = UI.Button(scroll, "gradeImport", function()
				local path = directory..name
				local size = file.Size(path, "DATA")

				if (size < 0 or size > MAX_IMPORT_BYTES) then
					description:SetText(L("gradeCubeTooLarge"))

					return
				end

				local text = file.Read(path, "DATA")
				local success, errorKey = self:ImportText(kind, text)

				if (!success) then
					description:SetText(L(errorKey or "gradeImportFailed"))
					description:SetTextColor(C.warning)

					return
				end

				self.overlay:Remove()
				self.overlay = nil
			end)
			button:SetActiveText(name)

			DockTop(button, 42, 5)
		end
	end

	if (offered == 0) then
		local label = UI.Label(scroll, L("gradeBrowserEmpty"), 20, true)
		label:SetWrap(true)
		DockTop(label, 100)
	elseif (#files > MAX_LOCAL_FILES) then
		description:SetText(L("gradeBrowserLimit", MAX_LOCAL_FILES, "data/"..directory))
	end

	self:OverlayActions(actions, {{label = "gradeClose"}})
end

function PANEL:ImportText(kind, text)
	if (!self.session) then return false, "gradeInvalidDocument" end
	if (!isstring(text)) then return false, "gradeImportFailed" end
	if (#text > MAX_IMPORT_BYTES) then return false, "gradeCubeTooLarge" end

	if (kind == "lut") then
		if (!self:CommitInputs()) then return false, "gradeInvalidParameter" end

		self.session:Commit()
		local success, errorKey = self.session:SetLUT(text)

		if (!success) then return false, errorKey end

		self:AddActivity(L("gradeImportLUT"))
		self:Refresh()

		return true
	end

	local document, errorKey = ix.colorgrade.DecodeDocument(text)

	if (!document) then return false, errorKey or "gradeInvalidDocument" end
	if (!self:CommitInputs()) then return false, "gradeInvalidParameter" end

	self.session:Commit()
	local success, reason = self.session:ReplaceDocument(document)

	if (!success) then return false, reason end

	self:AddActivity(L("gradeImportProfile"))
	self:Refresh()

	return true
end

function PANEL:ExportProfile()
	if (!self.session) then return false end
	if (!self:CommitInputs()) then return false end

	local doc = self.session:GetDocument()
	local text = doc:Encode()

	if (!text) then
		self:ShowNotice("gradeExportFailed")

		return false
	end

	local directory = DATA_ROOT.."/profiles/"
	file.CreateDir(directory)
	local path = ExportPath(directory, doc.name, ".json")

	if (!path) then
		self:ShowNotice("gradeExportFailed")

		return false
	end

	file.Write(path, text)

	if (file.Read(path, "DATA") != text) then
		self:ShowNotice("gradeExportFailed")

		return false
	end

	self:ShowNotice("gradeExported", "data/"..path)

	return true
end

function PANEL:ConfirmCubeExport()
	if (!self:CommitInputs()) then return end

	local content, actions, description = self:OpenOverlay("gradeExportCube", L("gradeExportSpatialWarning"), 380)
	DockTop(description, 140, 12)
	local size = ix.colorgrade.MAX_LUT_SIZE
	local row = content:Add("ixColorGradeParameter")
	DockTop(row, 48)
	row:SetDefinition({
		label = "gradeCubeResolution",
		min = 2,
		max = ix.colorgrade.MAX_LUT_SIZE,
		default = ix.colorgrade.MAX_LUT_SIZE,
		decimals = 0
	})
	row:SetValue(size)
	row.OnCancelEdit = function() self.keyState[KEY_ESCAPE] = true end
	row.OnValueChanged = function(_, value) size = value end
	self:OverlayActions(actions, {
		{label = "gradeCancel"},
		{
			label = "gradeExportCube",
			callback = function()
				local success, _, target = row:TryCommitInput()

				if (!success) then
					description:SetText(L("gradeInvalidCubeSize"))
					if (IsValid(target)) then
						target:RequestFocus()
					end

					return true
				end

				local text, errorKey = self.session:GetDocument():ExportCube(math.Round(size))

				if (!text) then
					description:SetText(L(errorKey or "gradeExportFailed"))

					return true
				end

				local directory = DATA_ROOT.."/luts/"
				file.CreateDir(directory)
				local doc = self.session:GetDocument()
				local path = ExportPath(directory, doc.name, ".cube.txt")

				if (!path) then
					description:SetText(L("gradeExportFailed"))

					return true
				end

				file.Write(path, text)

				if (file.Read(path, "DATA") != text) then
					description:SetText(L("gradeExportFailed"))

					return true
				end

				self:ShowNotice("gradeCubeExported", "data/"..path)
			end
		}
	})
end

function PANEL:TryClose()
	if (self.closing) then return end
	if (self.session and !self:CommitInputs()) then return end

	if (!self.session or (!self.session:IsDirty() and !self.session.pending)) then
		self:Close()

		return
	end

	local _, actions = self:OpenOverlay(
		"gradeUnsavedTitle",
		L(self.session.pending and "gradePendingClose" or "gradeUnsavedClose"),
		326
	)
	self:OverlayActions(actions, {
		{label = "gradeKeepEditing"},
		{
			label = "gradeSaveLocalClose",
			callback = function()
				if (!self:ExportProfile()) then return true end

				self:Close()
			end
		},
		{label = "gradeDiscardClose", callback = function() self:Close() end}
	})
end

function PANEL:Close()
	if (self.closing) then return end

	self.closing = true
	self:Remove()
end

function PANEL:OnRemove()
	if (!self.session) then return end

	if (self.session.OnChanged == self.sessionChanged) then
		self.session.OnChanged = self.previousOnChanged
	end

	self.session:Close()
end

function PANEL:HandleEscape()
	if (gui.IsGameUIVisible()) then
		gui.HideGameUI()
	end

	if (IsValid(self.overlay)) then
		self.overlay:Remove()

		return
	end

	for _, collection in ipairs({self.rows, self.mixerRows or {}}) do
		for _, row in pairs(collection) do
			if (IsValid(row.slider.entry) and row.slider.entry:HasFocus()) then
				row.slider:EndEdit()

				return
			end
		end
	end

	self:TryClose()
end

function PANEL:OnKeyCodeTyped(key)
	if (key == KEY_ESCAPE) then
		return true
	end
end

function PANEL:Think()
	local scale = GC.Scale(1)
	local scaleChanged = self.layoutScale != scale

	if (scaleChanged) then
		self.layoutScale = scale
		UI.RescaleTree(self)
		self:UpdateHistoryHeight()
	end

	if (scaleChanged or self:GetWide() != ScrW() or self:GetTall() != ScrH()) then
		self:SetSize(ScrW(), ScrH())
		self:InvalidateLayout(true)
	end

	if (!self.session) then return end

	local ctrl = input.IsKeyDown(KEY_LCONTROL) or input.IsKeyDown(KEY_RCONTROL)
	local shift = input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT)
	local focus = vgui.GetKeyboardFocus()
	local typing = IsValid(focus) and (focus:GetClassName() == "TextEntry" or focus.ixEntryOwner != nil)

	for _, key in ipairs(SHORTCUTS) do
		local down = input.IsKeyDown(key)

		if (down and !self.keyState[key]) then
			if (key == KEY_ESCAPE) then
				self:HandleEscape()
			elseif (ctrl and key == KEY_S and !IsValid(self.overlay)) then
				self:Publish()
			elseif (ctrl and !typing and !IsValid(self.overlay)) then
				if (key == KEY_Z and !shift) then
					self:Action("gradeUndo", function() self.session:Undo() end)
				elseif (key == KEY_Y or (key == KEY_Z and shift)) then
					self:Action("gradeRedo", function() self.session:Redo() end)
				end
			end
		end

		self.keyState[key] = down
	end

	local status = self:GetStatePhrase()

	local undo = self.session:CanUndo()
	local redo = self.session:CanRedo()

	if (self.lastState != status or self.lastError != self.session.error
		or self.lastStorageError != ix.colorgrade.statusError
		or self.lastUndo != undo or self.lastRedo != redo) then
		self.lastState = status
		self.lastError = self.session.error
		self.lastStorageError = ix.colorgrade.statusError
		self.lastUndo = undo
		self.lastRedo = redo
		self:Refresh()
	end
end

function PANEL:Paint(w, h)
	UI.Fill(0, 0, w, h, C.background)
end

function PANEL:PaintFooter(w, h)
	UI.Fill(0, 0, w, h, C.panel)
	UI.Line(0, 0, w, 0, C.line)

	local message = L("gradeFooterHint")
	local color = C.muted

	if (self.session and self.session.conflict) then
		message = L("gradeConflictHelp")
		color = C.warning
	elseif (self.session and self.session.error) then
		message = L(self.session.error)
		color = C.warning
	elseif (ix.colorgrade.statusError) then
		message = L(ix.colorgrade.statusError)
		color = C.warning
	elseif (self.notice and RealTime() < self.noticeUntil) then
		message = self.notice
		color = C.text
	elseif (self.session and self.session.pending) then
		message = L("gradePendingHint")
	end

	UI.Text(message, UI.Scale(16), h * 0.5, w - UI.Scale(32), 18, color)
end

function PANEL:PerformLayout(w, h)
	local headerH = UI.Scale(HEADER_HEIGHT)
	local toolbarH = UI.Scale(TOOLBAR_HEIGHT)
	local footerH = UI.Scale(FOOTER_HEIGHT)
	local inspectorW = UI.Scale(INSPECTOR_WIDTH)
	local bottomH = UI.Scale(BOTTOM_HEIGHT)
	local leftW = w - inspectorW
	local contentY = headerH + toolbarH
	local contentH = h - contentY - footerH
	self.header:SetPos(0, 0)
	self.header:SetSize(w, headerH)
	self.toolbar:SetPos(0, headerH)
	self.toolbar:SetSize(w, toolbarH)
	self.footer:SetPos(0, h - footerH)
	self.footer:SetSize(w, footerH)
	self.inspector:SetPos(leftW, contentY)
	self.inspector:SetSize(inspectorW, contentH)
	self.bottom:SetPos(0, h - footerH - bottomH)
	self.bottom:SetSize(leftW, bottomH)
	self.preview:SetPos(0, contentY)
	self.preview:SetSize(leftW, math.max(1, contentH - bottomH))

	local closeSize = UI.Scale(36)
	self.closeButton:SetPos(w - closeSize - UI.Scale(14), (headerH - closeSize) * 0.5)
	self.closeButton:SetSize(closeSize, closeSize)
	local publishW = UI.Scale(205)
	self.publishButton:SetPos(w - closeSize - publishW - UI.Scale(28), UI.Scale(16))
	self.publishButton:SetSize(publishW, headerH - UI.Scale(32))
	local nameW = UI.Scale(265)
	self.nameEntry:SetPos(w - closeSize - publishW - nameW - UI.Scale(42), UI.Scale(16))
	self.nameEntry:SetSize(nameW, headerH - UI.Scale(32))

	local x = UI.Scale(12)

	for _, button in ipairs(self.toolbarButtons) do
		button:SetPos(x, UI.Scale(6))
		button:SetSize(UI.Scale(button.widthRef), toolbarH - UI.Scale(12))
		x = x + UI.Scale(button.widthRef + 6)
	end

	local gap = UI.Scale(4)
	local tabW = (inspectorW - UI.Scale(24) - gap * (TAB_COLUMNS - 1)) / TAB_COLUMNS
	local tabH = UI.Scale(38)

	for index, tab in ipairs(TABS) do
		self.tabs[tab.key]:SetPos(
			UI.Scale(12) + ((index - 1) % TAB_COLUMNS) * (tabW + gap),
			UI.Scale(10) + math.floor((index - 1) / TAB_COLUMNS) * (tabH + gap)
		)
		self.tabs[tab.key]:SetSize(tabW, tabH)
	end

	local searchY = UI.Scale(96)
	self.search:SetPos(UI.Scale(14), searchY)
	self.search:SetSize(inspectorW - UI.Scale(28), UI.Scale(38))
	self.resetGroup:SetPos(UI.Scale(14), contentH - UI.Scale(48))
	self.resetGroup:SetSize(inspectorW - UI.Scale(28), UI.Scale(36))
	self.scroll:SetPos(UI.Scale(2), searchY + UI.Scale(46))
	self.scroll:SetSize(inspectorW - UI.Scale(4), math.max(1, contentH - searchY - UI.Scale(104)))

	local scopeH = UI.Scale(158)
	local scopeGap = UI.Scale(6)
	local scopeW = (leftW - scopeGap * 4) / 3

	for index, scope in ipairs(self.scopes) do
		scope:SetPos(scopeGap + (index - 1) * (scopeW + scopeGap), UI.Scale(6))
		scope:SetSize(scopeW, scopeH)
	end

	self.lookLabel:SetPos(UI.Scale(12), scopeH + UI.Scale(9))
	self.lookLabel:SetSize(leftW * 0.5, UI.Scale(27))
	self.previousLooks:SetPos(leftW - UI.Scale(178), scopeH + UI.Scale(9))
	self.previousLooks:SetSize(UI.Scale(78), UI.Scale(27))
	self.nextLooks:SetPos(leftW - UI.Scale(94), scopeH + UI.Scale(9))
	self.nextLooks:SetSize(UI.Scale(78), UI.Scale(27))

	local looksY = scopeH + UI.Scale(43)
	local looksW = (leftW - scopeGap * (PRESET_PAGE_SIZE + 1)) / PRESET_PAGE_SIZE

	for index, button in ipairs(self.presetButtons) do
		button:SetPos(scopeGap + (index - 1) * (looksW + scopeGap), looksY)
		button:SetSize(looksW, math.max(1, bottomH - looksY - UI.Scale(8)))
	end

	if (IsValid(self.overlay)) then
		self.overlay:SetSize(w, h)
	end
end

vgui.Register("ixColorGradeEditor", PANEL, "EditablePanel")
