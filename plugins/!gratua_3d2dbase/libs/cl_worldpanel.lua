ix.worldPanel = ix.worldPanel or {}
ix.worldPanel.surfaces = ix.worldPanel.surfaces or {}
ix.worldPanel.resources = ix.worldPanel.resources or {}
ix.worldPanel.MAX_RESOURCES = 32
ix.worldPanel.MAX_PIXELS = 67108864
ix.worldPanel.MIN_TEXTURE_SIZE = 64
ix.worldPanel.MAX_CANVAS_SIZE = 2048
ix.worldPanel.MAX_ATLAS_SIZE = 4096
ix.worldPanel.MAX_SUBMATERIAL = 31
ix.worldPanel.MIN_UV_SPAN = 0.000001
ix.worldPanel.TEXTURE_FLAGS = 12
ix.worldPanel.MAX_EFFECTS = 4
ix.worldPanel.MAX_EFFECT_TARGETS = 2
ix.worldPanel.MAX_EFFECT_PARAMETERS = 32
ix.worldPanel.MAX_CURVATURE = 0.5
ix.worldPanel.CRT_PARAMETERS = {
	grille = true,
	scanDensity = true,
	barrel = true,
	vignette = true,
	bloomGain = true,
	bloomRadius = true,
	rollStrength = true,
	rollSpeed = true,
	convergence = true,
	quantize = true,
	scanGlow = true,
	rampEnable = true,
	time = true,
	intensity = true,
	scanPitch = true
}
ix.worldPanel.mouseButtons = ix.worldPanel.mouseButtons or {}
ix.worldPanel.MOUSE_CODES = {MOUSE_LEFT, MOUSE_RIGHT, MOUSE_MIDDLE}
ix.worldPanel.DEFAULT_DRAW_DISTANCE = 512
ix.worldPanel.MAX_DRAW_DISTANCE = 8192
ix.worldPanel.MAX_VIEW_FOV = 180

function ix.worldPanel.ClampNumber(value, fallback, minimum, maximum)
	value = tonumber(value)

	if (!value or value != value or value == math.huge or value == -math.huge) then
		return fallback
	end

	return math.Clamp(value, minimum, maximum)
end

function ix.worldPanel.TextureSize(size)
	local result = ix.worldPanel.MIN_TEXTURE_SIZE

	while (result < size) do
		result = result * 2
	end

	return result
end

function ix.worldPanel.ResolveSubmaterial(materials, value)
	if (isstring(value)) then
		for index = 1, #materials do
			if (materials[index] == value) then
				return index - 1
			end
		end

		return nil, "material path is not present on the model"
	end

	if (!isnumber(value) or value != math.floor(value)
		or value < 0 or value > ix.worldPanel.MAX_SUBMATERIAL or !materials[value + 1]) then
		return nil, "submaterial must be an existing zero-based model slot"
	end

	return value
end

local function CreatePlaneMaterial(texture)
	return CreateMaterial(texture:GetName().."_Plane", "UnlitGeneric", {
		["$basetexture"] = texture:GetName(),
		["$translucent"] = 1,
		["$vertexalpha"] = 1,
		["$vertexcolor"] = 1,
		["$ignorez"] = 0
	})
end

local function CreateCoverageMaterial(texture)
	return CreateMaterial(texture:GetName().."_Coverage", "UnlitGeneric", {
		["$basetexture"] = texture:GetName(),
		["$alphatest"] = 1,
		["$alphatestreference"] = 0.5 / 255,
		["$nocull"] = 1,
		["$ignorez"] = 1
	})
end

function ix.worldPanel.Acquire(width, height)
	local textureWidth = ix.worldPanel.TextureSize(width)
	local textureHeight = ix.worldPanel.TextureSize(height)
	local pixels = textureWidth * textureHeight
	local totalPixels = 0
	local resources = ix.worldPanel.resources

	for index = 1, #resources do
		local resource = resources[index]

		if (!resource.inUse and resource.width == textureWidth and resource.height == textureHeight) then
			resource.planeMaterial = resource.planeMaterial or CreatePlaneMaterial(resource.texture)
			resource.coverageMaterial = resource.coverageMaterial or CreateCoverageMaterial(resource.texture)
			resource.inUse = true

			return resource
		end

		totalPixels = totalPixels + resource.width * resource.height
	end

	if (#resources >= ix.worldPanel.MAX_RESOURCES or totalPixels + pixels > ix.worldPanel.MAX_PIXELS) then
		return nil, "render target pool budget exhausted"
	end

	local name = "ixWorldPanelRT_"..(#resources + 1).."_"..textureWidth.."x"..textureHeight
	local texture = GetRenderTargetEx(
		name,
		textureWidth,
		textureHeight,
		RT_SIZE_LITERAL,
		MATERIAL_RT_DEPTH_SEPARATE,
		ix.worldPanel.TEXTURE_FLAGS,
		0,
		IMAGE_FORMAT_BGRA8888
	)
	local resource = {
		width = textureWidth,
		height = textureHeight,
		texture = texture,
		material = CreateMaterial(name.."_Material", "UnlitGeneric", {
			["$basetexture"] = texture:GetName(),
			["$model"] = 1
		}),
		planeMaterial = CreatePlaneMaterial(texture),
		coverageMaterial = CreateCoverageMaterial(texture),
		inUse = true
	}
	resources[#resources + 1] = resource

	return resource
end

function ix.worldPanel.AcquireCanvas(width, height, effectCount, backdrop, atlasWidth, atlasHeight)
	local textureWidth = ix.worldPanel.TextureSize(width)
	local textureHeight = ix.worldPanel.TextureSize(height)
	local compose = backdrop != nil or atlasWidth != nil or atlasHeight != nil
	local sizes = {}
	for index = 1, 1 + math.min(effectCount, ix.worldPanel.MAX_EFFECT_TARGETS) do
		sizes[index] = {width = textureWidth, height = textureHeight}
	end

	if (compose) then
		sizes[#sizes + 1] = {
			width = ix.worldPanel.TextureSize(atlasWidth or textureWidth),
			height = ix.worldPanel.TextureSize(atlasHeight or textureHeight)
		}
	end

	local requested = {}
	for _, size in ipairs(sizes) do
		local key = size.width.."x"..size.height
		local requirement = requested[key] or {width = size.width, height = size.height, count = 0}
		requirement.count = requirement.count + 1
		requested[key] = requirement
	end

	local totalPixels = 0
	for _, resource in ipairs(ix.worldPanel.resources) do
		totalPixels = totalPixels + resource.width * resource.height
		local requirement = requested[resource.width.."x"..resource.height]
		if (!resource.inUse and requirement) then
			requirement.count = requirement.count - 1
		end
	end

	local needed, neededPixels = 0, 0
	for _, requirement in pairs(requested) do
		local count = math.max(requirement.count, 0)
		needed = needed + count
		neededPixels = neededPixels + count * requirement.width * requirement.height
	end

	if (#ix.worldPanel.resources + needed > ix.worldPanel.MAX_RESOURCES
		or totalPixels + neededPixels > ix.worldPanel.MAX_PIXELS) then
		return nil, "render target pool budget exhausted"
	end

	local result = {}
	for index, size in ipairs(sizes) do
		local resource, err = ix.worldPanel.Acquire(size.width, size.height)
		if (!resource) then
			for _, acquired in ipairs(result) do
				acquired.inUse = false
			end

			return nil, err
		end

		result[index] = resource
	end

	local composition = compose and table.remove(result) or nil
	local resource = table.remove(result, 1)
	if (composition and backdrop) then
		composition.backdropMaterial = composition.backdropMaterial or CreateMaterial(
			composition.texture:GetName().."_Backdrop",
			"UnlitGeneric",
			{["$basetexture"] = "color/white"}
		)
		composition.backdropMaterial:SetTexture("$basetexture", backdrop)
	end

	return resource, result, composition
end

function ix.worldPanel.ResolveUV(value)
	if (value == nil) then return {left = 0, top = 0, right = 1, bottom = 1} end
	if (!istable(value)) then return nil, "UV rectangle must be a table" end

	local result = {}
	for _, key in ipairs({"left", "top", "right", "bottom"}) do
		local bound = value[key]
		if (!isnumber(bound) or bound != bound or bound < 0 or bound > 1) then
			return nil, "UV bounds must be finite numbers between 0 and 1"
		end

		result[key] = bound
	end

	if (result.right - result.left < ix.worldPanel.MIN_UV_SPAN
		or result.bottom - result.top < ix.worldPanel.MIN_UV_SPAN) then
		return nil, "UV rectangle spans must be at least "..ix.worldPanel.MIN_UV_SPAN
	end

	return result
end

function ix.worldPanel.IsFiniteNumber(value)
	return isnumber(value) and value == value and value != math.huge and value != -math.huge
end

function ix.worldPanel.ResolveTint(value)
	if (value == nil) then return Color(255, 255, 255) end
	if (!istable(value)) then return nil, "tint must be an RGB color" end

	for _, key in ipairs({"r", "g", "b"}) do
		local channel = value[key]
		if (!ix.worldPanel.IsFiniteNumber(channel) or channel < 0 or channel > 255) then
			return nil, "tint channels must be finite numbers between 0 and 255"
		end
	end

	if (value.a != nil and value.a != 255) then return nil, "tint alpha must be 255" end

	return Color(value.r, value.g, value.b)
end

function ix.worldPanel.ResolveEffectParameters(value)
	if (value == nil) then return {} end
	if (!istable(value)) then return nil, "effect parameters must be a table" end

	local result = {}
	local count = 0
	for key, parameter in pairs(value) do
		count = count + 1

		if (count > ix.worldPanel.MAX_EFFECT_PARAMETERS) then return nil, "too many effect parameters" end

		if (!ix.worldPanel.CRT_PARAMETERS[key] or !ix.worldPanel.IsFiniteNumber(parameter)) then
			return nil, "effect parameters must be supported finite numeric CRT parameters"
		end

		if (key == "scanPitch" and parameter <= 0) then return nil, "scanPitch must be positive" end
		if (key == "rampEnable" and parameter != 0) then return nil, "CRT ramps are not supported on world panels" end

		result[key] = parameter
	end

	return result
end

function ix.worldPanel.ResolveEffects(effects, curvature)
	if (curvature != nil and (!ix.worldPanel.IsFiniteNumber(curvature)
		or curvature < 0 or curvature > ix.worldPanel.MAX_CURVATURE)) then
		return nil, "curvature must be a finite number between 0 and "..ix.worldPanel.MAX_CURVATURE
	end

	if (isstring(effects)) then
		effects = {{unit = effects, preset = "ui"}}
	end

	if (effects == nil) then
		effects = {}
	end

	if (!istable(effects)) then return nil, "effects must be a stage array or CRT shorthand" end

	local count = 0
	for key in pairs(effects) do
		count = count + 1

		if (count > ix.worldPanel.MAX_EFFECTS) then return nil, "too many effect stages" end

		if (!isnumber(key) or key != math.floor(key) or key < 1 or key > ix.worldPanel.MAX_EFFECTS) then
			return nil, "effects must be a dense stage array"
		end
	end

	local result = {}
	for index = 1, count do
		local stage = effects[index]
		if (!istable(stage) or stage.unit != "crt") then
			return nil, "only the stateless CRT panel unit is supported"
		end

		for key in pairs(stage) do
			if (key != "unit" and key != "preset" and key != "overrides") then
				return nil, "effect stages accept only unit, preset and overrides"
			end
		end

		local preset = stage.preset
		if (preset != nil and !isstring(preset) and !istable(preset)) then
			return nil, "effect preset must be a name or parameter table"
		end

		local shader = ix.shader
		if (shader and shader.units and shader.units.crt and !shader.units.crt.panel) then
			return nil, "CRT must be a panel shader unit"
		end

		if (isstring(preset)) then
			if (#preset > ix.worldPanel.MAX_EFFECT_PARAMETERS or !preset:match("^[%w_]+$")) then
				return nil, "invalid effect preset name"
			end

			if (shader and isfunction(shader.GetPreset)) then
				preset = shader.GetPreset("crt", preset)
				if (!preset) then return nil, "unknown CRT preset" end
			end
		end

		local err
		if (!isstring(preset)) then
			preset, err = ix.worldPanel.ResolveEffectParameters(preset)
			if (!preset) then return nil, err end
		end

		local overrides
		overrides, err = ix.worldPanel.ResolveEffectParameters(stage.overrides)
		if (!overrides) then return nil, err end

		result[index] = {
			unit = "crt",
			preset = preset,
			overrides = overrides,
			scratch = {}
		}
	end

	if (curvature != nil) then
		if (#result == 0) then
			local err
			result, err = ix.worldPanel.ResolveEffects("crt")
			if (!result) then return nil, err end
		end

		result[1].overrides.barrel = curvature
	end

	return result
end

function ix.worldPanel.Attach(entity, panel, data)
	if (!IsValid(entity) or !IsValid(panel) or !istable(data)) then
		return nil, "valid entity, panel and configuration required"
	end

	if ((data.flipX != nil and !isbool(data.flipX)) or (data.flipY != nil and !isbool(data.flipY))) then
		return nil, "flipX and flipY must be booleans"
	end

	local parent = panel:GetParent()
	if (IsValid(parent) and parent != vgui.GetWorldPanel()) then
		return nil, "world panels require a top-level panel"
	end

	if (panel.ixWorldPanelSurface) then
		return nil, "panel already has a surface"
	end

	local canBind, bindError = ix.meta.worldPanelCursor:CanBindTree(panel)
	if (!canBind) then return nil, bindError end

	local effects, effectError = ix.worldPanel.ResolveEffects(data.effects, data.curvature)
	if (!effects) then return nil, effectError end

	local tint, tintError = ix.worldPanel.ResolveTint(data.tint)
	if (!tint) then return nil, tintError end

	local plane = data.submaterial == nil
	local submaterial, err
	if (plane) then
		if (data.effects == nil and data.curvature == nil and data.flipX == nil and data.flipY == nil) then
			return nil, "plane capture requires effects, curvature or flips"
		end

		if (!isvector(data.pos) or !isangle(data.ang) or !ix.worldPanel.IsFiniteNumber(data.res)
			or data.res <= 0) then
			return nil, "plane capture requires pos, ang and a positive finite res"
		end

		for _, component in ipairs({data.pos.x, data.pos.y, data.pos.z, data.ang.p, data.ang.y, data.ang.r}) do
			if (!ix.worldPanel.IsFiniteNumber(component)) then return nil, "plane transform must be finite" end
		end

		if (data.uv != nil) then return nil, "atlas UV rectangles require a submaterial surface" end
		if (data.atlasWidth != nil or data.atlasHeight != nil) then
			return nil, "atlas dimensions require a submaterial surface"
		end
	else
		submaterial, err = ix.worldPanel.ResolveSubmaterial(entity:GetMaterials(), data.submaterial)
		if (submaterial == nil) then return nil, err end
	end

	local uv
	uv, err = ix.worldPanel.ResolveUV(data.uv)
	if (!uv) then return nil, err end

	for panelSurface in pairs(ix.worldPanel.surfaces) do
		if (!plane and panelSurface.entity == entity and panelSurface.submaterial == submaterial) then
			return nil, "submaterial already has a surface"
		end
	end

	local width = data.width or panel:GetWide()
	local height = data.height or panel:GetTall()

	for _, size in ipairs({width, height}) do
		if (!isnumber(size) or size != size or size < 1 or size > ix.worldPanel.MAX_CANVAS_SIZE) then
			return nil, "canvas dimensions must be between 1 and "..ix.worldPanel.MAX_CANVAS_SIZE
		end
	end

	for _, key in ipairs({"atlasWidth", "atlasHeight"}) do
		local size = data[key]
		if (size != nil and (!ix.worldPanel.IsFiniteNumber(size) or size != math.floor(size)
			or size < ix.worldPanel.MIN_TEXTURE_SIZE or size > ix.worldPanel.MAX_ATLAS_SIZE)) then
			return nil, "atlas dimensions must be integers between "..ix.worldPanel.MIN_TEXTURE_SIZE
				.." and "..ix.worldPanel.MAX_ATLAS_SIZE
		end
	end

	local backdrop, originalMaterial, originalMaterialName
	if (!plane) then
		originalMaterialName = entity:GetSubMaterial(submaterial)
		if (originalMaterialName == "") then
			originalMaterialName = entity:GetMaterials()[submaterial + 1]
		end

		local materialPath = originalMaterialName:sub(1, 1) == "!" and originalMaterialName:sub(2) or originalMaterialName
		originalMaterial = Material(materialPath)
		if (originalMaterial and isfunction(originalMaterial.GetTexture)
			and (!isfunction(originalMaterial.IsError) or !originalMaterial:IsError())) then
			backdrop = originalMaterial:GetTexture("$basetexture")
			if (backdrop and backdrop:IsError()) then
				backdrop = nil
			end
		end
	end

	local atlasWidth, atlasHeight = data.atlasWidth, data.atlasHeight
	if (!plane and data.tint != nil) then
		atlasWidth = atlasWidth or ix.worldPanel.TextureSize(math.floor(width))
		atlasHeight = atlasHeight or ix.worldPanel.TextureSize(math.floor(height))
	end

	local resource, effectResources, composition = ix.worldPanel.AcquireCanvas(
		math.floor(width),
		math.floor(height),
		#effects,
		backdrop,
		atlasWidth,
		atlasHeight
	)
	if (!resource) then return nil, effectResources end

	local panelSurface = ix.meta.worldPanelSurface:New(
		entity,
		panel,
		submaterial,
		resource,
		data,
		uv,
		effects,
		effectResources,
		composition,
		tint
	)
	panelSurface.originalMaterialName = originalMaterialName
	panelSurface.originalMaterial = originalMaterial
	panelSurface.backdropTexture = backdrop

	ix.worldPanel.surfaces[panelSurface] = true

	return panelSurface
end

function ix.worldPanel.GetFocused()
	if (IsValid(ix.worldPanel.uvEditor)) then return end

	local focused = ix.worldPanel.focused
	if (focused and focused:IsAvailable()) then
		return focused
	end

	local client = LocalPlayer()
	if (!IsValid(client)) then return end

	local entity = client:Get3D2DInteraction()
	if (IsValid(entity) and entity.GetCursorSurface) then
		return entity:GetCursorSurface()
	end
end

local cullViews = {}

function ix.worldPanel.GetCullView(current)
	local setup = render.GetViewSetup(current == true)
	if (!setup or !isvector(setup.origin)) then return end

	local angles = setup.angles
	local fov = setup.fov
	if (setup.ortho or setup.offcenter or !isangle(angles)
		or !isfunction(angles.Forward) or !isfunction(angles.Right) or !isfunction(angles.Up)
		or !ix.worldPanel.IsFiniteNumber(fov) or fov <= 0 or fov >= ix.worldPanel.MAX_VIEW_FOV) then
		return {origin = setup.origin}
	end

	local aspect = setup.aspect
	if (!ix.worldPanel.IsFiniteNumber(aspect) or aspect <= 0) then
		aspect = (setup.width or ScrW()) / (setup.height or ScrH())
	end

	if (!ix.worldPanel.IsFiniteNumber(aspect) or aspect <= 0) then return {origin = setup.origin} end

	local index = current == true and 1 or 2
	local cached = cullViews[index]
	local origin = setup.origin
	local near = ix.worldPanel.ClampNumber(setup.znear, 0, 0, math.huge)
	local far = ix.worldPanel.ClampNumber(setup.zfar, math.huge, near, math.huge)
	if (cached and cached.originX == origin.x and cached.originY == origin.y and cached.originZ == origin.z
		and cached.pitch == angles.p and cached.yaw == angles.y and cached.roll == angles.r
		and cached.fov == fov and cached.aspect == aspect and cached.near == near and cached.far == far) then
		return cached
	end

	local view = {
		origin = origin,
		originX = origin.x,
		originY = origin.y,
		originZ = origin.z,
		pitch = angles.p,
		yaw = angles.y,
		roll = angles.r,
		fov = fov,
		aspect = aspect,
		near = near,
		far = far
	}

	view.forward = angles:Forward()
	view.right = angles:Right()
	view.up = angles:Up()
	view.tanX = math.tan(math.rad(fov) * 0.5)
	view.tanY = view.tanX / aspect
	view.radiusX = math.sqrt(1 + view.tanX * view.tanX)
	view.radiusY = math.sqrt(1 + view.tanY * view.tanY)
	cullViews[index] = view

	return view
end

function ix.worldPanel.IsSphereVisible(view, x, y, z, radius)
	if (!view or !view.forward) then return true end

	x, y, z = x - view.origin.x, y - view.origin.y, z - view.origin.z
	local forward, right, up = view.forward, view.right, view.up
	local depth = x * forward.x + y * forward.y + z * forward.z
	if (depth + radius < view.near or depth - radius > view.far) then return false end

	local horizontal = math.abs(x * right.x + y * right.y + z * right.z)
	if (horizontal > depth * view.tanX + radius * view.radiusX) then return false end

	local vertical = math.abs(x * up.x + y * up.y + z * up.z)

	return vertical <= depth * view.tanY + radius * view.radiusY
end

function ix.worldPanel.IsPlaneVisible(view, position, angles, resolution, width, height, drawDistance)
	if (!view or !view.forward) then return true end

	local normal = angles:Up()
	local x, y, z = view.origin.x - position.x, view.origin.y - position.y, view.origin.z - position.z
	if (x * normal.x + y * normal.y + z * normal.z < 0) then return false end

	local forward, right = angles:Forward(), angles:Right()
	local halfWidth, halfHeight = width * resolution * 0.5, height * resolution * 0.5
	local centerX = position.x + forward.x * halfWidth + right.x * halfHeight
	local centerY = position.y + forward.y * halfWidth + right.y * halfHeight
	local centerZ = position.z + forward.z * halfWidth + right.z * halfHeight
	local radius = math.sqrt(halfWidth * halfWidth + halfHeight * halfHeight)

	if (drawDistance) then
		x, y, z = centerX - view.origin.x, centerY - view.origin.y, centerZ - view.origin.z
		local maximum = drawDistance + radius
		if (x * x + y * y + z * z > maximum * maximum) then return false end
	end

	return ix.worldPanel.IsSphereVisible(view, centerX, centerY, centerZ, radius)
end

local updatingView = false

local function UpdateSurfaces(focused, origin, now, view)
	for panelSurface in pairs(ix.worldPanel.surfaces) do
		panelSurface:Update(focused, origin, now, view)
		panelSurface:RecordShaderMask(view)
	end
end

function ix.worldPanel.UpdateView(current)
	if (updatingView or ix.worldPanel.painting) then return end

	local view = ix.worldPanel.GetCullView(current)
	local origin = view and view.origin or EyePos()
	updatingView = true

	local success, err = pcall(UpdateSurfaces, ix.worldPanel.GetFocused(), origin, RealTime(), view)
	updatingView = false

	if (!success) then
		ErrorNoHalt(tostring(err).."\n")
	end
end

function ix.worldPanel.Update()
	ix.worldPanel.UpdateView(false)
	local focused = ix.worldPanel.GetFocused()

	for index = 1, #ix.worldPanel.MOUSE_CODES do
		local code = ix.worldPanel.MOUSE_CODES[index]
		local down = input.IsMouseDown(code)
		local previous = ix.worldPanel.mouseButtons[code] == true
		ix.worldPanel.mouseButtons[code] = down

		if (focused and down != previous) then
			if (down) then
				focused:Press(code)
			else
				focused.cursor:Release(code)
			end
		end
	end
end
