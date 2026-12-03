local ipairs = ipairs
local IsValid = IsValid
local ix = ix
local Vector = Vector
local EyePos = EyePos
local EyeAngles = EyeAngles
local util_TraceLine = util.TraceLine
local math_NormalizeAngle = math.NormalizeAngle
local math_max = math.max
local string_format = string.format

ix.cinematic = ix.cinematic or {}
ix.cinematic.trackmenu = ix.cinematic.trackmenu or {}

local function TL() return ix.cinematic.timeline end

ix.cinematic.trackmenu.CLIP_KINDS = {
	{
		kind = "shots",
		label = "Shots"
	},
	{
		kind = "focus",
		label = "Look-at"
	},
	{
		kind = "audio",
		label = "Audio"
	},
	{
		kind = "particle",
		label = "Particles"
	},
	{
		kind = "light",
		label = "Lights"
	},
	{
		kind = "event",
		label = "Events"
	},
	{
		kind = "subtitle",
		label = "Subtitles"
	},
	{
		kind = "fade",
		label = "Fades"
	},
	{
		kind = "subscene",
		label = "Sub-scenes"
	},
	{
		kind = "marker",
		label = "Markers"
	}
}

ix.cinematic.trackmenu.OBJECT_KINDS = {
	{
		kind = "camera",
		label = "Camera"
	},
	{
		kind = "actor",
		label = "Actor  (NPC / player model)"
	},
	{
		kind = "prop",
		label = "Prop"
	}
}

function ix.cinematic.trackmenu.Authorable()
	local out = {}

	for _, entry in ipairs(ix.cinematic.trackmenu.CLIP_KINDS) do
		if (TL().IsAuthorable(entry.kind)) then
			out[#out + 1] = entry
		end
	end

	return out
end

local function Commit(editor, status)
	if (!IsValid(editor)) then return end

	editor:MarkDirty()
	editor:Refresh()

	if (status and editor.SetStatus) then
		editor:SetStatus(status)
	end
end

local function TrackOfRow(tl, row)
	if (!row or !row.trackId) then return nil end

	return TL().GetTrack(tl, row.trackId)
end

function ix.cinematic.trackmenu.ForTree(editor, row)
	local tl = editor and editor.timeline
	if (!tl) then return end

	local menu = ix.cinematic.Menu()
	local isScene = (!row or row.id == ix.cinematic.tree.SCENE_ID)
	local object = row and row.object and TL().GetObject(tl, row.object)

	local function DropPoint()
		local FC = ix.cinematic.flycam
		local eye, dir

		if (FC and FC:IsActive()) then
			eye, dir = Vector(FC.pos), FC.ang:Forward()
		else
			eye, dir = EyePos(), EyeAngles():Forward()
		end

		local tr = util_TraceLine({
			start = eye,
			endpos = eye + dir * 400,
			mask = MASK_SOLID_BRUSHONLY
		})
		local pos = tr.Hit and (tr.HitPos - dir * 24) or (eye + dir * 200)
		local yaw = math_NormalizeAngle((eye - pos):Angle().y)

		return pos, yaw
	end

	local addObj = menu:AddSubMenu("Add object")

	for _, entry in ipairs(ix.cinematic.trackmenu.OBJECT_KINDS) do
		addObj:AddOption(entry.label, function()
			local pos, yaw = DropPoint()
			local obj = TL().AddObject(tl, {
				kind = entry.kind,
				label = entry.label,
				pos = {x = pos.x, y = pos.y, z = pos.z},
				ang = {p = 0, y = yaw, r = 0}
			})

			if (editor.tree) then
				editor.tree.selected = obj.id

				if (editor.tree.Reveal) then
					editor.tree:Reveal(obj.id)
				end
			end

			Commit(
				editor,
				"Added "..(obj.label or obj.id).." at your view \xE2\x80\x94 set its model in the inspector"
			)
		end)
	end

	local addTrack = menu:AddSubMenu("Add track")

	for _, entry in ipairs(ix.cinematic.trackmenu.Authorable()) do
		addTrack:AddOption(entry.label, function()
			TL().AddTrack(tl, {kind = entry.kind})
			Commit(
				editor,
				"Added a "..entry.label.." track \xE2\x80\x94 right-click its lane to add a clip"
			)
		end)
	end

	addTrack:AddSpacer()
	addTrack:AddOption("Camera shake", function()
		if (ix.cinematic.runtime.GlobalChannel(tl, "shake")) then
			Commit(editor, "This scene already has a camera shake track")

			return
		end

		local track = TL().AddTrack(tl, {
			kind = "scalar",
			channel = "shake",
			label = "Camera shake"
		})
		TL().SetKeyAt(tl, track, 0, 0, "v")
		Commit(editor, "Added camera shake \xE2\x80\x94 key its amount over time (0 = still)")
	end)

	if (object) then
		menu:AddSpacer()

		local xf = menu:AddSubMenu("Add track for "..(object.label or object.id))
		xf:AddOption("Transform  (position + rotation)", function()
			local track = TL().ObjectXform(tl, object.id)
				or TL().AddTrack(tl, {kind = "xform", object = object.id})
			Commit(
				editor,
				object.kind == "camera"
				and "Added a transform track \xE2\x80\x94 press J to key the camera here"
				or "Added a transform track \xE2\x80\x94 drag the gizmo to key it, or K to key it here"
			)

			return track
		end)

		if (object.kind != "camera") then
			xf:AddOption("Look-at (this object as target)", function()
				local track = TL().AddTrack(tl, {kind = "focus"})
				local clip = TL().NewClipFor(tl, track, editor.play.playhead or 0)
				if (clip) then
					clip.target = object.id
				end

				Commit(editor, "Added a look-at clip aimed at "..(object.label or object.id))
			end)

			xf:AddOption("Actions  (gestures, sequences, speech)", function()
				local existing

				for _, tr in ipairs(tl.tracks or {}) do
					if (tr.kind == "event" and tr.object == object.id) then
						existing = tr

						break
					end
				end

				if (existing) then
					Commit(editor, (object.label or object.id).." already has an actions track")

					return
				end

				TL().AddTrack(tl, {
					kind = "event",
					object = object.id,
					label = "Actions"
				})
				Commit(
					editor,
					"Added an actions track for "..(object.label or object.id)..
					" \xE2\x80\x94 right-click its lane to add one"
				)
			end)
		end
	end

	if (!isScene and object) then
		menu:AddSpacer()
		menu:AddOption("Remove "..(object.label or object.id), function()
			TL().RemoveObject(tl, object.id)
			Commit(editor, "Removed "..(object.label or object.id))
		end)
	end

	local track = TrackOfRow(tl, row)
	if (track) then
		menu:AddSpacer()

		menu:AddOption(track.hidden and "Show this track" or "Hide this track", function()
			track.hidden = !track.hidden
			Commit(
				editor,
				track.hidden
				and "Track hidden \xE2\x80\x94 the HIDDEN chip brings it back"
				or "Track shown"
			)
		end)

		menu:AddOption(track.muted and "Unmute this track" or "Mute this track", function()
			track.muted = !track.muted
			Commit(editor, track.muted and "Track muted \xE2\x80\x94 it will not play" or "Track unmuted")
		end)

		menu:AddOption("Remove this track", function()
			TL().RemoveTrack(tl, track.id)
			Commit(editor, "Removed the track")
		end)
	end

	local anyHidden

	for _, tr in ipairs(tl.tracks or {}) do
		if (tr.hidden) then
			anyHidden = true

			break
		end
	end

	if (anyHidden) then
		menu:AddOption("Show all hidden tracks", function()
			local n = 0

			for _, tr in ipairs(tl.tracks or {}) do
				if (tr.hidden) then
					tr.hidden = nil
					n = n + 1
				end
			end

			Commit(editor, "Restored "..n.." hidden track(s)")
		end)
	end

	return menu
end

function ix.cinematic.trackmenu.ForLanes(editor, lanes, row, track, item, t)
	local tl = editor and editor.timeline
	if (!tl) then return end

	local menu = ix.cinematic.Menu()
	t = math_max(0, t or 0)

	if (track) then
		local isClips = TL().IsClipKind(track.kind)
		local label = isClips and "Add clip here" or "Add key here"

		menu:AddOption(string_format("%s  (%.2fs)", label, t), function()
			if (isClips) then
				local clip = TL().NewClipFor(tl, track, t)
				if (!clip) then
					Commit(editor, "No room for a clip there")

					return
				end
			else
				if (editor.OnKeyChannel and row) then
					editor:OnKeyChannel(row, t)
				else
					TL().SetKeyAt(tl, track, t, 0, "v")
				end
			end

			Commit(editor, label:gsub(" here", "")..string_format(" at %.2fs", t))
		end)
	end

	local event = ix.cinematic.event
	local action = "audio_subtitled"
	if (track and track.kind == "event" and event.IsKnown(action)) then
		local label = L("cineAddVoiceLine")
		menu:AddOption(label, function()
			local clip = TL().AddClip(track, t, 0, {action = action, params = event.Defaults(action)})

			lanes:SetSelection({{track = track, item = clip, row = row}})
			Commit(editor)
		end)
	end

	if (item) then
		menu:AddSpacer()

		menu:AddOption("Duplicate", function()
			local made = ix.cinematic.edit.Duplicate(lanes:Selection(), 0.5)
			if (#made > 0) then
				lanes:SetSelection(made)
			end

			Commit(editor, "Duplicated "..#made.." item(s)")
		end)

		if (item.tm != nil or (track and TL().IsKeyKind(track.kind))) then
			local ease = menu:AddSubMenu("Interpolation")

			for _, mode in ipairs({"auto", "linear", "ease", "step"}) do
				ease:AddOption(mode, function()
					for _, entry in ipairs(lanes:Selection()) do
						entry.item.tm = mode
					end

					if (#lanes:Selection() == 0) then
						item.tm = mode
					end

					Commit(editor, "Interpolation: "..mode)
				end)
			end
		end

		if (item.tan) then
			menu:AddOption("Reset path tangent (auto)", function()
				for _, entry in ipairs(lanes:Selection()) do
					entry.item.tan = nil
				end

				item.tan = nil
				Commit(editor, "Tangent back to automatic")
			end)
		end

		menu:AddSpacer()
		menu:AddOption("Delete", function()
			local n = lanes:DeleteSelection()
			if (n == 0) then
				ix.cinematic.edit.Delete({{track = track, item = item}})
				n = 1
			end

			Commit(editor, "Deleted "..n.." item(s)")
		end)
	end

	return menu
end
