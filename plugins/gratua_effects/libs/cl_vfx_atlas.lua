ix.vfx = ix.vfx or {}
ix.vfx.atlas = ix.vfx.atlas or {}

local ATLAS = ix.vfx.atlas
local CELL = 256
local COLS = 4
local ROWS = 4
local MAX_CELLS = COLS * ROWS
local MAX_BATCH_QUADS = 64
local UV_INSET = 0.5 / (CELL * COLS)
local BUILD_RETRY_INTERVAL = 5

local TEXTUREFLAGS_CLAMPS = 4
local TEXTUREFLAGS_CLAMPT = 8
local TEXTUREFLAGS_NOMIP = 256
local TEXTUREFLAGS_NOLOD = 512
local RT_FLAGS = bit.bor(TEXTUREFLAGS_CLAMPS, TEXTUREFLAGS_CLAMPT, TEXTUREFLAGS_NOMIP, TEXTUREFLAGS_NOLOD)

local RT_NAME = "ixVFXAtlas_"..(CELL * COLS).."x"..(CELL * ROWS).."_"..RT_FLAGS
local FULL_UV = {u0 = 0, v0 = 0, u1 = 1, v1 = 1}

ix.vfx.atlas.cells = ix.vfx.atlas.cells or {}
ix.vfx.atlas.count = ix.vfx.atlas.count or 0
ix.vfx.atlas.materials = ix.vfx.atlas.materials or {}
ix.vfx.atlas.bBuilt = ix.vfx.atlas.bBuilt or false
ix.vfx.atlas.nextBuildAttempt = 0

local batch = {}
local batchCount = 0
local batchBlend

local function GetRT()
	if (ix.vfx.atlas.rt) then
		return ix.vfx.atlas.rt
	end

	local ok, rt = pcall(GetRenderTargetEx, RT_NAME,
		CELL * COLS, CELL * ROWS,
		RT_SIZE_NO_CHANGE,
		MATERIAL_RT_DEPTH_NONE,
		RT_FLAGS,
		0,
		IMAGE_FORMAT_RGBA8888)

	if (!ok or !rt) then
		ix.vfx.atlas.buildError = "GetRenderTargetEx failed: "..tostring(rt)
		return nil
	end

	ix.vfx.atlas.rt = rt

	return rt
end

local function GetAtlasMaterial(blendMode)
	local mat = ix.vfx.atlas.materials[blendMode]
	local rt = GetRT()

	if (mat) then
		if (rt) then
			mat:SetTexture("$basetexture", rt)
		end

		return mat
	end

	local keyValues = {
		["$basetexture"] = "color/white",
		["$translucent"] = "1",
		["$vertexalpha"] = "1",
		["$vertexcolor"] = "1",
		["$nolod"] = "1",
		["$nocull"] = "1"
	}

	if (blendMode == "additive") then
		keyValues["$additive"] = "1"
	end

	mat = CreateMaterial(RT_NAME.."_"..blendMode, "UnlitGeneric", keyValues)

	if (rt) then
		mat:SetTexture("$basetexture", rt)
	end

	ix.vfx.atlas.materials[blendMode] = mat

	return mat
end

ix.vfx.atlas.direct = ix.vfx.atlas.direct or {}
ix.vfx.atlas.animRate = ix.vfx.atlas.animRate or {}
ix.vfx.atlas.animCache = ix.vfx.atlas.animCache or {}

local DEFAULT_ANIM_FPS = 30

function ix.vfx.atlas.SetDirect(path, frameRate)
	if (frameRate) then
		ix.vfx.atlas.animRate[path] = frameRate
		ix.vfx.atlas.animCache[path] = nil
	end

	if (ix.vfx.atlas.direct[path]) then
		return
	end

	ix.vfx.atlas.direct[path] = true
	ix.vfx.atlas.cells[path] = nil
end

local function FrameCount(mat, key)
	local ok, tex = pcall(mat.GetTexture, mat, key)

	if (!ok or !tex) then
		return 0
	end

	local okFrames, frames = pcall(tex.GetNumAnimationFrames, tex)

	return (okFrames and frames) or 0
end

local function AdvanceAnimation(path, mat)
	local info = ix.vfx.atlas.animCache[path]

	if (info == nil) then
		local frames = FrameCount(mat, "$basetexture")
		local frames2 = FrameCount(mat, "$texture2")

		info = false

		if (frames > 1 or frames2 > 1) then
			info = {
				frames = frames,
				frames2 = frames2,
				rate = ix.vfx.atlas.animRate[path] or DEFAULT_ANIM_FPS
			}
		end

		ix.vfx.atlas.animCache[path] = info
	end

	if (!info) then
		return
	end

	local tick = math.floor(CurTime() * info.rate)

	if (info.frames > 1) then
		mat:SetInt("$frame", tick % info.frames)
	end

	if (info.frames2 > 1) then
		mat:SetInt("$frame2", tick % info.frames2)
	end
end

function ix.vfx.atlas.TickAnimations()
	for path in pairs(ATLAS.direct) do
		if (ATLAS.animCache[path] != false) then
			local mat = ix.util.GetMaterial(path)

			if (mat and !mat:IsError()) then
				AdvanceAnimation(path, mat)
			end
		end
	end
end

hook.Add("Think", "ixVFXAtlasAnimate", ix.vfx.atlas.TickAnimations)

function ix.vfx.atlas.Register(path)
	if (!path or path == "" or ix.vfx.atlas.direct[path]) then
		return nil
	end

	if (ix.vfx.atlas.cells[path]) then
		return ix.vfx.atlas.cells[path].index
	end

	if (ix.vfx.atlas.count >= MAX_CELLS) then
		ErrorNoHalt("VFX atlas is full ("..MAX_CELLS.." cells); cannot register '"..path.."'.\n")
		return nil
	end

	local index = ix.vfx.atlas.count
	local col = index % COLS
	local row = math.floor(index / COLS)

	ix.vfx.atlas.cells[path] = {
		index = index,
		u0 = col / COLS + UV_INSET,
		v0 = row / ROWS + UV_INSET,
		u1 = (col + 1) / COLS - UV_INSET,
		v1 = (row + 1) / ROWS - UV_INSET
	}

	ix.vfx.atlas.count = index + 1
	ix.vfx.atlas.bBuilt = false
	ix.vfx.atlas.nextBuildAttempt = 0

	return index
end

function ix.vfx.atlas.Build()
	local rt = GetRT()
	if (!rt) then
		return false
	end

	local baked = 0

	local ok, err = pcall(function()
		render.PushRenderTarget(rt)
		render.Clear(0, 0, 0, 0, true, true)

		cam.Start2D()
		for path, cell in pairs(ix.vfx.atlas.cells) do
			local mat = ix.util.GetMaterial(path)
			if (mat and !mat:IsError()) then
				local col = cell.index % COLS
				local row = math.floor(cell.index / COLS)

				surface.SetMaterial(mat)
				surface.SetDrawColor(255, 255, 255, 255)
				surface.DrawTexturedRect(col * CELL, row * CELL, CELL, CELL)

				baked = baked + 1
			end
		end
		cam.End2D()
		render.PopRenderTarget()
	end)

	if (!ok) then
		ix.vfx.atlas.buildError = tostring(err)
		ix.vfx.atlas.bBuilt = false

		return false
	end

	for blendMode in pairs(ix.vfx.atlas.materials) do
		GetAtlasMaterial(blendMode)
	end

	ix.vfx.atlas.buildError = nil
	ix.vfx.atlas.bakedCount = baked
	ix.vfx.atlas.bBuilt = true

	return true
end

function ix.vfx.atlas.EnsureBuilt()
	if (ix.vfx.atlas.bBuilt or ix.vfx.atlas.count == 0) then
		return ix.vfx.atlas.bBuilt
	end

	if (CurTime() < ix.vfx.atlas.nextBuildAttempt) then
		return false
	end

	if (!ix.vfx.atlas.Build()) then
		ix.vfx.atlas.nextBuildAttempt = CurTime() + BUILD_RETRY_INTERVAL

		if (!ix.vfx.atlas.bWarned) then
			ix.vfx.atlas.bWarned = true
			ErrorNoHalt(
				"VFX atlas failed to build ("..tostring(ix.vfx.atlas.buildError)
				.."); falling back to per-material binds.\n"
			)
		end
	end

	return ix.vfx.atlas.bBuilt
end

function ix.vfx.atlas.GetUV(path)
	local cell = ix.vfx.atlas.cells[path]
	if (!cell) then
		return nil
	end

	return cell.u0, cell.v0, cell.u1, cell.v1
end

function ix.vfx.atlas.BeginBatch(blendMode)
	batchBlend = blendMode or "alpha"
	batchCount = 0
end

function ix.vfx.atlas.AddQuad(path, pos, normal, width, height, color, rotation, colorBottom)
	if (batchCount >= MAX_BATCH_QUADS) then
		ix.vfx.atlas.dbgRejectFull = (ATLAS.dbgRejectFull or 0) + 1
		return false
	end

	local bDirect = ATLAS.direct[path] == true
	local cell

	if (bDirect) then
		cell = FULL_UV
	else
		if (!ATLAS.cells[path]) then
			ATLAS.Register(path)
		end

		cell = ATLAS.cells[path]
		if (!cell) then
			ix.vfx.atlas.dbgRejectUnregistered = (ATLAS.dbgRejectUnregistered or 0) + 1
			return false
		end
	end

	local ang = normal:Angle()
	ang:RotateAroundAxis(normal, rotation or 0)

	local right = ang:Right() * (width * 0.5)
	local up = ang:Up() * (height * 0.5)

	batchCount = batchCount + 1

	local slot = batch[batchCount]
	if (!slot) then
		slot = {}
		batch[batchCount] = slot
	end

	colorBottom = colorBottom or color

	slot.path = path
	slot.direct = bDirect
	slot.p1 = pos - right + up
	slot.p2 = pos + right + up
	slot.p3 = pos + right - up
	slot.p4 = pos - right - up
	slot.u0 = cell.u0
	slot.v0 = cell.v0
	slot.u1 = cell.u1
	slot.v1 = cell.v1
	slot.r = color.r
	slot.g = color.g
	slot.b = color.b
	slot.a = color.a
	slot.br = colorBottom.r
	slot.bg = colorBottom.g
	slot.bb = colorBottom.b
	slot.ba = colorBottom.a

	return true
end

local function EmitQuad(q, u0, v0, u1, v1)
	mesh.Position(q.p1)
	mesh.TexCoord(0, u0, v0)
	mesh.Color(q.r, q.g, q.b, q.a)
	mesh.AdvanceVertex()

	mesh.Position(q.p2)
	mesh.TexCoord(0, u1, v0)
	mesh.Color(q.r, q.g, q.b, q.a)
	mesh.AdvanceVertex()

	mesh.Position(q.p3)
	mesh.TexCoord(0, u1, v1)
	mesh.Color(q.br, q.bg, q.bb, q.ba)
	mesh.AdvanceVertex()

	mesh.Position(q.p4)
	mesh.TexCoord(0, u0, v1)
	mesh.Color(q.br, q.bg, q.bb, q.ba)
	mesh.AdvanceVertex()
end

local function DrawSingle(q, mat, bFullUV)
	if (!mat or mat:IsError()) then
		return
	end

	render.SetMaterial(mat)
	mesh.Begin(MATERIAL_QUADS, 1)
	if (bFullUV) then
		EmitQuad(q, 0, 0, 1, 1)
	else
		EmitQuad(q, q.u0, q.v0, q.u1, q.v1)
	end
	mesh.End()
end

function ix.vfx.atlas.FlushBatch()
	if (batchCount == 0) then
		return 0
	end

	local drawn = batchCount
	local batched = 0
	batchCount = 0

	for i = 1, drawn do
		local q = batch[i]

		if (q.direct) then
			DrawSingle(q, ix.util.GetMaterial(q.path))
		else
			batched = batched + 1
		end
	end

	if (batched == 0) then
		return drawn
	end

	if (!ATLAS.bBuilt) then
		ix.vfx.atlas.dbgFallbackDraws = (ATLAS.dbgFallbackDraws or 0) + batched

		for i = 1, drawn do
			local q = batch[i]

			if (!q.direct) then
				DrawSingle(q, ix.util.GetMaterial(q.path), true)
			end
		end

		return drawn
	end

	render.SetMaterial(GetAtlasMaterial(batchBlend))
	mesh.Begin(MATERIAL_QUADS, batched)
	for i = 1, drawn do
		local q = batch[i]
		if (!q.direct) then
			EmitQuad(q, q.u0, q.v0, q.u1, q.v1)
		end
	end
	mesh.End()

	return drawn
end

function ix.vfx.atlas.GetStats()
	return {
		cells = ix.vfx.atlas.count,
		capacity = MAX_CELLS,
		built = ix.vfx.atlas.bBuilt,
		baked = ix.vfx.atlas.bakedCount,
		resolution = (CELL * COLS).."x"..(CELL * ROWS),
		rtName = RT_NAME,
		rtValid = ix.vfx.atlas.rt != nil,
		buildError = ix.vfx.atlas.buildError,
		fallbackDraws = ix.vfx.atlas.dbgFallbackDraws
	}
end

hook.Add("OnScreenSizeChanged", "ixVFXAtlasRebuild", function()
	ix.vfx.atlas.bBuilt = false
	ix.vfx.atlas.nextBuildAttempt = 0
end)

concommand.Add("ix_vfx_atlas_rebuild", function()
	ix.vfx.atlas.rt = nil
	ix.vfx.atlas.bBuilt = false
	ix.vfx.atlas.bWarned = false
	ix.vfx.atlas.nextBuildAttempt = 0
	ix.vfx.atlas.EnsureBuilt()

	print("[ixVFX] atlas rebuild: "..util.TableToJSON(ix.vfx.atlas.GetStats()))
end)

local bShowAtlas = false

concommand.Add("ix_vfx_atlas_show", function(_, _, args)
	bShowAtlas = (args[1] or "1") != "0"

	print("[ixVFX] atlas: "..util.TableToJSON(ix.vfx.atlas.GetStats()))

	for path, cell in pairs(ix.vfx.atlas.cells) do
		print(string.format(
			"[ixVFX]   cell %d %s uv=(%.4f,%.4f)-(%.4f,%.4f)",
			cell.index,
			path,
			cell.u0,
			cell.v0,
			cell.u1,
			cell.v1
		))
	end
end)

hook.Add("HUDPaint", "ixVFXAtlasShow", function()
	if (!bShowAtlas) then
		return
	end

	local size = 320

	surface.SetDrawColor(255, 0, 255, 255)
	surface.DrawRect(6, 6, size + 4, size + 4)

	surface.SetDrawColor(0, 0, 0, 255)
	surface.DrawRect(8, 8, size, size)

	surface.SetMaterial(GetAtlasMaterial("alpha"))
	surface.SetDrawColor(255, 255, 255, 255)
	surface.DrawTexturedRect(8, 8, size, size)
end)
