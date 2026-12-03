local PLUGIN = PLUGIN
local MAX_HISTORY_GAP = 0.15
local HISTORY_MOVE_SQR = 256 * 256
local HISTORY_DIRECTION_DOT = 0.8
local HISTORY_WEIGHT = 0.96
local HISTORY_FRAMERATE = 60
local DEPTH_SCALE = 4000
local TEXTURE_FLAGS = bit.bor(4, 8, 256)

local cameraMatrix = Matrix()
local visible = {}
local materials, cleanSources = {}, {}
local history, materialKey
local sourceIndex = 1
local lastFrame = -1
local lastAttemptFrame = -1
local lastActiveFrame = -1
local depthReady = false
local lastTime = 0
local previousX, previousY, previousZ
local previousFX, previousFY, previousFZ
local previousFov
local lastError

local function InvalidateHistory()
	previousX = nil
end

local function GetMaterial()
	local shader = ix.shader
	if (!shader or !shader.packMounted) then return end

	local pixelShader = shader.PixShader("rift")
	if (!pixelShader) then return end

	local width, height = ScrW(), ScrH()
	local key = pixelShader.."_"..width.."x"..height
	if (key == materialKey) then return materials[sourceIndex] end

	history = GetRenderTargetEx(
		"ixRiftHistory_"..width.."x"..height,
		width,
		height,
		RT_SIZE_LITERAL,
		MATERIAL_RT_DEPTH_NONE,
		TEXTURE_FLAGS,
		0,
		IMAGE_FORMAT_BGRA8888
	)
	for index = 1, 2 do
		local source = GetRenderTargetEx(
			"ixRiftSource_"..index.."_"..width.."x"..height,
			width,
			height,
			RT_SIZE_LITERAL,
			MATERIAL_RT_DEPTH_NONE,
			TEXTURE_FLAGS,
			0,
			IMAGE_FORMAT_BGRA8888
		)
		cleanSources[index] = source
		materials[index] = CreateMaterial("ixRift_"..key.."_"..index, "screenspace_general", {
			["$pixshader"] = pixelShader,
			["$basetexture"] = "_rt_FullFrameFB",
			["$texture1"] = render.GetResolvedFullFrameDepth():GetName(),
			["$texture2"] = history:GetName(),
			["$texture3"] = source:GetName(),
			["$vertextransform"] = "1",
			["$ignorez"] = "1",
			["$copyalpha"] = "1",
			["$linearread_basetexture"] = "1",
			["$linearread_texture1"] = "1",
			["$linearread_texture2"] = "1",
			["$linearread_texture3"] = "1",
			["$linearwrite"] = "1"
		})
	end

	materialKey = key
	sourceIndex = 1
	InvalidateHistory()

	return materials[sourceIndex]
end

local function Nearer(a, b)
	if (a.renderDistance == b.renderDistance) then return a.id < b.id end

	return a.renderDistance < b.renderDistance
end

local function DrawVolumes(mat, count, historyWeight, elapsedSeconds)
	render.CopyRenderTargetToTexture(cleanSources[3 - sourceIndex])

	for index = count, 1, -1 do
		render.UpdateScreenEffectTexture()
		visible[index]:ApplyMaterial(mat, cameraMatrix, historyWeight, elapsedSeconds)
		render.SetMaterial(mat)
		render.DrawScreenQuad()
	end

	render.CopyRenderTargetToTexture(history)
end

function ix.rift.Draw()
	if (!next(ix.rift.stored)) then
		InvalidateHistory()

		return
	end

	if (!PLUGIN:GetOption("rift.enabled", true)) then
		InvalidateHistory()

		return
	end

	if (ix.shadermask.Suppressed()) then
		InvalidateHistory()

		return
	end

	if (render.GetRenderTarget()) then return end
	if (!ix.shader or !ix.shader.packMounted) then
		InvalidateHistory()

		return
	end

	local frame = FrameNumber()
	if (lastAttemptFrame == frame) then return end

	local view = render.GetViewSetup(true)
	if (view.ortho or view.offcenter) then
		InvalidateHistory()

		return
	end

	if (shaderlib and shaderlib.CanDrawEffects and !shaderlib.CanDrawEffects(view)) then return end

	local origin = view.origin
	local forward = view.angles:Forward()
	local maximum = PLUGIN:GetOption("rift.drawDistance", 8192)
	local maximumSqr = maximum * maximum
	local count = 0

	for _, volume in pairs(ix.rift.stored) do
		if (!volume.enabled or volume.intensity <= 0) then continue end

		local distance = volume:DistanceSqr(origin)
		if (distance > maximumSqr) then continue end

		local mins, maxs = volume.mins, volume.maxs
		local farX = forward.x >= 0 and maxs.x or mins.x
		local farY = forward.y >= 0 and maxs.y or mins.y
		local farZ = forward.z >= 0 and maxs.z or mins.z
		local facing = (farX - origin.x) * forward.x + (farY - origin.y) * forward.y
			+ (farZ - origin.z) * forward.z
		if (facing <= 0) then continue end

		count = count + 1
		visible[count] = volume
		volume.renderDistance = distance
	end

	for index = #visible, count + 1, -1 do
		visible[index] = nil
	end

	if (count == 0) then
		InvalidateHistory()

		return
	end

	if (lastActiveFrame != frame) then
		depthReady = lastActiveFrame == frame - 1
		lastActiveFrame = frame
	end

	if (!depthReady) then
		InvalidateHistory()

		return
	end

	table.sort(visible, Nearer)
	count = math.min(count, PLUGIN:GetOption("rift.maxVisible", 4))

	local mat = GetMaterial()
	if (!mat) then
		InvalidateHistory()

		return
	end

	local right, up = view.angles:Right(), view.angles:Up()
	local tanX = math.tan(math.rad(view.fov) * 0.5)
	local tanY = tanX / (view.aspect or ScrW() / ScrH())
	cameraMatrix:SetUnpacked(
		forward.x, right.x, up.x, origin.x,
		forward.y, right.y, up.y, origin.y,
		forward.z, right.z, up.z, origin.z,
		tanX, tanY, 0, DEPTH_SCALE
	)

	local now = RealTime()
	local elapsedSeconds = now - lastTime
	local historyWeight = 0

	if (previousX and lastFrame == frame - 1 and elapsedSeconds > 0 and elapsedSeconds < MAX_HISTORY_GAP) then
		local dx, dy, dz = origin.x - previousX, origin.y - previousY, origin.z - previousZ
		local facing = forward.x * previousFX + forward.y * previousFY + forward.z * previousFZ

		if (dx * dx + dy * dy + dz * dz < HISTORY_MOVE_SQR
			and facing > HISTORY_DIRECTION_DOT and previousFov == view.fov) then
			historyWeight = HISTORY_WEIGHT ^ (elapsedSeconds * HISTORY_FRAMERATE)
		end
	end

	lastAttemptFrame = frame
	render.OverrideDepthEnable(true, false)
	render.OverrideAlphaWriteEnable(true, false)

	local success, err = pcall(DrawVolumes, mat, count, historyWeight, elapsedSeconds)

	render.OverrideAlphaWriteEnable(false, false)
	render.OverrideDepthEnable(false, false)

	if (!success) then
		InvalidateHistory()

		if (lastError != err) then
			lastError = err
			ErrorNoHalt("[Rift] "..tostring(err).."\n")
		end

		return
	end

	lastError = nil
	sourceIndex = 3 - sourceIndex
	lastFrame, lastTime = frame, now
	previousX, previousY, previousZ = origin.x, origin.y, origin.z
	previousFX, previousFY, previousFZ = forward.x, forward.y, forward.z
	previousFov = view.fov
end

PLUGIN:BindRenderHook("rift.enabled", "RenderScreenspaceEffects", "ixShaders.Rift", function()
	ix.rift.Draw()
end)

PLUGIN:BindRenderHook("rift.enabled", "NeedsDepthPass", "ixShaders.RiftDepth", function()
	for _, volume in pairs(ix.rift.stored) do
		if (volume.enabled and volume.intensity > 0) then return true end
	end
end)
