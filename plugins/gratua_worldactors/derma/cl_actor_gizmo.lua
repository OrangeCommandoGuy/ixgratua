ix.actor = ix.actor or {}

ix.actor.GIZMO_MODES = {"move", "rotate", "bone", "bonemove"}
ix.actor.BONE_GIZMO = {bone = true, bonemove = true}
ix.actor.ITEM_GIZMO_MODES = {"itemmove", "itemrotate"}
ix.actor.ITEM_GIZMOS = {}

for _, mode in ipairs(ix.actor.ITEM_GIZMO_MODES) do
	ix.actor.ITEM_GIZMOS[mode] = true
end

local RECONCILE_TIME = 0.6
local CONTEXT_RANGE = 3072
local COMMIT_DELAY = 0.15
local ITEM_GIZMO = ix.actor.ITEM_GIZMOS

local drag = nil
local preview = nil
local bPressed = false
local wheel = 0
local context = {}
local strip = {}

local function ContextOpen()
	return IsValid(g_ContextMenu) and g_ContextMenu:IsVisible()
end

local function Snapping()
	return input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT)
end

local function Sensitivity()
	return input.IsKeyDown(KEY_LALT) and 0.2 or 1
end

function ix.actor.BoneEntries(entity)
	local out = {}

	for index = 0, (entity:GetBoneCount() or 0) - 1 do
		local name = entity:GetBoneName(index)

		if (name and name != "" and name != "__INVALIDBONE__") then
			out[#out + 1] = {
				name = name,
				index = index,
				parent = entity:GetBoneParent(index) >= 0
					and entity:GetBoneName(entity:GetBoneParent(index)) or nil
			}
		end
	end

	return out
end

local function BonePoints(entity)
	local bones = ix.cinematic and ix.cinematic.bones
	if (!bones) then return {} end

	local eye = EyePos()
	local out = {}

	for _, entry in ipairs(bones.Pickable(ix.actor.BoneEntries(entity))) do
		local pos = entity:GetBonePosition(entry.index)

		if (pos) then
			local screen = pos:ToScreen()

			if (screen.visible) then
				out[#out + 1] = {
					x = screen.x,
					y = screen.y,
					visible = true,
					dist = eye:Distance(pos),
					name = entry.name,
					pos = pos
				}
			end
		end
	end

	return out
end

local function BoneOrigin(entity, name)
	local index = entity:LookupBone(name or "")

	if (!index) then return nil end

	return entity:GetBonePosition(index)
end

local function BoneBasis(entity, name)
	local index = entity:LookupBone(name or "")
	if (!index) then return nil end

	local parent = entity:GetBoneParent(index)

	if (parent and parent >= 0) then
		entity:SetupBones()

		local matrix = entity:GetBoneMatrix(parent)

		if (matrix) then
			return {origin = matrix:GetTranslation(), angles = matrix:GetAngles()}
		end
	end

	return {origin = entity:GetPos(), angles = entity:GetAngles()}
end

function ix.actor.BoneValues(entity, name)
	local index = entity:LookupBone(name or "")

	if (!index) then return Angle(0, 0, 0), Vector(0, 0, 0) end

	return entity:GetManipulateBoneAngles(index), entity:GetManipulateBonePosition(index)
end

function ix.actor.CommitBone(index, name, angles, pos)
	netstream.Start("ixActorSetBone", index, name, angles, pos)
end

function ix.actor.QueueBone(index, name, angles, pos)
	timer.Create("ixActorBone."..name, COMMIT_DELAY, 1, function()
		ix.actor.CommitBone(index, name, angles, pos)
	end)
end

local function ClearPreview()
	if (!preview) then return end

	local entity = preview.entity

	if (IsValid(entity)) then
		entity:SetRenderOrigin(nil)
		entity:SetRenderAngles(nil)
	end

	preview = nil
end

local function SetPreview(entity, pos, angles)
	if (!preview or preview.entity != entity) then
		ClearPreview()

		preview = {entity = entity}
	end

	preview.expires = nil

	if (pos) then
		preview.pos = pos
		entity:SetRenderOrigin(pos)
	end

	if (angles) then
		preview.angles = angles
		entity:SetRenderAngles(angles)
	end
end

local function Origin(entity)
	if (preview and preview.entity == entity and preview.pos) then return preview.pos end

	return entity:GetPos()
end

local function Facing(entity)
	if (preview and preview.entity == entity and preview.angles) then return preview.angles end

	return entity:GetAngles()
end

local function EditorSession()
	local editor = ix.actor.editor

	if (!IsValid(editor) or !editor.cfg or !editor.gizmoMode) then return nil end

	local entity = Entity(editor.index or 0)
	if (!ix.actor.IsActor(entity)) then return nil end

	return {
		panel = editor,
		index = editor.index,
		entity = entity,
		mode = editor.gizmoMode,
		bone = editor.gizmoBone,
		item = editor.gizmoItem
	}
end

local function ContextActors()
	local origin = EyePos()
	local out = {}

	for _, entity in ipairs(ix.actor.GetAll()) do
		if (IsValid(entity) and origin:DistToSqr(entity:GetPos()) <= CONTEXT_RANGE * CONTEXT_RANGE) then
			out[#out + 1] = entity
		end
	end

	return out
end

local function TraceActor(mx, my)
	local origin = EyePos()
	local trace = util.TraceLine({
		start = origin,
		endpos = origin + gui.ScreenToVector(mx, my) * CONTEXT_RANGE,
		filter = LocalPlayer()
	})

	return ix.actor.IsActor(trace.Entity) and trace.Entity or nil
end

local function ContextSession(mx, my)
	if (!ContextOpen() or !ix.actor.CanManage(LocalPlayer())) then
		context.target = nil

		return nil
	end

	local hovered = TraceActor(mx, my)

	if (IsValid(hovered) and hovered != context.target) then
		context.target = hovered
		context.bone = nil
	end

	local entity = context.target

	if (!ix.actor.IsActor(entity)) then
		context.target = nil

		return nil
	end

	return {
		index = entity:EntIndex(),
		entity = entity,
		mode = context.mode,
		bone = context.bone,
		bContext = true
	}
end

local function SetBone(session, name)
	if (session.bContext) then
		context.bone = name

		return
	end

	session.panel.gizmoBone = name
	session.panel:Rebuild()
end

local function SetMode(session, mode)
	if (!ix.actor.BONE_GIZMO[mode]) then
		context.bone = nil

		if (IsValid(session.panel)) then
			session.panel.gizmoBone = nil
		end
	end

	if (session.bContext) then
		context.mode = mode

		return
	end

	session.panel.gizmoMode = mode
	session.panel:Rebuild()
end

local function OverPanel(session, mx, my)
	for _, button in ipairs(strip.buttons or {}) do
		if (mx >= button.x and my >= button.y
			and mx <= button.x + button.w and my <= button.y + button.h) then return true end
	end

	local panel = session.panel
	if (!IsValid(panel)) then return false end

	local ex, ey = panel:LocalToScreen(0, 0)

	return mx >= ex and my >= ey and mx <= ex + panel:GetWide() and my <= ey + panel:GetTall()
end

local function ItemHandoff(session)
	local panel, item, entity = session.panel, session.item, session.entity
	if (!IsValid(panel) or panel != ix.actor.editor or panel.index != session.index) then return end
	if (!item or panel.gizmoItem != item or panel.gizmoMode != session.mode) then return end
	if (!IsValid(entity) or entity:GetNoDraw() or panel.itemPreviewEntity != entity) then return end

	local handoff = entity.ixItemPreview
	if (!handoff or handoff.owner != panel) then return end

	for _, entry in ipairs(handoff.items) do
		if (entry == item) then return handoff end
	end
end

local function ItemDragValid(current)
	local item = current.session.item
	local draft = current.itemDraft

	return ItemHandoff(current.session) == current.handoff and item.bone == draft.bone and item.model == draft.model
end

local function EndDrag()
	local current = drag
	drag = nil

	if (!current) then return end

	local session = current.session
	local panel = session.panel

	if (IsValid(panel)) then
		panel:MouseCapture(false)
	end

	if (ITEM_GIZMO[current.kind]) then
		local handoff, draft = current.handoff, current.itemDraft
		if (handoff.draft != draft) then return end

		handoff.draft = nil

		if (!ItemDragValid(current)) then return end

		local item = session.item
		item.pos = draft.pos or item.pos
		item.ang = draft.ang or item.ang
		panel:MarkDirty()
		panel:RefreshItemTransform(item)

		return
	end

	if (!current.moved) then return end

	local entity = session.entity
	if (!IsValid(entity)) then return end

	if (current.kind == "move") then
		netstream.Start("ixActorSetPos", session.index, current.pos)

		if (preview) then
			preview.expires = CurTime() + RECONCILE_TIME
		end
	elseif (current.kind == "rotate") then
		netstream.Start("ixActorSetAngles", session.index, current.angles)

		if (preview) then
			preview.expires = CurTime() + RECONCILE_TIME
		end
	elseif (current.bone) then
		local angles, pos = ix.actor.BoneValues(entity, current.bone)

		ix.actor.CommitBone(session.index, current.bone, angles, pos)
	end
end

local function BeginDrag(session, kind, mx, my)
	drag = {
		kind = kind,
		session = session,
		bone = session.bone,
		frame = FrameNumber(),
		mx = mx,
		my = my,
		moved = false
	}

	if (IsValid(session.panel)) then
		session.panel:MouseCapture(true)
	end

	return drag
end

local function Moved(mx, my)
	if (drag.moved) then return true end

	local threshold = ix.gratua.Scale(ix.actor.GIZMO_GRAB_PIXELS)

	if ((mx - drag.mx) ^ 2 + (my - drag.my) ^ 2 < threshold * threshold) then return false end

	drag.moved = true

	return true
end

local function Readout(text, x, y)
	local GC = ix.gratua

	GC.DrawText(text, GC.GetFont("val", 14), x, y - GC.Scale(26),
		GC.Accent(ix.actor.ACCENT).main, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

local function DrawMove(session, gizmo, eye, mx, my, bFree, origin, kind, apply)
	if (drag and drag.dir) then
		local param, bValid = gizmo.AxisParam(drag.origin, drag.dir, eye, gui.ScreenToVector(mx, my))

		if (bValid) then
			drag.param = param
		end

		if (Moved(mx, my)) then
			local delta = (drag.param - drag.start) * Sensitivity()
			local bSnapping = Snapping()
			if (bSnapping and kind == "itemmove") then
				delta = ix.actor.SnapTo(delta, ix.actor.GIZMO_SNAP_UNITS)
			end

			local target = drag.origin + drag.dir * delta

			if (bSnapping and kind != "itemmove") then
				target[drag.axis] = ix.actor.SnapTo(target[drag.axis], ix.actor.GIZMO_SNAP_UNITS)
			end

			drag.pos = target
			drag.shown = apply(target - drag.origin, target)
		end

		local shown = (kind == "itemmove" and (drag.shown or origin)) or drag.pos or drag.origin
		local screen = shown:ToScreen()

		gizmo.DrawAxes(shown, eye, drag.axis)

		if (screen.visible) then
			local offset = (drag.pos or drag.origin) - drag.origin

			Readout(string.format("%.1f  %.1f  %.1f", offset.x, offset.y, offset.z),
				screen.x, screen.y)
		end

		return
	end

	local hovered = gizmo.HitAxis(origin, mx, my, eye)

	gizmo.DrawAxes(origin, eye, hovered and hovered.id)

	if (!bPressed or !bFree or !hovered) then return end

	local param, bValid = gizmo.AxisParam(origin, hovered.dir, eye, gui.ScreenToVector(mx, my))
	if (!bValid) then return end

	local entry = BeginDrag(session, kind, mx, my)

	entry.axis = hovered.id
	entry.dir = hovered.dir
	entry.origin = origin
	entry.start = param
	entry.param = param

	return entry
end

local function RingRadius(origin, eye)
	return math.max(18, eye:Distance(origin) * 0.18)
end

local function DrawRings(session, gizmo, eye, mx, my, bFree, centre, current, kind, apply)
	local radius = RingRadius(centre, eye)

	if (drag and drag.ring) then
		local rayDir = gui.ScreenToVector(mx, my)
		local angles = drag.angles

		if (math.abs(drag.ring.normal:Dot(rayDir)) >= ix.actor.GIZMO_MIN_FACING) then
			local now = gizmo.RingAngle(drag.ring, drag.itemCentre or centre, eye, rayDir)

			if (now and Moved(mx, my)) then
				now = math.deg(now)

				drag.total = drag.total + ix.actor.AngleDelta(now, drag.last) * Sensitivity()
				drag.last = now

				angles = Angle(drag.base.p, drag.base.y, drag.base.r)

				local value = angles[drag.ring.comp] + drag.total

				if (Snapping()) then
					value = ix.actor.SnapTo(value, ix.actor.GIZMO_SNAP_ANGLE)
				end

				angles[drag.ring.comp] = math.NormalizeAngle(value)
				drag.angles = angles

				apply(angles)
			end
		end

		gizmo.DrawRings(centre, radius, angles, drag.ring.comp)

		local screen = centre:ToScreen()

		if (screen.visible) then
			Readout(string.format("%s  %.1f", drag.ring.label, angles[drag.ring.comp]),
				screen.x, screen.y)
		end

		return
	end

	local hovered = gizmo.HitRing(centre, radius, current, mx, my)

	gizmo.DrawRings(centre, radius, current, hovered and hovered.comp)

	if (!bPressed or !bFree or !hovered) then return end

	local start = gizmo.RingAngle(hovered, centre, eye, gui.ScreenToVector(mx, my))
	if (!start) then return end

	local entry = BeginDrag(session, kind, mx, my)

	entry.ring = hovered
	entry.last = math.deg(start)
	entry.total = 0
	entry.base = Angle(current.p, current.y, current.r)
	entry.angles = Angle(current.p, current.y, current.r)

	return entry
end

local function DrawBonePicker(session, mx, my, bFree)
	local bones = ix.cinematic and ix.cinematic.bones
	if (!bones) then return true end

	local GC = ix.gratua
	local tone = GC.Accent(ix.actor.ACCENT)
	local selected = session.bone
	local points = BonePoints(session.entity)
	local nearest = bones.PickNearest(points, mx, my, 12)

	for _, point in ipairs(points) do
		local bSelected = point.name == selected
		local size = GC.Scale(bSelected and 4 or 2.5)

		surface.SetDrawColor(bSelected and tone.main
			or (nearest and nearest.name == point.name and GC.colors.tx or GC.colors.txFaint))
		surface.DrawRect(point.x - size, point.y - size, size * 2, size * 2)
	end

	if (!nearest) then return false end

	GC.DrawText(bones.ShortName(nearest.name), GC.GetFont("sub", 12),
		nearest.x, nearest.y - GC.Scale(14), GC.colors.tx,
		TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	if (bPressed and bFree) then
		SetBone(session, nearest.name)

		return true
	end

	return false
end

local function DrawBoneRotate(session, gizmo, eye, mx, my, bFree)
	if (!drag and DrawBonePicker(session, mx, my, bFree)) then return end

	local selected = session.bone
	if (!selected) then return end

	local entity = session.entity
	local centre = BoneOrigin(entity, selected)
	if (!centre) then return end

	local index = entity:LookupBone(selected)
	if (!index) then return end

	DrawRings(session, gizmo, eye, mx, my, bFree, centre,
		ix.actor.BoneValues(entity, selected), "bone", function(angles)
			entity:ManipulateBoneAngles(index, angles)
		end)
end

local function DrawBoneMove(session, gizmo, eye, mx, my, bFree)
	if (!drag and DrawBonePicker(session, mx, my, bFree)) then return end

	local selected = session.bone
	if (!selected) then return end

	local entity = session.entity
	local centre = BoneOrigin(entity, selected)
	if (!centre) then return end

	local index = entity:LookupBone(selected)
	if (!index) then return end

	DrawMove(session, gizmo, eye, mx, my, bFree, centre, "bone", function(offset)
		if (!drag.basis) then
			drag.basis = BoneBasis(entity, selected)
			drag.base = select(2, ix.actor.BoneValues(entity, selected))
		end

		local moved = WorldToLocal(drag.basis.origin + offset, angle_zero,
			drag.basis.origin, drag.basis.angles) + drag.base

		entity:ManipulateBonePosition(index, Vector(
			math.Clamp(moved.x, -256, 256),
			math.Clamp(moved.y, -256, 256),
			math.Clamp(moved.z, -256, 256)))
	end)
end

local function MoveItem(offset)
	local localOffset = WorldToLocal(offset, angle_zero, vector_origin, drag.itemBasis)
	local pos = drag.itemPos + localOffset
	local limit = ix.actor.ITEM_OFFSET_MAX
	local draft = drag.itemDraft

	draft.pos[1] = math.Clamp(pos.x, -limit, limit)
	draft.pos[2] = math.Clamp(pos.y, -limit, limit)
	draft.pos[3] = math.Clamp(pos.z, -limit, limit)
	drag.handoff.draft = draft

	return drag.session.entity:GetActorItemTransform(draft.item, draft)
end

local function RotateItem(delta)
	local ring = drag.ring
	local base = drag.itemAngles
	local worldAngles = Angle(base.p, base.y, base.r)
	worldAngles:RotateAroundAxis(ring.normal, delta[ring.comp] * drag.ringSign)

	local _, angles = WorldToLocal(vector_origin, worldAngles, vector_origin, drag.itemBasis)
	local draft = drag.itemDraft

	draft.ang[1] = math.NormalizeAngle(angles.p)
	draft.ang[2] = math.NormalizeAngle(angles.y)
	draft.ang[3] = math.NormalizeAngle(angles.r)
	drag.handoff.draft = draft
end

local function DrawItem(session, gizmo, eye, mx, my, bFree)
	local handoff = ItemHandoff(session)
	if (!handoff or (drag and !ItemDragValid(drag))) then return end

	local item = session.item
	if (!drag and !ix.actor.SanitiseModel(item.model)) then return end

	local centre, angles, basis = session.entity:GetActorItemTransform(item)
	if (!centre) then return end

	local entry
	if (session.mode == "itemmove") then
		entry = DrawMove(session, gizmo, eye, mx, my, bFree, centre, session.mode, MoveItem)
	else
		entry = DrawRings(session, gizmo, eye, mx, my, bFree, centre, angle_zero, session.mode, RotateItem)
	end

	if (!entry) then return end

	entry.handoff = handoff
	entry.itemDraft = {item = item, model = item.model, bone = item.bone}
	entry.itemCentre = centre
	entry.itemBasis = basis

	if (entry.ring) then
		local ring = entry.ring
		entry.ringSign = ring.u:Cross(ring.v):Dot(ring.normal) < 0 and -1 or 1
		entry.itemAngles = angles
		entry.itemDraft.ang = {}
	else
		entry.itemPos = Vector(unpack(item.pos))
		entry.itemDraft.pos = {}
	end
end

local function DrawStrip(session, mx, my)
	local GC = ix.gratua
	local tone = GC.Accent(ix.actor.ACCENT)
	local font = GC.GetFont("label", 13)
	local pending = {}

	for _, mode in ipairs(ix.actor.GIZMO_MODES) do
		pending[#pending + 1] = {
			text = L("actorGizmo"..mode):utf8upper(),
			bOn = session.mode == mode,
			fn = function() SetMode(session, session.mode != mode and mode or nil) end
		}
	end

	if (session.bone) then
		pending[#pending + 1] = {
			text = L("actorBoneClear"):utf8upper(),
			fn = function()
				ix.actor.CommitBone(session.index, session.bone, nil, nil)
				SetBone(session, nil)
			end
		}
	end

	pending[#pending + 1] = {
		text = L("actorContextEdit"):utf8upper(),
		fn = function()
			netstream.Start("ixActorEditRequest", session.index)
		end
	}

	surface.SetFont(font)

	local padding = GC.Scale(14)
	local gap = GC.Scale(6)
	local tall = GC.Scale(30)
	local total = 0

	for _, button in ipairs(pending) do
		button.w = surface.GetTextSize(button.text) + padding * 2
		button.h = tall
		total = total + button.w + gap
	end

	local x = (ScrW() - (total - gap)) * 0.5
	local y = ScrH() - GC.Scale(96)
	local label = session.entity:GetNetVar("ixActorLabel", "")

	GC.DrawText((label != "" and label or L("actorMarker")):utf8upper(), GC.GetFont("disp", 18),
		ScrW() * 0.5, y - GC.Scale(18), tone.main, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	for _, button in ipairs(pending) do
		local bHover = mx >= x and my >= y and mx <= x + button.w and my <= y + button.h

		button.x, button.y = x, y

		surface.SetDrawColor(button.bOn and tone.main
			or GC.WithAlpha(GC.colors.ink, bHover and 235 or 200))
		surface.DrawRect(x, y, button.w, button.h)
		surface.SetDrawColor(GC.WithAlpha(tone.main, button.bOn and 255 or (bHover and 190 or 90)))
		surface.DrawOutlinedRect(x, y, button.w, button.h, math.max(1, GC.Scale(1)))

		GC.DrawText(button.text, font, x + button.w * 0.5, y + button.h * 0.5,
			button.bOn and GC.colors.ink or GC.colors.tx, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

		x = x + button.w + gap
	end

	GC.DrawText(L("actorContextNote"), GC.GetFont("cond", 12),
		ScrW() * 0.5, y + tall + GC.Scale(12), GC.colors.txFaint,
		TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	strip.buttons = pending
end

local function DrawContextMarkers(session)
	local GC = ix.gratua
	local tone = GC.Accent(ix.actor.ACCENT)

	for _, entity in ipairs(ContextActors()) do
		if (entity == session.entity) then continue end

		local screen = (entity:GetPos() + entity:OBBMaxs().z * entity:GetUp()):ToScreen()
		if (!screen.visible) then continue end

		local size = GC.Scale(3)

		surface.SetDrawColor(GC.WithAlpha(tone.main, 120))
		surface.DrawRect(screen.x - size, screen.y - size, size * 2, size * 2)
	end
end

local function StripPressed(mx, my)
	for _, button in ipairs(strip.buttons or {}) do
		if (mx >= button.x and my >= button.y
			and mx <= button.x + button.w and my <= button.y + button.h) then
			button.fn()

			return true
		end
	end

	return false
end

local function CycleMode(session)
	local modes = ix.actor.GIZMO_MODES
	local at = 0

	for index, mode in ipairs(modes) do
		if (mode == session.mode) then
			at = index

			break
		end
	end

	at = at + wheel

	SetMode(session, (at >= 1 and at <= #modes) and modes[at] or nil)
end

hook.Add("VGUIMousePressed", "ixActorGizmo", function(_, code)
	if (code == MOUSE_WHEEL_UP) then
		wheel = 1
	elseif (code == MOUSE_WHEEL_DOWN) then
		wheel = -1
	elseif (code == MOUSE_LEFT) then
		bPressed = true
	end
end)

hook.Add("HUDPaint", "ixActorGizmo", function()
	local gizmo = ix.cinematic and ix.cinematic.gizmo
	if (!gizmo) then return end

	local mx, my = gui.MousePos()
	local editor = EditorSession()
	local bItem = editor and ITEM_GIZMO[editor.mode]
	local session = drag and drag.session or bItem and editor or ContextSession(mx, my) or editor

	if (!session or !IsValid(session.entity)) then
		bPressed, wheel = false, 0
		strip.buttons = nil
		EndDrag()

		return
	end

	if (session.bContext) then
		DrawContextMarkers(session)
		DrawStrip(session, mx, my)

		if (wheel != 0) then
			CycleMode(session)
		end
	else
		strip.buttons = nil
	end

	local bFree = !OverPanel(session, mx, my)

	if (bPressed and !bFree and session.bContext and StripPressed(mx, my)) then
		bPressed, wheel = false, 0

		return
	end

	if (session.mode) then
		local eye = EyePos()
		local entity = session.entity

		if (session.mode == "move") then
			DrawMove(session, gizmo, eye, mx, my, bFree, Origin(entity), "move",
				function(_, target) SetPreview(entity, target, nil) end)
		elseif (session.mode == "rotate") then
			DrawRings(session, gizmo, eye, mx, my, bFree, Origin(entity), Facing(entity),
				"rotate", function(angles) SetPreview(entity, nil, angles) end)
		elseif (session.mode == "bone") then
			DrawBoneRotate(session, gizmo, eye, mx, my, bFree)
		elseif (session.mode == "bonemove") then
			DrawBoneMove(session, gizmo, eye, mx, my, bFree)
		elseif (ITEM_GIZMO[session.mode]) then
			DrawItem(session, gizmo, eye, mx, my, bFree)
		end
	end

	bPressed, wheel = false, 0
end)

hook.Add("Think", "ixActorGizmo", function()
	if (drag and ((ITEM_GIZMO[drag.kind] and !ItemDragValid(drag))
		or (FrameNumber() > drag.frame and !input.IsMouseDown(MOUSE_LEFT)))) then
		EndDrag()
	end

	if (!preview or !preview.expires) then return end

	if (!IsValid(preview.entity) or CurTime() > preview.expires) then
		ClearPreview()
	end
end)

hook.Add("OnContextMenuClose", "ixActorGizmo", function()
	EndDrag()

	context.target = nil
	strip.buttons = nil
end)
