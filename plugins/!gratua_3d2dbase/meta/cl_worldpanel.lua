local SURFACE = ix.meta.worldPanelSurface or {}
SURFACE.__index = SURFACE
SURFACE.fps = 30
SURFACE.drawDistance = ix.worldPanel.DEFAULT_DRAW_DISTANCE
SURFACE.sensitivity = 0.35
SURFACE.MAX_FPS = 120
SURFACE.MAX_DRAW_DISTANCE = ix.worldPanel.MAX_DRAW_DISTANCE
SURFACE.MIN_SENSITIVITY = 0.1
SURFACE.MAX_SENSITIVITY = 10

local STENCIL_MASK = 255
local EMPTY_EFFECTS = {}
local CURSOR_AXIS_EPSILON = 0.000001
local BODYGROUP_CODES = "0123456789abcdefghijklmnopqrstuvwxyz"

local function CallRenderScope(fn, ...)
	local previousPainting = ix.worldPanel.painting
	ix.worldPanel.painting = true
	local success, result, err = pcall(fn, ...)
	ix.worldPanel.painting = previousPainting

	return success, result, err
end

local function ResetRenderState()
	render.OverrideBlend(false)
	render.OverrideColorWriteEnable(false)
	render.OverrideAlphaWriteEnable(false)
	render.OverrideDepthEnable(false)
	render.SetBlend(1)
	render.SetColorModulation(1, 1, 1)
	render.DepthRange(0, 1)
	render.SetStencilEnable(false)
	render.SetStencilWriteMask(STENCIL_MASK)
	render.SetStencilTestMask(STENCIL_MASK)
	render.SetStencilReferenceValue(0)
	render.SetStencilCompareFunction(STENCIL_ALWAYS)
	render.SetStencilPassOperation(STENCIL_KEEP)
	render.SetStencilFailOperation(STENCIL_KEEP)
	render.SetStencilZFailOperation(STENCIL_KEEP)
	render.SetScissorRect(0, 0, 0, 0, false)
	cam.IgnoreZ(false)
	surface.SetAlphaMultiplier(1)
end

local function UVTransform(uv, flipX, flipY)
	uv = uv or {left = 0, top = 0, right = 1, bottom = 1}
	local spanX, spanY = uv.right - uv.left, uv.bottom - uv.top
	local matrix = Matrix()
	matrix:Scale(Vector((flipX and -1 or 1) / spanX, (flipY and -1 or 1) / spanY, 1))
	matrix:SetTranslation(Vector(
		(flipX and uv.right or -uv.left) / spanX,
		(flipY and uv.bottom or -uv.top) / spanY,
		0
	))

	return matrix
end

local IDENTITY_UV = UVTransform()

function SURFACE:New(entity, panel, submaterial, resource, data, uv, effects, effectResources, composition, tint)
	local x, y = panel:GetPos()
	local width, height = panel:GetSize()
	local instance = setmetatable({
		entity = entity,
		panel = panel,
		plane = submaterial == nil,
		pos = data.pos,
		ang = data.ang,
		res = data.res,
		submaterial = submaterial,
		resource = resource,
		uv = uv,
		flipX = data.flipX == true,
		flipY = data.flipY == true,
		uvFlipX = data.flipX == true,
		uvFlipY = data.flipY == true,
		effects = effects,
		effectResources = effectResources,
		compositionResource = composition,
		tint = tint,
		model = entity:GetModel(),
		previousMaterial = submaterial != nil and entity:GetSubMaterial(submaterial) or nil,
		materialName = "!"..resource.material:GetName(),
		interactive = data.interactive != false,
		fps = ix.worldPanel.ClampNumber(data.fps, self.fps, 1, self.MAX_FPS),
		drawDistance = ix.worldPanel.ClampNumber(data.drawDistance, self.drawDistance, 1, self.MAX_DRAW_DISTANCE),
		sensitivity = ix.worldPanel.ClampNumber(
			data.sensitivity,
			self.sensitivity,
			self.MIN_SENSITIVITY,
			self.MAX_SENSITIVITY
		),
		width = math.floor(data.width or width),
		height = math.floor(data.height or height),
		previousPanel = {
			x = x,
			y = y,
			width = width,
			height = height,
			manual = data.restorePaintedManually != false,
			mouse = panel:IsMouseInputEnabled(),
			keyboard = panel:IsKeyboardInputEnabled()
		}
	}, self)
	instance.matrix = Matrix()
	instance.matrix:Scale(Vector(resource.width / instance.width, resource.height / instance.height, 1))
	instance.uvMatrix = UVTransform(uv, instance.flipX, instance.flipY)
	instance.cursor = ix.meta.worldPanelCursor:New(panel, instance.width, instance.height)
	instance.cursor:BindTree(panel)

	panel:SetPos(0, 0)
	panel:SetSize(instance.width, instance.height)
	panel:SetPaintedManually(true)
	panel:SetMouseInputEnabled(false)
	panel:SetKeyboardInputEnabled(false)
	panel.ixWorldPanelSurface = instance

	return instance
end

function SURFACE:SetUV(value)
	if (self.removed or self.plane) then return false, "UV editing requires an attached submaterial surface" end

	local uv, err = ix.worldPanel.ResolveUV(value)
	if (!uv) then return false, err end

	local matrix = UVTransform(uv, self.flipX, self.flipY)
	self.uv = uv
	self.uvMatrix = matrix
	self.uvFlipX = self.flipX == true
	self.uvFlipY = self.flipY == true

	if (self.initialized and !self.compositionResource) then
		local output = self.outputResource or self.resource
		output.material:SetMatrix("$basetexturetransform", matrix)
	end

	self.nextRender = nil
	self.renderedFrame = nil

	return true
end

function SURFACE:IsDormant()
	return self.transmitting == false or (isfunction(self.entity.IsDormant) and self.entity:IsDormant())
end

function SURFACE:NotifyShouldTransmit(shouldTransmit)
	self.transmitting = shouldTransmit
	self.rebindMaterial = true
	self.renderedFrame = nil

	if (!shouldTransmit) then
		self:Blur()
	end
end

function SURFACE:IsAvailable()
	return !self.removed and self.interactive and IsValid(self.entity)
		and !self:IsDormant()
		and IsValid(self.panel) and self.panel:IsVisible() and !self.panel.bClosing
end

function SURFACE:IsInputEnabled()
	return self:IsAvailable() and !LocalPlayer().ixDisable3D2DMouseEvents
end

local function SeparatesUVRectangle(a, b, c, uv)
	local nx, ny = a.v - b.v, b.u - a.u
	local pa, pb, pc = a.u * nx + a.v * ny, b.u * nx + b.v * ny, c.u * nx + c.v * ny
	local center = ((uv.left + uv.right) * nx + (uv.top + uv.bottom) * ny) * 0.5
	local radius = ((uv.right - uv.left) * math.abs(nx) + (uv.bottom - uv.top) * math.abs(ny)) * 0.5

	return math.max(pa, pb, pc) < center - radius or math.min(pa, pb, pc) > center + radius
end

local function TriangleIntersectsUV(a, b, c, uv)
	if (math.max(a.u, b.u, c.u) < uv.left or math.min(a.u, b.u, c.u) > uv.right
		or math.max(a.v, b.v, c.v) < uv.top or math.min(a.v, b.v, c.v) > uv.bottom) then return false end

	return !SeparatesUVRectangle(a, b, c, uv) and !SeparatesUVRectangle(b, c, a, uv)
		and !SeparatesUVRectangle(c, a, b, uv)
end

local function TriangleContainsUVCenter(a, b, c, uv, determinant)
	local u, v = (uv.left + uv.right) * 0.5 - a.u, (uv.top + uv.bottom) * 0.5 - a.v
	local s = (u * (c.v - a.v) - v * (c.u - a.u)) / determinant
	local t = (v * (b.u - a.u) - u * (b.v - a.v)) / determinant

	return s >= 0 and t >= 0 and s + t <= 1
end

function SURFACE:GetModelBodygroupMask()
	if (!isfunction(self.entity.GetNumBodyGroups) or !isfunction(self.entity.GetBodygroup)) then return 0 end

	local mask = ""
	for index = 0, self.entity:GetNumBodyGroups() - 1 do
		local value = self.entity:GetBodygroup(index) + 1
		mask = mask..BODYGROUP_CODES:sub(value, value)
	end

	return mask
end

function SURFACE:GetModelCursorAxes()
	if (self.plane or !util or !isfunction(util.GetModelMeshes)) then return end
	local skin = isfunction(self.entity.GetSkin) and self.entity:GetSkin() or 0
	local bodygroups = self:GetModelBodygroupMask()
	if (self.cursorAxesModel == self.model and self.cursorAxesUV == self.uv
		and self.cursorAxesSkin == skin and self.cursorAxesBodygroups == bodygroups
		and self.cursorAxesSelector == TriangleContainsUVCenter) then
		return self.cursorAxes
	end

	local uv = self.uv or {left = 0, top = 0, right = 1, bottom = 1}
	local material = self.entity:GetMaterials()[self.submaterial + 1]
	local meshes = util.GetModelMeshes(self.model, 0, bodygroups, skin)
	if (!meshes or #meshes == 0) then return end

	local axes
	local largest = 0
	local centered = false
	for _, panelMesh in ipairs(meshes) do
		if (panelMesh.material == material) then
			local triangles = panelMesh.triangles or EMPTY_EFFECTS
			for index = 1, #triangles, 3 do
				local a, b, c = triangles[index], triangles[index + 1], triangles[index + 2]
				if (!a or !b or !c) then break end

				local determinant = (b.u - a.u) * (c.v - a.v) - (c.u - a.u) * (b.v - a.v)
				local area = math.abs(determinant)
				local containsCenter = area > 0 and TriangleContainsUVCenter(a, b, c, uv, determinant)
				local preferred = containsCenter and !centered or containsCenter == centered and area > largest

				if (preferred and TriangleIntersectsUV(a, b, c, uv)) then
					local bu, bv, cu, cv = b.u - a.u, b.v - a.v, c.u - a.u, c.v - a.v
					local bx, by, bz = b.pos.x - a.pos.x, b.pos.y - a.pos.y, b.pos.z - a.pos.z
					local cx, cy, cz = c.pos.x - a.pos.x, c.pos.y - a.pos.y, c.pos.z - a.pos.z
					axes = {
						u = Vector(
							(bx * cv - cx * bv) / determinant,
							(by * cv - cy * bv) / determinant,
							(bz * cv - cz * bv) / determinant
						),
						v = Vector(
							(cx * bu - bx * cu) / determinant,
							(cy * bu - by * cu) / determinant,
							(cz * bu - bz * cu) / determinant
						)
					}
					largest = area
					centered = containsCenter
				end
			end
		end
	end

	self.cursorAxesModel = self.model
	self.cursorAxesUV = self.uv
	self.cursorAxesSkin = skin
	self.cursorAxesBodygroups = bodygroups
	self.cursorAxesSelector = TriangleContainsUVCenter
	self.cursorAxes = axes

	return axes
end

local function ProjectCursorAxis(point, origin, right, up, scale)
	local x, y, z = point.x - origin.x, point.y - origin.y, point.z - origin.z
	local screenX = (x * right.x + y * right.y + z * right.z) * scale
	local screenY = -(x * up.x + y * up.y + z * up.z) * scale
	local length = math.sqrt(screenX * screenX + screenY * screenY)
	if (length <= 0) then return end

	return screenX, screenY, length
end

function SURFACE:GetModelCursorDelta(x, y)
	local axes = self:GetModelCursorAxes()
	if (!axes or !isfunction(EyeAngles) or !isfunction(self.entity.LocalToWorld)) then return x, y end

	local angles = EyeAngles()
	local right, up = angles:Right(), angles:Up()
	local origin = self.entity:LocalToWorld(vector_origin)
	local uv = self.uv or {left = 0, top = 0, right = 1, bottom = 1}
	local ux, uy, lengthU = ProjectCursorAxis(
		self.entity:LocalToWorld(axes.u),
		origin,
		right,
		up,
		(uv.right - uv.left) / self.width
	)
	local vx, vy, lengthV = ProjectCursorAxis(
		self.entity:LocalToWorld(axes.v),
		origin,
		right,
		up,
		(uv.bottom - uv.top) / self.height
	)
	if (!ux or !vx) then return x, y end

	local determinant = ux * vy - uy * vx
	local area = lengthU * lengthV
	if (math.abs(determinant) <= CURSOR_AXIS_EPSILON * area) then return x, y end

	local scale = math.sqrt(area)

	return (vy * x - vx * y) * scale / determinant, (ux * y - uy * x) * scale / determinant
end

function SURFACE:MoveCursor(x, y)
	self.cursor:SetActive(self:IsInputEnabled())
	if (!self.cursor.active) then return end

	x, y = self:GetModelCursorDelta(x, y)
	self.cursor:SetPosition(
		self.cursor.x + x * self.sensitivity * (self.flipX and -1 or 1),
		self.cursor.y + y * self.sensitivity * (self.flipY and -1 or 1)
	)
end

function SURFACE:SetFlip(flipX, flipY)
	if (!isbool(flipX) or !isbool(flipY)) then return false, "flipX and flipY must be booleans" end
	if (self.removed) then return false, "surface has been removed" end

	local matrix = UVTransform(self.uv, flipX, flipY)
	self.flipX = flipX
	self.flipY = flipY
	self.uvMatrix = matrix
	self.uvFlipX = self.flipX == true
	self.uvFlipY = self.flipY == true

	if (self.initialized and !self.plane and !self.compositionResource) then
		local output = self.outputResource or self.resource
		output.material:SetMatrix("$basetexturetransform", matrix)
	end

	self.nextRender = nil
	self.renderedFrame = nil

	return true
end

function SURFACE:Press(code)
	self.cursor:SetActive(self:IsInputEnabled())

	return self.cursor:Press(code)
end

function SURFACE:Scroll(delta)
	self.cursor:SetActive(self:IsInputEnabled())
	self.cursor:UpdateHover()
	local target = self.cursor.hovered

	while (IsValid(target)) do
		if (target.OnMouseWheeled) then
			local success, handled = self.cursor:Call(target.OnMouseWheeled, target, delta)
			if (success and handled) then return true end
		end

		if (target == self.panel) then break end
		target = target:GetParent()
	end

	return false
end

function SURFACE:Focus()
	if (!self:IsAvailable()) then return false end
	ix.worldPanel.focused = self

	return true
end

function SURFACE:Blur()
	if (ix.worldPanel.focused == self) then
		ix.worldPanel.focused = nil
	end

	self.cursor:SetActive(false)
end

function SURFACE:IsInView(view)
	if (!view or !view.forward) then return true end

	if (self.plane) then
		return ix.worldPanel.IsPlaneVisible(
			view,
			self.entity:LocalToWorld(self.pos),
			self.entity:LocalToWorldAngles(self.ang),
			self.res,
			self.width,
			self.height
		)
	end

	if (!isfunction(self.entity.GetRenderBounds)) then return true end

	local minimum, maximum = self.entity:GetRenderBounds()
	local x = math.max(math.abs(minimum.x), math.abs(maximum.x))
	local y = math.max(math.abs(minimum.y), math.abs(maximum.y))
	local z = math.max(math.abs(minimum.z), math.abs(maximum.z))
	local radius = math.sqrt(x * x + y * y + z * z)
	local position = self.entity:GetPos()

	return ix.worldPanel.IsSphereVisible(view, position.x, position.y, position.z, radius)
end

function SURFACE:Update(focused, origin, now, view)
	if (!IsValid(self.entity) or !IsValid(self.panel)) then
		self:Remove()

		return
	end

	if (self:IsDormant()) then
		self.rebindMaterial = true
		self:Blur()

		return
	end

	if (self.entity:GetModel() != self.model) then
		self:Remove()

		return
	end

	if (self.rebindMaterial and self.initialized) then
		self:BindMaterial(self.materialName)
	end

	self.cursor:SetActive(self == focused and self:IsInputEnabled())
	if (!self.panel:IsVisible() or (self != focused and !self:IsInView(view))) then
		self.culled = true

		return
	end

	local frame = FrameNumber()
	local visibleLastFrame = self.visibleFrame and self.visibleFrame >= frame - 1

	if (self.initialized and self != focused) then
		if (origin:DistToSqr(self.entity:GetPos()) > self.drawDistance * self.drawDistance) then
			self.culled = true

			return
		end

		if ((!self.culled or visibleLastFrame) and (self.nextRender or 0) > now) then
			self.visibleFrame = frame
			self.culled = nil

			return
		end
	end

	self.visibleFrame = frame
	self.culled = nil
	self.nextRender = now + 1 / self.fps
	self:Render()
end

function SURFACE:Paint()
	self.panel:PaintManual(true)

	local clipping = DisableClipping(true)
	self.cursor:Paint()
	DisableClipping(clipping)
end

function SURFACE:IsAttached()
	return !self.removed and IsValid(self.entity) and IsValid(self.panel)
		and !self:IsDormant()
		and self.panel.ixWorldPanelSurface == self and self.resource.inUse
		and self.entity:GetModel() == self.model
end

function SURFACE:RecordShaderMask(view)
	if (self.plane or !self.initialized or !self:IsAttached() or !ix.shadermask) then return end
	if (!self.panel:IsVisible() or self.panel.bNoShaderMask) then return end
	if (!self:IsInView(view)) then return end

	ix.shadermask.RecordEntity(self.entity, self.panel:GetAlpha())
end

function SURFACE:BindMaterial(materialName)
	if (self.plane or !self:IsAttached()) then return false end

	local current = self.entity:GetSubMaterial(self.submaterial)
	local owned = self.initialized and self.materialName or self.previousMaterial
	local recover = self.rebindMaterial and (current == self.previousMaterial or current == "")
	self.rebindMaterial = nil

	if (current != owned and !recover) then return false end

	self.entity:SetSubMaterial(self.submaterial, materialName)

	return true
end

function SURFACE:Render()
	if (self.removed or !IsValid(self.entity) or !IsValid(self.panel)
		or self.renderedFrame == FrameNumber()) then return false end

	self.renderedFrame = FrameNumber()

	if (self.uvFlipX != (self.flipX == true) or self.uvFlipY != (self.flipY == true)) then
		self.uvMatrix = UVTransform(self.uv, self.flipX, self.flipY)
		self.uvFlipX = self.flipX == true
		self.uvFlipY = self.flipY == true
	end

	self.cursor:UpdateHover()
	if (!self:IsAttached()) then return false end

	ResetRenderState()
	render.PushRenderTarget(self.resource.texture)
	render.Clear(0, 0, 0, (self.compositionResource or self.plane) and 0 or 255, true, true)

	cam.Start2D()
	if (self.compositionResource or self.plane) then
		render.OverrideAlphaWriteEnable(true, true)
		render.OverrideBlend(
			true,
			BLEND_SRC_ALPHA,
			BLEND_ONE_MINUS_SRC_ALPHA,
			BLENDFUNC_ADD,
			BLEND_ONE,
			BLEND_ONE_MINUS_SRC_ALPHA,
			BLENDFUNC_ADD
		)
		render.OverrideDepthEnable(true, false)
	end

	cam.PushModelMatrix(self.matrix, true)
	local clipping = DisableClipping(false)
	local previousPainting = ix.worldPanel.painting
	ix.worldPanel.painting = true
	local success, err = self.cursor:Call(self.Paint, self)
	ix.worldPanel.painting = previousPainting

	DisableClipping(clipping)
	cam.PopModelMatrix()
	cam.End2D()

	ResetRenderState()
	render.PopRenderTarget()

	self.lastError = !success and err or nil
	if (!self:IsAttached()) then return false end

	if (success) then
		local shaded, output, effectError = CallRenderScope(self.RenderEffects, self)
		if (!self:IsAttached()) then return false end

		self.effectsApplied = shaded and output != nil
		self.lastEffectError = !shaded and output or effectError
		output = self.effectsApplied and output or self.resource

		if (self.compositionResource) then
			local composed, compositionError = self:Compose(output)
			if (!self:IsAttached()) then return false end
			if (!composed) then
				self.lastError = compositionError

				return false
			end

			output = self.compositionResource
		end

		ResetRenderState()
		output.material:SetMatrix("$basetexturetransform", self.compositionResource and IDENTITY_UV or self.uvMatrix)
		local materialName = "!"..output.material:GetName()
		self:BindMaterial(materialName)

		self.materialName = materialName
		self.outputResource = output
		self.initialized = true
	end

	return success
end

function SURFACE:PaintComposition(source)
	local target = self.compositionResource
	local uv = self.uv

	surface.SetDrawColor(255, 255, 255, 255)
	if (self.backdropTexture) then
		surface.SetMaterial(target.backdropMaterial)
		render.OverrideBlend(
			true,
			BLEND_ONE,
			BLEND_ZERO,
			BLENDFUNC_ADD,
			BLEND_ZERO,
			BLEND_ONE,
			BLENDFUNC_ADD
		)
		surface.DrawTexturedRectUV(0, 0, target.width, target.height, 0, 0, 1, 1)
	end

	surface.SetDrawColor(self.tint or color_white)
	surface.SetMaterial(source.planeMaterial)
	render.OverrideBlend(
		true,
		BLEND_ONE,
		BLEND_ONE_MINUS_SRC_ALPHA,
		BLENDFUNC_ADD,
		BLEND_ZERO,
		BLEND_ONE,
		BLENDFUNC_ADD
	)
	surface.DrawTexturedRectUV(
		uv.left * target.width,
		uv.top * target.height,
		(uv.right - uv.left) * target.width,
		(uv.bottom - uv.top) * target.height,
		self.flipX and 1 or 0,
		self.flipY and 1 or 0,
		self.flipX and 0 or 1,
		self.flipY and 0 or 1
	)
end

function SURFACE:Compose(source)
	ResetRenderState()
	render.PushRenderTarget(self.compositionResource.texture)
	render.Clear(0, 0, 0, 255, true, true)

	cam.Start2D()
	local clipping = DisableClipping(true)
	render.OverrideDepthEnable(true, false)
	local success, err = CallRenderScope(self.PaintComposition, self, source)

	DisableClipping(clipping)
	cam.End2D()

	ResetRenderState()
	render.PopRenderTarget()

	return success, err
end

local COVERAGE_CELLS = 64
local COVERAGE_NORMAL = Vector(0, 0, 1)

local function CoverageVertex(x, y, width, height, barrel)
	local px, py = x * 2 - 1, y * 2 - 1
	local scale = 1 + barrel * (px * px + py * py)

	return {
		pos = Vector(x * width, y * height, 0),
		normal = COVERAGE_NORMAL,
		u = (px * scale + 1) * 0.5,
		v = (py * scale + 1) * 0.5
	}
end

local function ClipCoverage(vertices, key, bound, direction)
	local result = {}
	local previous = vertices[#vertices]
	if (!previous) then return result end

	local previousDistance = (previous[key] - bound) * direction
	for _, vertex in ipairs(vertices) do
		local distance = (vertex[key] - bound) * direction
		if ((distance >= 0) != (previousDistance >= 0)) then
			local fraction = previousDistance / (previousDistance - distance)
			local clipped = {
				pos = Vector(
					previous.pos.x + (vertex.pos.x - previous.pos.x) * fraction,
					previous.pos.y + (vertex.pos.y - previous.pos.y) * fraction,
					0
				),
				normal = COVERAGE_NORMAL,
				u = previous.u + (vertex.u - previous.u) * fraction,
				v = previous.v + (vertex.v - previous.v) * fraction
			}
			clipped[key] = bound
			result[#result + 1] = clipped
		end

		if (distance >= 0) then
			result[#result + 1] = vertex
		end

		previous, previousDistance = vertex, distance
	end

	return result
end

function SURFACE:GetCoverageMesh(stage, source, barrel)
	if (stage.coverageMesh and stage.coverageBarrel == barrel) then return stage.coverageMesh end

	local vertices = {}
	for y = 0, COVERAGE_CELLS - 1 do
		for x = 0, COVERAGE_CELLS - 1 do
			local left, top = x / COVERAGE_CELLS, y / COVERAGE_CELLS
			local right, bottom = (x + 1) / COVERAGE_CELLS, (y + 1) / COVERAGE_CELLS
			local polygon = {
				CoverageVertex(left, top, source.width, source.height, barrel),
				CoverageVertex(right, top, source.width, source.height, barrel),
				CoverageVertex(right, bottom, source.width, source.height, barrel),
				CoverageVertex(left, bottom, source.width, source.height, barrel)
			}
			polygon = ClipCoverage(polygon, "u", 0, 1)
			polygon = ClipCoverage(polygon, "u", 1, -1)
			polygon = ClipCoverage(polygon, "v", 0, 1)
			polygon = ClipCoverage(polygon, "v", 1, -1)

			for index = 2, #polygon - 1 do
				vertices[#vertices + 1] = polygon[1]
				vertices[#vertices + 1] = polygon[index]
				vertices[#vertices + 1] = polygon[index + 1]
			end
		end
	end

	local panelMesh = Mesh()
	local success, err = pcall(panelMesh.BuildFromTriangles, panelMesh, vertices)
	if (!success) then
		panelMesh:Destroy()
		error(err)
	end

	if (stage.coverageMesh) then
		stage.coverageMesh:Destroy()
	end

	stage.coverageMesh = panelMesh
	stage.coverageBarrel = barrel

	return panelMesh
end

function SURFACE:DrawCoverage(stage, source, barrel)
	render.SetStencilEnable(true)
	render.SetStencilReferenceValue(1)
	render.SetStencilPassOperation(STENCIL_REPLACE)
	render.OverrideColorWriteEnable(true, false)
	render.OverrideAlphaWriteEnable(true, true)
	render.OverrideBlend(
		true,
		BLEND_ZERO,
		BLEND_ONE,
		BLENDFUNC_ADD,
		BLEND_ONE,
		BLEND_ZERO,
		BLENDFUNC_ADD
	)
	render.SetMaterial(source.coverageMaterial)
	if (barrel == 0) then
		render.DrawScreenQuad()
	else
		self:GetCoverageMesh(stage, source, barrel):Draw()
	end
	render.OverrideColorWriteEnable(false)
	render.OverrideAlphaWriteEnable(true, false)
	render.OverrideBlend(false)
	render.SetStencilPassOperation(STENCIL_KEEP)
	render.SetStencilCompareFunction(STENCIL_EQUAL)
end

function SURFACE:DrawEffect(stage, source)
	if (isstring(stage.preset)) then
		local preset = ix.shader.GetPreset(stage.unit, stage.preset)
		if (!preset) then return false, "unknown CRT preset" end

		local resolved, err = ix.worldPanel.ResolveEffectParameters(preset)
		if (!resolved) then return false, err end

		stage.preset = resolved
	end

	local material = ix.shader.GetMaterial(stage.unit)
	if (!material) then return false, "CRT shader material unavailable" end

	local overrides = stage.scratch
	table.Empty(overrides)

	for key, value in pairs(stage.overrides) do
		overrides[key] = value
	end

	local preset = ix.shader.GetPreset(stage.unit, stage.preset)
	local pitch = overrides.scanPitch or (preset and preset.scanPitch)
	overrides.texel = 1 / source.width
	overrides.uvInset = 0

	if (pitch) then
		overrides.scanDensity = 2 * self.height / pitch
	end

	local params = ix.shader.SetParams(stage.unit, material, stage.preset, overrides)
	material = params.material or material
	material:SetTexture("$basetexture", source.texture)
	if (self.compositionResource or self.plane) then
		local definition = ix.shader.units.crt.params.barrel
		local barrel = overrides.barrel or (preset and preset.barrel) or definition[2]
		self:DrawCoverage(stage, source, math.Clamp(barrel, definition[3], definition[4]))
	end
	render.SetMaterial(material)
	render.DrawScreenQuad()

	return true
end

function SURFACE:RenderEffects()
	local effects = self.effects or EMPTY_EFFECTS
	if (#effects == 0) then return end
	if (!ix.shader or !isfunction(ix.shader.IsReady) or !isfunction(ix.shader.GetMaterial)
		or !isfunction(ix.shader.GetPreset) or !isfunction(ix.shader.SetParams)
		or !ix.shader.units or !ix.shader.units.crt or !ix.shader.units.crt.panel
		or !ix.shader.IsReady()) then return nil, "shader pack not ready" end

	local source = self.resource
	for index = 1, #effects do
		if (!self:IsAttached()) then return nil, "surface detached during effects" end

		local target = self.effectResources[(index - 1) % #self.effectResources + 1]
		ResetRenderState()
		render.PushRenderTarget(target.texture)
		render.Clear(0, 0, 0, (self.compositionResource or self.plane) and 0 or 255, true, true)
		cam.Start2D()
		local clipping = DisableClipping(false)
		render.OverrideDepthEnable(true, false)
		local success, drawn, err = pcall(self.DrawEffect, self, effects[index], source)
		DisableClipping(clipping)
		cam.End2D()
		ResetRenderState()
		render.PopRenderTarget()

		if (!success or !drawn) then return nil, !success and drawn or err end
		if (!self:IsAttached()) then return nil, "surface detached during effects" end

		source = target
	end

	return source
end

function SURFACE:PaintPlane()
	surface.SetDrawColor(self.tint or color_white)
	surface.SetMaterial(self.outputResource.planeMaterial)
	surface.DrawTexturedRectUV(
		0,
		0,
		self.width,
		self.height,
		self.flipX and 1 or 0,
		self.flipY and 1 or 0,
		self.flipX and 0 or 1,
		self.flipY and 0 or 1
	)
end

function SURFACE:DrawPlane()
	if (!self.plane or !self.initialized or !self:IsAttached()
		or !self.panel:IsVisible()) then return false end

	local pos = self.entity:LocalToWorld(self.pos)
	local ang = self.entity:LocalToWorldAngles(self.ang)
	local view = ix.worldPanel.GetCullView(true)
	if (self != ix.worldPanel.GetFocused()
		and !ix.worldPanel.IsPlaneVisible(view, pos, ang, self.res, self.width, self.height, self.drawDistance)) then
		return false
	end

	cam.Start3D2D(pos, ang, self.res)
	render.OverrideBlend(true, BLEND_ONE, BLEND_ONE_MINUS_SRC_ALPHA, BLENDFUNC_ADD)
	local success, err = CallRenderScope(self.PaintPlane, self)
	render.OverrideBlend(false)
	cam.End3D2D()
	self.lastDrawError = !success and err or nil

	if (success and ix.shadermask and !self.panel.bNoShaderMask) then
		ix.shadermask.Record(pos, ang, self.res, 0, 0, self.width, self.height, false, self.panel:GetAlpha())
	end

	return success
end

function SURFACE:Remove()
	if (self.removed) then return end

	self.removed = true
	ix.worldPanel.surfaces[self] = nil
	self:Blur()
	self.cursor:Remove()

	if (!self.plane and IsValid(self.entity) and self.entity:GetSubMaterial(self.submaterial) == self.materialName) then
		self.entity:SetSubMaterial(self.submaterial, self.previousMaterial)
	end

	if (IsValid(self.panel)) then
		local previous = self.previousPanel
		self.panel.ixWorldPanelSurface = nil
		self.panel:SetPos(previous.x, previous.y)
		self.panel:SetSize(previous.width, previous.height)
		self.panel:SetPaintedManually(previous.manual)
		self.panel:SetMouseInputEnabled(previous.mouse)
		self.panel:SetKeyboardInputEnabled(previous.keyboard)

		if (self.ownsPanel) then
			self.panel:Remove()
		end
	end

	for _, stage in ipairs(self.effects or EMPTY_EFFECTS) do
		if (stage.coverageMesh) then
			stage.coverageMesh:Destroy()
			stage.coverageMesh = nil
		end
	end

	self.resource.inUse = false

	if (self.compositionResource) then
		self.compositionResource.inUse = false
	end

	for _, resource in ipairs(self.effectResources or EMPTY_EFFECTS) do
		resource.inUse = false
	end
end

ix.meta.worldPanelSurface = SURFACE
