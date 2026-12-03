ix.cinematic.scenegizmo = ix.cinematic.scenegizmo or {}

local function GC() return ix.gratua end
local function G() return ix.cinematic.gizmo end
local function TL() return ix.cinematic.timeline end

ix.cinematic.scenegizmo.MODES = {"move", "rotate"}

ix.cinematic.scenegizmo.SNAP_ANGLE = 15
ix.cinematic.scenegizmo.SNAP_UNITS = 8

function ix.cinematic.scenegizmo.Snapping()
	return input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT)
end

local function SnapTo(value, step)
	if (!step or step <= 0) then return value end
	return math.Round(value / step) * step
end

ix.cinematic.scenegizmo.SnapTo = SnapTo

function ix.cinematic.scenegizmo.Ctx(ed)
	return {
		RootBone = function(objectID)
			return ix.cinematic.previews.RootBone(ed.previewSet, objectID)
		end
	}
end

local function ObjectOf(ed)
	local id = ed.tree and ed.tree.selected
	if (!id) then return nil end

	local objID = string.Explode("/", tostring(id))[1]
	for _, obj in ipairs((ed.timeline and ed.timeline.objects) or {}) do
		if (obj.id == objID) then return obj end
	end
end

function ix.cinematic.scenegizmo.BaseTrack(tl, objID)
	for _, track in ipairs((tl and tl.tracks) or {}) do
		if (track.kind == "xform" and track.object == objID and !track.channel) then return track end
	end
end

function ix.cinematic.scenegizmo.Model(ed, objID)
	return ed.previewSet and ed.previewSet.models[objID] or nil
end

function ix.cinematic.scenegizmo.SelectedBone(ed)
	local id = ed.tree and ed.tree.selected
	if (!id) then return nil end

	local parts = string.Explode("/", tostring(id))
	if (parts[2] != "bone" or !parts[3]) then return nil end

	return parts[1], parts[3]
end

function ix.cinematic.scenegizmo.Target(ed)
	local boneObj, boneName = ix.cinematic.scenegizmo.SelectedBone(ed)
	if (boneObj and boneName) then
		local obj = TL().GetObject(ed.timeline, boneObj)
		local model = ix.cinematic.scenegizmo.Model(ed, boneObj)
		local world = model and ix.cinematic.pick.WorldPos(model, boneName)

		if (obj and world) then
			local rot = TL().FindChannel(ed.timeline, boneObj, "bone", boneName)
			local cur = rot and TL().EvalAngleField(rot.keys, ed.play.playhead, "ang") or Angle()

			return {
				obj = obj,
				mode = "bone",
				bone = boneName,
				model = model,
				label = ix.cinematic.bones.ShortName(boneName),
				track = rot,
				pos = world,
				ang = cur,
				keyed = rot != nil
			}
		end
	end

	local obj = ObjectOf(ed)
	if (!obj) then return nil end

	local tl, t = ed.timeline, ed.play.playhead
	local cutil = ix.cinematic.util

	if (obj.kind == "camera") then
		local track = ix.cinematic.scenegizmo.BaseTrack(tl, obj.id)
		local pos, ang = TL().EvalXform(track, t)

		if (pos and obj.parent) then
			local base = ix.cinematic.scenegizmo.ParentWorld(ed, obj)
			if (base) then
				pos, ang = LocalToWorld(pos, ang or Angle(), base.pos, base.ang)
			end
		end

		if (!pos and !obj.pos) then
			pos = EyePos() + EyeAngles():Forward() * 120
			ang = Angle(0, EyeAngles().y, 0)
		end

		return {
			obj = obj,
			track = track,
			mode = "key",
			label = obj.label or obj.id,
			pos = pos or cutil.ToVector(obj.pos),
			ang = ang or (obj.ang and cutil.ToAngle(obj.ang)) or Angle(),
			keyed = TL().EvalXform(track, t) != nil,
			parented = obj.parent != nil
		}
	end

	local motion = TL().FindChannel(tl, obj.id, "motion", "move")
	if (motion and motion.keys and #motion.keys > 0) then
		local facing = TL().FindChannel(tl, obj.id, "motion", "moveang")

		return {
			obj = obj,
			track = motion,
			mode = "key",
			label = obj.label or obj.id,
			pos = TL().EvalChannel(motion, t, "pos") or Vector(),
			ang = (facing and TL().EvalChannel(facing, t, "ang")) or Angle(),
			angTrack = facing,
			keyed = true,
			path = motion
		}
	end

	local base = ix.cinematic.scenegizmo.BaseTrack(tl, obj.id)
	if (base) then
		local kpos, kang = TL().EvalXform(base, t)
		local placed = obj.pos and cutil.ToVector(obj.pos)
		local placedAng = (obj.ang and cutil.ToAngle(obj.ang)) or Angle()

		if (kpos and obj.parent) then
			local pbase = ix.cinematic.scenegizmo.ParentWorld(ed, obj)
			if (pbase) then
				kpos, kang = LocalToWorld(kpos, kang or Angle(), pbase.pos, pbase.ang)
			end
		elseif (!kpos and placed and obj.parent) then
			local resolved = ix.cinematic.runtime.ResolveParented(tl, obj, t, ix.cinematic.scenegizmo.Ctx(ed))
			if (resolved and resolved.pos) then
				placed, placedAng = resolved.pos, resolved.ang or placedAng
			end
		end

		return {
			obj = obj,
			track = base,
			mode = "key",
			label = obj.label or obj.id,
			pos = kpos or placed or (EyePos() + EyeAngles():Forward() * 120),
			ang = kang or placedAng,
			keyed = kpos != nil,
			parented = obj.parent != nil
		}
	end

	local pos = obj.pos and cutil.ToVector(obj.pos)
	local ang = (obj.ang and cutil.ToAngle(obj.ang)) or Angle()

	if (pos and obj.parent) then
		local resolved = ix.cinematic.runtime.ResolveParented(
			ed.timeline,
			obj,
			ed.play.playhead,
			ix.cinematic.scenegizmo.Ctx(ed)
		)
		if (resolved and resolved.pos) then
			pos, ang = resolved.pos, resolved.ang or ang
		end
	end

	if (!pos) then
		pos = EyePos() + EyeAngles():Forward() * 120
	end

	return {
		obj = obj,
		mode = "static",
		label = obj.label or obj.id,
		pos = pos,
		ang = ang,
		parented = obj.parent != nil,
		keyed = true
	}
end

function ix.cinematic.scenegizmo.ParentWorld(ed, obj)
	if (!obj or !obj.parent) then return nil end

	local parent = TL().GetObject(ed.timeline, obj.parent)
	if (!parent) then return nil end

	return ix.cinematic.runtime.ParentSpace(
		ed.timeline,
		parent,
		ed.play.playhead,
		ix.cinematic.scenegizmo.Ctx(ed)
	)
end

function ix.cinematic.scenegizmo.ToLocal(ed, target, pos)
	if (!target.parented) then return pos end

	return (ix.cinematic.runtime.ToParentLocal(
		ed.timeline,
		target.obj,
		ed.play.playhead,
		ix.cinematic.scenegizmo.Ctx(ed),
		pos,
		Angle()
	))
end

function ix.cinematic.scenegizmo.ToLocalAng(ed, target, ang)
	if (!target.parented) then return ang end

	local space = ix.cinematic.runtime.ParentSpaceOf(
		ed.timeline,
		target.obj,
		ed.play.playhead,
		ix.cinematic.scenegizmo.Ctx(ed)
	)
	if (!space) then return ang end

	return (select(2, WorldToLocal(space.pos, ang, space.pos, space.ang)))
end

local function WritePos(ed, target, pos)
	if (target.mode == "bone") then
		local track = TL().EnsureChannel(ed.timeline, target.obj.id, "bone", target.bone)
		track.axis = "pos"

		local cur = TL().EvalVectorField(track.keys, ed.play.playhead, "pos") or Vector()
		local delta = pos - target.pos
		TL().SetBoneKey(ed.timeline, track, ed.play.playhead, cur + delta, "pos")

		target.pos = pos
		ed:MarkDirty()
		ed.unsaved = true

		return
	end

	if (target.mode == "static") then
		local write = pos
		if (target.obj.parent) then
			local base = ix.cinematic.scenegizmo.ParentWorld(ed, target.obj)
			if (base) then
				write = WorldToLocal(pos, Angle(), base.pos, base.ang or Angle())
			end
		end

		target.obj.pos = ix.cinematic.util.FromVector(write)
	else
		local track = target.track
		if (!track) then
			track = TL().AddTrack(ed.timeline, {kind = "xform", object = target.obj.id})
			target.track = track
		end

		TL().SetXformKey(
			ed.timeline,
			track,
			ed.play.playhead,
			ix.cinematic.scenegizmo.ToLocal(ed, target, pos),
			"pos"
		)
	end

	target.pos = pos
	ed:MarkDirty()
	ed.unsaved = true
end

local function WriteAng(ed, target, ang)
	if (target.mode == "bone") then
		local track = TL().EnsureChannel(ed.timeline, target.obj.id, "bone", target.bone)
		track.axis = nil

		TL().SetBoneKey(ed.timeline, track, ed.play.playhead, ang, "ang")
		target.track = track
		target.ang = ang
		ed:MarkDirty()
		ed.unsaved = true

		return
	end

	if (target.mode == "static") then
		local write = ang
		if (target.obj.parent) then
			local base = ix.cinematic.scenegizmo.ParentWorld(ed, target.obj)
			if (base) then
				write = select(2, WorldToLocal(base.pos, ang, base.pos, base.ang or Angle()))
			end
		end

		target.obj.ang = ix.cinematic.util.FromAngle(write)
	else
		local track = target.angTrack or target.track
		if (target.obj.kind != "camera" and !target.angTrack and target.track
			and target.track.channel) then
			track = TL().EnsureChannel(ed.timeline, target.obj.id, "motion", "moveang")
			target.angTrack = track
		end
		if (!track) then return end

		TL().SetXformKey(
			ed.timeline,
			track,
			ed.play.playhead,
			ix.cinematic.scenegizmo.ToLocalAng(ed, target, ang),
			"ang"
		)
	end

	target.ang = ang
	ed:MarkDirty()
	ed.unsaved = true
end

function ix.cinematic.scenegizmo.PathPoints(target)
	local out = {}
	if (!target or !target.track) then return out end

	for _, key in ipairs(target.track.keys or {}) do
		if (key.pos) then
			out[#out + 1] = ix.cinematic.util.ToVector(key.pos)
		end
	end

	return out
end

function ix.cinematic.scenegizmo.SampledPath(target, duration)
	local out = {}
	if (!target or !target.track or #(target.track.keys or {}) < 2) then return out end

	local keys = target.track.keys
	local first, last = keys[1].t or 0, keys[#keys].t or 0
	if (last <= first) then return out end

	local steps = math.Clamp(math.floor((last - first) * 12), 8, 160)
	for i = 0, steps do
		local t = first + (last - first) * (i / steps)
		local pos = TL().EvalVectorField(keys, t, "pos")
		if (pos) then
			out[#out + 1] = pos
		end
	end

	return out
end

function ix.cinematic.scenegizmo.Active(ed)
	if (!IsValid(ed) or ed.showMonitor or !ed.timeline or !IsValid(ed.viewport)) then return false end
	if (ed.IsTesting and ed:IsTesting()) then return false end
	if (ed.IsPreviewing and ed:IsPreviewing()) then return false end
	if (ix.cinematic.flycam:IsLooking()) then return false end
	return true
end

function ix.cinematic.scenegizmo.Hud(ed)
	if (!ix.cinematic.scenegizmo.Active(ed)) then return end

	local gc, c = GC(), GC().colors
	local x, y = ed.viewport:LocalToScreen(0, 0)
	local w, h = ed.viewport:GetSize()
	if (w < 8 or h < 8) then return end

	local target = ix.cinematic.scenegizmo.Target(ed)

	render.SetScissorRect(x, y, x + w, y + h, true)

	if (!target) then
		gc.DrawText(
			"SELECT AN OBJECT TO MOVE IT IN THE WORLD",
			gc.GetFont("cond", 14),
			x + w * 0.5,
			y + h * 0.5,
			c.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
		render.SetScissorRect(0, 0, 0, 0, false)

		return
	end

	local eye = EyePos()
	local markers = ix.cinematic.scenegizmo.PathPoints(target)

	G().DrawPath(ix.cinematic.scenegizmo.SampledPath(target, ed:Duration()), c.red, 170)
	G().DrawMarkers(markers, c.redMid, gc.Scale(3), ed.gizmoHover)

	local skelObj = target.obj and target.obj.id
	local skelModel = skelObj and ix.cinematic.scenegizmo.Model(ed, skelObj)
	if (IsValid(skelModel) and target.obj.kind != "camera") then
		ix.cinematic.pick.DrawSkeleton(skelModel, {
			selected = target.mode == "bone" and target.bone or nil,
			hovered = ed.boneHover,
			showHidden = ed.state and ed.state.showHidden
		})
	end

	ix.cinematic.scenegizmo.DrawTangents(ed, target)

	if (ed.gizmoMode == "rotate") then
		G().DrawRings(
			target.pos,
			G().HandleLength(target.pos, eye),
			target.ang,
			ed.gizmoDrag and ed.gizmoDrag.ring and ed.gizmoDrag.ring.comp
		)
	else
		G().DrawAxes(target.pos, eye, ed.gizmoDrag and ed.gizmoDrag.axis and ed.gizmoDrag.axis.id)
	end

	local head = target.pos:ToScreen()
	if (head.visible) then
		gc.DrawText(
			string.upper(target.label).."  \xC2\xB7  "..string.upper(ed.gizmoMode or "move"),
			gc.GetFont("label", 12),
			head.x,
			head.y + gc.Scale(16),
			c.tx,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	local cx, cy2 = x + gc.Scale(12), y + h - gc.Scale(18)
	for _, entry in ipairs({{id = "move", key = "W"}, {id = "rotate", key = "E"}}) do
		local on = (ed.gizmoMode or "move") == entry.id
		local label = entry.key.." "..string.upper(entry.id)
		surface.SetFont(gc.GetFont("cond", 12))
		local tw = (surface.GetTextSize(label)) + gc.Scale(12)

		surface.SetDrawColor(on and c.red or gc.WithAlpha(c.red, 45))
		surface.DrawRect(cx, cy2 - gc.Scale(9), tw, gc.Scale(18))
		gc.DrawText(
			label,
			gc.GetFont("cond", 12),
			cx + tw * 0.5,
			cy2,
			on and c.ink or c.tx,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)

		cx = cx + tw + gc.Scale(4)
	end

	local hint = (target.mode == "bone" and "BONE \xC2\xB7 KEYS AT PLAYHEAD")
		or (target.mode == "static" and "PLACEMENT" or "KEYS AT PLAYHEAD")
	gc.DrawText(
		hint.."   \xC2\xB7   SHIFT SNAPS",
		gc.GetFont("cond", 12),
		cx + gc.Scale(6),
		cy2,
		ix.cinematic.scenegizmo.Snapping() and c.tx or c.txFaint,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	render.SetScissorRect(0, 0, 0, 0, false)
end

function ix.cinematic.scenegizmo.KeyAtPlayhead(ed, target)
	if (!target or !target.track or target.mode == "bone") then return nil end

	local keys = target.track.keys
	if (!keys or #keys == 0) then return nil end

	if (IsValid(ed.lanes)) then
		for _, entry in ipairs(ed.lanes:Selection()) do
			if (entry.track == target.track and entry.item and entry.item.pos) then return entry.item end
		end
	end

	local best, bestD
	for _, key in ipairs(keys) do
		if (key.pos) then
			local d = math.abs((key.t or 0) - (ed.play.playhead or 0))
			if (!bestD or d < bestD) then
				best, bestD = key, d
			end
		end
	end

	return best
end

function ix.cinematic.scenegizmo.KeyTangent(track, key)
	if (key.tan) then return ix.cinematic.util.ToVector(key.tan) end

	local keys = track.keys or {}
	local index
	for i, k in ipairs(keys) do
		if (k == key) then
			index = i

			break
		end
	end
	if (!index) then return Vector() end

	local prev = keys[index - 1] or key
	local nxt = keys[index + 1] or key
	local a = ix.cinematic.util.ToVector(prev.pos or key.pos or {x = 0, y = 0, z = 0})
	local b = ix.cinematic.util.ToVector(nxt.pos or key.pos or {x = 0, y = 0, z = 0})

	return (b - a) * 0.5
end

function ix.cinematic.scenegizmo.TangentsApply(track, key)
	local keys = (track and track.keys) or {}
	local index
	for i, k in ipairs(keys) do
		if (k == key) then
			index = i

			break
		end
	end
	if (!index) then return false end

	if (keys[index - 1] and TL().SegmentMode(keys[index - 1], key) == "cubic") then return true end
	if (keys[index + 1] and TL().SegmentMode(key, keys[index + 1]) == "cubic") then return true end
	return false
end

function ix.cinematic.scenegizmo.TangentPoints(ed, target)
	local key = ix.cinematic.scenegizmo.KeyAtPlayhead(ed, target)
	if (!key or !key.pos) then return nil end
	if (!ix.cinematic.scenegizmo.TangentsApply(target.track, key)) then return nil, key end

	local tan = ix.cinematic.scenegizmo.KeyTangent(target.track, key)
	if (tan:LengthSqr() <= 1) then return nil, key end

	local base = ix.cinematic.util.ToVector(key.pos)

	return key, base + tan, base - tan, base
end

function ix.cinematic.scenegizmo.DrawTangents(ed, target)
	local key, outPos, inPos = ix.cinematic.scenegizmo.TangentPoints(ed, target)
	local gc, c = GC(), GC().colors

	if (!key) then
		local blocked = select(2, ix.cinematic.scenegizmo.TangentPoints(ed, target))
		if (blocked and blocked.pos and !ix.cinematic.scenegizmo.TangentsApply(target.track, blocked)) then
			local s = ix.cinematic.util.ToVector(blocked.pos):ToScreen()
			if (s.visible) then
				gc.DrawText(
					string.upper(tostring(blocked.tm or "auto")).."  \xC2\xB7  TANGENTS IGNORED",
					gc.GetFont("cond", 12),
					s.x,
					s.y - gc.Scale(18),
					c.amber,
					TEXT_ALIGN_CENTER,
					TEXT_ALIGN_CENTER
				)
			end
		end

		return
	end

	local o, i = outPos:ToScreen(), inPos:ToScreen()
	if (o.visible and i.visible) then
		surface.SetDrawColor(gc.WithAlpha(c.cyan, 190))
		surface.DrawLine(i.x, i.y, o.x, o.y)
	end

	for mode, p in pairs({tanOut = o, tanIn = i}) do
		if (p.visible) then
			local r = (ed.tangentHover == mode) and gc.Scale(6) or gc.Scale(4)
			surface.SetDrawColor(c.cyan)
			surface.DrawRect(p.x - r, p.y - r, r * 2, r * 2)
			surface.SetDrawColor(c.ink)
			surface.DrawOutlinedRect(p.x - r, p.y - r, r * 2, r * 2, 1)
		end
	end
end

function ix.cinematic.scenegizmo.HitTangent(ed, target, mx, my)
	local key, outPos, inPos = ix.cinematic.scenegizmo.TangentPoints(ed, target)
	if (!key) then return nil end

	local tol = GC().Scale(9)
	local function Near(world)
		local p = world:ToScreen()

		return p.visible and (p.x - mx) ^ 2 + (p.y - my) ^ 2 <= tol * tol
	end

	if (Near(outPos)) then return "tanOut", key end
	if (Near(inPos)) then return "tanIn", key end
end

local function Ray()
	return EyePos(), gui.ScreenToVector(gui.MousePos())
end

function ix.cinematic.scenegizmo.Press(ed)
	if (!ix.cinematic.scenegizmo.Active(ed)) then return end

	local target = ix.cinematic.scenegizmo.Target(ed)
	if (!target) then return end

	local mx, my = gui.MousePos()
	local rayStart, rayDir = Ray()

	local tanMode, tanKey = ix.cinematic.scenegizmo.HitTangent(ed, target, mx, my)
	if (tanMode) then
		local base = ix.cinematic.util.ToVector(tanKey.pos)
		ed.gizmoDrag = {
			tangent = tanMode,
			key = tanKey,
			target = target,
			base = base,
			sign = (tanMode == "tanOut") and 1 or -1,
			planePos = base + ix.cinematic.scenegizmo.KeyTangent(target.track, tanKey) *
				((tanMode == "tanOut") and 1 or -1),
			planeNormal = EyeAngles():Forward()
		}

		return true
	end

	if (ed.gizmoMode == "rotate") then
		local radius = G().HandleLength(target.pos, rayStart)
		local ring = G().HitRing(target.pos, radius, target.ang, mx, my, GC().Scale(12))

		if (ring) then
			local theta = G().RingAngle(ring, target.pos, rayStart, rayDir)
			if (theta) then
				ed.gizmoDrag = {
					ring = ring,
					target = target,
					theta = theta,
					ang = Angle(target.ang.p, target.ang.y, target.ang.r)
				}

				return true
			end
		end
	else
		local axis = G().HitAxis(target.pos, mx, my, rayStart, GC().Scale(11))

		if (axis) then
			ed.gizmoDrag = {
				axis = axis,
				target = target,
				param = G().AxisParam(target.pos, axis.dir, rayStart, rayDir),
				origin = Vector(target.pos)
			}

			return true
		end
	end

	local index = G().HitPoints(ix.cinematic.scenegizmo.PathPoints(target), mx, my, GC().Scale(10))
	if (index and target.track and target.track.keys and target.track.keys[index]) then
		ed.play.playhead = target.track.keys[index].t or 0
		ed.lanes.playhead = ed.play.playhead
		ed:SetStatus(string.format("key %d  \xC2\xB7  %.2fs", index, ed.play.playhead))

		return true
	end

	return ix.cinematic.scenegizmo.PickBone(ed, target, mx, my)
end

function ix.cinematic.scenegizmo.BoneObject(ed, target)
	local obj = target and target.obj
	if (obj and obj.kind != "camera") then return obj.id end

	local id = ed.tree and ed.tree.selected
	local objID = id and string.Explode("/", tostring(id))[1]
	local o = objID and TL().GetObject(ed.timeline, objID)

	return (o and o.kind != "camera") and o.id or nil
end

function ix.cinematic.scenegizmo.PickBone(ed, target, mx, my)
	local objID = ix.cinematic.scenegizmo.BoneObject(ed, target)
	local model = objID and ix.cinematic.scenegizmo.Model(ed, objID)
	if (!IsValid(model)) then return end

	local name = ix.cinematic.pick.Bone(model, mx, my, ed.state and ed.state.showHidden)
	if (!name) then return end

	local rowID = ix.cinematic.pick.ChannelID(objID, name)
	ed.tree.selected = rowID
	ed.tree:Reveal(rowID)
	ed.tree:Rebuild()
	ed.lanes:SetRows(ed.tree:GetRows())
	ed:SetStatus(
		"Bone "..ix.cinematic.bones.ShortName(name)..
			"  \xC2\xB7  W move  E rotate  \xC2\xB7  K keys it"
	)

	return true
end

function ix.cinematic.scenegizmo.Think(ed)
	if (!ix.cinematic.scenegizmo.Active(ed)) then
		if (ed.gizmoHover) then
			ed.gizmoHover = nil
		end

		return
	end

	local drag = ed.gizmoDrag

	if (!drag) then
		if (ed.viewport:IsHovered()) then
			local target = ix.cinematic.scenegizmo.Target(ed)
			local mx, my = gui.MousePos()

			ed.gizmoHover = target and G().HitPoints(
				ix.cinematic.scenegizmo.PathPoints(target),
				mx,
				my,
				GC().Scale(10)
			)
			ed.tangentHover = target and ix.cinematic.scenegizmo.HitTangent(ed, target, mx, my) or nil

			local objID = ix.cinematic.scenegizmo.BoneObject(ed, target)
			local model = objID and ix.cinematic.scenegizmo.Model(ed, objID)
			ed.boneHover = IsValid(model)
				and ix.cinematic.pick.Bone(model, mx, my, ed.state and ed.state.showHidden) or nil
		else
			ed.gizmoHover, ed.boneHover, ed.tangentHover = nil, nil, nil
		end

		return
	end

	if (!input.IsMouseDown(MOUSE_LEFT)) then
		ed.gizmoDrag = nil

		if (drag.moved) then
			ed:Refresh()
		end

		return
	end

	local rayStart, rayDir = Ray()
	local target = drag.target
	drag.moved = true

	if (drag.tangent) then
		local hit = util.IntersectRayWithPlane(rayStart, rayDir, drag.planePos, drag.planeNormal)
		if (!hit) then return end

		local tan = (hit - drag.base) * drag.sign
		local snapped = ix.cinematic.scenegizmo.Snapping()
		if (snapped) then
			tan = Vector(
				SnapTo(tan.x, ix.cinematic.scenegizmo.SNAP_UNITS),
				SnapTo(tan.y, ix.cinematic.scenegizmo.SNAP_UNITS),
				SnapTo(tan.z, ix.cinematic.scenegizmo.SNAP_UNITS)
			)
		end

		drag.key.tan = ix.cinematic.util.FromVector(tan)
		ed:MarkDirty()
		ed.unsaved = true
		ed:SetStatus(string.format(
			"tangent  %.0f  %.0f  %.0f%s",
			tan.x,
			tan.y,
			tan.z,
			snapped and ("   SNAP "..ix.cinematic.scenegizmo.SNAP_UNITS.."u") or ""
		))

		return
	end

	if (drag.ring) then
		local theta = G().RingAngle(drag.ring, target.pos, rayStart, rayDir)
		if (!theta) then return end

		local delta = math.deg(theta - drag.theta)
		local ang = Angle(drag.ang.p, drag.ang.y, drag.ang.r)
		local snapped = ix.cinematic.scenegizmo.Snapping()
		local value = math.NormalizeAngle(ang[drag.ring.comp] + delta)
		if (snapped) then
			value = math.NormalizeAngle(SnapTo(value, ix.cinematic.scenegizmo.SNAP_ANGLE))
		end

		ang[drag.ring.comp] = value

		WriteAng(ed, target, ang)
		ed:SetStatus(string.format(
			"%s  %.1f\xC2\xB0%s",
			drag.ring.label,
			value,
			snapped and ("   SNAP "..ix.cinematic.scenegizmo.SNAP_ANGLE.."\xC2\xB0") or ""
		))

		return
	end

	local param = G().AxisParam(drag.origin, drag.axis.dir, rayStart, rayDir)
	local pos = drag.origin + drag.axis.dir * (param - drag.param)
	local snapped = ix.cinematic.scenegizmo.Snapping()

	if (snapped) then
		local comp = string.lower(tostring(drag.axis.id))
		if (pos[comp] != nil) then
			pos[comp] = SnapTo(pos[comp], ix.cinematic.scenegizmo.SNAP_UNITS)
		end
	end

	WritePos(ed, target, pos)
	ed:SetStatus(string.format(
		"%s  %.0f  %.0f  %.0f%s",
		string.upper(drag.axis.id),
		pos.x,
		pos.y,
		pos.z,
		snapped and ("   SNAP "..ix.cinematic.scenegizmo.SNAP_UNITS.."u") or ""
	))
end

function ix.cinematic.scenegizmo.SetMode(ed, mode)
	ed.gizmoMode = mode
	ed.gizmoDrag = nil
	ed:SetStatus("Gizmo: "..string.upper(mode))
end

hook.Add("HUDPaint", "ixCineSceneGizmo", function()
	local ed = ix.cinematic.editor
	if (IsValid(ed) and ed:IsVisible()) then
		ix.cinematic.scenegizmo.Hud(ed)
	end
end)
