local function Director()
	return ix.director
end

local function ED()
	return ix.gratua.editor
end

local TIER_LABEL = {ambient = "Ambient", tense = "Tense", combat = "Combat"}

local function SplitCSV(text)
	local out = {}

	for _, part in ipairs(string.Explode(",", text or "")) do
		part = string.Trim(part)

		if (part != "") then
			out[#out + 1] = part
		end
	end

	return out
end

local function ParseLayers(text)
	local layers = {}
	local count = 0

	for _, pair in ipairs(SplitCSV(text)) do
		local name, value = string.match(pair, "^(.-)%s*=%s*(.+)$")

		if (name and name != "" and tonumber(value)) then
			layers[string.Trim(name)] = tonumber(value)
			count = count + 1
		end
	end

	if (count == 0) then return nil end

	return layers
end

local function LayersToText(layers)
	if (!istable(layers)) then return "" end

	local names = {}

	for name in pairs(layers) do
		names[#names + 1] = name
	end

	table.sort(names)

	local parts = {}

	for _, name in ipairs(names) do
		parts[#parts + 1] = name.."="..tostring(layers[name])
	end

	return table.concat(parts, ", ")
end

local PANEL = {}

function PANEL:Init()
	local GC = ix.gratua

	self:SetSize(GC.Scale(1020), GC.Scale(720))
	self:Center()
	self:MakePopup()
	self:DockPadding(GC.Scale(6), GC.Scale(6), GC.Scale(6), GC.Scale(6))

	self.Paint = function(_, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {alpha = 250, border = GC.colors.red})
	end

	self.comps = {}
	self.compIDs = {}
	self.playlists = {}
	self.mapSel = {}
	self.currentMap = ""
	self.selectedID = nil
	self.working = nil

	local header = self:Add("EditablePanel")
	header:Dock(TOP)
	header:SetTall(GC.Scale(52))
	header.Paint = function(_, w, h)
		GC.DrawHeaderBand(0, 0, w, h, "red", {border = GC.colors.red})
		GC.DrawText("MUSIC PLAYLISTS", GC.GetFont("disp", 23), GC.Scale(18), h * 0.5,
			GC.colors.red, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		GC.DrawText(self.currentMap or "", GC.GetFont("cond", 15), w - GC.Scale(58), h * 0.5,
			GC.colors.txDim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end

	local close = header:Add("ixGratuaButton")
	close:Dock(RIGHT)
	close:DockMargin(0, GC.Scale(9), GC.Scale(9), GC.Scale(9))
	close:SetWide(GC.Scale(40))
	close:SetButtonStyle("outline")
	close:SetActiveText("X")
	close.DoClick = function() self:Remove() end

	local footer = self:Add("EditablePanel")
	footer:Dock(BOTTOM)
	footer:SetTall(GC.Scale(50))
	footer:DockPadding(GC.Scale(6), GC.Scale(8), GC.Scale(6), GC.Scale(6))
	footer.Paint = nil

	self.saveBtn = footer:Add("ixGratuaButton")
	self.saveBtn:Dock(RIGHT)
	self.saveBtn:SetWide(GC.Scale(150))
	self.saveBtn:SetButtonStyle("solid")
	self.saveBtn:SetAccent(GC.colors.green)
	self.saveBtn:SetActiveText("SAVE")
	self.saveBtn.DoClick = function() self:Save() end

	self.deleteBtn = footer:Add("ixGratuaButton")
	self.deleteBtn:Dock(RIGHT)
	self.deleteBtn:DockMargin(GC.Scale(6), 0, 0, 0)
	self.deleteBtn:SetWide(GC.Scale(120))
	self.deleteBtn:SetButtonStyle("outline")
	self.deleteBtn:SetAccent(GC.colors.red)
	self.deleteBtn:SetActiveText("DELETE")
	self.deleteBtn.DoClick = function() self:DeleteCurrent() end

	self.activateBtn = footer:Add("ixGratuaButton")
	self.activateBtn:Dock(LEFT)
	self.activateBtn:SetWide(GC.Scale(210))
	self.activateBtn:SetButtonStyle("outline")
	self.activateBtn:SetAccent(GC.colors.cyan)
	self.activateBtn:SetActiveText("ACTIVATE ON THIS MAP")
	self.activateBtn.DoClick = function() self:Activate() end

	local col = self:Add("EditablePanel")
	col:Dock(LEFT)
	col:SetWide(GC.Scale(288))
	col:DockMargin(0, GC.Scale(6), GC.Scale(6), GC.Scale(6))
	col:DockPadding(GC.Scale(6), GC.Scale(6), GC.Scale(6), GC.Scale(6))
	col.Paint = function(_, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {})
	end

	local newBtn = col:Add("ixGratuaButton")
	newBtn:Dock(BOTTOM)
	newBtn:SetTall(GC.Scale(34))
	newBtn:SetButtonStyle("solid")
	newBtn:SetAccent(GC.colors.green)
	newBtn:SetActiveText("+ NEW PLAYLIST")
	newBtn.DoClick = function() self:NewPlaylist() end

	self.list = col:Add("ixGratuaScroll")
	self.list:Dock(FILL)
	self.list:DockMargin(0, 0, 0, GC.Scale(6))

	self.form = self:Add("ixGratuaForm")
	self.form:Dock(FILL)
	self.form:DockMargin(0, GC.Scale(6), 0, GC.Scale(6))

	self:UpdateButtons()
end

function PANEL:OnKeyCodePressed(key)
	if (key == KEY_ESCAPE) then
		self:Remove()
		return true
	end
end

function PANEL:UpdateButtons()
	local has = self.working != nil
	local saved = has and self.playlists[self.working.id] != nil

	if (IsValid(self.saveBtn)) then
		self.saveBtn:SetDisabled(!has)
	end

	if (IsValid(self.deleteBtn)) then
		self.deleteBtn:SetDisabled(!has)
	end

	if (IsValid(self.activateBtn)) then
		self.activateBtn:SetDisabled(!saved)
		self.activateBtn:SetActiveText(saved and "ACTIVATE ON THIS MAP" or "SAVE TO ACTIVATE")
	end
end

function PANEL:SetData(payload)
	self.comps = payload.comps or {}
	self.playlists = payload.playlists or {}
	self.mapSel = payload.mapSel or {}
	self.currentMap = payload.currentMap or ""

	self.compIDs = {}

	for _, comp in ipairs(self.comps) do
		self.compIDs[#self.compIDs + 1] = comp.id
	end

	table.sort(self.compIDs)

	self:RebuildList()

	if (self.selectedID and self.playlists[self.selectedID]) then
		self:Edit(self.selectedID)
	elseif (self.working and !self.playlists[self.working.id]) then
		self:RebuildForm()
	else
		self.working = nil
		self.form:Clear()
		self:UpdateButtons()
	end
end

function PANEL:RebuildList()
	local GC = ix.gratua

	self.list:Clear()

	local ids = {}

	for id in pairs(self.playlists) do
		ids[#ids + 1] = id
	end

	table.sort(ids)

	local activeID = self.mapSel[string.lower(self.currentMap)]

	for _, id in ipairs(ids) do
		local def = self.playlists[id]

		local row = self.list:Add("ixGratuaButton")
		row:Dock(TOP)
		row:SetTall(GC.Scale(34))
		row:DockMargin(0, 0, 0, GC.Scale(4))

		local tag = ""

		if (id == activeID) then
			row:SetButtonStyle("solid")
			row:SetAccent(GC.colors.green)
			tag = "  ▸"
		elseif (def.global) then
			row:SetButtonStyle("outline")
			row:SetAccent(GC.colors.cyan)
			tag = "  *"
		else
			row:SetButtonStyle("outline")
		end

		row:SetActiveText(def.name..tag)
		row.DoClick = function() self:Edit(id) end
	end
end

function PANEL:MakeWorking(def)
	local director = Director()

	local working = {
		id = def.id,
		name = def.name,
		global = def.global == true,
		mapsText = table.concat(director.MapsToList(def), ", "),
		tuning = table.Copy(def.tuning or director.DEFAULT_TUNING),
		tiers = {}
	}

	for _, tierName in ipairs(director.TIERS) do
		local out = {}
		local tier = def.tiers and def.tiers[tierName]

		for _, target in ipairs((tier and tier.targets) or {}) do
			out[#out + 1] = {
				comp = target.comp or "",
				section = target.section or "",
				volume = target.volume == nil and 1 or target.volume,
				loop = target.loop != false,
				loopCrossfade = target.loopCrossfade or 0,
				stems = LayersToText(target.layers)
			}
		end

		working.tiers[tierName] = {targets = out}
	end

	return working
end

function PANEL:Edit(id)
	local def = self.playlists[id]
	if (!def) then return end

	self.selectedID = id
	self.working = self:MakeWorking(def)
	self:RebuildForm()
end

function PANEL:RebuildForm()
	local GC = ix.gratua
	local director = Director()
	local working = self.working

	self.form:Clear()

	if (!working) then
		self:UpdateButtons()
		return
	end

	self.form:AddSection("PLAYLIST", working.id):SetAuthoredAurebesh(true)
	self.form:AddNote(function()
		local active = self.mapSel[string.lower(self.currentMap)]
		return "Active on "..self.currentMap..": "..(active or "none")
	end)
	self.form:AddField("Name", working.name, {onSet = function(v) working.name = v end})
	self.form:AddToggle("Global default", working.global, function(state) working.global = state end)
	self.form:AddField("Default on maps", working.mapsText, {onSet = function(v) working.mapsText = v end})
	self.form:AddButton("+ ADD THIS MAP", "ghost", GC.colors.cyan, function()
		working.mapsText = (working.mapsText != "" and (working.mapsText..", ") or "")..self.currentMap
		self:RebuildForm()
	end)

	if (#self.compIDs > 0) then
		self.form:AddNote(function()
			return "Registered compositions: "..table.concat(self.compIDs, ", ")
				.."\nTracks accept a composition id OR a sound file path (e.g. gratua_music/ambient.ogg)."
		end)
	end

	self.form:AddSection("ESCALATION", "TUNING")
	self.form:AddNumber("Tense radius", working.tuning.tenseRadius, {
		min = 128,
		max = 20000,
		onSet = function(v) working.tuning.tenseRadius = v end
	})
	self.form:AddNumber("Combat radius", working.tuning.combatRadius, {
		min = 128,
		max = 20000,
		onSet = function(v) working.tuning.combatRadius = v end
	})
	self.form:AddNumber("Tense hold (s)", working.tuning.tenseHold, {
		min = 0,
		max = 120,
		decimals = 1,
		onSet = function(v) working.tuning.tenseHold = v end
	})
	self.form:AddNumber("Combat hold (s)", working.tuning.combatHold, {
		min = 0,
		max = 120,
		decimals = 1,
		onSet = function(v) working.tuning.combatHold = v end
	})
	self.form:AddNumber("Tier crossfade (s)", working.tuning.blend, {
		min = 0,
		max = 30,
		decimals = 1,
		onSet = function(v) working.tuning.blend = v end
	})
	self.form:AddNumber("Initial fade-in (s)", working.tuning.fadeIn, {
		min = 0,
		max = 30,
		decimals = 1,
		onSet = function(v) working.tuning.fadeIn = v end
	})

	for _, tierName in ipairs(director.TIERS) do
		local tier = working.tiers[tierName]

		self.form:AddSection(string.upper(TIER_LABEL[tierName]).." TIER", tierName)

		for i, target in ipairs(tier.targets) do
			self.form:AddField(TIER_LABEL[tierName].." #"..i.." — comp id / sound path", target.comp, {
				onSet = function(v) target.comp = v end
			})
			self.form:AddField("- section (optional)", target.section, {onSet = function(v) target.section = v end})
			self.form:AddNumber("- volume", target.volume, {
				min = 0,
				max = 2,
				decimals = 2,
				onSet = function(v) target.volume = v end
			})
			self.form:AddToggle("- loop", target.loop, function(state) target.loop = state end)
			self.form:AddNumber("- loop crossfade (s)", target.loopCrossfade, {
				min = 0,
				max = 30,
				decimals = 1,
				onSet = function(v) target.loopCrossfade = v end
			})
			self.form:AddField("- stems (Name=vol, ...)", target.stems, {onSet = function(v) target.stems = v end})
			self.form:AddButton("REMOVE #"..i, "outline", GC.colors.red, function()
				table.remove(tier.targets, i)
				self:RebuildForm()
			end)
		end

		self.form:AddButton("+ ADD TRACK TO "..string.upper(TIER_LABEL[tierName]), "ghost", GC.colors.green, function()
			tier.targets[#tier.targets + 1] = {
				comp = "",
				section = "",
				volume = 1,
				loop = true,
				loopCrossfade = 0,
				stems = ""
			}

			self:RebuildForm()
		end)
	end

	self:UpdateButtons()
end

function PANEL:HarvestRaw()
	local director = Director()
	local working = self.working
	local tiers = {}

	for _, tierName in ipairs(director.TIERS) do
		local targets = {}

		for _, target in ipairs(working.tiers[tierName].targets) do
			local comp = string.Trim(target.comp or "")

			if (comp != "") then
				local section = string.Trim(target.section or "")

				targets[#targets + 1] = {
					comp = comp,
					section = section != "" and section or nil,
					volume = target.volume,
					loop = target.loop,
					loopCrossfade = target.loopCrossfade,
					layers = ParseLayers(target.stems)
				}
			end
		end

		tiers[tierName] = {targets = targets}
	end

	return {
		name = working.name,
		global = working.global,
		maps = SplitCSV(working.mapsText),
		tuning = working.tuning,
		tiers = tiers
	}
end

function PANEL:Save()
	if (!self.working) then return end

	self.selectedID = self.working.id
	netstream.Start("ixMusicSave", self.working.id, self:HarvestRaw())
end

function PANEL:Activate()
	if (!self.working) then return end

	netstream.Start("ixMusicActivate", self.working.id)
end

function PANEL:DeleteCurrent()
	if (!self.working) then return end

	local id = self.working.id

	if (!self.playlists[id]) then
		self.working = nil
		self.selectedID = nil
		self.form:Clear()
		self:UpdateButtons()
		return
	end

	ED().Confirm("Delete playlist '"..id.."'?", function()
		if (!IsValid(self)) then return end
		netstream.Start("ixMusicDelete", id)
		self.selectedID = nil
	end)
end

function PANEL:NewPlaylist()
	ED().Prompt("New playlist id", "", function(text)
		if (!IsValid(self)) then return end

		local id = string.lower(string.gsub(string.Trim(text or ""), "[^%w_]", "_"))
		if (id == "") then return end

		self.selectedID = nil
		self.working = self:MakeWorking(Director().NormalizePlaylist(id, {name = id}))
		self:RebuildForm()
	end)
end

vgui.Register("ixMusicEditor", PANEL, "EditablePanel")

netstream.Hook("ixMusicEditorOpen", function(payload)
	local editor = ix.gui.musicEditor

	if (!IsValid(editor)) then
		editor = vgui.Create("ixMusicEditor")
		ix.gui.musicEditor = editor
	end

	editor:SetData(payload)
end)

netstream.Hook("ixMusicNotify", function(key, arg, bError)
	local text = key

	if (isstring(key) and key:sub(1, 1) == "@") then
		text = L(key:sub(2), arg)
	end

	ix.util.Notify(text)
end)
