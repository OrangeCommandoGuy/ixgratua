local IsValid = IsValid
local ClientsideModel = ClientsideModel
local isstring = isstring
local table_sort = table.sort
local pairs = pairs
local ipairs = ipairs
local ix = ix
local vgui_Create = vgui.Create
local game_GetMap = game.GetMap
local EyePos = EyePos
local EyeAngles = EyeAngles
local Angle = Angle
local netstream = netstream
local string_lower = string.lower
local string_Trim = string.Trim
local tostring = tostring
local string_format = string.format
local MsgC = MsgC
local Color = Color
local concommand_Add = concommand.Add
local LocalPlayer = LocalPlayer
local istable = istable

ix.cinematic = ix.cinematic or {}

ix.cinematic.open = ix.cinematic.open or {}

ix.cinematic.open.previews = ix.cinematic.open.previews or {}

function ix.cinematic.open.PreviewModel(objectID, model)
	local entry = ix.cinematic.open.previews[objectID]
	if (IsValid(entry) and entry:GetModel() == model) then return entry end

	if (IsValid(entry)) then
		entry:Remove()
	end

	if (!model or model == "") then
		ix.cinematic.open.previews[objectID] = nil

		return
	end

	local m = ClientsideModel(model, RENDERGROUP_BOTH)
	if (!IsValid(m)) then return end

	m:SetNoDraw(false)
	m:SetupBones()
	ix.cinematic.open.previews[objectID] = m

	return m
end

function ix.cinematic.PoseParamNames(model)
	if (!isstring(model) or model == "") then return nil end

	local ent = ix.cinematic.open.PreviewModel("__poseparams", model)
	if (!IsValid(ent)) then return nil end

	local out = {}

	for i = 0, ent:GetNumPoseParameters() - 1 do
		out[#out + 1] = ent:GetPoseParameterName(i)
	end

	table_sort(out)

	return out
end

function ix.cinematic.open.ClearPreviews()
	for id, m in pairs(ix.cinematic.open.previews) do
		if (IsValid(m)) then
			m:Remove()
		end

		ix.cinematic.open.previews[id] = nil
	end
end

function ix.cinematic.open.Provider()
	local function ModelOf(obj)
		if (obj.kind == "camera" or !obj.model or obj.model == "") then return nil end

		return ix.cinematic.open.PreviewModel(obj.id, obj.model)
	end

	return {
		Skeleton = function(obj)
			local m = ModelOf(obj)
			if (!IsValid(m)) then return nil end

			local out = {}

			for _, e in ipairs(ix.cinematic.pick.Entries(m)) do
				out[#out + 1] = {name = e.name, parent = e.parent}
			end

			return out
		end,
		PoseParams = function(obj)
			local m = ModelOf(obj)
			if (!IsValid(m)) then return nil end

			local out = {}

			for i = 0, m:GetNumPoseParameters() - 1 do
				out[#out + 1] = m:GetPoseParameterName(i)
			end

			return out
		end,
		Flexes = function(obj)
			local m = ModelOf(obj)
			if (!IsValid(m) or (m:GetFlexNum() or 0) == 0) then return nil end

			local out = {}

			for i = 0, m:GetFlexNum() - 1 do
				out[#out + 1] = m:GetFlexName(i)
			end

			return out
		end
	}
end

function ix.cinematic.open.Editor(tl)
	if (ix.cinematic.workspace and IsValid(ix.cinematic.workspace.active)) then
		chat.AddText(L("cineWCloseBeta"))
		return
	end

	if (IsValid(ix.cinematic.editor)) then
		ix.cinematic.editor:Remove()
	end

	local ed = vgui_Create("ixCineEditor")
	ed:MakePopup()
	ed:SetProvider(ix.cinematic.open.Provider())
	ed:SetTimeline(tl or ix.cinematic.timeline.NewEmpty("untitled", game_GetMap()))

	ed.OnKeyChannel = function(panel, row, t)
		local TL = ix.cinematic.timeline
		t = t or 0

		if (!row) then return end

		if (!row.object) then
			local track = row.trackId and TL.GetTrack(panel.timeline, row.trackId)
			if (!track or !TL.IsKeyKind(track.kind)) then return end

			TL.SetKeyAt(panel.timeline, track, t, TL.EvalEffect(track, t) or 0, "v")
			panel:Refresh()

			return
		end

		if (row.channel == "xform") then
			local track = TL.ObjectXform(panel.timeline, row.object)
				or TL.AddTrack(panel.timeline, {kind = "xform", object = row.object})

			local pos, ang, fov = TL.EvalXform(track, t)
			if (!pos) then
				pos = EyePos() + EyeAngles():Forward() * 120
				ang = Angle(0, EyeAngles().y, 0)
				pos, ang = ix.cinematic.runtime.ToParentLocal(
					panel.timeline,
					TL.GetObject(panel.timeline, row.object),
					t,
					ix.cinematic.scenegizmo.Ctx(panel),
					pos,
					ang
				)
			end

			if (row.field == "pos") then
				TL.SetKeyAt(panel.timeline, track, t, pos, "pos")
			elseif (row.field == "ang") then
				TL.SetKeyAt(panel.timeline, track, t, ang or Angle(), "ang")
			elseif (row.field == "fov") then
				local key = TL.SetKeyAt(panel.timeline, track, t, pos, "pos")
				if (key) then
					key.pos = nil
					key.fov = fov or 75
				end
			else
				local key = TL.SetKeyAt(panel.timeline, track, t, pos, "pos")
				TL.SetKeyAt(panel.timeline, track, t, ang or Angle(), "ang")

				if (key) then
					key.fov = fov or 75
				end
			end

			panel:Refresh()

			return
		end

		local track = TL.EnsureChannel(panel.timeline, row.object, row.channel, row.name)
		local key = {t = t, tm = "auto"}

		if (row.channel == "bone" and track.axis != "pos") then
			key.ang = {p = 0, y = 0, r = 0}
		elseif (row.channel == "bone" or row.channel == "motion" and row.name == "move") then
			key.pos = {x = 0, y = 0, z = 0}
		elseif (row.channel == "motion") then
			key.ang = {p = 0, y = 0, r = 0}
		else
			key.v = 0
		end

		track.keys = track.keys or {}
		track.keys[#track.keys + 1] = key
		table_sort(track.keys, function(a, b) return (a.t or 0) < (b.t or 0) end)
		panel:Refresh()
	end

	ed.OnSave = function(panel)
		if (!panel.timeline) then return end

		netstream.Start("ixCineStoreSave", ix.cinematic.timeline.ToJSON(panel.timeline))
		panel.unsaved = false
	end

	ed.OnPlayTest = function(panel)
		if (!panel.timeline) then return end

		local d = panel:Duration()
		if (!d or d <= 0) then
			panel:SetStatus(
				"Nothing to play \xE2\x80\x94 the scene has no duration; add a clip or a key past 0s"
			)

			return
		end

		netstream.Start("ixCinePlayTest", ix.cinematic.timeline.ToJSON(panel.timeline))
	end

	ed.OnStopTest = function(panel)
		netstream.Start("ixCineSceneStopTest", panel.timeline and panel.timeline.uniqueID or "")
	end

	ed.OnNewScene = function(panel)
		panel:Prompt("New scene id", "my_scene", function(id)
			id = string_lower(string_Trim(tostring(id))):gsub("[^%w_]", "_")
			if (id == "") then return end

			panel:SetTimeline(ix.cinematic.timeline.NewEmpty(id, game_GetMap()))
		end)
	end

	ed.OnOpenScene = function(panel)
		ix.cinematic.open.pendingOpen = true
		netstream.Start("ixCineStoreList")

		if (panel.SetStatus) then
			panel:SetStatus("Fetching scene list...")
		end
	end

	ed.OnClosed = function() ix.cinematic.open.ClearPreviews() end

	ix.cinematic.editor = ed

	return ed
end

netstream.Hook("ixCineStoreIndex", function(index)
	ix.cinematic.open.index = index or {}

	if (ix.cinematic.open.pendingOpen) then
		ix.cinematic.open.pendingOpen = false
		ix.cinematic.open.ShowList()
	end
end)

function ix.cinematic.open.ShowList(panel)
	panel = IsValid(panel) and panel or ix.cinematic.editor
	local index = ix.cinematic.open.index or {}

	if (#index == 0) then
		if (IsValid(panel) and panel.SetStatus) then
			panel:SetStatus("No saved scenes yet \xE2\x80\x94 SAVE this one to start an archive")
		end

		return
	end

	local items, byLabel = {}, {}

	for _, meta in ipairs(index) do
		local label = string_format("%s   (%s, %.1fs)", meta.uniqueID, meta.map or "?", meta.duration or 0)
		items[#items + 1] = label
		byLabel[label] = meta.uniqueID
	end

	ix.cinematic.ListBrowser("OPEN SCENE", items, nil, function(label)
		local id = byLabel[label]
		if (id and id != "") then
			netstream.Start("ixCineStoreOpen", id)
		end
	end)
end

ix.cinematic.open.legacyIndex = ix.cinematic.open.legacyIndex or {}

netstream.Hook("ixCineLegacyIndex", function(index)
	ix.cinematic.open.legacyIndex = index or {}

	if (ix.cinematic.open.pendingLegacy) then
		ix.cinematic.open.pendingLegacy = false
		ix.cinematic.open.ShowLegacyList()
	end
end)

function ix.cinematic.open.ShowLegacyList(panel)
	panel = IsValid(panel) and panel or ix.cinematic.editor
	local index = ix.cinematic.open.legacyIndex or {}

	if (#index == 0) then
		if (IsValid(panel) and panel.SetStatus) then
			panel:SetStatus("No legacy scene files found on disk")
		end

		return
	end

	local items, byLabel = {}, {}

	for _, meta in ipairs(index) do
		local label

		if (meta.registered) then
			label = string_format(
				"%s   (%s, %d shots)",
				meta.uniqueID,
				meta.map or "?",
				meta.shots or 0
			)
		else
			label = string_format(
				"%s   (%s \xE2\x80\x94 other map)",
				meta.uniqueID,
				meta.map or "?"
			)
		end

		items[#items + 1] = label
		byLabel[label] = meta.key
	end

	ix.cinematic.ListBrowser("CONVERT LEGACY SCENE", items, nil, function(label)
		local key = byLabel[label]
		if (key) then
			netstream.Start("ixCineLegacyImport", key)
		end
	end)
end

netstream.Hook("ixCineLegacyOpen", function(data)
	local tl = data and data.json and ix.cinematic.timeline.FromJSON(data.json)
	if (!tl) then return end

	local ed = ix.cinematic.open.Editor(tl)
	if (!IsValid(ed)) then return end

	ed.unsaved = true

	local notes = data.notes or {}
	ed:SetStatus(string_format(
		"Converted '%s' \xE2\x80\x94 %d shots, %d note(s) \xC2\xB7 see console",
		tostring(data.source),
		data.shots or 0,
		#notes
	))

	MsgC(Color(255, 90, 60), "[cinematic] converted '"..tostring(data.source).."'\n")

	if (#notes == 0) then
		MsgC(Color(150, 220, 150), "  everything converted cleanly\n")
	end

	for _, note in ipairs(notes) do
		MsgC(Color(230, 190, 90), "  NOT CONVERTED  "..tostring(note).."\n")
	end
end)

netstream.Hook("ixCineOpen", function(json)
	local tl = json and json != "" and ix.cinematic.timeline.FromJSON(json) or nil
	ix.cinematic.open.Editor(tl)
end)

concommand_Add("ix_cine_editor", function()
	if (!LocalPlayer():IsAdmin()) then return end

	ix.cinematic.open.Editor()
end)

netstream.Hook("ixCineAnimGenders", function(map)
	ix.cinematic.anim.genders = istable(map) and map or {}
end)
