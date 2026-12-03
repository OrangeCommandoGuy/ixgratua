local PANEL = {}

local function TL() return ix.cinematic.timeline end

local TANGENTS = {"auto", "flat", "linear", "hold", "broken", "ease"}

local AIM_SECTION = "Composer \xC2\xB7 aim"
local FOLLOW_SECTION = "Body \xC2\xB7 follow"

PANEL.COMPACT_ROW = 30
PANEL.LABEL_FRAC = 0.42

PANEL.FOLDED_BY_DEFAULT = {
	[AIM_SECTION] = true,
	[FOLLOW_SECTION] = true,
	["Objects"] = true
}

function PANEL:Init()
	self.timeline = false
	self.row = false
	self.item = false
end

function PANEL:SetTimeline(tl)
	self.timeline = tl
	self.row, self.item = false, false
	self:Rebuild()
end

function PANEL:SetContext(playhead, record)
	self.playhead, self.record = playhead or 0, record == true
end

function PANEL:SetSelection(row, item)
	self.row, self.item = row or false, item or false
	self:Rebuild()
end

function PANEL:Changed()
	self:MarkChanged()

	if (self.OnEdit) then
		self:OnEdit()
	end
end

function PANEL:Compact(label, value, opts)
	opts = opts or {}
	local gc = ix.gratua

	local row = self:GetCanvas():Add("EditablePanel")
	row:Dock(TOP)
	gc.DockMargin(row, 14, 0, 14, 2)
	row:SetTall(gc.Scale(self.COMPACT_ROW))
	row.Paint = function(_, _, h)
		gc.DrawText(
			label,
			gc.GetFont("cond", 14),
			0,
			h * 0.5,
			gc.colors.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	local slider = row:Add("ixGratuaNumberSlider")
	slider:Dock(RIGHT)
	slider:SetWide(math.floor(self:GetWide() * (1 - self.LABEL_FRAC)))
	slider:SetRange(opts.min or 0, opts.max or 100, opts.decimals or 2)
	if (opts.suffix) then
		slider:SetSuffix(opts.suffix)
	end

	if (opts.step) then
		slider:SetStep(opts.step)
	end

	slider:SetUnbounded(opts.unbounded == true)
	slider:SetValue(value, true)
	slider.OnValueChanged = function(_, v)
		if (opts.onSet) then
			opts.onSet(v)
		end

		self:MarkChanged()
	end

	return row
end

function PANEL:CompactVec(target, field, label, opts)
	opts = opts or {}

	local cur = target[field]
	if (isvector(cur)) then
		target[field] = {x = cur.x, y = cur.y, z = cur.z}
	elseif (isangle(cur)) then
		target[field] = {p = cur.p, y = cur.y, r = cur.r}
	elseif (!istable(cur)) then
		target[field] = opts.angle and {p = 0, y = 0, r = 0} or {x = 0, y = 0, z = 0}
	end
	local v = target[field]

	for _, axis in ipairs(opts.angle and {"p", "y", "r"} or {"x", "y", "z"}) do
		self:Compact(label.." "..axis, v[axis] or 0, {
			unbounded = true,
			decimals = opts.decimals or 1,
			suffix = opts.angle and "\xC2\xB0" or opts.suffix,
			onSet = function(value)
				v[axis] = value
				self:Changed()
			end
		})
	end
end

function PANEL:PickBone(clip)
	local ed = ix.cinematic.editor
	local model = IsValid(ed) and ed.provider and ed.provider.Skeleton
	local obj

	for _, o in ipairs((self.timeline and self.timeline.objects) or {}) do
		if (o.id == clip.target) then
			obj = o

			break
		end
	end

	local entries = (model and obj) and ed.provider.Skeleton(obj) or nil
	if (!entries or #entries == 0) then
		if (IsValid(ed)) then
			ed:Prompt("bone name", clip.bone or "", function(v)
				clip.bone = v
				self:Changed()
				self:Rebuild()
			end)
		end

		return
	end

	local NO_BONE = "»  centre (no bone)"
	local names = {NO_BONE}
	for _, bucket in ipairs(ix.cinematic.bones.BuildSkeletonGroups(entries)) do
		for _, item in ipairs(bucket.items) do
			names[#names + 1] = item.name
		end
	end

	ix.cinematic.ListBrowser("BONE", names, clip.bone, function(name)
		clip.bone = (name == NO_BONE) and "" or name
		self:Changed()
		self:Rebuild()
	end)
end

function PANEL:ObjectItems(kind)
	local out = {}
	for _, obj in ipairs((self.timeline and self.timeline.objects) or {}) do
		if (!kind or obj.kind == kind) then
			out[#out + 1] = {value = obj.id, label = (obj.label or obj.id).."  ("..obj.id..")"}
		end
	end

	return out
end

function PANEL:BuildTimeline()
	local tl = self.timeline
	self:AddSection("Timeline")
	self:AddField("name", tl.name or "", {
		onSet = function(v)
			tl.name = v
			self:Changed()
		end
	})

	local isLocal = (!tl.map or tl.map == "" or tl.map == "nomap")
	self:AddToggle("local (any map)", isLocal, function(state)
		tl.map = state and "nomap" or ((game and game.GetMap()) or "nomap")
		self:Changed()
	end)
	self:AddToggle("cinematic bars", tl.bars == true, function(state)
		tl.bars = state or nil
		self:Changed()
	end)

	self:Compact("fps", tl.fps or 30, {
		min = 1,
		max = 120,
		decimals = 0,
		onSet = function(v)
			tl.fps = math.floor(v)
			self:Changed()
		end
	})
	self:Compact("duration", tl.duration or 0, {
		unbounded = true,
		decimals = 2,
		suffix = " s",
		onSet = function(v)
			tl.duration = v
			self:Changed()
		end
	})

	self:AddSection("Anchor")
	self:AddPicker(
		"relative to",
		tl.anchor or "world",
		ix.cinematic.runtime.ANCHOR_MODES,
		function(mode)
			tl.anchor = (mode != "world") and mode or nil
			self:Changed()
			self:Rebuild()
		end
	)

	if (tl.anchor == "object") then
		self:AddField("anchor object", tl.anchorObject or "", {
			onSet = function(v)
				tl.anchorObject = (v != "" and v) or nil
				self:Changed()
			end
		})

		if (!tl.anchorObject or tl.anchorObject == "") then
			self:AddNote(function() return "No object named \xE2\x80\x94 the scene plays at the origin." end)
		end

		self:AddWrappedNote("Positions are relative to that entity's transform when the scene is triggered.")
	elseif (tl.anchor == "player") then
		self:AddWrappedNote("Positions are relative to whoever triggers the scene. Play test uses you.")
	else
		self:AddWrappedNote("Positions are absolute world coordinates.")
	end

	self:AddSection("Objects")
	for _, obj in ipairs(tl.objects or {}) do
		local o = obj
		local text = (o.label or o.id).."   \xC2\xB7   "..(o.kind or "?")
		self:AddButton(text, nil, ix.gratua.colors.redMid, function()
			if (self.OnPickObject) then
				self:OnPickObject(o.id)
			end
		end)
	end

	local riding = TL().RidingCameras(tl)
	if (#riding > 0) then
		self:AddWrappedNote(string.format(
			"%d shot%s attached to something that MOVES, so a single keyframe does not "..
			"hold still - each one drifts away from the framing it was authored with. "..
			"Locking them off keeps every camera exactly where you put it.",
			#riding,
			(#riding == 1) and " is" or "s are"
		))

		self:AddButton(
			"LOCK OFF ALL "..#riding.." RIDING SHOTS",
			nil,
			ix.gratua.colors.red,
			function()
				local done = 0
				for _, id in ipairs(riding) do
					if (PANEL.LockOff(self.timeline, id)) then
						done = done + 1
					end
				end

				if (self.OnStatus) then
					self:OnStatus(
						done.." shot"..((done == 1) and "" or "s")..
							" locked off, each one stayed exactly where it was framed"
					)
				end

				self:Changed()
				self:Rebuild()
			end
		)
	end

	self:AddButton("+ ACTOR", nil, ix.gratua.colors.red, function()
		ix.cinematic.ModelBrowser(nil, function(path)
			local pos, ang = PANEL.DropPoint()
			local obj = TL().AddObject(tl, {
				kind = "actor",
				model = path,
				pos = ix.cinematic.util.FromVector(pos),
				ang = ix.cinematic.util.FromAngle(ang)
			})

			self:Changed()
			self:Rebuild()

			if (self.OnPickObject) then
				self:OnPickObject(obj.id)
			end
		end)
	end)

	self:AddButton("+ CAMERA", nil, ix.gratua.colors.red, function()
		local obj = TL().AddObject(tl, {kind = "camera"})
		self:Changed()
		self:Rebuild()

		if (self.OnPickObject) then
			self:OnPickObject(obj.id)
		end
	end)

	self:AddSection("Archive")

	local EX = ix.cinematic.export

	self:AddButton("EXPORT TO FILE", nil, ix.gratua.colors.red, function()
		local path, err = EX.Write(tl)
		if (self.OnStatus) then
			self:OnStatus(path and ("Wrote garrysmod/data/"..path) or ("Export failed: "..tostring(err)))
		end
	end)

	self:AddButton("CONVERT LEGACY SCENE", nil, ix.gratua.colors.redMid, function()
		ix.cinematic.open.pendingLegacy = true
		netstream.Start("ixCineLegacyList")

		if (self.OnStatus) then
			self:OnStatus("Fetching legacy scenes...")
		end
	end)

	local exports = EX.List()
	self:AddButton("IMPORT FROM FILE  \xC2\xB7  "..#exports, nil, ix.gratua.colors.redMid, function()
		if (#exports == 0) then
			if (self.OnStatus) then
				self:OnStatus("No exports in garrysmod/data/"..EX.DIR)
			end

			return
		end

		ix.cinematic.ListBrowser("IMPORT SCENE", exports, nil, function(name)
			local imported, info = EX.Read(name)

			if (!imported) then
				if (self.OnStatus) then
					self:OnStatus("Import failed: "..tostring(info))
				end

				return
			end

			if (self.OnImport) then
				self:OnImport(imported)
			end

			if (self.OnStatus) then
				self:OnStatus(string.format(
					"Imported '%s' (%d objects, %d tracks) \xE2\x80\x94 SAVE to keep it",
					info.uniqueID,
					info.objects,
					info.tracks
				))
			end
		end)
	end)

	self:AddButton(
		self._armDelete and "PRESS AGAIN TO DELETE" or "DELETE SAVED SCENE",
		nil,
		self._armDelete and ix.gratua.colors.tx or ix.gratua.colors.redHot,
		function()
			local id = tl.uniqueID

			if (!id or id == "") then
				if (self.OnStatus) then
					self:OnStatus("This scene has no id to delete")
				end

				return
			end

			if (!self._armDelete) then
				self._armDelete = true
				self:Rebuild()

				if (self.OnStatus) then
					self:OnStatus("Press again to delete '"..id.."' from the archive")
				end

				timer.Simple(4, function()
					if (IsValid(self) and self._armDelete) then
						self._armDelete = nil
						self:Rebuild()
					end
				end)

				return
			end

			self._armDelete = nil
			netstream.Start("ixCineStoreDelete", id)
			self:Rebuild()

			if (self.OnStatus) then
				self:OnStatus("Deleted '"..id.."' \xE2\x80\x94 this copy is still open, unsaved")
			end
		end
	)
end

function PANEL.DropPoint()
	local ply = LocalPlayer()
	if (!IsValid(ply)) then return Vector(), Angle() end

	local eye, aim = ply:EyePos(), ply:GetAimVector()
	local hit = util.TraceLine({start = eye, endpos = eye + aim * 300, filter = ply})
	local pos = hit.Hit and (hit.HitPos - aim * 16) or (eye + aim * 200)

	local floor = util.TraceLine({start = pos, endpos = pos - Vector(0, 0, 300), filter = ply})
	if (floor.Hit) then
		pos = floor.HitPos
	end

	return pos, Angle(0, ply:EyeAngles().y + 180, 0)
end

function PANEL:BuildAppearance(obj)
	local ed = ix.cinematic.editor
	local model = IsValid(ed) and ed.previewSet and ed.previewSet.models[obj.id]

	if (!IsValid(model)) then
		self:AddNote(function() return "appearance options appear once the model loads" end)

		return
	end

	local skins = model:SkinCount() or 1
	if (skins > 1) then
		self:Compact("skin", tonumber(obj.skin) or 0, {
			min = 0,
			max = skins - 1,
			decimals = 0,
			onSet = function(v)
				obj.skin = math.floor(v)
				self:Changed()
			end
		})
	end

	local groups = (model:GetNumBodyGroups() or 1) - 1
	local shown = 0

	for i = 0, groups do
		local count = model:GetBodygroupCount(i) or 1
		if (count > 1) then
			shown = shown + 1
			local key = tostring(i)
			local name = model:GetBodygroupName(i)
			if (!name or name == "") then
				name = "group "..i
			end

			self:Compact(
				string.lower(name),
				(obj.bodygroups and tonumber(obj.bodygroups[key])) or 0,
				{
					min = 0,
					max = count - 1,
					decimals = 0,
					onSet = function(v)
						obj.bodygroups = obj.bodygroups or {}
						obj.bodygroups[key] = math.floor(v)
						self:Changed()
					end
				}
			)
		end
	end

	if (shown == 0 and skins <= 1) then
		self:AddNote(function() return "this model has no skins or bodygroups" end)
	end
end

function PANEL.LockOff(tl, objectID)
	local ed = ix.cinematic.editor
	local at = TL().AuthoredAt(tl, objectID) or (IsValid(ed) and ed.play.playhead) or 0

	return (TL().Reparent(tl, objectID, "", function(otherID)
		local other = TL().GetObject(tl, otherID)
		if (!other) then return nil end

		return ix.cinematic.runtime.ParentSpace(
			tl,
			other,
			at,
			IsValid(ed) and ix.cinematic.scenegizmo.Ctx(ed) or nil
		)
	end))
end

function PANEL:BuildParent(obj)
	local items = {{value = "", label = "â  none (world)"}}

	for _, o in ipairs((self.timeline and self.timeline.objects) or {}) do
		if (o.id != obj.id and !TL().WouldCycle(self.timeline, obj.id, o.id)) then
			items[#items + 1] = {value = o.id, label = (o.label or o.id).."  ("..o.id..")"}
		end
	end

	self:AddSection("Parent", nil, true)
	self:AddPicker("moves with", obj.parent or "", items, function(id)
		local ed = ix.cinematic.editor
		local t = IsValid(ed) and ed.play.playhead or 0

		local ok, why = TL().Reparent(self.timeline, obj.id, id, function(objectID)
			local other = TL().GetObject(self.timeline, objectID)
			if (!other) then return nil end

			return ix.cinematic.runtime.ParentSpace(
				self.timeline,
				other,
				t,
				IsValid(ed) and ix.cinematic.scenegizmo.Ctx(ed) or nil
			)
		end)

		if (!ok) then
			if (self.OnStatus) then
				self:OnStatus(why or "Could not re-parent")
			end

			return
		end

		if (self.OnStatus) then
			self:OnStatus(
				id != "" and ((obj.label or obj.id).." now moves with "..id)
					or ((obj.label or obj.id).." detached \xE2\x80\x94 it stayed put")
			)
		end

		self:Changed()
		self:Rebuild()
	end)

	if (obj.parent) then
		self:AddNote(function()
			return "position and keys are relative to "..tostring(obj.parent)
		end)

		local travel = TL().TrackTravel(self.timeline, obj.parent)
		if (obj.kind == "camera" and travel > 1) then
			self:AddWrappedNote(string.format(
				"This shot RIDES %s, which travels about %.0f units. A single keyframe "..
				"holds a local offset, not a fixed place â for a locked-off shot set "..
				"'moves with' to none, and the camera stays exactly where it is now.",
				tostring(obj.parent),
				travel
			))

			self:AddButton("LOCK OFF THIS SHOT", nil, ix.gratua.colors.red, function()
				if (!PANEL.LockOff(self.timeline, obj.id)) then
					if (self.OnStatus) then
						self:OnStatus("Could not detach")
					end

					return
				end

				if (self.OnStatus) then
					self:OnStatus(
						(obj.label or obj.id).." is locked off, it stayed exactly where it was framed"
					)
				end

				self:Changed()
				self:Rebuild()
			end)
		end
	end

	if (obj.kind == "camera" and obj.parent) then
		self:AddWrappedNote(
			"This shot is authored in "..tostring(obj.parent)..
				"'s space and rides it. Blends with an unparented camera still work: "..
				"each shot is resolved to world before they blend."
		)
	end
end

function PANEL:BuildObject(row)
	local obj
	for _, o in ipairs((self.timeline and self.timeline.objects) or {}) do
		if (o.id == row.object) then
			obj = o

			break
		end
	end
	if (!obj) then return end

	self:AddSection(obj.kind == "camera" and "Camera" or "Actor")
	self:AddField("label", obj.label or obj.id, {
		onSet = function(v)
			obj.label = v
			self:Changed()
		end
	})

	if (obj.kind != "camera") then
		self:AddToggle("is the player", obj.bindPlayer == true, function(state)
			obj.bindPlayer = state or nil

			if (state) then
				obj.bindOther = nil
			end

			self:Changed()
			self:Rebuild()
		end)

		self:AddToggle("is another player", obj.bindOther == true, function(state)
			obj.bindOther = state or nil

			if (state) then
				obj.bindPlayer = nil
			end

			self:Changed()
			self:Rebuild()
		end)

		if (obj.bindOther and !obj.bindPlayer) then
			local C = ix.cinematic.casting
			local demand = C.Demand(self.timeline)
			local needs = C.NeedsViewers(self.timeline)

			self:AddWrappedNote(
				"Wears a random person who is WATCHING this scene and is not "..
					"the viewer, and never the same one twice. With nobody left to cast, this "..
					"actor is hidden rather than repeated."
			)

			self:AddNote(function()
				return string.format(
					"%d extra%s \xC2\xB7 needs %d watching to fill them all",
					demand,
					demand == 1 and "" or "s",
					needs
				)
			end)
		end

		if (obj.bindPlayer) then
			self:AddWrappedNote(
				"Takes the player's model at play time and hides them behind it. "..
					"The model below is only used when no player is bound."
			)
			local ply = LocalPlayer()
			if (IsValid(ply)) then
				local gender = ix.cinematic.anim.GenderOf(ply:GetModel())
				self:AddNote(function()
					return "previewing as "..string.GetFileFromFilename(ply:GetModel() or "?")..
						"  ("..gender..")"
				end)
			end
		end

		self:AddButton(
			(obj.model != nil and obj.model != "") and string.GetFileFromFilename(obj.model) or "PICK MODEL",
			nil,
			ix.gratua.colors.red,
			function()
				ix.cinematic.ModelBrowser(obj.model, function(path)
					obj.model = path
					obj.bodygroups = nil
					obj.skin = nil
					self:Changed()
					self:Rebuild()
				end)
			end
		)

		self:BuildAppearance(obj)

		local CL = ix.cinematic.classes
		local class = obj.class or CL.DEFAULT_ACTOR

		self:AddPicker(
			"spawns as",
			class,
			CL.List(),
			function(id)
				obj.class = id
				self:Changed()
				self:Rebuild()
			end
		)
		self:AddNote(function() return CL.Label(class) end)

		if (!CL.CanAnimate(class)) then
			self:AddWrappedNote("This class cannot gesture or play sequences \xE2\x80\x94 actor actions will not run on it.")
		end
	end

	self:BuildParent(obj)

	local channels = 0
	for _, track in ipairs(self.timeline.tracks or {}) do
		if (track.object == obj.id) then
			channels = channels + 1
		end
	end

	self:AddNote(function() return channels.." channel(s) keyed on this object" end)

	self:AddButton("REMOVE "..string.upper(obj.kind or "object"), nil, ix.gratua.colors.redHot, function()
		local ok, result = TL().RemoveObject(self.timeline, obj.id)

		if (!ok) then
			if (self.OnStatus) then
				self:OnStatus(result)
			end

			return
		end

		if (self.OnPickObject) then
			self:OnPickObject(nil)
		end

		self:Changed()
		self:Rebuild()

		if (self.OnStatus) then
			self:OnStatus("Removed "..(obj.label or obj.id).."  ("..result.." track(s))")
		end
	end)
end

PANEL.NOTE_CHARS = 42

function PANEL:AddWrappedNote(text)
	if (!isstring(text) or text == "") then return end

	local line = ""
	for word in string.gmatch(text, "%S+") do
		if (line == "") then
			line = word
		elseif (#line + #word + 1 <= self.NOTE_CHARS) then
			line = line.." "..word
		else
			local done = line
			self:AddNote(function() return done end)
			line = word
		end
	end

	if (line != "") then
		local done = line
		self:AddNote(function() return done end)
	end
end

function PANEL:BuildScene()
	local TLm, tl = TL(), self.timeline

	self:AddSection("Scene tracks")
	self:AddNote(function() return "Belong to the scene, not to an actor." end)

	for _, entry in ipairs(ix.cinematic.tree.GLOBAL_KINDS) do
		local kind, label = entry.kind, entry.label

		if (TLm.IsAuthorable(kind)) then
			local existing = TLm.FindGlobalTrack(tl, kind)

			if (existing) then
				local n = #(existing.clips or existing.keys or {})
				self:AddNote(function() return label.."   \xC2\xB7   "..n.." clip(s)" end)
			else
				self:AddButton("+ "..string.upper(label), nil, ix.gratua.colors.redMid, function()
					TLm.EnsureGlobalTrack(tl, kind)
					self:Changed()
					self:Rebuild()

					if (self.OnStatus) then
						self:OnStatus("Added "..label.." track")
					end
				end)
			end
		end
	end

	local pending = TLm.UnimplementedKinds()
	if (#pending > 0) then
		self:AddNote(function() return "Not played by the runtime yet:" end)

		for i = 1, #pending, 3 do
			local line = table.concat(pending, ", ", i, math.min(i + 2, #pending))
			self:AddNote(function() return "   "..line end)
		end
	end

	local stale = {}
	for _, track in ipairs(tl.tracks or {}) do
		if (!track.object and TLm.IsClipKind(track.kind) and !TLm.IsAuthorable(track.kind)) then
			stale[#stale + 1] = track.kind
		end
	end

	if (#stale > 0) then
		local text = #stale.." track(s) here will not play:"
		local list = "   "..table.concat(stale, ", ")
		self:AddNote(function() return text end)
		self:AddNote(function() return list end)
	end
end

function PANEL:BuildChannel(row)
	local track = row.trackId and TL().GetTrack(self.timeline, row.trackId)

	self:AddSection("Channel")
	self:AddField(
		"channel",
		(row.channel or "?")..(row.name and ("  \xC2\xB7  "..row.name) or ""),
		{readOnly = true}
	)

	if (!track) then
		self:AddNote(function() return "Not keyed yet \xE2\x80\x94 pose it, or key it at the playhead." end)
	else
		self:Compact("keys", #(track.keys or track.clips or {}), {min = 0, max = 999, decimals = 0})
		self:AddToggle("muted", track.muted == true, function(state)
			track.muted = state or nil
			self:Changed()
		end)
	end

	if (track and TL().IsClipKind(row.channel)) then
		local word = (row.channel == "shots") and "SHOT" or "CLIP"

		self:AddButton("+ "..word.." AT PLAYHEAD", nil, ix.gratua.colors.red, function()
			local clip = TL().NewClipFor(self.timeline, track, self.playhead or 0)
			self:Changed()
			self:Rebuild()

			if (self.OnStatus and clip) then
				self:OnStatus(string.format("%s at %.2fs  \xC2\xB7  %.2fs long", word, clip.t, clip.dur))
			end
		end)
	end

	if (self.record and row.channel and row.channel != "xform") then
		local TLm = TL()
		local field = TLm.ChannelField(row.channel, row.name)
		local t = self.playhead or 0

		self:AddSection("Value @ playhead")
		self:AddNote(function()
			return "REC is on â editing here keys at the playhead."
		end)

		local function Commit(mutate)
			local live = track or TLm.EnsureChannel(self.timeline, row.object, row.channel, row.name)
			local current = TLm.EvalChannel(live, t, field)
			local value = mutate(current)
			TLm.SetKeyAt(self.timeline, live, t, value, field)
			self:Changed()
		end

		if (field == "v") then
			local current = (track and TLm.EvalChannel(track, t, field)) or 0
			self:Compact("value", current, {
				unbounded = true,
				decimals = 3,
				onSet = function(v) Commit(function() return v end) end
			})
		else
			local isAngle = (field == "ang")
			local current = (track and TLm.EvalChannel(track, t, field))
				or (isAngle and Angle() or Vector())
			local axes = isAngle and {"p", "y", "r"} or {"x", "y", "z"}
			for _, axis in ipairs(axes) do
				self:Compact(axis, current[axis] or 0, {
					unbounded = true,
					decimals = isAngle and 1 or 0,
					suffix = isAngle and "Â°" or nil,
					onSet = function(v)
						Commit(function(cur)
							cur = cur or (isAngle and Angle() or Vector())
							local out = isAngle and {p = cur.p, y = cur.y, r = cur.r}
								or {x = cur.x, y = cur.y, z = cur.z}
							out[axis] = v

							return out
						end)
					end
				})
			end
		end
	end

	self:AddButton("KEY AT PLAYHEAD", nil, ix.gratua.colors.red, function()
		if (self.OnKeyChannel) then
			self:OnKeyChannel(row)
		end
	end)

	if (track) then
		self:AddButton("DELETE CHANNEL", nil, ix.gratua.colors.redHot, function()
			if (self.OnDeleteChannel) then
				self:OnDeleteChannel(row, track)
			end
		end)
	end
end

function PANEL:BuildKey(row, key)
	local track = row.trackId and TL().GetTrack(self.timeline, row.trackId)
	local obj = row.object and TL().GetObject(self.timeline, row.object)
	local isXform = track and track.kind == "xform" and !track.channel
	local isCamera = obj and obj.kind == "camera"

	self:AddSection("Keyframe")
	self:Compact("time", key.t or 0, {
		unbounded = true,
		decimals = 3,
		suffix = " s",
		onSet = function(v)
			local t = math.max(0, v)
			if (track and track.keys) then
				local selection = {{track = track, item = key, row = row}}
				ix.cinematic.edit.Move(selection, t - (key.t or 0))
			else
				key.t = t
			end

			self:Changed()
		end
	})

	if (isXform and isCamera and track == TL().ObjectXform(self.timeline, obj.id) and self.OnViewCameraKey) then
		self:AddButton(
			L("cineViewCameraKey"),
			nil,
			ix.gratua.colors.red,
			function() self:OnViewCameraKey(row, key) end
		)
	end

	self:AddPicker(
		"interpolation",
		key.tm or "auto",
		TANGENTS,
		function(mode)
			key.tm = mode
			self:Changed()
			self:Rebuild()
		end,
		true
	)

	if ((key.tm or "auto") == "broken") then
		self:Compact("in tangent", key.ti or 0, {
			unbounded = true,
			decimals = 3,
			onSet = function(v)
				key.ti = v
				self:Changed()
			end
		})
		self:Compact("out tangent", key.to or 0, {
			unbounded = true,
			decimals = 3,
			onSet = function(v)
				key.to = v
				self:Changed()
			end
		})
	elseif ((key.tm or "auto") == "ease") then
		self:AddPicker(
			"ease",
			key.ease or "InOutSine",
			ix.cinematic.EASE_NAMES or {"InOutSine"},
			function(name)
				key.ease = name
				self:Changed()
			end
		)
	end

	if (!isXform) then
		self:AddSection("Value", nil, true)
	end

	if (isXform) then
		local only = row.field

		if ((!only or only == "pos") and key.pos) then
			self:AddSection("Position", nil, true)
			self:CompactVec(key, "pos", "pos", {decimals = 1})
		end

		if ((!only or only == "ang") and key.ang) then
			self:AddSection("Rotation", nil, true)
			self:CompactVec(key, "ang", "ang", {angle = true})
		end

		if (isCamera and (!only or only == "fov") and (key.fov != nil or only == "fov")) then
			self:AddSection("Lens", nil, true)
			self:Compact("fov", tonumber(key.fov) or 75, {
				min = 5,
				max = 140,
				decimals = 1,
				suffix = "\xC2\xB0",
				onSet = function(v)
					key.fov = v
					self:Changed()
				end
			})
		end
	elseif (row.channel == "bone") then
		if (key.pos) then
			self:CompactVec(key, "pos", "offset", {decimals = 2})
		end

		if (key.ang) then
			self:CompactVec(key, "ang", "rot", {angle = true})
		end

		if (!key.pos and !key.ang) then
			self:CompactVec(key, "ang", "rot", {angle = true})
		end
	elseif (row.channel == "motion" and row.name == "move") then
		self:CompactVec(key, "pos", "waypoint", {decimals = 0})
	elseif (row.channel == "motion") then
		self:CompactVec(key, "ang", "facing", {angle = true})
	else
		self:Compact("value", tonumber(key.v) or 0, {
			unbounded = true,
			decimals = 3,
			onSet = function(v)
				key.v = v
				self:Changed()
			end
		})
	end
end

function PANEL:BuildShotClip(clip)
	self:AddSection("Shot")
	self:AddPicker(
		"camera",
		clip.camera or "",
		self:ObjectItems("camera"),
		function(id)
			clip.camera = id
			self:Changed()
		end
	)
	self:Compact("start", clip.t or 0, {
		unbounded = true,
		decimals = 3,
		suffix = " s",
		onSet = function(v)
			clip.t = math.max(0, v)
			self:Changed()
		end
	})
	self:Compact("length", clip.dur or 0, {
		min = 0,
		max = 120,
		decimals = 3,
		suffix = " s",
		onSet = function(v)
			clip.dur = math.max(0, v)
			self:Changed()
		end
	})
	self:Compact("blend in", clip.blendIn or 0, {
		min = 0,
		max = 10,
		decimals = 2,
		suffix = " s",
		onSet = function(v)
			clip.blendIn = math.max(0, v)
			self:Changed()
		end
	})
	self:AddNote(function()
		return ((clip.blendIn or 0) <= 0) and "Zero blend = a hard cut."
			or string.format("Blends from the previous shot over %.2fs.", clip.blendIn or 0)
	end)
end

function PANEL:BuildFocusClip(clip)
	self:AddSection("Look-at")
	self:AddPicker(
		"target",
		clip.target or "",
		self:ObjectItems(),
		function(id)
			clip.target = id
			self:Changed()
		end
	)
	self:AddButton(
		(clip.bone != nil and clip.bone != "") and ix.cinematic.bones.ShortName(clip.bone) or "PICK BONE",
		nil,
		ix.gratua.colors.red,
		function()
			self:PickBone(clip)
		end
	)
	self:Compact("start", clip.t or 0, {
		unbounded = true,
		decimals = 3,
		suffix = " s",
		onSet = function(v)
			clip.t = math.max(0, v)
			self:Changed()
		end
	})
	self:Compact("length", clip.dur or 0, {
		min = 0,
		max = 120,
		decimals = 2,
		suffix = " s",
		onSet = function(v)
			clip.dur = math.max(0, v)
			self:Changed()
		end
	})
	self:Compact("ease in/out", clip.blend or 0.6, {
		min = 0,
		max = 5,
		suffix = " s",
		onSet = function(v)
			clip.blend = v
			self:Changed()
		end
	})
	self:Compact("influence", clip.lookBlend or 100, {
		min = 0,
		max = 100,
		decimals = 0,
		suffix = " %",
		onSet = function(v)
			clip.lookBlend = v
			self:Changed()
		end
	})

	self:AddSection("Also frame")
	clip.targets = istable(clip.targets) and clip.targets or {}

	for i = #clip.targets, 1, -1 do
		local extra, index = clip.targets[i], i

		self:AddPicker(
			"target "..index,
			extra.object or "",
			self:ObjectItems(),
			function(id)
				extra.object = id
				self:Changed()
			end
		)
		self:Compact("  screen x", extra.screenX or 0, {
			min = -1,
			max = 1,
			onSet = function(v)
				extra.screenX = v
				self:Changed()
			end
		})
		self:Compact("  screen y", extra.screenY or 0, {
			min = -1,
			max = 1,
			onSet = function(v)
				extra.screenY = v
				self:Changed()
			end
		})
		self:AddButton("REMOVE TARGET "..index, nil, ix.gratua.colors.redHot, function()
			table.remove(clip.targets, index)
			self:Changed()
			self:Rebuild()
		end)
	end

	self:AddButton("+ FRAME ANOTHER", nil, ix.gratua.colors.red, function()
		clip.targets[#clip.targets + 1] = {object = "", screenX = 0, screenY = 0}
		self:Changed()
		self:Rebuild()
	end)

	if (#clip.targets == 0) then
		self:AddWrappedNote("Add a second actor and the shot pulls back to hold both.")
	else
		self:AddWrappedNote("The camera frames the group and widens to contain it.")
	end

	self:AddSection(AIM_SECTION)
	self:Compact("screen x", clip.screenX or 0, {
		min = -1,
		max = 1,
		onSet = function(v)
			clip.screenX = v
			self:Changed()
		end
	})
	self:Compact("screen y", clip.screenY or 0, {
		min = -1,
		max = 1,
		onSet = function(v)
			clip.screenY = v
			self:Changed()
		end
	})
	self:Compact("dead zone w", clip.deadZoneW or 0, {
		min = 0,
		max = 0.9,
		onSet = function(v)
			clip.deadZoneW = v
			self:Changed()
		end
	})
	self:Compact("dead zone h", clip.deadZoneH or 0, {
		min = 0,
		max = 0.9,
		onSet = function(v)
			clip.deadZoneH = v
			self:Changed()
		end
	})
	self:Compact("soft zone w", clip.softZoneW or 0, {
		min = 0,
		max = 1,
		onSet = function(v)
			clip.softZoneW = v
			self:Changed()
		end
	})
	self:Compact("soft zone h", clip.softZoneH or 0, {
		min = 0,
		max = 1,
		onSet = function(v)
			clip.softZoneH = v
			self:Changed()
		end
	})
	if ((clip.deadZoneW or 0) > 0 or (clip.deadZoneH or 0) > 0) then
		if ((clip.aimDamp or 0) <= 0) then
			self:AddWrappedNote(
				"The target drifts freely inside the dead zone, then the "..
					"camera corrects INSTANTLY at its edge. Raise aim damping to smooth that "..
					"correction \xE2\x80\x94 it applies to everything between the dead zone and the "..
					"soft zone."
			)
		else
			self:AddWrappedNote(
				"Corrections between the dead zone and the soft zone are "..
					"eased over the damping time; past the soft zone the camera is forced."
			)
		end
	end

	self:Compact("aim damping", clip.aimDamp or 0, {
		min = 0,
		max = 3,
		suffix = " s",
		onSet = function(v)
			clip.aimDamp = v
			self:Changed()
		end
	})
	self:Compact("lookahead", clip.lookahead or 0, {
		min = 0,
		max = 1,
		suffix = " s",
		onSet = function(v)
			clip.lookahead = v
			self:Changed()
		end
	})
	self:Compact("lookahead smoothing", clip.lookaheadSmooth or 0, {
		min = 0,
		max = 2,
		suffix = " s",
		onSet = function(v)
			clip.lookaheadSmooth = v
			self:Changed()
		end
	})
	self:Compact("fov fit", clip.fovFit or 0, {
		min = 0,
		max = 1,
		onSet = function(v)
			clip.fovFit = v
			self:Changed()
		end
	})
	self:AddPicker(
		"offset space",
		clip.offsetMode or "local",
		{"local", "worldup", "world"},
		function(m)
			clip.offsetMode = m
			self:Changed()
		end
	)
	self:CompactVec(clip, "offset", "aim", {decimals = 0})

	self:AddSection(FOLLOW_SECTION)
	self:AddToggle("follow target", clip.follow == true, function(state)
		clip.follow = state or nil
		self:Changed()
		self:Rebuild()
	end)
	if (clip.follow) then
		self:AddPicker(
			"binding",
			clip.followMode or "local",
			{"local", "worldup", "world", "simple"},
			function(m)
				clip.followMode = m
				self:Changed()
			end
		)
		self:CompactVec(clip, "followOffset", "follow", {decimals = 0})
		self:Compact("min distance", clip.followMinDist or 64, {
			min = 0,
			max = 512,
			decimals = 0,
			suffix = " u",
			onSet = function(v)
				clip.followMinDist = v
				self:Changed()
			end
		})
		clip.followDamp = istable(clip.followDamp) and clip.followDamp or {x = 0.3, y = 0.3, z = 0.3}
		for _, axis in ipairs({{"x", "damp lateral"}, {"y", "damp vertical"}, {"z", "damp distance"}}) do
			self:Compact(axis[2], clip.followDamp[ axis[1] ] or 0.3, {
				min = 0,
				max = 3,
				suffix = " s",
				onSet = function(v)
					clip.followDamp[ axis[1] ] = v
					self:Changed()
				end
			})
		end
	end
end

function PANEL:BuildAudioClip(clip)
	local A = ix.cinematic.audio

	self:AddSection("Audio")
	self:AddButton(
		A.Sanitise(clip.sound) and string.GetFileFromFilename(clip.sound) or "PICK SOUND",
		nil,
		ix.gratua.colors.red,
		function()
			ix.cinematic.SoundBrowser(clip.sound, function(path)
				clip.sound = path
				self:Changed()
				self:Rebuild()
			end)
		end
	)

	if (!A.Sanitise(clip.sound)) then
		self:AddNote(function() return "No sound picked \xE2\x80\x94 this clip is silent." end)
	end

	self:Compact("start", clip.t or 0, {
		unbounded = true,
		decimals = 3,
		suffix = " s",
		onSet = function(v)
			clip.t = math.max(0, v)
			self:Changed()
		end
	})
	self:Compact("volume", clip.volume or A.DEFAULT_VOLUME, {
		min = 0,
		max = 1,
		onSet = function(v)
			clip.volume = v
			self:Changed()
		end
	})
	self:Compact("pitch", clip.pitch or A.DEFAULT_PITCH, {
		min = 1,
		max = 255,
		decimals = 0,
		onSet = function(v)
			clip.pitch = math.floor(v)
			self:Changed()
		end
	})

	self:AddSection("Emitter")
	self:AddPicker(
		"from",
		clip.target or "",
		self:ObjectItems(),
		function(id)
			clip.target = id
			self:Changed()
			self:Rebuild()
		end
	)

	if (clip.target and clip.target != "") then
		self:Compact("falloff", clip.level or A.DEFAULT_LEVEL, {
			min = 0,
			max = 180,
			decimals = 0,
			onSet = function(v)
				clip.level = math.floor(v)
				self:Changed()
			end
		})
		self:AddNote(function() return "Plays from the actor. 0 falloff = heard everywhere." end)
	else
		self:AddNote(function() return "No emitter: a flat cue, for music or narration." end)
	end
end

function PANEL:BuildParticleClip(clip)
	local P = ix.cinematic.particle

	self:AddSection("Particle")
	self:AddButton(P.Sanitise(clip.effect) or "PICK EFFECT", nil, ix.gratua.colors.red, function()
		ix.cinematic.ParticleBrowser(clip.effect, function(name)
			clip.effect = name
			self:Changed()
			self:Rebuild()
		end)
	end)

	if (!P.Sanitise(clip.effect)) then
		self:AddNote(function() return "No effect picked \xE2\x80\x94 this clip does nothing." end)
	end

	self:Compact("start", clip.t or 0, {
		unbounded = true,
		decimals = 3,
		suffix = " s",
		onSet = function(v)
			clip.t = math.max(0, v)
			self:Changed()
		end
	})
	self:Compact("length", clip.dur or 0, {
		min = 0,
		max = 300,
		decimals = 2,
		suffix = " s",
		onSet = function(v)
			clip.dur = math.max(0, v)
			self:Changed()
		end
	})

	self:AddSection("Emitter")
	self:AddPicker(
		"from",
		clip.target or "",
		self:ObjectItems(),
		function(id)
			clip.target = id
			self:Changed()
			self:Rebuild()
		end
	)

	if (clip.target and clip.target != "") then
		self:AddPicker(
			"attach",
			clip.attach or "follow",
			P.ATTACH_MODES,
			function(m)
				clip.attach = m
				self:Changed()
			end
		)
		self:AddNote(function()
			return (clip.attach == "origin") and "Spawns at the actor, then stays put."
				or "Rides with the actor."
		end)
	else
		self:AddNote(function() return "No emitter: plays at the scene anchor." end)
	end

	self:AddToggle("loops", clip.loops == true, function(state)
		clip.loops = state or nil
		self:Changed()
		self:Rebuild()
	end)
	self:AddNote(function()
		return (clip.loops == true) and "Stopped when the clip ends."
			or "One-shot: left to finish on its own."
	end)
end

local OV = function() return ix.cinematic.overlay end

function PANEL:FadeShape(clip)
	self:Compact("start", clip.t or 0, {
		unbounded = true,
		decimals = 3,
		suffix = " s",
		onSet = function(v)
			clip.t = math.max(0, v)
			self:Changed()
		end
	})
	self:Compact("length", clip.dur or 0, {
		min = 0,
		max = 60,
		decimals = 2,
		suffix = " s",
		onSet = function(v)
			clip.dur = math.max(0, v)
			self:Changed()
		end
	})
	self:Compact("fade in", clip.fadeIn or OV().DEFAULT_FADE, {
		min = 0,
		max = 10,
		suffix = " s",
		onSet = function(v)
			clip.fadeIn = v
			self:Changed()
		end
	})
	self:Compact("fade out", clip.fadeOut or OV().DEFAULT_FADE, {
		min = 0,
		max = 10,
		suffix = " s",
		onSet = function(v)
			clip.fadeOut = v
			self:Changed()
		end
	})

	local inT = clip.fadeIn or OV().DEFAULT_FADE
	local outT = clip.fadeOut or OV().DEFAULT_FADE
	if (inT + outT > (clip.dur or 0) and (clip.dur or 0) > 0) then
		self:AddNote(function()
			return "Ramps are longer than the clip \xE2\x80\x94 they share it and never reach full."
		end)
	end
end

function PANEL:BuildFadeClip(clip)
	self:AddSection("Fade")

	clip.colour = istable(clip.colour) and clip.colour or {r = 0, g = 0, b = 0}
	for _, ch in ipairs({{"r", "red"}, {"g", "green"}, {"b", "blue"}}) do
		self:Compact(ch[2], clip.colour[ ch[1] ] or 0, {
			min = 0,
			max = 255,
			decimals = 0,
			onSet = function(v)
				clip.colour[ ch[1] ] = math.floor(v)
				self:Changed()
			end
		})
	end

	self:Compact("opacity", clip.opacity or 1, {
		min = 0,
		max = 1,
		onSet = function(v)
			clip.opacity = v
			self:Changed()
		end
	})

	self:FadeShape(clip)
	self:AddNote(function()
		return "Overlapping fades do not stack \xE2\x80\x94 the strongest wins."
	end)
end

function PANEL:BuildSubtitleClip(clip)
	self:AddSection("Subtitle")
	self:AddField("text", clip.text or clip.label or "", {
		onSet = function(v)
			clip.text = v
			self:Changed()
			self:Rebuild()
		end
	})

	if (!isstring(clip.text) or string.Trim(clip.text or "") == "") then
		self:AddNote(function() return "No text \xE2\x80\x94 this clip shows nothing." end)
	end

	self:AddField("speaker", clip.speaker or "", {
		onSet = function(v)
			clip.speaker = (v != "" and v) or nil
			self:Changed()
		end
	})

	clip.colour = istable(clip.colour) and clip.colour or {r = 255, g = 255, b = 255}
	for _, ch in ipairs({{"r", "red"}, {"g", "green"}, {"b", "blue"}}) do
		self:Compact(ch[2], clip.colour[ ch[1] ] or 255, {
			min = 0,
			max = 255,
			decimals = 0,
			onSet = function(v)
				clip.colour[ ch[1] ] = math.floor(v)
				self:Changed()
			end
		})
	end

	self:FadeShape(clip)
end

function PANEL:ModelOfParamTarget(params)
	local id = params.target or params.actor
	if (!id or id == "") then return nil, "Pick an actor first \xE2\x80\x94 sequences come from its model" end

	local obj = TL().GetObject(self.timeline, id)
	if (!obj) then return nil, "That actor is not in this scene any more" end

	local model = ix.cinematic.previews.WantedModel(obj)
	if (!model or model == "" or model == ix.cinematic.previews.PLACEHOLDER) then
		return nil, "'"..(obj.label or obj.id).."' has no model yet \xE2\x80\x94 pick one first"
	end

	return model
end

local function EventLabel(id)
	local action = ix.cinematic.event.Action(id)

	return action and action.nameKey and L(action.nameKey) or id
end

function PANEL:BuildEventClip(clip)
	local E = ix.cinematic.event

	self:AddSection("Event")
	self:AddButton(
		clip.action and clip.action != "" and EventLabel(clip.action) or L("cinePickAction"),
		nil,
		ix.gratua.colors.red,
		function()
			ix.cinematic.ListBrowser(
				L("cineActionBrowser"),
				E.List(),
				clip.action,
				function(id)
					if (!E.IsKnown(id)) then return end

					clip.action = id
					clip.params = E.Defaults(id)

					local track = self.row and self.row.trackId
						and TL().GetTrack(self.timeline, self.row.trackId)
					if (track and track.object) then
						clip.params.target = track.object
					end

					self:Changed()
					self:Rebuild()
				end,
				{labelFor = EventLabel}
			)
		end
	)

	local problem = E.Problem(clip)
	if (problem) then
		self:AddNote(function() return problem end)
	end

	self:Compact("start", clip.t or 0, {
		unbounded = true,
		decimals = 3,
		suffix = " s",
		onSet = function(v)
			clip.t = math.max(0, v)
			self:Changed()
		end
	})

	local action = E.Action(clip.action)
	if (!action) then return end

	local description = action.descriptionKey and L(action.descriptionKey) or action.description
	if (description and description != "") then
		self:AddWrappedNote(description)
	end

	clip.params = istable(clip.params) and clip.params or {}
	local params = clip.params

	self:AddSection("Arguments")
	if (#(action.params or {}) == 0) then
		self:AddNote(function() return "This action takes none." end)

		return
	end

	for _, spec in ipairs(action.params) do
		local key = spec.key
		local label = spec.labelKey and L(spec.labelKey) or spec.label or key

		if (spec.type == "number") then
			self:Compact(
				label,
				tonumber(params[key]) or tonumber(spec.default) or 0,
				{
					unbounded = spec.min == nil,
					min = spec.min,
					max = spec.max,
					decimals = 2,
					onSet = function(v)
						params[key] = v
						self:Changed()
					end
				}
			)

		elseif (spec.type == "bool") then
			self:AddToggle(
				label,
				params[key] == true or (params[key] == nil and spec.default == true),
				function(state)
					params[key] = state
					self:Changed()
				end
			)

		elseif (spec.type == "vector") then
			self:CompactVec(params, key, label, {decimals = 0})

		elseif (spec.type == "angle") then
			params[key] = istable(params[key]) and params[key] or {p = 0, y = 0, r = 0}
			local a = params[key]
			for _, comp in ipairs({{"p", "pitch"}, {"y", "yaw"}, {"r", "roll"}}) do
				self:Compact(
					label.." "..comp[2],
					a[ comp[1] ] or 0,
					{
						unbounded = true,
						decimals = 1,
						onSet = function(v)
							a[ comp[1] ] = v
							self:Changed()
						end
					}
				)
			end

		elseif (spec.type == "color") then
			local rgb = E.Coerce(spec, params[key])
			local color = rgb and Color(rgb.r, rgb.g, rgb.b) or ix.gratua.colors.red

			self:AddButton(label, nil, color, function()
				ix.gratua.editor.Color(label, color, function(picked)
					if (!IsValid(self) or clip.params != params) then return end

					params[key] = E.Coerce(spec, {r = picked.r, g = picked.g, b = picked.b})
					self:Changed()
					self:Rebuild()
				end)
			end)

		elseif (spec.type == "entity") then
			self:AddPicker(
				label,
				params[key] or "",
				self:ObjectItems(),
				function(id)
					params[key] = id
					self:Changed()
				end
			)

		elseif (spec.type == "enum" and istable(spec.options)) then
			self:AddPicker(
				label,
				params[key] or spec.default or "",
				spec.options,
				function(v)
					params[key] = v
					self:Changed()
				end
			)

		elseif (spec.type == "sequence") then
			self:AddButton(
				label..((params[key] and params[key] != "")
					and ("  \xC2\xB7  "..params[key]) or "  \xC2\xB7  none"),
				nil,
				ix.gratua.colors.red,
				function()
					local model, why = self:ModelOfParamTarget(params)

					if (!model) then
						if (self.OnStatus) then
							self:OnStatus(why or "No model to read sequences from")
						end

						return
					end

					ix.cinematic.AnimBrowser(model, params[key], function(seq)
						params[key] = seq
						self:Changed()
						self:Rebuild()
					end)
				end
			)

		elseif (spec.type == "sound") then
			self:AddField(label, params[key] or "", {
				validate = function(path)
					return string.Trim(path) == "" or ix.cinematic.audio.VoicePath(path) != nil, L("cineVoiceInvalidSound")
				end,
				onSet = function(path)
					params[key] = path
					self:Changed()
				end
			})
			self:AddButton(L("cineVoiceBrowse"), nil, ix.gratua.colors.red, function()
				ix.cinematic.SoundBrowser(
					params[key],
					function(path)
						params[key] = path
						self:Changed()
						self:Rebuild()
					end,
					ix.cinematic.audio.VoicePath
				)
			end)

		elseif (spec.type == "composition") then
			local buttonLabel
			if (spec.allowPath) then
				self:AddField(label, params[key] or spec.default, {
					onSet = function(source)
						params[key] = source
						self:Changed()
					end
				})
				buttonLabel = L("cineMusicBrowseCompositions")
			else
				buttonLabel = label..((params[key] and params[key] != "")
					and ("  \xC2\xB7  "..params[key]) or "  \xC2\xB7  none")
			end

			self:AddButton(
				buttonLabel,
				nil,
				ix.gratua.colors.red,
				function()
					ix.cinematic.CompositionBrowser(params[key], function(comp)
						params[key] = comp
						self:Changed()
						self:Rebuild()
					end)
				end
			)

		elseif (spec.type == "poseparam") then
			local model = self:ModelOfParamTarget(params)
			local names = model and ix.cinematic.PoseParamNames and
				ix.cinematic.PoseParamNames(model) or nil

			if (names and #names > 0) then
				self:AddPicker(
					label,
					params[key] or spec.default or "",
					names,
					function(v)
						params[key] = v
						self:Changed()
					end
				)
			else
				self:AddField(label, tostring(params[key] or spec.default or ""), {
					onSet = function(v)
						params[key] = v
						self:Changed()
					end
				})
			end

		else
			self:AddField(label, tostring(params[key] or spec.default or ""), {
				multiline = spec.type == "caption",
				onSet = function(v)
					params[key] = v
					self:Changed()
				end
			})
		end
	end
end

function PANEL:BuildSubsceneClip(clip)
	local SS = ix.cinematic.subscene

	self:AddSection("Sub-scene")
	self:AddButton(
		clip.scene and clip.scene != "" and clip.scene or "PICK SCENE",
		nil,
		ix.gratua.colors.red,
		function()
			local items = {}
			for _, meta in ipairs(ix.cinematic.open.index or {}) do
				if (meta.uniqueID != self.timeline.uniqueID) then
					items[#items + 1] = meta.uniqueID
				end
			end

			if (#items == 0) then
				if (self.OnStatus) then
					self:OnStatus("No other saved scenes \xE2\x80\x94 press OPEN once to fetch the archive")
				end

				return
			end

			ix.cinematic.ListBrowser("SUB-SCENE", items, clip.scene, function(id)
				clip.scene = id
				self:Changed()
				self:Rebuild()
			end)
		end
	)

	if (!clip.scene or clip.scene == "") then
		self:AddNote(function() return "No scene picked \xE2\x80\x94 nothing will play." end)
	elseif (clip.scene == self.timeline.uniqueID) then
		self:AddNote(function() return "This is the scene itself \xE2\x80\x94 it will be skipped." end)
	end

	self:Compact("start", clip.t or 0, {
		unbounded = true,
		decimals = 3,
		suffix = " s",
		onSet = function(v)
			clip.t = math.max(0, v)
			self:Changed()
		end
	})

	self:AddWrappedNote("Contributes its audio, particles, fades and subtitles, offset to this start.")
	self:AddWrappedNote("Its camera and actors are not used \xE2\x80\x94 this scene owns those.")
	self:AddNote(function() return "Nesting limit: "..SS.MAX_DEPTH end)
end

function PANEL:BuildLightClip(clip)
	local LT = ix.cinematic.light

	self:AddSection("Light")
	self:Compact("start", clip.t or 0, {
		unbounded = true,
		decimals = 3,
		suffix = " s",
		onSet = function(v)
			clip.t = math.max(0, v)
			self:Changed()
		end
	})
	self:Compact("length", clip.dur or 0, {
		min = 0,
		max = 300,
		decimals = 2,
		suffix = " s",
		onSet = function(v)
			clip.dur = math.max(0, v)
			self:Changed()
		end
	})

	self:AddPicker(
		"style",
		clip.style or "steady",
		LT.STYLES,
		function(v)
			clip.style = v
			self:Changed()
			self:Rebuild()
		end,
		true
	)

	local style = clip.style or "steady"
	if (style == "pulse" or style == "strobe" or style == "flicker") then
		self:Compact("rate", tonumber(clip.rate) or 2, {
			min = 0.05,
			max = 30,
			decimals = 2,
			suffix = " hz",
			onSet = function(v)
				clip.rate = v
				self:Changed()
			end
		})
	end

	self:AddSection("Colour", nil, true)
	local col = clip.colour
	if (!istable(col)) then
		col = {r = 255, g = 200, b = 140}
		clip.colour = col
	end
	for _, comp in ipairs({{"r", "red"}, {"g", "green"}, {"b", "blue"}}) do
		self:Compact(comp[2], tonumber(col[ comp[1] ]) or 0, {
			min = 0,
			max = 255,
			decimals = 0,
			onSet = function(v)
				col[ comp[1] ] = math.floor(v)
				self:Changed()
			end
		})
	end

	self:Compact("brightness", tonumber(clip.brightness) or 2, {
		min = 0,
		max = LT.MAX_BRIGHTNESS,
		decimals = 2,
		onSet = function(v)
			clip.brightness = v
			self:Changed()
		end
	})
	self:Compact("radius", tonumber(clip.size) or 400, {
		min = 8,
		max = LT.MAX_SIZE,
		decimals = 0,
		suffix = " u",
		onSet = function(v)
			clip.size = math.floor(v)
			self:Changed()
		end
	})
	self:Compact("decay", tonumber(clip.decay) or 0, {
		min = 0,
		max = 2000,
		decimals = 0,
		onSet = function(v)
			clip.decay = math.floor(v)
			self:Changed()
		end
	})

	self:AddSection("Placement", nil, true)
	self:AddPicker("attach to", clip.target or "", self:ObjectItems(), function(id)
		clip.target = (id != "" and id) or nil
		self:Changed()
		self:Rebuild()
	end)

	if (clip.target and clip.target != "") then
		self:AddButton(
			(clip.bone and clip.bone != "")
				and ix.cinematic.bones.ShortName(clip.bone) or "PICK BONE (optional)",
			nil,
			ix.gratua.colors.red,
			function() self:PickBone(clip) end
		)
		self:CompactVec(clip, "offset", "offset", {decimals = 0})
		self:AddNote(function() return "rides the actor \xE2\x80\x94 offset is in world units" end)
	else
		self:CompactVec(clip, "pos", "position", {decimals = 0})
		self:AddButton("PICK IN WORLD", nil, ix.gratua.colors.redMid, function()
			local pos = PANEL.DropPoint()
			if (pos) then
				clip.pos = {x = pos.x, y = pos.y, z = pos.z}
				self:Changed()
				self:Rebuild()
			end
		end)
	end

	self:AddNote(function() return LT.Describe(clip) end)
end

function PANEL:BuildClip(row, clip)
	if (row.channel == "subscene") then return self:BuildSubsceneClip(clip) end
	if (row.channel == "event") then return self:BuildEventClip(clip) end
	if (row.channel == "shots") then return self:BuildShotClip(clip) end
	if (row.channel == "focus") then return self:BuildFocusClip(clip) end
	if (row.channel == "audio") then return self:BuildAudioClip(clip) end
	if (row.channel == "particle") then return self:BuildParticleClip(clip) end
	if (row.channel == "light") then return self:BuildLightClip(clip) end
	if (row.channel == "fade") then return self:BuildFadeClip(clip) end
	if (row.channel == "subtitle") then return self:BuildSubtitleClip(clip) end

	self:AddSection(tostring(row.channel or "Clip"))
	self:Compact("start", clip.t or 0, {
		unbounded = true,
		decimals = 3,
		suffix = " s",
		onSet = function(v)
			clip.t = math.max(0, v)
			self:Changed()
		end
	})
	if (clip.dur != nil) then
		self:Compact("length", clip.dur or 0, {
			min = 0,
			max = 300,
			decimals = 2,
			suffix = " s",
			onSet = function(v)
				clip.dur = math.max(0, v)
				self:Changed()
			end
		})
	end

	if (clip.label != nil or row.channel == "marker") then
		self:AddField("label", clip.label or "", {
			onSet = function(v)
				clip.label = v
				self:Changed()
			end
		})
	end
end

function PANEL:Rebuild()
	self:Clear()

	self._collapsed = self._collapsed or {}
	for title in pairs(self.FOLDED_BY_DEFAULT) do
		if (self._collapsed[title] == nil) then
			self._collapsed[title] = true
		end
	end

	if (!self.timeline) then
		self:AddSection("Cinematic")
		self:AddNote(function() return "No timeline loaded." end)
		self:ApplySectionCollapse()

		return
	end

	local row, item = self.row, self.item

	if (row and item) then
		if (item.t != nil and (item.dur != nil or row.channel == "shots" or row.channel == "focus")) then
			self:BuildClip(row, item)
		else
			self:BuildKey(row, item)
		end
	elseif (row and row.kind == "object" and row.objectKind == "scene") then
		self:BuildScene()
	elseif (row and row.kind == "object") then
		self:BuildObject(row)
	elseif (row and row.kind == "channel") then
		self:BuildChannel(row)
	else
		self:BuildTimeline()
	end

	self:ApplySectionCollapse()
end

function PANEL:Paint(w, h)
	local gc = ix.gratua
	if (!gc or !gc.colors) then return end
	local c = gc.colors

	local bg = c.surface or c.bg1
	surface.SetDrawColor(bg.r, bg.g, bg.b, 255)
	surface.DrawRect(0, 0, w, h)

	gc.DrawGradient(0, 0, w, math.min(h, gc.Scale(120)), gc.WithAlpha(c.surfaceTop, 90))

	surface.SetDrawColor(c.red)
	surface.DrawRect(0, 0, math.max(2, gc.Scale(3)), h)
end

vgui.Register("ixCineInspector", PANEL, "ixGratuaForm")
