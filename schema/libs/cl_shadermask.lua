ix.shadermask = ix.shadermask or {}

local REFERENCE = 0x60
local MIN_ALPHA = 25
local TEXTURE_FLAGS = 780

local records = {}
local targets = {}
local entities = {}
local count = 0
local entityCount = 0
local frame = -1
local stampedFrame = -1
local stampedCount = -1

ix.shadermask.REFERENCE = REFERENCE
ix.shadermask.MIN_ALPHA = MIN_ALPHA

function ix.shadermask.Reset()
	count = 0
	entityCount = 0
	stampedFrame = -1
	stampedCount = -1
end

local function Rollover()
	local current = FrameNumber()

	if (current != frame) then
		frame = current
		count = 0
		entityCount = 0
	end
end

function ix.shadermask.GetCount()
	return count + entityCount
end

function ix.shadermask.RecordEntity(entity, alpha)
	Rollover()

	if ((alpha or 255) <= MIN_ALPHA) then return end
	if (!IsValid(entity) or entity:IsWorld() or entity:GetNoDraw()) then return end

	for i = 1, entityCount do
		if (entities[i] == entity) then return end
	end

	entityCount = entityCount + 1
	entities[entityCount] = entity
end

function ix.shadermask.Record(origin, angles, scale, x, y, width, height, bIgnoreZ, alpha)
	Rollover()

	if ((alpha or 255) <= MIN_ALPHA) then return end
	if (!origin or !angles) then return end
	if ((scale or 0) <= 0 or (width or 0) <= 0 or (height or 0) <= 0) then return end
	if (!x or !y) then return end

	count = count + 1

	local record = records[count]
	if (!record) then
		record = {}
		records[count] = record
	end

	record.origin = origin
	record.angles = angles
	record.scale = scale
	record.x = x
	record.y = y
	record.width = width
	record.height = height
	record.ignoreZ = bIgnoreZ and true or false
	record.alpha = alpha or 255
	record.painter = nil
	record.panel = nil
	record.material = nil

	return record
end

function ix.shadermask.RecordPaint(origin, angles, scale, x, y, width, height, bIgnoreZ, alpha, painter, panel)
	if (!isfunction(painter) or !IsValid(panel)) then return end

	local record = ix.shadermask.Record(origin, angles, scale, x, y, width, height, bIgnoreZ, alpha)
	if (!record) then return end

	record.painter = painter
	record.panel = panel
end

local function Rasterize(record, index)
	record.material = nil

	if (!IsValid(record.panel)) then return end

	local width, height = math.ceil(record.width), math.ceil(record.height)
	local target = targets[index]

	if (!target or target.width != width or target.height != height) then
		local name = "ixShaderMaskAlpha_"..index.."_"..width.."x"..height
		local texture = GetRenderTargetEx(
			name,
			width,
			height,
			RT_SIZE_LITERAL,
			MATERIAL_RT_DEPTH_SEPARATE,
			TEXTURE_FLAGS,
			0,
			IMAGE_FORMAT_BGRA8888
		)

		target = {
			width = width,
			height = height,
			texture = texture,
			matrix = Matrix(),
			material = CreateMaterial(name.."_mask", "UnlitGeneric", {
				["$basetexture"] = texture:GetName(),
				["$alphatest"] = "1",
				["$alphatestreference"] = tostring((MIN_ALPHA + 1) / 255),
				["$vertexcolor"] = "1"
			})
		}

		targets[index] = target
	end

	local alphaMultiplier = surface.GetAlphaMultiplier()
	target.matrix:SetTranslation(Vector(-record.x, -record.y, 0))

	render.PushRenderTarget(target.texture)
	render.Clear(0, 0, 0, 0, true, true)
	render.SetStencilEnable(false)
	render.OverrideColorWriteEnable(true, true)
	render.OverrideAlphaWriteEnable(true, true)
	render.OverrideDepthEnable(true, false)
	render.OverrideBlend(
		true,
		BLEND_ONE,
		BLEND_ZERO,
		BLENDFUNC_ADD,
		BLEND_ONE,
		BLEND_ONE,
		BLENDFUNC_MAX
	)

	cam.Start2D()
	cam.PushModelMatrix(target.matrix)
	surface.SetAlphaMultiplier(record.alpha / 255)

	local ok, err = pcall(record.painter, record.panel, record.width, record.height)

	surface.SetAlphaMultiplier(alphaMultiplier)
	cam.PopModelMatrix()
	cam.End2D()

	render.SetStencilEnable(false)
	render.OverrideBlend(false)
	render.OverrideDepthEnable(false, false)
	render.OverrideAlphaWriteEnable(false, false)
	render.OverrideColorWriteEnable(false, false)
	render.PopRenderTarget()

	if (!ok) then
		ErrorNoHalt("[shadermask] "..tostring(err).."\n")

		return
	end

	record.material = target.material
end

local function StampEntities()
	if (entityCount < 1) then return end

	local drawModel = FindMetaTable("Entity").DrawModel
	cam.Start3D()

	for i = 1, entityCount do
		local entity = entities[i]
		if (!IsValid(entity) or entity:GetNoDraw()) then continue end

		local data = entity:GetTable()
		local previousDraw = rawget(data, "Draw")
		local previousTranslucent = rawget(data, "DrawTranslucent")
		local previousOverride = rawget(data, "RenderOverride")

		data.Draw = drawModel
		data.DrawTranslucent = drawModel
		entity.RenderOverride = nil

		local ok, err = pcall(drawModel, entity)

		data.Draw = previousDraw
		data.DrawTranslucent = previousTranslucent
		entity.RenderOverride = previousOverride

		if (!ok) then
			ErrorNoHalt("[shadermask] "..tostring(err).."\n")
		end
	end

	cam.End3D()
end

local function Stamp()
	Rollover()

	local total = count + entityCount
	if (total < 1) then return false end

	if (stampedFrame == frame and stampedCount == total) then return true end

	stampedFrame = frame
	stampedCount = total

	for i = 1, count do
		local record = records[i]
		if (record.painter) then
			Rasterize(record, i)
		end
	end

	render.SetStencilEnable(true)
	render.SetStencilWriteMask(0xFF)
	render.SetStencilTestMask(0xFF)
	render.SetStencilReferenceValue(REFERENCE)
	render.SetStencilCompareFunction(STENCIL_ALWAYS)
	render.SetStencilPassOperation(STENCIL_REPLACE)
	render.SetStencilFailOperation(STENCIL_KEEP)
	render.SetStencilZFailOperation(STENCIL_KEEP)

	render.OverrideColorWriteEnable(true, false)
	render.OverrideAlphaWriteEnable(true, false)
	render.OverrideDepthEnable(true, false)

	StampEntities()

	draw.NoTexture()
	surface.SetDrawColor(255, 255, 255, 255)

	for i = 1, count do
		local record = records[i]

		if (record.painter and !record.material) then continue end

		local bIgnoreZ = record.ignoreZ

		if (bIgnoreZ) then
			render.DepthRange(0, 0)
		end

		cam.Start3D2D(record.origin, record.angles, record.scale)
		if (bIgnoreZ) then
			cam.IgnoreZ(true)
		end

		if (record.material) then
			surface.SetMaterial(record.material)
			surface.DrawTexturedRect(record.x, record.y, record.width, record.height)
		else
			draw.NoTexture()
			surface.DrawRect(record.x, record.y, record.width, record.height)
		end

		if (bIgnoreZ) then
			cam.IgnoreZ(false)
		end
		cam.End3D2D()

		if (bIgnoreZ) then
			render.DepthRange(0, 1)
		end
	end

	render.OverrideDepthEnable(false, false)
	render.OverrideAlphaWriteEnable(false, false)
	render.OverrideColorWriteEnable(false, false)

	return true
end

ix.shadermask.Stamp = Stamp

function ix.shadermask.Begin()
	Rollover()

	if (count + entityCount < 1) then return false end

	Stamp()

	render.SetStencilEnable(true)
	render.SetStencilWriteMask(0xFF)
	render.SetStencilTestMask(0xFF)
	render.SetStencilReferenceValue(REFERENCE)
	render.SetStencilCompareFunction(STENCIL_NOTEQUAL)
	render.SetStencilPassOperation(STENCIL_KEEP)
	render.SetStencilFailOperation(STENCIL_KEEP)
	render.SetStencilZFailOperation(STENCIL_KEEP)

	return true
end

function ix.shadermask.Finish()
	render.SetStencilEnable(false)
end

function ix.shadermask.Suppressed()
	if (ix.focus and ix.focus.current) then return true end

	return hook.Run("ShouldSuppressScreenShaders") == true
end

hook.Add("PreDrawEffects", "ixShaderMaskStamp", function()
	if (Stamp()) then
		render.SetStencilEnable(false)
	end
end)
