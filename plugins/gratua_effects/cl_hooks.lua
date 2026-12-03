local IsValid = IsValid
local pairs = pairs
local ix = ix
local pcall = pcall
local ErrorNoHalt = ErrorNoHalt
local tostring = tostring
local CurTime = CurTime
local table_IsEmpty = table.IsEmpty
local Entity = Entity
local netstream = netstream
local istable = istable
local ipairs = ipairs
local timer_Create = timer.Create
local LocalPlayer = LocalPlayer
local DrawColorModify = DrawColorModify
local render_GetViewSetup = render.GetViewSetup
local ScrW = ScrW
local math_sqrt = math.sqrt
local render_SetStencilEnable = render.SetStencilEnable
local render_SetStencilWriteMask = render.SetStencilWriteMask
local render_SetStencilTestMask = render.SetStencilTestMask
local render_SetStencilReferenceValue = render.SetStencilReferenceValue
local render_SetStencilCompareFunction = render.SetStencilCompareFunction
local render_SetStencilPassOperation = render.SetStencilPassOperation
local render_SetStencilFailOperation = render.SetStencilFailOperation
local render_SetStencilZFailOperation = render.SetStencilZFailOperation
local render_ClearStencil = render.ClearStencil
local render_OverrideColorWriteEnable = render.OverrideColorWriteEnable
local render_OverrideDepthEnable = render.OverrideDepthEnable
local render_DepthRange = render.DepthRange
local ScrH = ScrH
local Vector = Vector
local util_TraceLine = util.TraceLine
local EyePos = EyePos
local EyeAngles = EyeAngles
local concommand_Add = concommand.Add
local util_TableToJSON = util.TableToJSON
local table_sort = table.sort
local string_format = string.format
local table_concat = table.concat
local table_Count = table.Count
local print = print

local PLUGIN = PLUGIN

ix.vfx = ix.vfx or {}
ix.vfx.emitters = ix.vfx.emitters or {}
ix.vfx.pending = ix.vfx.pending or {}

local MAX_EMITTERS = 12
local MASK_REFERENCE = 1
local BLEND_ORDER = {"alpha", "additive"}
local MASK_MODE_ORDER = {"outside", "inside"}
local MASK_COMPARE = {
	inside = STENCILCOMPARISONFUNCTION_EQUAL,
	outside = STENCILCOMPARISONFUNCTION_NOTEQUAL
}
local JIGGLE_BONES = 3
local PENDING_TTL = 900
local PENDING_PRUNE_INTERVAL = 5
local SYNC_RETRY_INTERVAL = 3
local SYNC_RECONCILE_INTERVAL = 30
local SYNC_TIMER = "ixVFXRequestSync"

local sortedCache = {}
local candidates = {}
local contributions = {}

local function ToggleJiggles(ent, bDisable)
	if (!IsValid(ent) or !ent.LookupBone) then
		return
	end

	local enum = bDisable and 2 or 0

	for i = 1, JIGGLE_BONES do
		local bone = ent:LookupBone("j"..i)

		if (bone) then
			ent:ManipulateBoneJiggle(bone, enum)
		end
	end
end

local function GetSortedLayers(ent)
	local cached = sortedCache[ent]

	if (cached) then
		return cached
	end

	local set = ix.vfx.emitters[ent]

	if (!set) then
		return nil
	end

	local layers = {}

	for id, state in pairs(set) do
		state.id = id
		state.order = state.vfx.order
		layers[#layers + 1] = state
	end

	ix.vfx.SortLayers(layers)
	sortedCache[ent] = layers

	return layers
end

local function SafeCall(vfx, method, ent, state, extra)
	local fn = vfx[method]

	if (!fn) then
		return
	end

	local ok, err = pcall(fn, vfx, ent, state, extra)

	if (!ok) then
		render.SetBlend(1)
		render.SetColorModulation(1, 1, 1)
		render.SuppressEngineLighting(false)
		render.MaterialOverride(nil)
		render.OverrideBlend(false)
		render.OverrideDepthEnable(false, false)
		render.OverrideColorWriteEnable(false, false)

		ErrorNoHalt("VFX '"..tostring(vfx.id).."' failed in "..method..": "..tostring(err).."\n")
	end
end

function ix.vfx.StartVFX(ent, id)
	local vfx = ix.vfx.list[id]

	if (!vfx or !IsValid(ent)) then
		return false
	end

	local set = ix.vfx.emitters[ent]

	if (!set) then
		set = {}
		ix.vfx.emitters[ent] = set
	end

	if (set[id]) then
		return false
	end

	local state = {
		vfx = vfx,
		id = id,
		order = vfx.order,
		startTime = CurTime(),
		data = {}
	}
	set[id] = state
	ent.ixVFX = set
	sortedCache[ent] = nil

	if (vfx.atlas) then
		ix.vfx.atlas.Register(vfx.atlas)
	end

	ToggleJiggles(ent, true)
	SafeCall(vfx, "OnStart", ent, state)

	return true
end

function ix.vfx.StopVFX(ent, id)
	local set = ix.vfx.emitters[ent]
	local state = set and set[id]

	if (!state) then
		return false
	end

	set[id] = nil
	sortedCache[ent] = nil

	SafeCall(state.vfx, "OnEnd", ent, state)

	if (table_IsEmpty(set)) then
		ix.vfx.emitters[ent] = nil

		if (IsValid(ent)) then
			ent.ixVFX = nil
			ToggleJiggles(ent, false)
		end
	end

	return true
end

local function Queue(index, id)
	local entry = ix.vfx.pending[index]

	if (!entry) then
		entry = {time = CurTime(), ids = {}}
		ix.vfx.pending[index] = entry
	end

	entry.time = CurTime()
	entry.ids[id] = true
end

local function Unqueue(index, id)
	local entry = ix.vfx.pending[index]

	if (!entry) then
		return
	end

	entry.ids[id] = nil

	if (table_IsEmpty(entry.ids)) then
		ix.vfx.pending[index] = nil
	end
end

local function ResolveOrQueue(index, id, bEnable)
	local ent = Entity(index)

	if (IsValid(ent)) then
		if (bEnable) then
			ix.vfx.StartVFX(ent, id)
		else
			ix.vfx.StopVFX(ent, id)
			Unqueue(index, id)
		end

		return true
	end

	if (bEnable) then
		Queue(index, id)
	else
		Unqueue(index, id)
	end

	return false
end

netstream.Hook("ixVFXToggle", function(index, id, bEnable)
	ResolveOrQueue(index, id, bEnable)
end)

local function Reconcile(desired)
	local mark = ix.vfx.syncMark or 0

	for ent, set in pairs(ix.vfx.emitters) do
		local live = IsValid(ent) and desired[ent:EntIndex()] or nil
		local stale = {}

		for id, state in pairs(set) do
			if ((!live or !live[id]) and state.startTime < mark) then
				stale[#stale + 1] = id
			end
		end

		for _, id in ipairs(stale) do
			ix.vfx.StopVFX(ent, id)
		end
	end

	for index, entry in pairs(ix.vfx.pending) do
		if (entry.time < mark) then
			local live = desired[index]

			for id in pairs(entry.ids) do
				if (!live or !live[id]) then
					entry.ids[id] = nil
				end
			end

			if (table_IsEmpty(entry.ids)) then
				ix.vfx.pending[index] = nil
			end
		end
	end
end

netstream.Hook("ixVFXSync", function(payload)
	if (!istable(payload)) then
		return
	end

	local desired = {}

	for _, entry in ipairs(payload) do
		if (istable(entry) and entry.index and istable(entry.ids)) then
			local set = {}

			for _, id in ipairs(entry.ids) do
				set[id] = true
				ResolveOrQueue(entry.index, id, true)
			end

			desired[entry.index] = set
		end
	end

	Reconcile(desired)
	ix.vfx.MarkSynced()
end)

netstream.Hook("ixVFXClear", function(index)
	ix.vfx.pending[index] = nil

	local ent = Entity(index)

	if (!IsValid(ent)) then
		return
	end

	local set = ix.vfx.emitters[ent]

	if (!set) then
		return
	end

	for _, id in ipairs(ix.vfx.GetActiveIDs(ent)) do
		ix.vfx.StopVFX(ent, id)
	end
end)

function PLUGIN:NetworkEntityCreated(ent)
	if (!IsValid(ent)) then
		return
	end

	local entry = ix.vfx.pending[ent:EntIndex()]

	if (!entry) then
		return
	end

	ix.vfx.pending[ent:EntIndex()] = nil

	for id in pairs(entry.ids) do
		ix.vfx.StartVFX(ent, id)
	end
end

function PLUGIN:EntityRemoved(ent)
	local set = ix.vfx.emitters[ent]

	if (!set) then
		return
	end

	local index = ent:EntIndex()
	local ids = {}

	for id in pairs(set) do
		ids[#ids + 1] = id
	end

	for _, id in ipairs(ids) do
		ix.vfx.StopVFX(ent, id)
		Queue(index, id)
	end

	ix.vfx.emitters[ent] = nil
	sortedCache[ent] = nil
end

timer_Create("ixVFXPendingPrune", PENDING_PRUNE_INTERVAL, 0, function()
	local now = CurTime()

	for index, entry in pairs(ix.vfx.pending) do
		local ent = Entity(index)

		if (IsValid(ent)) then
			for id in pairs(entry.ids) do
				ix.vfx.StartVFX(ent, id)
			end

			ix.vfx.pending[index] = nil
		elseif (now - entry.time > PENDING_TTL) then
			ix.vfx.pending[index] = nil
		end
	end
end)

function ix.vfx.RequestSync()
	local client = LocalPlayer()

	if (!IsValid(client) or !client.GetCharacter or !client:GetCharacter()) then
		return false
	end

	ix.vfx.syncMark = CurTime()

	netstream.Start("ixVFXRequestSync")

	return true
end

local function ArmTimer(interval)
	timer_Create(SYNC_TIMER, interval, 0, function()
		ix.vfx.RequestSync()
	end)
end

function ix.vfx.MarkSynced()
	if (ix.vfx.bSynced) then
		return
	end

	ix.vfx.bSynced = true

	ArmTimer(SYNC_RECONCILE_INTERVAL)
end

function ix.vfx.ArmSync()
	ix.vfx.bSynced = false

	ArmTimer(SYNC_RETRY_INTERVAL)
end

function PLUGIN:CharacterLoaded()
	ix.vfx.ArmSync()
end

ix.vfx.ArmSync()

concommand.Add("ix_vfx_resync", function()
	print("[ixVFX] resync requested: "..tostring(ix.vfx.RequestSync()))
end)

local function IsInRange(state)
	if (state.inRangeToken != ix.vfx.viewToken) then
		return true
	end

	return state.bInRange != false
end

local screenContributions = {}

local function ApplyScreenColorModify(candidates, count)
	local client = LocalPlayer()
	local total = 0

	for i = 1, count do
		local ent = candidates[i].ent
		local layers = candidates[i].layers

		for j = 1, #layers do
			local state = layers[j]
			local vfx = state.vfx

			if (IsInRange(state) and vfx.colorModifyScreen
			and (!vfx.bLocalOnly or ent == client)) then
				local ok, weight = pcall(vfx.GetStatusAlpha, vfx, ent)

				if (ok and weight and weight > 0) then
					total = total + 1
					local slot = screenContributions[total]

					if (!slot) then
						slot = {}
						screenContributions[total] = slot
					end

					slot.tbl = vfx.colorModifyScreen
					slot.weight = (vfx.colorModifyScreenWeight or 1) * weight
				end
			end
		end
	end

	for i = #screenContributions, total + 1, -1 do
		screenContributions[i] = nil
	end

	if (total == 0) then
		return
	end

	local blended = ix.vfx.BlendColorModify(screenContributions)

	if (blended) then
		DrawColorModify(blended)
	end
end

local function ApplyMaskedColorModify(ent, layers, bOverAtlas)
	local count = 0

	for i = 1, #layers do
		local state = layers[i]
		local vfx = state.vfx

		if (IsInRange(state) and vfx.bMasked and vfx.maskModeSet["inside"] and vfx.GetColorModify
		and (vfx.bColorModifyOverAtlas == true) == bOverAtlas) then
			local ok, tbl, weight = pcall(vfx.GetColorModify, vfx, ent, state)

			if (ok and tbl and weight and weight > 0) then
				count = count + 1
				local slot = contributions[count]

				if (!slot) then
					slot = {}
					contributions[count] = slot
				end

				slot.tbl = tbl
				slot.weight = weight
			end
		end
	end

	for i = #contributions, count + 1, -1 do
		contributions[i] = nil
	end

	if (count == 0) then
		return false
	end

	local blended = ix.vfx.BlendColorModify(contributions)

	if (!blended) then
		return false
	end

	DrawColorModify(blended)

	return true
end

local function GetProjFactor()
	local viewSetup = render_GetViewSetup()
	local fov = viewSetup and viewSetup.fov or 90
	local width = ScrW()

	if (ix.vfx.projFactor and ix.vfx.projFov == fov and ix.vfx.projWidth == width) then
		return ix.vfx.projFactor
	end

	ix.vfx.projFactor = ix.vfx.ComputeProjFactor(fov, width)
	ix.vfx.projFov = fov
	ix.vfx.projWidth = width

	return ix.vfx.projFactor
end

local function GetApparentHeight(ent, distSqr)
	local mins, maxs = ent:GetModelRenderBounds()
	local scale = ent.GetModelScale and ent:GetModelScale() or 1

	if (scale <= 0) then
		scale = 1
	end

	local worldHeight = (maxs.z - mins.z) * scale

	return ix.vfx.GetApparentPixelHeight(worldHeight, math_sqrt(distSqr), GetProjFactor()), scale
end

local veilScratch = {}

local function DrawEntityLayers(ent, layers, distSqr)
	local bMasked = false
	local pixelHeight, scale = GetApparentHeight(ent, distSqr)

	for i = 1, #layers do
		local state = layers[i]
		local vfx = state.vfx

		state.bInRange = true
		state.inRangeToken = ix.vfx.viewToken

		if (vfx.minPixelHeight > 0 and pixelHeight < vfx.minPixelHeight) then
			state.bInRange = false
		elseif (vfx.maxDistance > 0) then
			local reach = vfx.maxDistance * scale
			state.bInRange = distSqr <= (reach * reach)
		end

		if (!state.bInRange) then
			continue
		end

		state.bVeil = false

		if (vfx.veil and ix.shader and ix.shader.IsReady()) then
			local alpha = 1

			if (vfx.GetStatusAlpha) then
				local ok, value = pcall(vfx.GetStatusAlpha, vfx, ent)

				if (ok and isnumber(value)) then
					alpha = value
				end
			end

			if (alpha > 0.01) then
				for key in pairs(veilScratch) do
					veilScratch[key] = nil
				end

				veilScratch.intensity = alpha

				if (vfx.GetVeilOverrides) then
					local ok, extra = pcall(vfx.GetVeilOverrides, vfx, ent, state)

					if (ok and istable(extra)) then
						for key, value in pairs(extra) do
							veilScratch[key] = value
						end
					end
				end

				state.bVeil = ix.shader.DrawVeil(ent, vfx.veil, veilScratch) == true
			end
		end

		if (vfx.bMasked) then
			bMasked = true
		end

		SafeCall(vfx, "DrawWorld", ent, state)
	end

	if (!bMasked) then
		return
	end

	render_ClearStencil()
	render_SetStencilEnable(true)
	render_SetStencilWriteMask(0xFF)
	render_SetStencilTestMask(0xFF)
	render_SetStencilReferenceValue(MASK_REFERENCE)
	render_SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_ALWAYS)
	render_SetStencilPassOperation(STENCILOPERATION_REPLACE)
	render_SetStencilFailOperation(STENCILOPERATION_KEEP)
	render_SetStencilZFailOperation(STENCILOPERATION_KEEP)

	render_OverrideDepthEnable(true, false)
	render_OverrideColorWriteEnable(true, false)
	ent:SetupBones()
	ent:DrawModel()
	render_OverrideColorWriteEnable(false, false)
	render_OverrideDepthEnable(false, false)

	render_SetStencilPassOperation(STENCILOPERATION_KEEP)

	for _, maskMode in ipairs(MASK_MODE_ORDER) do
		render_SetStencilCompareFunction(MASK_COMPARE[maskMode])

		for i = 1, #layers do
			local state = layers[i]
			local vfx = state.vfx

			if (IsInRange(state) and vfx.bMasked and !state.bVeil
			and vfx.maskModeSet[maskMode] and vfx.DrawMaskedPre) then
				SafeCall(vfx, "DrawMaskedPre", ent, state, maskMode)
			end
		end

		if (maskMode == "inside") then
			ApplyMaskedColorModify(ent, layers, false)
		end

		render_DepthRange(0, 0)

		for _, blendMode in ipairs(BLEND_ORDER) do
			local bAny = false

			ix.vfx.atlas.BeginBatch(blendMode)

			for i = 1, #layers do
				local state = layers[i]
				local vfx = state.vfx

				if (IsInRange(state) and vfx.bMasked and !state.bVeil
				and vfx.maskModeSet[maskMode]
				and vfx.blend == blendMode and vfx.DrawMasked) then
					SafeCall(vfx, "DrawMasked", ent, state, maskMode)
					bAny = true
				end
			end

			if (bAny) then
				ix.vfx.atlas.FlushBatch()
			end
		end

		render_DepthRange(0, 1)

		if (maskMode == "inside") then
			ApplyMaskedColorModify(ent, layers, true)
		end

		for i = 1, #layers do
			local state = layers[i]
			local vfx = state.vfx

			if (IsInRange(state) and vfx.bMasked and vfx.maskModeSet[maskMode] and vfx.DrawMaskedRaw) then
				SafeCall(vfx, "DrawMaskedRaw", ent, state, maskMode)
			end
		end
	end

	render_SetStencilEnable(false)
	render_SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_ALWAYS)
	render_SetStencilPassOperation(STENCILOPERATION_KEEP)
	render_SetStencilReferenceValue(0)
	render_ClearStencil()
end

local SCREEN_CULL_MARGIN = 512

local function IsOnScreen(ent)
	if (ent == LocalPlayer()) then
		return true
	end

	local screen = ent:WorldSpaceCenter():ToScreen()

	if (!screen) then
		return true
	end

	if (!screen.visible) then
		return false
	end

	return screen.x >= -SCREEN_CULL_MARGIN and screen.x <= ScrW() + SCREEN_CULL_MARGIN
		and screen.y >= -SCREEN_CULL_MARGIN and screen.y <= ScrH() + SCREEN_CULL_MARGIN
end

local OCCLUSION_INTERVAL = 0.1

local function GetViewOrigin(client)
	local ok, setup = pcall(render.GetViewSetup, true)

	if (ok and setup and setup.origin) then
		return setup.origin
	end

	return ix.vfx.viewOrigin or client:EyePos()
end

local function UpdateVisibility()
	local client = LocalPlayer()

	if (!IsValid(client)) then
		return
	end

	local eye = GetViewOrigin(client)
	local now = CurTime()

	for ent in pairs(ix.vfx.emitters) do
		if (IsValid(ent) and ent != client
		and (!ent.ixVFXVisTime or now >= ent.ixVFXVisTime)) then
			ent.ixVFXVisTime = now + OCCLUSION_INTERVAL

			local _, maxs = ent:GetModelRenderBounds()
			local scale = ent:GetModelScale() or 1
			local bVisible = false

			for i = 1, 2 do
				local target = (i == 1) and ent:WorldSpaceCenter()
					or (ent:GetPos() + Vector(0, 0, maxs.z * scale * 0.9))

				local tr = util_TraceLine({
					start = eye,
					endpos = target,
					filter = {client, ent},
					mask = MASK_OPAQUE
				})

				if (!tr.Hit) then
					bVisible = true
					break
				end
			end

			ent.ixVFXVisible = bVisible
		end
	end
end

function PLUGIN:Think()
	UpdateVisibility()
end

local function LayersIgnoreCulling(layers)
	for i = 1, #layers do
		if (layers[i].vfx.bIgnoreCulling) then
			return true
		end
	end

	return false
end

local function LayersDrawHidden(layers)
	for i = 1, #layers do
		if (layers[i].vfx.bDrawsHidden) then
			return true
		end
	end

	return false
end

local function IsHiddenByParley(entity)
	local dialogues = ix.dialogues

	return dialogues and dialogues.IsCameraEntityHidden and dialogues:IsCameraEntityHidden(entity)
end

function PLUGIN:PostDrawTranslucentRenderables(bDrawingDepth, bDrawingSkybox, isDraw3DSkybox)
	if (bDrawingDepth or isDraw3DSkybox) then
		return
	end

	if (table_IsEmpty(ix.vfx.emitters)) then
		return
	end

	local origin = EyePos()
	local count = 0
	local stale
	local viewSetup = render_GetViewSetup()

	ix.vfx.viewToken = (ix.vfx.viewToken or 0) + 1
	ix.vfx.viewOrigin = origin
	ix.vfx.viewAngles = EyeAngles()
	ix.vfx.projFactor = ix.vfx.ComputeProjFactor(viewSetup and viewSetup.fov or 90, ScrW())

	for ent in pairs(ix.vfx.emitters) do
		if (!IsValid(ent)) then
			stale = stale or {}
			stale[#stale + 1] = ent
			continue
		end

		if (ent:IsDormant() or IsHiddenByParley(ent)) then
			continue
		end

		local layers = GetSortedLayers(ent)

		if (!layers or #layers == 0) then
			continue
		end

		if (ent:GetNoDraw() and !LayersDrawHidden(layers)) then
			continue
		end

		if ((!IsOnScreen(ent) or ent.ixVFXVisible == false) and !LayersIgnoreCulling(layers)) then
			continue
		end

		count = count + 1
		local slot = candidates[count]

		if (!slot) then
			slot = {}
			candidates[count] = slot
		end

		slot.ent = ent
		slot.layers = layers
		slot.distSqr = ent:GetPos():DistToSqr(origin)
		slot.id = ent:EntIndex()
	end

	for i = #candidates, count + 1, -1 do
		candidates[i] = nil
	end

	if (stale) then
		for _, ent in ipairs(stale) do
			ix.vfx.emitters[ent] = nil
			sortedCache[ent] = nil
		end
	end

	if (count == 0) then
		return
	end

	ix.vfx.SelectEmitters(candidates, MAX_EMITTERS)
	ix.vfx.atlas.EnsureBuilt()

	ApplyScreenColorModify(candidates, count)

	for i = 1, #candidates do
		DrawEntityLayers(candidates[i].ent, candidates[i].layers, candidates[i].distSqr)
	end
end

function PLUGIN:RenderScreenspaceEffects()
	if (table_IsEmpty(ix.vfx.emitters)) then
		return
	end

	local client = LocalPlayer()
	local origin = ix.vfx.viewOrigin or EyePos()

	for ent in pairs(ix.vfx.emitters) do
		if (!IsValid(ent) or IsHiddenByParley(ent)) then
			continue
		end

		local layers = GetSortedLayers(ent)

		if (!layers) then
			continue
		end

		local distSqr = ent:GetPos():DistToSqr(origin)
		local pixelHeight, scale = GetApparentHeight(ent, distSqr)

		for i = 1, #layers do
			local state = layers[i]
			local vfx = state.vfx

			if (!vfx.DrawScreen) then
				continue
			end

			if (vfx.bLocalOnly and ent != client) then
				continue
			end

			if (pixelHeight < vfx.minPixelHeight) then
				continue
			end

			if (vfx.maxDistance > 0) then
				local reach = vfx.maxDistance * scale

				if (distSqr > reach * reach) then
					continue
				end
			end

			SafeCall(vfx, "DrawScreen", ent, state)
		end
	end
end

concommand_Add("ix_vfx_debug", function()
	local lines = {"[ixVFX] atlas: "..util_TableToJSON(ix.vfx.atlas.GetStats())}
	local total = 0

	lines[#lines + 1] = "  projFactor="..tostring(ix.vfx.projFactor).." fov="..tostring(ix.vfx.projFov)

	local origin = ix.vfx.viewOrigin or EyePos()

	for ent, set in pairs(ix.vfx.emitters) do
		local ids = {}

		for id in pairs(set) do
			ids[#ids + 1] = id
			total = total + 1
		end

		table_sort(ids)

		local detail = ""

		if (IsValid(ent)) then
			local distSqr = ent:GetPos():DistToSqr(origin)
			local pixelHeight, scale = GetApparentHeight(ent, distSqr)

			detail = string_format(" dist=%.0f scale=%.2f apparent=%.1fpx", math_sqrt(distSqr), scale, pixelHeight)
		end

		lines[#lines + 1] = "  "..tostring(ent).." ["..ent:EntIndex().."]: "..table_concat(ids, ", ")..detail
	end

	local pendingCount = 0

	for _ in pairs(ix.vfx.pending) do
		pendingCount = pendingCount + 1
	end

	lines[#lines + 1] = "  layers="..total.." emitters="..table_Count(ix.vfx.emitters).." pending="..pendingCount

	print(table_concat(lines, "\n"))
end)
