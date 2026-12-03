local PLUGIN = PLUGIN
local previousPreRender = PLUGIN.PreRender
local previousPostDrawEffects = PLUGIN.PostDrawEffects

ix.colorgrade = ix.colorgrade or {}
ix.colorgrade.renderOwner = ix.colorgrade.renderOwner or {}

local ATLAS_SIZE = 512
local TILE_SIZE = 64
local TILES_PER_ROW = 8
local PREVIEW_SIZE = 1024
local SCOPE_WIDTH = 128
local SCOPE_HEIGHT = 64
local VECTOR_SIZE = 64
local PREVIEW_CUBE_SIZE = 17
local FINAL_CUBE_SIZE = 33
local MAX_THUMBNAILS = 8
local BAKE_SECONDS = 0.0015
local BAKE_BATCH = 192
local BAKE_SETTLE_SECONDS = 0.08
local REFINE_SECONDS = 0.35
local SCOPE_INTERVAL = 0.25
local GRAIN_TICKS_PER_SECOND = 24
local GRAIN_PHASE_STEPS = 1024
local GRAIN_TICK_MIDPOINT = 0.5

local PRESENTATION_PARAMETERS = {
	clarity = true,
	sharpen = true,
	vignette = true,
	vignetteMidpoint = true,
	vignetteFeather = true,
	grain = true,
	grainSize = true,
	strength = true
}

local state = {
	version = false,
	slots = {},
	active = nil,
	pending = nil,
	requested = true,
	sourceReady = false,
	captureFrame = -1,
	frame = -1,
	nextScopes = 0,
	scopes = nil,
	busy = false,
	error = nil,
	failures = {},
	diagnostics = {},
	restorePending = ix.colorgrade.renderOwner.restorePending or {},
	quarantine = ix.colorgrade.renderOwner.quarantine,
	tracked = nil,
	trackedGeneration = nil,
	trackedRevision = nil,
	changed = 0,
	thumbnailClock = 0
}

ix.colorgrade.renderOwner.state = state
ix.colorgrade.renderOwner.restorePending = state.restorePending
state.targetContext = {}
state.uploadContext = {}
state.worldContext = {}
state.scopeContext = {}

local vertex = Vector()
local constants = {}
local channels = {"red", "green", "blue"}
local components = {"x", "y", "z", "w"}
local constantKeys = {}

for index = 1, 16 do
	constantKeys[index] = "$c"..math.floor((index - 1) / 4).."_"..components[(index - 1) % 4 + 1]
end

local function SetFailure(stage, failed)
	state.failures[stage] = failed and true or nil
	state.error = next(state.failures) and "gradeRenderError" or nil
end

local function DrawRectangle(mat, x, y, width, height, alphaOwner)
	local du, dv = 0.5 / mat:Width(), 0.5 / mat:Height()
	surface.SetDrawColor(255, 255, 255, 255)
	surface.SetMaterial(mat)

	if (alphaOwner) then
		alphaOwner.blended = true
		render.OverrideBlend(
			true,
			BLEND_ONE,
			BLEND_ZERO,
			BLENDFUNC_ADD,
			BLEND_ZERO,
			BLEND_ONE,
			BLENDFUNC_ADD
		)
	end

	surface.DrawTexturedRectUV(
		x,
		y,
		width,
		height,
		-du / (1 - 2 * du),
		-dv / (1 - 2 * dv),
		(1 - du) / (1 - 2 * du),
		(1 - dv) / (1 - 2 * dv)
	)
end

local function SelectedDocument()
	local session = ix.colorgrade.session

	if (session and session.preview) then
		return session:GetDocument(), session
	end

	return ix.colorgrade.published, session
end

local function Texture(name, width, height, format)
	return GetRenderTargetEx(
		"ixColorGrade_"..state.version.."_"..name,
		width,
		height,
		RT_SIZE_LITERAL,
		MATERIAL_RT_DEPTH_NONE,
		bit.bor(4, 8, 256, 512),
		0,
		format
	)
end

local function CreateGradeMaterial(name, source, lut)
	return CreateMaterial(
		"ixColorGrade_"..state.version.."_rgba_"..name,
		"screenspace_general",
		{
			["$pixshader"] = ix.shader.PixShader("colorgrade"),
			["$vertexshader"] = ix.shader.VertexShader(),
			["$basetexture"] = source,
			["$texture1"] = lut,
			["$texture2"] = "color/white",
			["$texture3"] = "color/white",
			["$vertextransform"] = "1",
			["$vertexcolor"] = "0",
			["$nocull"] = "1",
			["$ignorez"] = "1",
			["$writealpha"] = "1",
			["$writedepth"] = "0",
			["$copyalpha"] = "1",
			["$alpha_blend"] = "0",
			["$linearwrite"] = "1",
			["$linearread_basetexture"] = "1",
			["$linearread_texture1"] = "1",
			["$linearread_texture2"] = "1",
			["$linearread_texture3"] = "1"
		}
	)
end

local function Initialize()
	if (!ix.shader or !ix.shader.IsReady() or !ix.shader.PixShader("colorgrade")) then
		return false
	end

	if (state.version == ix.shader.packVersion) then return true end

	state.version = ix.shader.packVersion
	state.slots = {}
	state.active = nil
	state.pending = nil
	state.tracked = nil
	state.trackedGeneration = nil
	state.trackedRevision = nil
	state.previewCopy = nil
	state.previewCopyConstants = nil
	state.sourceReady = false
	state.scopes = nil
	state.error = nil
	table.Empty(state.failures)
	table.Empty(state.diagnostics)
	state.source = Texture("source", PREVIEW_SIZE, PREVIEW_SIZE, IMAGE_FORMAT_BGRA8888)
	state.graded = Texture("graded", PREVIEW_SIZE, PREVIEW_SIZE, IMAGE_FORMAT_BGRA8888)
	state.scopeTexture = Texture("scopes", SCOPE_WIDTH, SCOPE_HEIGHT, IMAGE_FORMAT_BGRA8888)
	state.copy = CreateGradeMaterial("copy", "_rt_FullFrameFB", "color/white")
	state.scopeCopy = CreateGradeMaterial("scopeCopy", state.graded:GetName(), "color/white")
	state.upload = CreateMaterial(
		"ixColorGrade_"..state.version.."_upload",
		"screenspace_general",
		{
			["$pixshader"] = ix.shader.PixShader("colorgrade_upload"),
			["$vertexshader"] = ix.shader.VertexShader("gratua_colorgrade_upload"),
			["$basetexture"] = "color/white",
			["$vertextransform"] = "1",
			["$vertexcolor"] = "0",
			["$tcsize0"] = "4",
			["$nocull"] = "1",
			["$ignorez"] = "1",
			["$writealpha"] = "1",
			["$writedepth"] = "0",
			["$alpha_blend"] = "0",
			["$linearwrite"] = "1",
			["$linearread_basetexture"] = "1"
		}
	)

	return true
end

local function Slot(index)
	local cached = state.slots[index]
	if (cached) then return cached end

	local lut = Texture("lut"..index, ATLAS_SIZE, ATLAS_SIZE, IMAGE_FORMAT_RGBA16161616F)
	cached = {
		index = index,
		texture = lut,
		world = CreateGradeMaterial("world"..index, "_rt_FullFrameFB", lut:GetName()),
		preview = CreateGradeMaterial("preview"..index, state.source:GetName(), lut:GetName()),
		worldConstants = {},
		previewConstants = {},
		size = PREVIEW_CUBE_SIZE,
		ready = false
	}
	state.slots[index] = cached

	return cached
end

local function GrainPhaseTime()
	local tick = math.floor(RealTime() * GRAIN_TICKS_PER_SECOND) % GRAIN_PHASE_STEPS

	return (tick + GRAIN_TICK_MIDPOINT) / GRAIN_TICKS_PER_SECOND
end

local function SetConstants(mat, cache, document, mode, split, width, height, cubeSize)
	local params = document and document.params
	local enabled = document and document.enabled and params
	local strength = enabled and (params.strength or 100) * 0.01 or 0
	constants[1] = mode == "original" and 0 or mode == "split" and 2 or 1
	constants[2] = cubeSize or PREVIEW_CUBE_SIZE
	constants[3] = strength
	constants[4] = math.Clamp(tonumber(split) or 0.5, 0, 1)
	constants[5] = params and (params.clarity or 0) * 0.01 or 0
	constants[6] = params and (params.sharpen or 0) * 0.01 or 0
	constants[7] = params and (params.vignette or 0) * 0.01 or 0
	constants[8] = params and (params.vignetteMidpoint or 0.6) or 0.6
	constants[9] = params and (params.vignetteFeather or 0.5) or 0.5
	constants[10] = params and (params.grain or 0) * 0.01 or 0
	constants[11] = params and (params.grainSize or 1) or 1
	constants[12] = constants[10] > 0 and GrainPhaseTime() or 0
	constants[13] = state.aspect or (ScrW() / math.max(ScrH(), 1))
	constants[14] = width
	constants[15] = height
	constants[16] = 0

	for index = 1, 16 do
		if (cache[index] != constants[index]) then
			mat:SetFloat(constantKeys[index], constants[index])
			cache[index] = constants[index]
		end
	end
end

local copyConstants = {}
local scopeCopyConstants = {}

local function Quarantine(context, name, err)
	local quarantine = state.quarantine or {}
	quarantine[context.stage..":"..name] = tostring(err)
	state.quarantine = quarantine
	ix.colorgrade.renderOwner.quarantine = quarantine
end

local function PrepareContext(context, stage)
	context.stage = stage
	context.cleanupErrors = context.cleanupErrors or {}
	table.Empty(context.cleanupErrors)
	context.oldAlpha, context.oldRed, context.oldSurfaceAlpha = nil, nil, nil
	context.pushed, context.camera, context.begun, context.masked = false, false, false, false
	context.blended = false
end

local function SaveRenderState(context)
	context.oldAlpha = render.GetBlend()
	context.oldRed, context.oldGreen, context.oldBlue = render.GetColorModulation()
	context.oldSurfaceAlpha = surface.GetAlphaMultiplier()
end

local function RestoreValue(context, name, callback, ...)
	local ok, err = pcall(callback, ...)
	if (ok) then return true end

	context.cleanupErrors[name] = tostring(err)
	ok, err = pcall(callback, ...)

	if (!ok) then
		context.cleanupErrors[name.."Retry"] = tostring(err)
		state.restorePending[context] = true

		return false
	end

	return true
end

local function RestoreRenderState(context)
	state.restorePending[context] = nil

	if (context.blended and RestoreValue(context, "blendOverride", render.OverrideBlend, false)) then
		context.blended = false
	end

	RestoreValue(context, "alphaWrite", render.OverrideAlphaWriteEnable, false, false)
	RestoreValue(context, "depth", render.OverrideDepthEnable, false, false)

	if (context.oldAlpha != nil) then
		RestoreValue(context, "blend", render.SetBlend, context.oldAlpha)
	end

	if (context.oldRed != nil) then
		RestoreValue(
			context,
			"modulation",
			render.SetColorModulation,
			context.oldRed,
			context.oldGreen,
			context.oldBlue
		)
	end

	if (context.oldSurfaceAlpha != nil) then
		RestoreValue(context, "surfaceAlpha", surface.SetAlphaMultiplier, context.oldSurfaceAlpha)
	end
end

local function ReleaseOwned(context, key, callback)
	local owned = context[key]
	context[key] = false
	if (!owned) then return end

	if (owned != true) then
		Quarantine(context, key, "acquisition outcome unknown")

		return
	end

	local ok, err = pcall(callback)

	if (!ok) then
		context.cleanupErrors[key] = tostring(err)
		Quarantine(context, key, err)
	end
end

local function FinishPass(context, ok, err)
	ReleaseOwned(context, "begun", mesh.End)
	RestoreRenderState(context)
	ReleaseOwned(context, "camera", cam.End2D)
	ReleaseOwned(context, "pushed", render.PopRenderTarget)
	ReleaseOwned(context, "masked", ix.shadermask and ix.shadermask.Finish)
	local failed = !ok or next(context.cleanupErrors) != nil or state.quarantine != nil
	SetFailure(context.stage, failed)

	if (failed) then
		local details = {worker = !ok and tostring(err) or nil, cleanup = {}}

		for key, value in pairs(context.cleanupErrors) do
			details.cleanup[key] = value
		end

		state.diagnostics[context.stage] = details
		ErrorNoHalt("[colorgrade] "..context.stage..": "..tostring(err or next(context.cleanupErrors)).."\n")
	else
		state.diagnostics[context.stage] = nil
	end

	return !failed
end

local function RecoverRenderState()
	if (state.quarantine) then return false end

	for context in pairs(state.restorePending) do
		RestoreRenderState(context)
	end

	return next(state.restorePending) == nil
end

local function TargetWorker(context)
	SaveRenderState(context)
	context.pushed = "attempting"
	render.PushRenderTarget(context.target)
	context.pushed = true
	context.camera = "attempting"
	cam.Start2D()
	context.camera = true
	render.SetBlend(1)
	render.SetColorModulation(1, 1, 1)
	surface.SetAlphaMultiplier(1)
	render.OverrideDepthEnable(true, false)
	render.OverrideAlphaWriteEnable(true, true)
	DrawRectangle(context.material, 0, 0, context.width, context.height)
end

local function DrawToTarget(target, mat, width, height)
	local context = state.targetContext
	PrepareContext(context, target:GetName())
	context.target, context.material = target, mat
	context.width, context.height = width, height
	local ok, err = pcall(TargetWorker, context)

	return FinishPass(context, ok, err)
end

local function MatchingSlot(document)
	if (!document) then return nil end

	local best

	for index = 1, 2 do
		local candidate = state.slots[index]

		if (candidate and candidate.ready and (!best or candidate.size > best.size)
		and !document:HasColorChangesFrom(candidate.document)) then
			best = candidate
		end
	end

	return best
end

local function PreviewSlot(document, session)
	local matching = MatchingSlot(document)
	if (matching) then return matching, document end

	local active = state.active

	if (!document or !document.enabled or (document.params.strength or 100) <= 0
	or !session or session.closed or !session.preview
	or !session.id or !rawequal(session:GetDocument(), document)
	or !active or !active.ready or active.ownerID != session.id
	or !rawequal(active.source, document)) then
		return nil, document
	end

	return active, active.presentation
end

local function RequestBake(document, target, size, thumbnail, ownerID)
	local snapshot = document:Clone()
	local presentation = {enabled = snapshot.enabled, params = {}}

	for key in pairs(PRESENTATION_PARAMETERS) do
		presentation.params[key] = snapshot.params[key]
	end

	snapshot.enabled = true
	snapshot.params.strength = 100
	target.ready = false
	target.job = {
		document = snapshot,
		presentation = presentation,
		ownerID = ownerID,
		source = document,
		size = size,
		cursor = 0,
		requested = RealTime(),
		thumbnail = thumbnail,
		values = {}
	}

	return target
end

local function PrepareLive()
	local document, session = SelectedDocument()
	if (!document or !document.params) then return end

	local matching = MatchingSlot(document)
	if (matching) then
		state.active = matching
	end

	local generation = session and session.preview and session.generation or false
	local ownerID = session and session.preview and session.id or false
	local revision = ix.colorgrade.revision
	local changed = state.tracked != document or state.trackedGeneration != generation
		or state.trackedRevision != revision

	if (changed) then
		state.tracked = document
		state.trackedGeneration = generation
		state.trackedRevision = revision
		state.changed = RealTime()
	end

	local pending = state.pending and state.pending.job

	if (state.pending and !pending) then
		state.pending = nil
	end

	if (changed or !pending) then
		local comparison = pending and pending.document or state.active and state.active.document

		if (document:HasColorChangesFrom(comparison)
		and (!pending or pending.cursor == 0 or pending.size == FINAL_CUBE_SIZE)) then
			local target = Slot(state.active and state.active.index == 1 and 2 or 1)
			local requested = pending and pending.size == PREVIEW_CUBE_SIZE and pending.requested
			state.pending = RequestBake(document, target, PREVIEW_CUBE_SIZE, false, ownerID)
			state.pending.job.requested = requested or state.pending.job.requested
		end
	end

	if (state.active and !state.pending and state.active.size < FINAL_CUBE_SIZE
	and RealTime() - state.changed > REFINE_SECONDS) then
		local target = Slot(state.active.index == 1 and 2 or 1)
		state.pending = RequestBake(document, target, FINAL_CUBE_SIZE, false, ownerID)
	end
end

local function EmitVertex(x, y, red, green, blue)
	vertex:SetUnpacked(x, y, 0)
	mesh.Position(vertex)
	mesh.TexCoord(0, red, green, blue, 1)
	mesh.AdvanceVertex()
end

local function UploadWorker(context)
	SaveRenderState(context)
	local values = context.values
	context.pushed = "attempting"
	render.PushRenderTarget(context.target.texture)
	context.pushed = true
	context.camera = "attempting"
	cam.Start2D()
	context.camera = true
	render.SetBlend(1)
	render.SetColorModulation(1, 1, 1)
	render.OverrideDepthEnable(true, false)
	render.OverrideAlphaWriteEnable(true, true)
	render.SetMaterial(state.upload)
	context.begun = "attempting"
	mesh.Begin(MATERIAL_QUADS, #values / 5)
	context.begun = true

	for index = 1, #values, 5 do
		local x, y = values[index], values[index + 1]
		local red, green, blue = values[index + 2], values[index + 3], values[index + 4]
		EmitVertex(x, y, red, green, blue)
		EmitVertex(x + 1, y, red, green, blue)
		EmitVertex(x + 1, y + 1, red, green, blue)
		EmitVertex(x, y + 1, red, green, blue)
	end
end

local function UploadBatch(target)
	local job = target.job
	local values = job.values
	local count = #values / 5
	if (count == 0) then return true end

	local context = state.uploadContext
	PrepareContext(context, target.texture:GetName())
	context.target, context.values = target, values
	local ok, err = pcall(UploadWorker, context)
	ok = FinishPass(context, ok, err)
	table.Empty(values)

	if (!ok) then
		target.job = nil
	end

	return ok
end

local function Bake(target, deadline)
	local job = target.job
	if (!job) then return end

	local size = job.size
	local plane = size * size
	local total = plane * size
	local values = job.values
	local batch = 0

	while (job.cursor < total and batch < BAKE_BATCH and SysTime() < deadline) do
		local cursor = job.cursor
		local red = cursor % size
		local green = math.floor(cursor / size) % size
		local blue = math.floor(cursor / plane)
		local r, g, b = job.document:Evaluate(red / (size - 1), green / (size - 1), blue / (size - 1))
		values[#values + 1] = blue % TILES_PER_ROW * TILE_SIZE + red
		values[#values + 1] = math.floor(blue / TILES_PER_ROW) * TILE_SIZE + green
		values[#values + 1] = r
		values[#values + 1] = g
		values[#values + 1] = b
		job.cursor = cursor + 1
		batch = batch + 1
	end

	if (!UploadBatch(target)) then return end

	if (job.cursor == total) then
		target.document = job.document
		target.presentation = job.presentation
		target.ownerID = job.ownerID
		target.source = job.source
		target.size = size
		target.fidelity = {
			representation = "uniformTrilinearCube",
			cubeSize = size,
			certified = false,
			domainMin = 0,
			domainMax = 1,
			storage = "rgba16f"
		}
		target.job = nil
		target.ready = true

		if (!job.thumbnail and state.pending == target) then
			state.active = target
			state.pending = nil
		end
	end
end

local function ThumbnailSlot(document)
	local frame = FrameNumber()
	local oldest

	for index = 3, MAX_THUMBNAILS + 2 do
		local candidate = state.slots[index]
		if (candidate and candidate.source == document) then
			candidate.usedFrame = frame

			local comparison = candidate.job and candidate.job.document or candidate.document
			if ((!candidate.ready and !candidate.job)
			or (document:HasColorChangesFrom(comparison) and (!candidate.job or candidate.job.cursor == 0))) then
				return RequestBake(document, candidate, PREVIEW_CUBE_SIZE, true)
			end

			return candidate
		end
	end

	for index = 3, MAX_THUMBNAILS + 2 do
		local candidate = Slot(index)
		if (!candidate.source) then
			candidate.source = document
			candidate.usedFrame = frame

			return RequestBake(document, candidate, PREVIEW_CUBE_SIZE, true)
		end

		if (!oldest or (candidate.usedFrame or -1) < (oldest.usedFrame or -1)) then
			oldest = candidate
		end
	end

	if (oldest and (oldest.usedFrame or -1) < frame - 1) then
		oldest.source = document
		oldest.usedFrame = frame

		return RequestBake(document, oldest, PREVIEW_CUBE_SIZE, true)
	end

	return nil
end

function ix.colorgrade.renderOwner.PreRender()
	if (state.busy or !RecoverRenderState() or !Initialize()) then return end

	local document, session = SelectedDocument()
	if (!session and (!document or !document.enabled)) then return end

	PrepareLive()
	local deadline = SysTime() + BAKE_SECONDS

	if (state.pending and RealTime() - state.pending.job.requested >= BAKE_SETTLE_SECONDS) then
		Bake(state.pending, deadline)
	end

	if (state.quarantine or next(state.restorePending) or SysTime() >= deadline) then return end

	for _ = 1, MAX_THUMBNAILS do
		state.thumbnailClock = state.thumbnailClock % MAX_THUMBNAILS + 1
		local candidate = state.slots[state.thumbnailClock + 2]
		if (candidate and candidate.job) then
			Bake(candidate, deadline)
			break
		end
	end
end

local function ScopesWorker(context)
	SaveRenderState(context)
	context.pushed = "attempting"
	render.PushRenderTarget(state.scopeTexture)
	context.pushed = true
	local result = context.result
	render.CapturePixels()

	for y = 0, SCOPE_HEIGHT - 1 do
		for x = 0, SCOPE_WIDTH - 1 do
			local red, green, blue = render.ReadPixel(x, y)
			result.histogram.red[red + 1] = result.histogram.red[red + 1] + 1
			result.histogram.green[green + 1] = result.histogram.green[green + 1] + 1
			result.histogram.blue[blue + 1] = result.histogram.blue[blue + 1] + 1
			local luminance = (red * 0.2126 + green * 0.7152 + blue * 0.0722) / 255
			local row = math.Clamp(math.floor(luminance * (SCOPE_HEIGHT - 1)) + 1, 1, SCOPE_HEIGHT)
			result.waveform[x + 1][row] = result.waveform[x + 1][row] + 1
			local u = (blue / 255 - luminance) * 0.5389
			local v = (red / 255 - luminance) * 0.6350
			local vx = math.Clamp(math.floor((u + 0.5) * (VECTOR_SIZE - 1)), 0, VECTOR_SIZE - 1)
			local vy = math.Clamp(math.floor((v + 0.5) * (VECTOR_SIZE - 1)), 0, VECTOR_SIZE - 1)
			local index = vy * VECTOR_SIZE + vx + 1
			result.vectorscope[index] = result.vectorscope[index] + 1
		end
	end
end

local function UpdateScopes()
	if (RealTime() < state.nextScopes) then return end
	state.nextScopes = RealTime() + SCOPE_INTERVAL
	SetConstants(state.scopeCopy, scopeCopyConstants, nil, "original", nil, SCOPE_WIDTH, SCOPE_HEIGHT)
	if (!DrawToTarget(state.scopeTexture, state.scopeCopy, SCOPE_WIDTH, SCOPE_HEIGHT)) then return end

	local result = {
		histogram = {},
		waveform = {},
		vectorscope = {},
		width = SCOPE_WIDTH,
		height = SCOPE_HEIGHT
	}

	for _, channel in ipairs(channels) do
		result.histogram[channel] = {}

		for index = 1, 256 do
			result.histogram[channel][index] = 0
		end
	end

	for x = 1, SCOPE_WIDTH do
		result.waveform[x] = {}

		for index = 1, SCOPE_HEIGHT do
			result.waveform[x][index] = 0
		end
	end

	for index = 1, VECTOR_SIZE * VECTOR_SIZE do
		result.vectorscope[index] = 0
	end

	local context = state.scopeContext
	PrepareContext(context, "scopes")
	context.result = result
	local ok, err = pcall(ScopesWorker, context)
	ok = FinishPass(context, ok, err)
	context.result = nil

	if (!ok) then return end

	result.time = RealTime()
	result.samples = SCOPE_WIDTH * SCOPE_HEIGHT
	result.vectorSize = VECTOR_SIZE
	state.scopes = result
end

local function FrameWorker(context)
	SaveRenderState(context)
	local document, session = context.document, context.session
	state.aspect = ScrW() / math.max(ScrH(), 1)
	render.UpdateScreenEffectTexture()

	if (context.wantsCapture and (!session or !session.freeze or !state.sourceReady)) then
		SetConstants(state.copy, copyConstants, nil, "original", nil, PREVIEW_SIZE, PREVIEW_SIZE)
		state.sourceReady = DrawToTarget(state.source, state.copy, PREVIEW_SIZE, PREVIEW_SIZE)
		state.requested = false
		state.captureFrame = context.frame
	end

	if (state.quarantine or next(state.restorePending)) then return end

	local active, presentation = PreviewSlot(document, session)

	if (session and state.sourceReady) then
		if (active) then
			SetConstants(
				active.preview,
				active.previewConstants,
				presentation,
				"graded",
				nil,
				PREVIEW_SIZE,
				PREVIEW_SIZE,
				active.size
			)
			if (!DrawToTarget(state.graded, active.preview, PREVIEW_SIZE, PREVIEW_SIZE)) then return end
		else
			render.CopyTexture(state.source, state.graded)
		end

		if (state.quarantine or next(state.restorePending)) then return end

		UpdateScopes()
	end

	if (state.quarantine or next(state.restorePending)) then return end

	if (!context.wantsDraw or context.mode == "original" or !active) then return end

	SetConstants(
		active.world,
		active.worldConstants,
		presentation,
		context.mode,
		session and session.split,
		ScrW(),
		ScrH(),
		active.size
	)

	if (ix.shadermask) then
		context.masked = "attempting"
		context.masked = ix.shadermask.Begin()
	end

	render.SetBlend(1)
	render.SetColorModulation(1, 1, 1)
	surface.SetAlphaMultiplier(1)
	render.OverrideDepthEnable(true, false)
	render.OverrideAlphaWriteEnable(true, true)
	context.camera = "attempting"
	cam.Start2D()
	context.camera = true
	DrawRectangle(active.world, 0, 0, ScrW(), ScrH(), context)
end

function ix.colorgrade.renderOwner.PostDrawEffects()
	if (state.busy or !RecoverRenderState() or render.GetRenderTarget() != nil or !Initialize()) then return end
	if (ix.shadermask and ix.shadermask.Suppressed()) then return end

	local frame = FrameNumber()
	if (state.frame == frame) then return end

	local document, session = SelectedDocument()
	local wantsCapture = session != nil or state.requested
	local wantsDraw = document and document.enabled and (document.params.strength or 100) > 0
	local mode = session and session.preview and session.compare or "graded"
	if (!wantsCapture and (!wantsDraw or mode == "original")) then return end

	local view = render.GetViewSetup(true)
	if (view.ortho or view.offcenter or view.dopostprocess == false) then return end
	if (shaderlib and shaderlib.CanDrawEffects and !shaderlib.CanDrawEffects(view)) then return end

	state.frame = frame
	state.busy = true
	local context = state.worldContext
	PrepareContext(context, "render")
	context.document, context.session = document, session
	context.wantsCapture, context.wantsDraw = wantsCapture, wantsDraw
	context.mode, context.frame, context.masked = mode, frame, false
	context.camera = false
	local ok, err = pcall(FrameWorker, context)
	FinishPass(context, ok, err)
	state.busy = false
end

function ix.colorgrade.DrawPreview(x, y, width, height, mode, split, document)
	if (state.busy or !RecoverRenderState() or !Initialize() or !state.sourceReady) then return false, false end

	local selected, session = SelectedDocument()
	document = document or selected
	local requestedBypass = mode == "original" or !document or !document.enabled
		or (document.params.strength or 100) <= 0
	local active
	local presentation = document

	if (document == selected) then
		active, presentation = PreviewSlot(document, session)
	elseif (document) then
		active = ThumbnailSlot(document)
	end

	local mat, cache

	if (active and active.ready) then
		mat, cache = active.preview, active.previewConstants
	else
		mat, cache = state.previewCopy, state.previewCopyConstants

		if (!mat) then
			mat = CreateGradeMaterial("previewCopy", state.source:GetName(), "color/white")
			cache = {}
			state.previewCopy, state.previewCopyConstants = mat, cache
		end

		mode = "original"
	end

	SetConstants(
		mat,
		cache,
		presentation,
		mode or "graded",
		split,
		PREVIEW_SIZE,
		PREVIEW_SIZE,
		active and active.size
	)
	DrawRectangle(mat, x, y, width, height)

	return active and active.ready or mode == "original", requestedBypass or active and active.ready or false
end

function ix.colorgrade.GetScopes()
	return state.scopes
end

function ix.colorgrade.RequestCapture()
	state.requested = true
end

function ix.colorgrade.GetRenderStatus()
	if (state.quarantine) then return false, "gradeRenderQuarantined", state.quarantine end
	if (next(state.restorePending)) then return false, "gradeRenderError", state.diagnostics end
	if (state.error) then return false, state.error, state.diagnostics end
	if (!Initialize()) then return false, "gradeShaderUnavailable" end
	if (!state.sourceReady) then return false, "gradeRenderWarming" end

	local document = SelectedDocument()
	if (document and document.enabled and (document.params.strength or 100) > 0) then
		local matching = MatchingSlot(document)
		if (!matching) then return false, "gradeRenderWarming" end

		return true, "gradeRenderApproximate", matching.fidelity
	end

	return true
end

function ix.colorgrade.GetRenderTextures()
	return state.source, state.graded, state.active and state.active.texture, state
end

local function PreRenderHook()
	ix.colorgrade.renderOwner.PreRender()
end

local function PostDrawEffectsHook()
	ix.colorgrade.renderOwner.PostDrawEffects()
end

local function RefreshCachedHook(name, previous, current)
	local cached = HOOKS_CACHE and HOOKS_CACHE[name]
	if (!cached or !previous or previous == current) then return end

	for index = 1, #cached do
		local entry = cached[index]

		if (entry[1] == PLUGIN and entry[2] == previous) then
			entry[2] = current
		end
	end
end

ix.colorgrade.renderOwner.preRenderHook = ix.colorgrade.renderOwner.preRenderHook or PreRenderHook
ix.colorgrade.renderOwner.postDrawEffectsHook = ix.colorgrade.renderOwner.postDrawEffectsHook or PostDrawEffectsHook
PLUGIN.PreRender = ix.colorgrade.renderOwner.preRenderHook
PLUGIN.PostDrawEffects = ix.colorgrade.renderOwner.postDrawEffectsHook
RefreshCachedHook("PreRender", previousPreRender, PLUGIN.PreRender)
RefreshCachedHook("PostDrawEffects", previousPostDrawEffects, PLUGIN.PostDrawEffects)
