local PLUGIN = PLUGIN
local RENDERER = ix.meta.surfaceDamageRenderer or {}
RENDERER.__index = RENDERER

local SLOT_COUNT = 32
local TILE_PIXELS = 256
local FIELD_BYTES_PER_TEXEL = 8
local UPDATES_PER_FRAME = 16
local TRANSPORT_SEED_MODULUS = 4093
local GRID_WIDTH = 8
local GRID_HEIGHT = 4
local ATLAS_WIDTH = TILE_PIXELS * GRID_WIDTH
local ATLAS_HEIGHT = TILE_PIXELS * GRID_HEIGHT
local TEXTURE_FLAGS = bit.bor(2, 4, 8, 256, 512)

if (!RENDERER.New) then
	local renderer

	function RENDERER:New()
		if (!renderer) then
			renderer = setmetatable(rawget(ix.surfaceDamage, "rendererState") or {
				slots = {},
				updates = 0,
				failures = 0
			}, self)
			renderer.fieldVertex = Vector()
			renderer.surfaceVertex = Vector()
		end

		ix.surfaceDamage.rendererState = nil

		return {
			Update = function(...) return renderer:Update(...) end,
			Draw = function(...) return renderer:Draw(...) end,
			NeedsDepthPass = function(...) return renderer:NeedsDepthPass(...) end,
			Reset = function(...) return renderer:Reset(...) end,
			GetStats = function(...) return renderer:GetStats(...) end
		}
	end
end

function RENDERER:ReportFailure(err, prefix)
	local ok, message = pcall(tostring, err)
	self.failures = self.failures + 1
	self.lastError = (prefix or "")..(ok and message or "unprintable render error")

	if (self.reportedError != self.lastError) then
		self.reportedError = self.lastError
		pcall(ErrorNoHalt, "[SurfaceDamage] "..self.lastError.."\n")
	end
end

function RENDERER:CleanupCall(name, callback, ...)
	local ok, err = pcall(callback, ...)
	if (ok) then return true end

	self.quarantine = self.quarantine or name
	self:ReportFailure(err, "cleanup "..name.." failed; renderer quarantined: ")

	return false
end

function RENDERER:CloseScope(name, open, callback, ...)
	if (!open) then return true end
	if (open == true) then return self:CleanupCall(name, callback, ...) end

	self.quarantine = self.quarantine or name
	self:ReportFailure(name.." acquisition indeterminate; renderer quarantined")

	return false
end

function RENDERER:CloseOverrides()
	local success = self:CloseScope("blend override", self.blendOwned, render.OverrideBlend, false)
	self.blendOwned = false

	success = self:CloseScope("alpha override", self.alphaOwned, render.OverrideAlphaWriteEnable, false, false) and success
	self.alphaOwned = false

	success = self:CloseScope("depth override", self.depthOwned, render.OverrideDepthEnable, false, false) and success
	self.depthOwned = false

	return success
end

function RENDERER:CloseField()
	local success = self:CloseScope("mesh.End", self.meshOpen, mesh.End)
	self.meshOpen = false

	success = self:CloseScope("cam.End2D", self.cameraOpen, cam.End2D) and success
	self.cameraOpen = false

	success = self:CloseScope("render.PopRenderTarget", self.targetOpen, render.PopRenderTarget) and success
	self.targetOpen = false

	return self:CloseOverrides() and success
end

function RENDERER:GetResources()
	if (!ix.shader.IsReady()) then return false end

	self.targets = self.targets or {}

	for bank = 1, 2 do
		if (!self.targets[bank]) then
			self.targets[bank] = GetRenderTargetEx(
				"ixSurfaceDamageField256_"..bank,
				ATLAS_WIDTH,
				ATLAS_HEIGHT,
				RT_SIZE_LITERAL,
				MATERIAL_RT_DEPTH_NONE,
				TEXTURE_FLAGS,
				0,
				IMAGE_FORMAT_RGBA16161616F
			)
		end

		if (self.targets[bank]:IsErrorTexture()) then return false end
	end

	if (self.version != ix.shader.packVersion) then
		self.fieldMaterials = {}

		for bank = 1, 2 do
			self.fieldMaterials[bank] = CreateMaterial(
				"ixSurfaceDamage_"..ix.shader.packVersion.."_field_"..bank,
				"screenspace_general",
				{
					["$pixshader"] = ix.shader.PixShader("damage_field"),
					["$vertexshader"] = ix.shader.VertexShader("gratua_damage"),
					["$basetexture"] = self.targets[bank]:GetName(),
					["$vertextransform"] = "1",
					["$linearwrite"] = "1",
					["$linearread_basetexture"] = "1",
					["$copyalpha"] = "1",
					["$alpha_blend"] = "0",
					["$ignorez"] = "1"
				}
			)

			if (self.fieldMaterials[bank]:IsError()) then return false end
		end

		self.version = ix.shader.packVersion
	end

	return true
end

function RENDERER:GetSlot(mark)
	for index = 1, SLOT_COUNT do
		local slot = self.slots[index]

		if (slot and slot.mark == mark) then return slot end
	end

	for index = 1, SLOT_COUNT do
		if (!self.slots[index] or !self.slots[index].mark) then
			local column = (index - 1) % GRID_WIDTH
			local row = math.floor((index - 1) / GRID_WIDTH)
			local slot = self.slots[index] or {
				bank = 1,
				ready = false,
				x = column * TILE_PIXELS,
				y = row * TILE_PIXELS,
				u = column / GRID_WIDTH,
				v = row / GRID_HEIGHT
			}
			slot.mark = mark
			slot.ready = false
			slot.lightAt = nil
			slot.surfaceMeshReady = false
			slot.index = index
			slot.failedFrame = nil
			self.slots[index] = slot

			return slot
		end
	end
end

function RENDERER:SyncSlots(now)
	self.live = self.live or {}

	for mark in pairs(self.live) do
		self.live[mark] = nil
	end

	for index = 1, math.min(#ix.surfaceDamage.marks, SLOT_COUNT) do
		local mark = ix.surfaceDamage.marks[index]

		if (mark:IsValid(now)) then
			self.live[mark] = true
		end
	end

	for index = 1, SLOT_COUNT do
		local slot = self.slots[index]

		if (slot and slot.mark and !self.live[slot.mark]) then
			slot.mark = nil
			slot.ready = false
		end
	end
end

function RENDERER:DrawField(slot, segment)
	local mark = slot.mark
	local mat = self.fieldMaterials[slot.bank]
	mat:SetFloat("$c0_x", segment.ax)
	mat:SetFloat("$c0_y", segment.ay)
	mat:SetFloat("$c0_z", segment.bx)
	mat:SetFloat("$c0_w", segment.by)
	mat:SetFloat("$c1_x", segment.startTime - mark.born)
	mat:SetFloat("$c1_y", segment.endTime - mark.born)
	mat:SetFloat("$c1_z", mark.radius)
	mat:SetFloat("$c1_w", mark.size)
	mat:SetFloat("$c2_x", mark.options.irregularity)
	mat:SetFloat("$c2_y", mark.seed % TRANSPORT_SEED_MODULUS)
	mat:SetFloat("$c2_z", slot.ready and 0 or 1)
	mat:SetFloat("$c2_w", 0)
	mat:SetFloat("$c3_x", slot.u)
	mat:SetFloat("$c3_y", slot.v)
	mat:SetFloat("$c3_z", 1 / GRID_WIDTH)
	mat:SetFloat("$c3_w", 1 / GRID_HEIGHT)
	render.SetMaterial(mat)

	if (!slot.fieldMeshReady) then
		slot.fieldMesh = slot.fieldMesh or Mesh()
		self.meshOpen = "pending"
		mesh.Begin(slot.fieldMesh, MATERIAL_QUADS, 1)
		self.meshOpen = true

		for corner = 1, 4 do
			local u = (corner == 2 or corner == 3) and 1 or 0
			local v = corner >= 3 and 1 or 0
			self.fieldVertex:SetUnpacked(slot.x + u * TILE_PIXELS, slot.y + v * TILE_PIXELS, 0)
			mesh.Position(self.fieldVertex)
			mesh.TexCoord(0, u, v)
			mesh.Color(255, 255, 255, 255)
			mesh.AdvanceVertex()
		end

		self.meshOpen = false
		if (!self:CleanupCall("mesh.End", mesh.End)) then return end

		slot.fieldMeshReady = true
	end

	self.targetOpen = "pending"
	render.PushRenderTarget(self.targets[3 - slot.bank])
	self.targetOpen = true
	self.cameraOpen = "pending"
	cam.Start2D()
	self.cameraOpen = true
	self.depthOwned = "pending"
	render.OverrideDepthEnable(true, false)
	self.depthOwned = true
	self.alphaOwned = "pending"
	render.OverrideAlphaWriteEnable(true, true)
	self.alphaOwned = true
	self.blendOwned = "pending"
	render.OverrideBlend(true, BLEND_ONE, BLEND_ZERO, BLENDFUNC_ADD, BLEND_ONE, BLEND_ZERO, BLENDFUNC_ADD)
	self.blendOwned = true
	slot.fieldMesh:Draw()
end

function RENDERER:CurrentTime()
	local now = CurTime()

	if (now != now or now == math.huge or now == -math.huge) then
		self.depthFrame = nil
		self.depthReady = false

		return
	end

	if (self.clock and now < self.clock) then
		self:Reset()
	end

	self.clock = now

	return now
end

function RENDERER:TrackDepthActivity()
	local frame = FrameNumber()

	if (self.depthFrame != frame) then
		self.depthReady = self.depthFrame == frame - 1
		self.depthFrame = frame
	end
end

function RENDERER:Update()
	if (self.quarantine) then return end

	local now = self:CurrentTime()
	if (!now) then return end

	self:SyncSlots(now)

	if (!PLUGIN:GetOption("surfaceDamage.enabled", true) or #ix.surfaceDamage.marks == 0) then
		self.depthFrame = nil
		self.depthReady = false

		return
	end

	if (!render.GetRenderTarget()) then
		self:TrackDepthActivity()
	end

	local ok, ready = pcall(self.GetResources, self)

	if (!ok) then
		self:ReportFailure(ready)

		return
	end
	if (!ready) then return end

	if (self.updateFrame == FrameNumber()) then return end

	self.updateFrame = FrameNumber()
	self.frameUpdates = 0
	self.frameAttempts = 0
	self.cursor = self.cursor or 0

	for index = 1, math.min(#ix.surfaceDamage.marks, SLOT_COUNT) do
		local mark = ix.surfaceDamage.marks[index]

		if (self.live[mark]) then
			self:GetSlot(mark)
		end
	end

	local attempts = 0
	local idle = 0

	while (attempts < UPDATES_PER_FRAME and idle < SLOT_COUNT) do
		self.cursor = self.cursor % SLOT_COUNT + 1
		local slot = self.slots[self.cursor]
		local mark = slot and slot.mark

		if (!mark or #mark.pending == 0 or slot.failedFrame == self.updateFrame) then
			idle = idle + 1
		else
			attempts = attempts + 1
			self.frameAttempts = attempts
			idle = 0
			local success, err = pcall(self.DrawField, self, slot, mark.pending[1])
			if (!success) then
				self:ReportFailure(err)
			end

			local cleaned = self:CloseField()

			if (success and cleaned and !self.quarantine) then
				slot.bank = 3 - slot.bank
				slot.ready = true
				table.remove(mark.pending, 1)
				self.updates = self.updates + 1
				self.frameUpdates = self.frameUpdates + 1
			else
				slot.failedFrame = self.updateFrame
			end

			if (self.quarantine) then return end
		end
	end
end

local SURFACE_LIFT = 0.055
local SURFACE_MATERIAL_ABI = 2
local LIGHT_REFRESH = 0.25
local LIGHT_SAMPLE_LIFT = 1
local KEY_X = -0.36
local KEY_Y = -0.48
local KEY_Z = 0.8

function RENDERER:MainPass()
	if (self.quarantine) then return false end
	if (!PLUGIN:GetOption("surfaceDamage.enabled", true) or render.GetRenderTarget()) then return false end
	if (ix.shadermask and ix.shadermask.Suppressed()) then return false end
	if (shaderlib and shaderlib.CanDrawEffects and !shaderlib.CanDrawEffects()) then return false end

	local view = render.GetViewSetup()
	local id = view.id or view.viewid

	return !id or id == (VIEW_MAIN or 0)
end

function RENDERER:GetSurfaceMaterials()
	if (!self:GetResources()) then return false end

	local version = ix.shader.packVersion.."_surface"..SURFACE_MATERIAL_ABI

	if (self.surfaceVersion == version) then
		return !self.surfaceMaterials[1]:IsError() and !self.surfaceMaterials[2]:IsError()
	end

	local depth = render.GetResolvedFullFrameDepth()
	if (!depth or depth:IsErrorTexture()) then return false end

	self.surfaceMaterials = {}

	for bank = 1, 2 do
		self.surfaceMaterials[bank] = CreateMaterial(
			"ixSurfaceDamage_"..version.."_"..bank,
			"screenspace_general",
			{
				["$pixshader"] = ix.shader.PixShader("damage"),
				["$vertexshader"] = ix.shader.VertexShader("gratua_damage"),
				["$basetexture"] = self.targets[bank]:GetName(),
				["$texture1"] = "_rt_FullFrameFB",
				["$texture2"] = depth:GetName(),
				["$vertextransform"] = "1",
				["$vertexcolor"] = "1",
				["$vertexalpha"] = "1",
				["$linearwrite"] = "1",
				["$linearread_basetexture"] = "1",
				["$linearread_texture1"] = "1",
				["$linearread_texture2"] = "1",
				["$copyalpha"] = "1",
				["$alpha_blend"] = "0",
				["$depthtest"] = "1",
				["$writedepth"] = "0",
				["$ignorez"] = "0"
			}
		)

		if (self.surfaceMaterials[bank]:IsError()) then return false end
	end

	self.surfaceVersion = version

	return true
end

local function GammaLight(value)
	return math.sqrt(math.Clamp(value, 0, 1))
end

function RENDERER:PrepareSurface(slot, now)
	local mark = slot.mark
	local origin, normal, tangent, bitangent = slot.origin, slot.normal, slot.tangent, slot.bitangent

	slot.model = slot.model or Matrix()
	slot.extra = slot.extra or Matrix()
	slot.aux = slot.aux or Matrix()
	slot.sample = slot.sample or Vector()
	slot.negativeT = slot.negativeT or Vector()
	slot.negativeB = slot.negativeB or Vector()
	slot.light = slot.light or {{}, {}, {}, {}}
	slot.model:SetUnpacked(
		tangent.x * mark.size, bitangent.x * mark.size, normal.x, origin.x + normal.x * SURFACE_LIFT,
		tangent.y * mark.size, bitangent.y * mark.size, normal.y, origin.y + normal.y * SURFACE_LIFT,
		tangent.z * mark.size, bitangent.z * mark.size, normal.z, origin.z + normal.z * SURFACE_LIFT,
		0, 0, 0, 1
	)

	local moved = slot.lightOX != origin.x or slot.lightOY != origin.y or slot.lightOZ != origin.z
		or slot.lightNX != normal.x or slot.lightNY != normal.y or slot.lightNZ != normal.z
		or slot.lightTX != tangent.x or slot.lightTY != tangent.y or slot.lightTZ != tangent.z
		or slot.lightBX != bitangent.x or slot.lightBY != bitangent.y or slot.lightBZ != bitangent.z

	if (moved or !slot.lightAt or now < slot.lightAt or now >= slot.lightAt + LIGHT_REFRESH) then
		slot.sample:SetUnpacked(
			origin.x + normal.x * LIGHT_SAMPLE_LIFT,
			origin.y + normal.y * LIGHT_SAMPLE_LIFT,
			origin.z + normal.z * LIGHT_SAMPLE_LIFT
		)
		slot.negativeT:SetUnpacked(-tangent.x, -tangent.y, -tangent.z)
		slot.negativeB:SetUnpacked(-bitangent.x, -bitangent.y, -bitangent.z)
		local front = render.ComputeLighting(slot.sample, normal)
		slot.red, slot.green, slot.blue = GammaLight(front.x), GammaLight(front.y), GammaLight(front.z)

		for direction = 1, 4 do
			local axis = direction == 1 and tangent or direction == 2 and slot.negativeT
				or direction == 3 and bitangent or slot.negativeB
			local light = render.ComputeLighting(slot.sample, axis)
			local stored = slot.light[direction]
			stored[1], stored[2], stored[3] = GammaLight(light.x), GammaLight(light.y), GammaLight(light.z)
		end

		slot.lightAt = now
		slot.lightOX, slot.lightOY, slot.lightOZ = origin.x, origin.y, origin.z
		slot.lightNX, slot.lightNY, slot.lightNZ = normal.x, normal.y, normal.z
		slot.lightTX, slot.lightTY, slot.lightTZ = tangent.x, tangent.y, tangent.z
		slot.lightBX, slot.lightBY, slot.lightBZ = bitangent.x, bitangent.y, bitangent.z
		slot.surfaceMeshReady = false
	end

	if (!slot.surfaceMeshReady) then
		slot.surfaceMesh = slot.surfaceMesh or Mesh()
		self.meshOpen = "pending"
		mesh.Begin(slot.surfaceMesh, MATERIAL_QUADS, 1)
		self.meshOpen = true

		for corner = 1, 4 do
			local u = (corner == 2 or corner == 3) and 1 or 0
			local v = corner <= 2 and 1 or 0
			self.surfaceVertex:SetUnpacked(u - 0.5, v - 0.5, 0)
			mesh.Position(self.surfaceVertex)
			mesh.TexCoord(0, u, v)
			mesh.Color(slot.red * 255, slot.green * 255, slot.blue * 255, 255)
			mesh.AdvanceVertex()
		end

		self.meshOpen = false
		if (!self:CleanupCall("mesh.End", mesh.End)) then return end

		slot.surfaceMeshReady = true
	end

	local eye = self.eye
	local dx, dy, dz = eye.x - origin.x, eye.y - origin.y, eye.z - origin.z
	local options = mark.options
	local hot, warm, cool = options.hotColor, options.warmColor, options.coolColor
	slot.extra:SetUnpacked(
		dx * tangent.x + dy * tangent.y + dz * tangent.z, hot.r / 255, warm.r / 255, cool.r / 255,
		dx * bitangent.x + dy * bitangent.y + dz * bitangent.z, hot.g / 255, warm.g / 255, cool.g / 255,
		dx * normal.x + dy * normal.y + dz * normal.z, hot.b / 255, warm.b / 255, cool.b / 255,
		mark.seed, options.glow * PLUGIN:GetOption("surfaceDamage.glow", 1),
		now > mark.lastDeposit + options.cooling and 1 or 0, 0
	)
	local l1, l2, l3, l4 = slot.light[1], slot.light[2], slot.light[3], slot.light[4]
	slot.aux:SetUnpacked(
		l1[1], l2[1], l3[1], l4[1],
		l1[2], l2[2], l3[2], l4[2],
		l1[3], l2[3], l3[3], l4[3],
		mark.radius,
		tangent.x * KEY_X + tangent.y * KEY_Y + tangent.z * KEY_Z,
		bitangent.x * KEY_X + bitangent.y * KEY_Y + bitangent.z * KEY_Z,
		1
	)

	return true
end

function RENDERER:SetSurfaceParams(slot, mat, now)
	local mark = slot.mark
	local options = mark.options
	mat:SetFloat("$c0_x", options.depth)
	mat:SetFloat("$c0_y", options.rimWidth)
	mat:SetFloat("$c0_z", options.scorch)
	mat:SetFloat("$c0_w", options.scorchSpread)
	mat:SetFloat("$c1_x", options.heat)
	mat:SetFloat("$c1_y", options.cooling)
	mat:SetFloat("$c1_z", options.emission * PLUGIN:GetOption("surfaceDamage.emission", 1))
	mat:SetFloat("$c1_w", options.coldStrength)
	mat:SetFloat("$c2_x", now - mark.born)
	mat:SetFloat("$c2_y", options.retention)
	mat:SetFloat("$c2_z", mark.kind == "impact" and 0 or 1)
	mat:SetFloat("$c2_w", mark.size)
	mat:SetFloat("$c3_x", slot.u)
	mat:SetFloat("$c3_y", slot.v)
	mat:SetFloat("$c3_z", 1 / GRID_WIDTH)
	mat:SetFloat("$c3_w", 1 / GRID_HEIGHT)
	mat:SetMatrix("$viewprojmat", slot.extra)
	mat:SetMatrix("$invviewprojmat", slot.aux)
end

function RENDERER:CloseSurface()
	self:CloseScope("mesh.End", self.meshOpen, mesh.End)
	self.meshOpen = false

	self:CloseScope("cam.PopModelMatrix", self.matrixOpen, cam.PopModelMatrix)
	self.matrixOpen = false

	self:CloseOverrides()

	if (self.blendChanged) then
		self.blendChanged = false
		self:CleanupCall("scalar blend", render.SetBlend, self.savedBlend)
	end

	if (self.modulationChanged) then
		self.modulationChanged = false
		self:CleanupCall("color modulation", render.SetColorModulation, self.savedRed, self.savedGreen, self.savedBlue)
	end
end

local function Nearer(left, right)
	if (left.distance != right.distance) then return left.distance < right.distance end
	if (left.mark.born != right.mark.born) then return left.mark.born < right.mark.born end

	return left.index < right.index
end

local function Older(left, right)
	if (left.mark.born != right.mark.born) then return left.mark.born < right.mark.born end
	if (left.mark.id != right.mark.id) then return left.mark.id < right.mark.id end

	return left.index < right.index
end

function RENDERER:CollectSurfaces(now)
	self:SyncSlots(now)
	self.candidates = self.candidates or {}
	local candidates = self.candidates
	local view = render.GetViewSetup()
	local eye = view.origin
	self.eye = eye
	local angles = view.angles
	local pitch, yaw, roll = math.rad(angles.p), math.rad(angles.y), math.rad(angles.r)
	local cp, sp, cy, sy, cr, sr = math.cos(pitch), math.sin(pitch), math.cos(yaw), math.sin(yaw),
		math.cos(roll), math.sin(roll)
	local fx, fy, fz = cp * cy, cp * sy, -sp
	local rx, ry, rz = -sr * sp * cy + cr * sy, -sr * sp * sy - cr * cy, -sr * cp
	local ux, uy, uz = cr * sp * cy + sr * sy, cr * sp * sy - sr * cy, cr * cp
	local tanX = math.tan(math.rad(view.fov) * 0.5)
	local tanY = tanX / (view.aspect or ScrW() / ScrH())
	local planeX, planeY = math.sqrt(1 + tanX * tanX), math.sqrt(1 + tanY * tanY)
	local maximum = PLUGIN:GetOption("surfaceDamage.drawDistance", 2048)
	local maximumSqr = maximum * maximum
	local count = 0

	for index = 1, SLOT_COUNT do
		local slot = self.slots[index]
		if (!slot or !slot.mark or !slot.ready) then continue end

		local origin, normal, tangent, bitangent = slot.mark:GetFrame()
		if (!origin) then continue end

		local dx, dy, dz = origin.x - eye.x, origin.y - eye.y, origin.z - eye.z
		local distance = dx * dx + dy * dy + dz * dz
		if (distance > maximumSqr or dx * normal.x + dy * normal.y + dz * normal.z >= 0) then continue end

		local radius = slot.mark.size * math.sqrt(0.5)
		local forward = dx * fx + dy * fy + dz * fz
		if (forward + radius < (view.znear or 1) or forward - radius > (view.zfar or maximum)) then continue end
		if (math.abs(dx * rx + dy * ry + dz * rz) > forward * tanX + radius * planeX) then continue end
		if (math.abs(dx * ux + dy * uy + dz * uz) > forward * tanY + radius * planeY) then continue end

		slot.origin, slot.normal, slot.tangent, slot.bitangent = origin, normal, tangent, bitangent
		slot.distance = distance
		count = count + 1
		candidates[count] = slot
	end

	for index = #candidates, count + 1, -1 do
		candidates[index] = nil
	end

	table.sort(candidates, Nearer)
	count = math.min(count, math.Clamp(math.floor(PLUGIN:GetOption("surfaceDamage.maxVisible", 16)), 0, SLOT_COUNT))

	for index = #candidates, count + 1, -1 do
		candidates[index] = nil
	end

	table.sort(candidates, Older)

	return count
end

function RENDERER:DrawSurfaces(now)
	self.savedBlend = render.GetBlend()
	self.savedRed, self.savedGreen, self.savedBlue = render.GetColorModulation()

	local count = self:CollectSurfaces(now)
	if (count == 0 or !self:GetSurfaceMaterials()) then return end

	local frame = FrameNumber()

	for index = 1, count do
		local slot = self.candidates[index]

		local mat = self.surfaceMaterials[slot.bank]
		render.SetMaterial(mat)
		if (!self:PrepareSurface(slot, now)) then return end

		self:SetSurfaceParams(slot, mat, now)

		if (self.snapshotFrame != frame) then
			render.UpdateScreenEffectTexture()
			self.snapshotFrame = frame
		end

		self.blendChanged = true
		render.SetBlend(1)
		self.modulationChanged = true
		render.SetColorModulation(1, 1, 1)
		self.depthOwned = self.depthOwned or "pending"
		render.OverrideDepthEnable(true, false)
		self.depthOwned = true
		self.alphaOwned = self.alphaOwned or "pending"
		render.OverrideAlphaWriteEnable(true, true)
		self.alphaOwned = true
		self.blendOwned = self.blendOwned or "pending"
		render.OverrideBlend(
			true, BLEND_SRC_ALPHA, BLEND_ONE_MINUS_SRC_ALPHA, BLENDFUNC_ADD,
			BLEND_ZERO, BLEND_ONE, BLENDFUNC_ADD
		)
		self.blendOwned = true
		self.matrixOpen = "pending"
		cam.PushModelMatrix(slot.model)
		self.matrixOpen = true
		slot.surfaceMesh:Draw()
		self.matrixOpen = false
		if (!self:CleanupCall("cam.PopModelMatrix", cam.PopModelMatrix)) then return end

		self.drawFrame = frame
		self.draws = (self.draws or 0) + 1

		if (self.drawCounterFrame != frame) then
			self.drawCounterFrame = frame
			self.frameDraws = 0
		end

		self.frameDraws = self.frameDraws + 1
	end
end

function RENDERER:Draw(depth, _, sky3D)
	if (depth or sky3D or self.drawing or !self:MainPass()) then return end
	local now = self:CurrentTime()
	if (!now) then return end

	local frame = FrameNumber()
	if (self.drawFrame == frame or self.depthFrame != frame or !self.depthReady) then return end

	self.drawing = true
	local success, err = pcall(self.DrawSurfaces, self, now)
	if (!success) then
		self:ReportFailure(err)
	end

	self:CloseSurface()
	self.drawing = false
end

function RENDERER:Reset()
	for index = 1, SLOT_COUNT do
		local slot = self.slots[index]

		if (slot) then
			slot.mark = nil
			slot.ready = false
			slot.lightAt = nil
			slot.surfaceMeshReady = false
			slot.failedFrame = nil
		end
	end

	if (self.live) then
		for mark in pairs(self.live) do
			self.live[mark] = nil
		end
	end

	if (self.candidates) then
		for index = #self.candidates, 1, -1 do
			self.candidates[index] = nil
		end
	end

	self.cursor = 0
	self.clock = nil
	self.depthFrame = nil
	self.depthReady = false
	self.updateFrame = nil
	self.drawFrame = nil
	self.drawCounterFrame = nil
	self.snapshotFrame = nil
	self.frameUpdates = 0
	self.frameAttempts = 0
	self.frameDraws = 0
end

local function ReadOnlyStats()
	error("surface damage render statistics are read-only", 2)
end

function RENDERER:GetStats()
	local now = CurTime()
	self:SyncSlots(now)
	local slots, pending, banks, meshes = 0, 0, 0, 0

	for index = 1, SLOT_COUNT do
		local slot = self.slots[index]

		if (slot) then
			slots = slots + (slot.mark and 1 or 0)
			meshes = meshes + (slot.fieldMesh and 1 or 0) + (slot.surfaceMesh and 1 or 0)
		end
	end

	for index = 1, math.min(#ix.surfaceDamage.marks, SLOT_COUNT) do
		local mark = ix.surfaceDamage.marks[index]

		if (mark:IsValid(now)) then
			pending = pending + #mark.pending
		end
	end

	for bank = 1, 2 do
		if (self.targets and self.targets[bank]) then
			banks = banks + 1
		end
	end

	local frame = FrameNumber()
	local snapshot = {
		slots = slots,
		pending = pending,
		draws = self.draws or 0,
		updates = self.updates,
		failures = self.failures,
		lastError = self.lastError,
		quarantined = self.quarantine != nil,
		quarantineReason = self.quarantine,
		frameDraws = self.drawCounterFrame == frame and self.frameDraws or 0,
		frameUpdates = self.updateFrame == frame and self.frameUpdates or 0,
		frameAttempts = self.updateFrame == frame and self.frameAttempts or 0,
		allocatedBanks = banks,
		atlasBytes = banks * ATLAS_WIDTH * ATLAS_HEIGHT * FIELD_BYTES_PER_TEXEL,
		atlasWidth = ATLAS_WIDTH,
		atlasHeight = ATLAS_HEIGHT,
		tilePixels = TILE_PIXELS,
		slotCapacity = SLOT_COUNT,
		maxFieldUpdates = UPDATES_PER_FRAME,
		meshCount = meshes,
		depthReady = self.depthFrame == frame and self.depthReady or false,
		depthRequestFrame = self.depthFrame,
		lastDrawFrame = self.drawFrame,
		lastUpdateFrame = self.updateFrame,
		version = self.version
	}

	return setmetatable({}, {
		__index = snapshot,
		__newindex = ReadOnlyStats,
		__pairs = function() return next, snapshot, nil end,
		__metatable = false
	})
end

function RENDERER:NeedsDepthPass()
	if (!PLUGIN:GetOption("surfaceDamage.enabled", true) or #ix.surfaceDamage.marks == 0) then
		self.depthFrame = nil
		self.depthReady = false

		return
	end

	if (!self:MainPass()) then return end
	if (!self:CurrentTime()) then return end

	self:TrackDepthActivity()

	return true
end

ix.meta.surfaceDamageRenderer = RENDERER
