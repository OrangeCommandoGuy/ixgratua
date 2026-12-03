include("shared.lua")

local SCREEN = "ixGCCraftingStationTerminal"
local MAT_ORIGIN = Vector(0, 0, 38.09)
local MAT_MINS = Vector(8, -34, -2.74)
local MAT_MAXS = Vector(36, 34, -0.09)
local MAT_TRIM_MINS = Vector(8, -34, -0.03)
local MAT_TRIM_MAXS = Vector(36, 34, -0.03)
local DROP_MIN_X = 19.5
local PAD_MINS = Vector(-7.8, -7.5, -0.01)
local PAD_MAXS = Vector(7.8, 7.5, -0.01)
local TRAY_ORIGIN = Vector(8.5, -32.5, MAT_ORIGIN.z)
local TRAY_ANGLES = Angle(0, 90, 0)
local TRAY_SCALE, TRAY_WIDTH, TRAY_HEIGHT = 0.065, 1000, 160
local PAD_COLOR = Color(105, 59, 42)
local MAT_COLOR = Color(28, 16, 13)
local PAD_FILL = Color(49, 27, 20)
local PAD_ACTIVE = Color(108, 39, 26)
local PAD_METAL = Color(132, 78, 49)
local PAD_INSET_MINS = Vector(-7.8, -7.5, -0.08)
local PAD_INSET_MAXS = Vector(7.8, 7.5, -0.02)
local CONTACT_MINS = Vector(-1, -1.2, -0.02)
local CONTACT_MAXS = Vector(1, 1.2, 0.04)
local CONTACT_POSITIONS = {{-6.5, -6}, {-6.5, 6}, {6.5, -6}, {6.5, 6}}
local EMPTY = {}
local ZERO_ANGLE = Angle(0, 0, 0)
local MAIN_VIEW = VIEW_MAIN or 0
local DEPTH_FLAGS = bit.bor(STUDIO_SHADOWDEPTHTEXTURE or 0, STUDIO_SSAODEPTHTEXTURE or 0)
local POSE_SCALE = 0.75
local MODEL_SCALE, RAW_SCALE, SUPPLY_SCALE = 0.75, 0.5, 0.31
local PACKAGE = "models/Items/BoxSRounds.mdl"
local PACKAGE_POSE = {
	angles = ZERO_ANGLE,
	lift = 0.4,
	mins = Vector(-5, -4, 0),
	maxs = Vector(5, 4, 8)
}
local TRAY_ALLOY_POSE = {
	angles = ZERO_ANGLE,
	lift = 0.42,
	mins = Vector(-2.63, -2.65, 0),
	maxs = Vector(2.63, 2.65, 13.65)
}
local POSES = {
	rawMaterials = {
		angles = Angle(0, 180, 0),
		lift = 2.41,
		mins = Vector(-5.03, -11.46, 0),
		maxs = Vector(5.05, 11.54, 4.45)
	},
	materials = {
		angles = Angle(90, 0, 0),
		lift = 2.63,
		forward = -6.4,
		mins = Vector(-0.42, -2.65, 0),
		maxs = Vector(13.23, 2.65, 5.26)
	},
	hqMaterials = {
		angles = Angle(90, 0, 0),
		lift = 1.9,
		mins = Vector(-11, -2, 0),
		maxs = Vector(11, 2, 5)
	}
}
local PAD_CENTERS = {
	Vector(27.5, -25.5, MAT_ORIGIN.z),
	Vector(27.5, -8.5, MAT_ORIGIN.z),
	Vector(27.5, 8.5, MAT_ORIGIN.z),
	Vector(27.5, 25.5, MAT_ORIGIN.z)
}
local modelOffset = Vector()
local PAD_PITCH = (MAT_MAXS.y - MAT_MINS.y) / #PAD_CENTERS
local SUPPLY_FIRST = -#PAD_CENTERS
local PREVIEW_SLOT = 0
local PICK_DISTANCE = 256
local DROP_TIME = 0.32
local DROP_HEIGHT = 4.5
local PREVIEW_HEIGHT = 1.7
local LAYER_STAGGER = 1.8
local PROCESS_PART_LIFT = 0.9
local PROCESS_PULSE_RATE = 8
local FIELD = {
	size = 16,
	height = 0.06,
	spin = 5.4,
	phaseStep = 0.7,
	fallbackPad = 2,
	minPulse = 0.01,
	finishTime = 0.85,
	scan = {color = Color(255, 99, 65, 218), intensity = 1.18},
	finish = {color = Color(134, 245, 126, 230), intensity = 1.3}
}

local function ScalePoseBounds(pose, scale)
	local gain = scale / POSE_SCALE
	local mins, maxs = pose.mins, pose.maxs

	return Vector(mins.x * gain, mins.y * gain, (mins.z - pose.lift) * gain),
		Vector(maxs.x * gain, maxs.y * gain, (maxs.z - pose.lift) * gain)
end

local function WorktopScale(part)
	return part.kind == "rawMaterials" and RAW_SCALE or MODEL_SCALE
end

ENT.storedPanels = {
	[SCREEN] = {
		pos = Vector(-2, -26, 69),
		ang = Angle(0, 90, 90),
		res = 0.05,
		drawDistance = 512
	}
}

ENT.shots = {
	[1] = {
		pos = Vector(100, 0, 88),
		ang = Angle(23, 180, 0),
		fov = 54,
		associatedPanels = {SCREEN}
	}
}

function ENT:IsFabricatorScreenReady()
	return self.GetFabricatorRevision != nil and self:IsConstructed() and self:GetDemolitionProgress() == 0
end

function ENT:GetFabricatorScreen()
	return self:GetActivePanel(SCREEN)
end

function ENT:TrimFabricatorModels(keepPass)
	for slot, entry in pairs(self.fabricatorModels or EMPTY) do
		if (keepPass and entry.pass == self.fabricatorModelPass) then continue end
		self:RemoveFabricatorModel(slot, entry)
	end
end

function ENT:RemoveFabricatorModel(slot, entry)
	if (IsValid(entry.model)) then
		entry.model:Remove()
	end

	self.fabricatorModels[slot] = nil
end

function ENT:DrawFabricatorModel(slot, part, x, y, lift, scale, pick)
	self.fabricatorModels = self.fabricatorModels or {}
	local path = ix.crew.MATERIAL_MODELS[part.kind] or PACKAGE
	local entry = self.fabricatorModels[slot]
	if (entry and (entry.path != path or entry.scale != scale or !IsValid(entry.model))) then
		self:RemoveFabricatorModel(slot, entry)

		entry = nil
	end

	if (!entry) then
		local model = ClientsideModel(path)
		local pose = (scale == SUPPLY_SCALE and part.kind == "materials" and TRAY_ALLOY_POSE)
			or POSES[part.kind] or PACKAGE_POSE
		if (!IsValid(model) and path != PACKAGE) then
			model = ClientsideModel(PACKAGE)
			pose = PACKAGE_POSE
		end

		if (!IsValid(model)) then return end

		model:SetNoDraw(true)
		model:SetModelScale(scale, 0)
		local mins, maxs = ScalePoseBounds(pose, scale)
		entry = {
			model = model,
			path = path,
			pose = pose,
			scale = scale,
			mins = mins,
			maxs = maxs
		}
		self.fabricatorModels[slot] = entry
	end

	local pose = entry.pose
	local model = entry.model
	if (scale != SUPPLY_SCALE) then
		x = x + (pose.forward or 0)
		x = math.Clamp(x, MAT_MINS.x - entry.mins.x, MAT_MAXS.x - entry.maxs.x)
		y = math.Clamp(y, MAT_MINS.y - entry.mins.y, MAT_MAXS.y - entry.maxs.y)
	end

	modelOffset:SetUnpacked(x, y, MAT_ORIGIN.z + pose.lift * scale / POSE_SCALE + lift)
	local position = self:LocalToWorld(modelOffset)
	model:SetPos(position)
	model:SetAngles(self:LocalToWorldAngles(pose.angles))
	model:SetupBones()
	model:DrawModel()
	entry.pass = self.fabricatorModelPass

	if (pick) then
		entry.pickPosition = position
		entry.pickPart = pick.part
		entry.pickSlot = pick.slot
		entry.pickFrame = FrameNumber()
		entry.trayX, entry.trayY = pick.x, pick.y
	end

	return entry.maxs.z - entry.mins.z
end

function ENT:DrawFabricatorTray(panel, mainTarget)
	local origin, angles = self:LocalToWorld(TRAY_ORIGIN), self:LocalToWorldAngles(TRAY_ANGLES)
	cam.Start3D2D(origin, angles, TRAY_SCALE)
	local success, err = pcall(panel.PaintFabricatorTray, panel, TRAY_WIDTH, TRAY_HEIGHT)
	cam.End3D2D()
	if (!success) then error(err) end

	for index = 1, #PAD_CENTERS do
		local part, x, y, lift = panel:GetFabricatorSupplyModel(index)
		if (!part) then break end
		self:DrawFabricatorModel(
			SUPPLY_FIRST + index - 1,
			part,
			TRAY_ORIGIN.x + y * TRAY_SCALE,
			TRAY_ORIGIN.y + x * TRAY_SCALE,
			lift,
			SUPPLY_SCALE,
			mainTarget and {x = x, y = y}
		)
	end
end

function ENT:DrawFabricatorPad(pad, angles, tint, hot)
	local position = self:LocalToWorld(pad)
	render.SetColorMaterial()
	render.DrawBox(position, angles, PAD_INSET_MINS, PAD_INSET_MAXS, hot and PAD_ACTIVE or PAD_FILL)
	render.DrawWireframeBox(position, angles, PAD_MINS, PAD_MAXS, tint, true)

	for _, offset in ipairs(CONTACT_POSITIONS) do
		modelOffset:SetUnpacked(pad.x + offset[1], pad.y + offset[2], pad.z)
		render.DrawBox(self:LocalToWorld(modelOffset), angles, CONTACT_MINS, CONTACT_MAXS, hot and tint or PAD_METAL)
	end
end

function ENT:DrawFabricatorStack(slot, pad, stack, pulse, arrival, pickable)
	local height = 0
	local layers = ix.crew.FABRICATOR_VISIBLE_LAYERS
	for index, part in ipairs(stack) do
		local top = index == #stack
		local x = pad.x + (index % 2 == 0 and LAYER_STAGGER or 0)
		local lift = height + pulse + (top and arrival or 0)
		local id = (slot - 1) * layers + index
		local pick = pickable and {slot = slot, part = top and part or nil}
		local depth = self:DrawFabricatorModel(id, part, x, pad.y, lift, WorktopScale(part), pick)
		height = height + (depth or 0)
	end

	return height
end

function ENT:DrawFabricatorField(pad, normal, phase, elapsed, slot)
	local shader = ix.shader
	if (!shader or !shader.DrawField) then return end
	local preset, settings
	if (phase == "run" or phase == "commit") then
		preset, settings = "scan", FIELD.scan
		settings.rotate = elapsed * FIELD.spin - slot * FIELD.phaseStep
	elseif (phase == "done" and elapsed >= 0 and elapsed < FIELD.finishTime) then
		preset, settings = "shockwave", FIELD.finish
		settings.pulse = math.max(FIELD.minPulse, elapsed / FIELD.finishTime)
	else
		return
	end

	modelOffset:SetUnpacked(pad.x, pad.y, pad.z + FIELD.height)
	local success, err = pcall(shader.DrawField, self:LocalToWorld(modelOffset), normal, FIELD.size, preset, settings)
	if (!success) then
		ErrorNoHalt("[gratua] fabricator field: "..tostring(err).."\n")
	end
end

function ENT:DrawFabricatorMat(panel, mainTarget)
	local origin = self:LocalToWorld(MAT_ORIGIN)
	local angles = self:GetAngles()
	local normal = angles:Up()
	local colors = ix.gratua.colors
	local parts, phase, startedAt, changedSlot = panel:GetFabricatorMatState()
	local hovered, preview, previewSlot, dragPoint = panel:GetFabricatorMatPointer()
	local previewHeight = PREVIEW_HEIGHT
	local elapsed = CurTime() - (startedAt or 0)
	local processing = phase == "run" or phase == "commit"
	local arrival = DROP_HEIGHT * (1 - math.Clamp(elapsed / DROP_TIME, 0, 1)) ^ 3
	local trim = preview and colors.red or phase == "done" and colors.green or colors.redLine
	self.fabricatorModelPass = (self.fabricatorModelPass or 0) + 1

	render.SetColorMaterial()
	render.DrawBox(origin, angles, MAT_MINS, MAT_MAXS, MAT_COLOR)
	render.DrawWireframeBox(origin, angles, MAT_TRIM_MINS, MAT_TRIM_MAXS, trim, true)
	for slot, pad in ipairs(PAD_CENTERS) do
		local stack = parts[slot] or EMPTY
		local hot = slot == hovered or slot == previewSlot
		local tint = hot and colors.red or #stack > 0 and trim or PAD_COLOR
		self:DrawFabricatorPad(pad, angles, tint, hot)
		if (mainTarget and (#stack > 0 or slot == FIELD.fallbackPad and processing)) then
			self:DrawFabricatorField(pad, normal, phase, elapsed, slot)
		end

		local bouncing = (phase == "done" or slot == changedSlot) and arrival or 0
		local pulse = processing and PROCESS_PART_LIFT * math.abs(math.sin(elapsed * PROCESS_PULSE_RATE + slot)) or 0
		local height = self:DrawFabricatorStack(slot, pad, stack, pulse, bouncing, mainTarget)
		if (slot == previewSlot) then
			previewHeight = previewHeight + height
		end
	end

	if (mainTarget and preview and dragPoint) then
		self:DrawFabricatorModel(PREVIEW_SLOT, preview, dragPoint.x, dragPoint.y, previewHeight, WorktopScale(preview))
	end

	self:DrawFabricatorTray(panel, mainTarget)
	self:TrimFabricatorModels(true)

	if (mainTarget) then
		self.fabricatorMatOrigin = origin
		self.fabricatorMatAngles = angles
		self.fabricatorMatFrame = FrameNumber()
	end
end

function ENT:HasFabricatorMatPaint(frame)
	return self.fabricatorMatFrame == (frame or FrameNumber())
end

function ENT:ProjectFabricatorMat(origin, ray, frame)
	if (!self:HasFabricatorMatPaint(frame)) then return end

	local angles = self.fabricatorMatAngles
	local normal = angles:Up()
	local mat = self.fabricatorMatOrigin
	local relative = WorldToLocal(origin, ZERO_ANGLE, mat, angles)
	if (relative.z <= 0 or ray:Dot(normal) >= 0) then return end

	local hit = util.IntersectRayWithPlane(origin, ray, mat, normal)
	if (!hit) then return end

	local point = WorldToLocal(hit, ZERO_ANGLE, mat, angles)
	local inside = point.x >= DROP_MIN_X and point.x <= MAT_MAXS.x and math.abs(point.y) <= MAT_MAXS.y
	local trayX = (point.y - TRAY_ORIGIN.y) / TRAY_SCALE
	local trayY = (point.x - TRAY_ORIGIN.x) / TRAY_SCALE
	local overTray = trayX >= 0 and trayX < TRAY_WIDTH and trayY >= 0 and trayY < TRAY_HEIGHT
	local nearest = (inside or overTray) and hit or nil
	local distance = nearest and origin:DistToSqr(nearest) or math.huge
	local picked, pickedSlot, supplyX, supplyY, pickID
	local delta = ray * PICK_DISTANCE

	for id, entry in pairs(self.fabricatorModels or EMPTY) do
		if (id == PREVIEW_SLOT or entry.pickFrame != self.fabricatorMatFrame or !IsValid(entry.model)) then continue end

		local part = entry.pickPart
		local propHit = util.IntersectRayWithOBB(origin, delta, entry.pickPosition, angles, entry.mins, entry.maxs)
		if (!propHit) then continue end

		local propDistance = origin:DistToSqr(propHit)
		if (propDistance < distance or (propDistance == distance and id > (pickID or -math.huge))) then
			picked, pickedSlot = part, entry.pickSlot
			supplyX, supplyY = entry.trayX, entry.trayY
			nearest, distance = propHit, propDistance
			pickID = id
		end
	end

	if (!nearest) then return nil, point end
	local result = {point = nearest, part = picked, slot = pickedSlot}
	if (supplyX) then
		result.trayX, result.trayY = supplyX, supplyY
	elseif (inside) then
		result.dropPoint = hit
		result.dropSlot = pickedSlot or math.Clamp(math.floor((point.y - MAT_MINS.y) / PAD_PITCH) + 1, 1, #PAD_CENTERS)
	elseif (pickedSlot) then
		result.dropSlot = pickedSlot
	elseif (overTray) then
		result.dropPoint = hit
		result.trayX, result.trayY = trayX, trayY
	end

	return result, point
end

function ENT:VerifyPanels()
	if (!self:IsFabricatorScreenReady()) then
		self:TrimFabricatorModels()
		if (self:GetFabricatorScreen()) then
			self:RemoveActivePanel(SCREEN, true)
		end

		return
	end

	scripted_ents.GetStored("ix_gc_3d2d_base").t.VerifyPanels(self)
end

function ENT:OnShotUpdate(name, old, new)
	if (new == self.startingShot and !self:IsFabricatorScreenReady()) then return end

	scripted_ents.GetStored("ix_gc_3d2d_base").t.OnShotUpdate(self, name, old, new)
end

function ENT:DrawPanels()
	if (!self:IsFabricatorScreenReady()) then return end

	scripted_ents.GetStored("ix_crew_structure").t.DrawPanels(self)
end

local function IsPlayerProjection(view)
	if (!view or view.viewid != MAIN_VIEW or view.ortho or view.offcenter) then return false end

	local playerView = render.GetViewSetup()
	if (!playerView or view.origin != playerView.origin or view.angles != playerView.angles) then return false end

	if (view.fov != playerView.fov or view.aspect != playerView.aspect
		or view.znear != playerView.znear or view.zfar != playerView.zfar) then
		return false
	end

	return view.subrect == playerView.subrect and view.x == playerView.x and view.y == playerView.y
		and view.width == playerView.width and view.height == playerView.height
end

function ENT:Draw(flags)
	local depthPass = flags and bit.band(flags, DEPTH_FLAGS) != 0
	local view = !depthPass and !render.GetRenderTarget() and render.GetViewSetup(true)
	local primary = IsPlayerProjection(view)
	if (primary) then
		self.fabricatorMatFrame = nil
	end

	if (self:DrawBuilderState(flags)) then return end

	self:DrawModel(flags)
	if (depthPass) then return end

	local panel = self:GetFabricatorScreen()
	local recordInput = primary and IsValid(panel) and panel.RecordScreenPaint != nil
	if (recordInput) then
		panel:SampleScreenPointer(view)
	end

	self:DrawPanels()

	if (!self:IsFabricatorScreenReady() or !IsValid(panel) or !panel.PaintFabricatorTray or self:IsDormant()) then
		return
	end

	local construction, demolition = self:GetBuilderVisualProgress()
	if (construction < 1 or demolition > 0) then return end

	local success, err = pcall(self.DrawFabricatorMat, self, panel, primary)
	if (!success) then
		ErrorNoHalt("[gratua] fabricator worktop: "..tostring(err).."\n")
	end

	if (recordInput and IsValid(panel)) then
		panel:RecordScreenPaint()
	end
end

function ENT:OnRemove(fullUpdate)
	self:TrimFabricatorModels()
	scripted_ents.GetStored("ix_gc_3d2d_base").t.OnRemove(self, fullUpdate)
end
