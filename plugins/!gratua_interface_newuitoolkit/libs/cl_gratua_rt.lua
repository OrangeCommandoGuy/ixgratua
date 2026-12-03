ix.gratua = ix.gratua or {}

local POOL_PREFIX = "ixGratuaRT_"
local MAX_DEPTH = 4

local pool = {}
local depth = 0
local peak = 0

local CLEAR_OPAQUE = Color(0, 0, 0, 255)
local CLEAR_NONE = Color(0, 0, 0, 0)

local function Slot(index)
	local w, h = ScrW(), ScrH()
	local entry = pool[index]
	if (entry and entry.w == w and entry.h == h) then return entry end

	local name = POOL_PREFIX..index.."_"..w.."x"..h
	local tex = GetRenderTargetEx(
		name,
		w,
		h,
		RT_SIZE_FULL_FRAME_BUFFER,
		MATERIAL_RT_DEPTH_SEPARATE,
		0,
		0,
		IMAGE_FORMAT_BGRA8888
	)

	entry = {
		w = w,
		h = h,
		tex = tex,
		mat = CreateMaterial(name.."_mat", "UnlitGeneric", {
			["$basetexture"] = tex:GetName(),
			["$translucent"] = 1,
			["$vertexcolor"] = 1,
			["$vertexalpha"] = 1,
			["$ignorez"] = 1
		})
	}

	pool[index] = entry

	return entry
end

local function DrawContents(clear, content, effects, w, h, x, y)
	render.Clear(clear.r, clear.g, clear.b, clear.a, true, true)

	if (content) then
		content(w, h, x, y)
	end

	if (effects) then
		render.UpdateScreenEffectTexture()
		effects(w, h, x, y)
	end
end

function ix.gratua.PanelRT(panel, opts, content, effects)
	if (!IsValid(panel)) then return false end

	opts = opts or {}

	local w, h = panel:GetWide(), panel:GetTall()
	if (w < 1 or h < 1) then return false end

	if (depth >= MAX_DEPTH) then return false end

	local sw, sh = ScrW(), ScrH()
	local x, y = panel:LocalToScreen(0, 0)

	local rt = Slot(depth + 1)
	local clear = opts.clear or (effects and CLEAR_OPAQUE or CLEAR_NONE)

	render.PushRenderTarget(rt.tex)
	depth = depth + 1
	peak = math.max(peak, depth)

	local success, err = pcall(DrawContents, clear, content, effects, w, h, x, y)
	render.PopRenderTarget()
	depth = depth - 1

	if (!success) then
		error(err, 0)
	end

	local tint = opts.color or color_white
	surface.SetMaterial(rt.mat)
	surface.SetDrawColor(tint.r, tint.g, tint.b, tint.a or 255)
	surface.DrawTexturedRectUV(0, 0, w, h, x / sw, y / sh, (x + w) / sw, (y + h) / sh)

	return true
end

local function DrawModel(entity, extra, w, h)
	entity:DrawModel()

	if (extra) then
		extra(entity, w, h)
	end
end

function ix.gratua.ModelPanelRT(panel, opts, effects, extra)
	return ix.gratua.PanelRT(panel, opts, function(w, h, x, y)
		local entity = panel.Entity
		if (!IsValid(entity)) then return end

		local camPos = panel:GetCamPos()

		cam.Start3D(
			camPos,
			(panel:GetLookAt() - camPos):Angle(),
			panel:GetFOV(),
			x,
			y,
			w,
			h,
			1,
			4096
		)
		local success, err = pcall(DrawModel, entity, extra, w, h)
		cam.End3D()

		if (!success) then
			error(err, 0)
		end
	end, effects)
end

hook.Add("OnScreenSizeChanged", "ixGratuaRTPool", function()
	pool = {}
	depth = 0
end)

function ix.gratua.RTPoolStats()
	local out = {
		peak = peak,
		targets = 0,
		w = 0,
		h = 0
	}

	for _, entry in pairs(pool) do
		out.targets = out.targets + 1
		out.w, out.h = entry.w, entry.h
	end

	return out
end
