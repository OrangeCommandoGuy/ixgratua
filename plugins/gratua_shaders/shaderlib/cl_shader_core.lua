--[[
	ix.shader - the Gra'tua shader library runtime.

	Units are compiled pixel shaders delivered by the versioned pack that
	cl_shaderpack.lua mounts; each unit declares a named parameter schema
	mapping friendly keys onto the sixteen screenspace_general constants.
	Presets are registered parameter tables validated against that schema at
	registration, so a typo fails at boot instead of drawing nothing; any call
	site can override any parameter inline. Colour ramps are 256x2 LUT render
	targets generated from Lua colour-stop tables and cached.

	Every unit reserves $c3_z for the clock and $c3_w for a global intensity,
	so one code path animates and dims the whole library.
]]

ix.shader = ix.shader or {}
ix.shader.units = ix.shader.units or {}
ix.shader.presets = ix.shader.presets or {}
ix.shader.materials = ix.shader.materials or {}

local SLOTS = {}

for i = 0, 3 do
	for _, comp in ipairs({"x", "y", "z", "w"}) do
		SLOTS["c" .. i .. comp] = "$c" .. i .. "_" .. comp
	end
end

-- special keys a preset may carry beyond the unit's constant schema
local SPECIALS = {
	color = true,	-- Color, vertex tint fed through the draw call
	blend = true,	-- "add" | "alpha" | "mul"
	ramp = true,	-- ITexture, or a colour-stop table passed to ix.shader.Ramp
	roll = true,	-- quad rotation in degrees (field)
	impacts = true,	-- {{dir = Vector, start = time}, ...} shell impact list
	contactWidth = true,
	contactGlitch = true,
	contactIntensity = true,
	scanPitch = true, -- crt over a panel: scanline spacing in PIXELS, which
					-- ix.shader.Panel converts to scanDensity from the panel's
					-- real height. scanDensity alone is per-panel-height, so a
					-- preset tuned on a small screen turns into thick stripes
					-- on a full-size menu.
	sunAz = true,	-- redscape: the sun's world bearing in degrees. A special
	sunElev = true,	-- rather than a constant because the pass turns the pair
					-- into a direction VECTOR for the matrix registers - so
					-- they would only waste two of the sixteen float slots.

	-- holo: the wireframe and the height gradient. All sixteen constants were
	-- already spoken for, and a model unit's ExtraParams columns 1 and 2 sit
	-- empty, so these ride the matrix rather than displace a raster parameter.
	wireCells = true,	-- wire cells across the subject's height
	wireWidth = true,	-- line thickness, in screen-space derivatives
	wireDrift = true,	-- how fast the lattice slides through the body
	wireGain = true,	-- wire brightness
	heightTint = true,	-- signed: >0 whitens toward the crown, <0 toward the feet

	-- ward: the flat floor of energy under the whole body, so a deflector
	-- washes its wearer in field colour instead of only outlining them.
	-- Rides the eye column's spare w (all sixteen constants are spoken for).
	base = true,

	-- ghost: the outline ring width in PIXELS. Lua-consumed - the ring is
	-- eight offset redraws, and the offset is a per-frame world distance
	-- derived from this - so it is a special rather than a constant.
	outline = true
}

local warned = {}

local function Warn(key, context)
	local id = context .. "." .. key

	if (!warned[id]) then
		warned[id] = true
		ErrorNoHalt("[ix.shader] unknown parameter '" .. key .. "' for " .. context .. "\n")
	end
end

--- Registers a shader unit. def.model is "20b" or "30"; def.params maps
-- friendly names to {slot, default, min, max}; def.base overrides material
-- keyvalues; def.defaults carries default specials (color, blend).
function ix.shader.Register(name, def)
	local compiled = {}

	for key, info in pairs(def.params) do
		local slot = SLOTS[info[1]]

		if (!slot) then
			error("[ix.shader] unit '" .. name .. "' param '" .. key .. "' names bad slot '" .. tostring(info[1]) .. "'")
		end

		compiled[#compiled + 1] = {
			key = key,
			slot = slot,
			default = info[2] or 0,
			min = info[3],
			max = info[4]
		}
	end

	def.compiled = compiled
	def.defaults = def.defaults or {}
	ix.shader.units[name] = def
end

--- Registers a preset as "unit.name". Keys are validated against the unit's
-- schema immediately - registration happens at boot, so a typo errors where
-- it can be seen instead of silently drawing nothing later.
function ix.shader.Preset(fullName, params)
	local unitName, presetName = fullName:match("^([^%.]+)%.(.+)$")

	if (!unitName) then
		error("[ix.shader] preset name must be 'unit.preset', got '" .. tostring(fullName) .. "'")
	end

	local unit = ix.shader.units[unitName]

	if (!unit) then
		error("[ix.shader] preset '" .. fullName .. "' names unknown unit '" .. unitName .. "'")
	end

	for key in pairs(params) do
		if (!unit.params[key] and !SPECIALS[key]) then
			error("[ix.shader] preset '" .. fullName .. "' sets unknown parameter '" .. key .. "'")
		end
	end

	ix.shader.presets[fullName] = params

	return params
end

function ix.shader.GetPreset(unitName, preset)
	if (istable(preset)) then return preset end
	if (!preset) then return nil end

	return ix.shader.presets[unitName .. "." .. preset]
end

--[[ ramps ------------------------------------------------------------------]]

local rampByTable = {}
local rampBySig = {}

local RAMP_FLAGS = bit.bor(2, 4, 8, 256) -- trilinear + clamp s/t, no depth

local function LerpColorStops(stops, frac)
	local prev = stops[1]

	if (frac <= prev[1]) then return prev[2] end

	for i = 2, #stops do
		local cur = stops[i]

		if (frac <= cur[1]) then
			local span = math.max(cur[1] - prev[1], 0.0001)
			local t = (frac - prev[1]) / span
			local a, b = prev[2], cur[2]

			return Color(
				Lerp(t, a.r, b.r),
				Lerp(t, a.g, b.g),
				Lerp(t, a.b, b.b),
				Lerp(t, a.a or 255, b.a or 255)
			)
		end

		prev = cur
	end

	return prev[2]
end

local function PaintRamp(rt, stops)
	render.PushRenderTarget(rt)
		cam.Start2D()
			for x = 0, 255 do
				local col = LerpColorStops(stops, x / 255)

				surface.SetDrawColor(col.r, col.g, col.b, 255)
				surface.DrawRect(x, 0, 1, 1)

				local a = col.a or 255
				surface.SetDrawColor(a, a, a, 255)
				surface.DrawRect(x, 1, 1, 1)
			end
		cam.End2D()
	render.PopRenderTarget()
end

local rampQueue = {}

local function FlushRampQueue()
	for i = 1, #rampQueue do
		PaintRamp(rampQueue[i][1], rampQueue[i][2])
	end

	table.Empty(rampQueue)
	hook.Remove("PreRender", "ixShaderRampPaint")
end

--- Builds (or fetches) a 256x2 ramp LUT from colour stops:
-- {{0, Color(..)}, {0.6, Color(..)}, {1, Color(..)}}. RGB lives on the top
-- row and alpha on the bottom row (as red), the MGFX layout, so gamma-on-
-- write never corrupts the alpha curve.
--
-- The paint is DEFERRED to the next PreRender: painting a render target in
-- the middle of a render pass silently produces garbage (measured live - a
-- LUT first built inside PostDrawTranslucentRenderables read back white),
-- so a palette's first-ever use costs one white frame instead.
function ix.shader.Ramp(stops)
	local cached = rampByTable[stops]
	if (cached) then return cached end

	local parts = {}

	for i = 1, #stops do
		local stop = stops[i]
		local col = stop[2]
		parts[#parts + 1] = string.format("%.3f:%d,%d,%d,%d", stop[1], col.r, col.g, col.b, col.a or 255)
	end

	local sig = table.concat(parts, ";")
	cached = rampBySig[sig]

	if (!cached) then
		local rt = GetRenderTargetEx("ixShaderRamp_" .. util.CRC(sig), 256, 2,
			RT_SIZE_LITERAL, MATERIAL_RT_DEPTH_NONE, RAMP_FLAGS, 0, IMAGE_FORMAT_BGRA8888)

		rampQueue[#rampQueue + 1] = {rt, stops}
		hook.Add("PreRender", "ixShaderRampPaint", FlushRampQueue)

		rampBySig[sig] = rt
		cached = rt
	end

	rampByTable[stops] = cached

	return cached
end

--[[ materials --------------------------------------------------------------]]

--- The one place the version prefix and the ps20b naming rule live: a "20b"
-- build is referenced as <version>_gratua_<name>_ps20 (the engine appends the
-- b itself), a "30" build by its exact name. Unit "field" ships in the pack
-- as "gratua_field".
function ix.shader.PixShader(name)
	local model = ix.shader.packUnits and ix.shader.packUnits["gratua_" .. name]
	if (!model or !ix.shader.packVersion) then return nil end

	local suffix = model == "30" and "_ps30" or "_ps20"

	return ix.shader.packVersion .. "_gratua_" .. name .. suffix
end

--- The library vertex shaders. Measured live: the stock screenspace_general
-- vertex path shreds world geometry into garbage triangles - only screen
-- overlays survive it - and studio models additionally need the model VS
-- paired with $softwareskin to receive skinned positions and real normals.
function ix.shader.VertexShader(stem)
	if (!ix.shader.packVersion) then return nil end

	return ix.shader.packVersion .. "_" .. (stem or "gratua") .. "_vs30"
end

function ix.shader.GetMaterial(name)
	local cache = ix.shader.materials

	-- a freshly mounted pack (new version, new names) invalidates every
	-- cached material - this is what makes the no-restart dev loop work
	if (cache.__version != ix.shader.packVersion) then
		table.Empty(cache)
		cache.__version = ix.shader.packVersion
	end

	local mat = cache[name]
	if (mat) then return mat end

	mat = ix.shader.BuildMaterial(name, "color/white", name)
	cache[name] = mat

	return mat
end

--- Builds one material for a unit. `rampName` becomes $texture1 AT CREATION,
-- which is the only time the engine binds it to a sampler, and `suffix`
-- distinguishes the material's engine-wide name.
function ix.shader.BuildMaterial(name, rampName, suffix)
	local unit = ix.shader.units[name]
	local pixshader = ix.shader.PixShader(name)

	if (!unit or !pixshader or !ix.shader.packMounted) then return nil end

	local kv

	if (unit.screen) then
		-- screen overlay. $vertextransform is NOT optional here: measured
		-- live, the stock vertex path rasterizes a "full-screen" quad as the
		-- top-right 3/4 of the screen AND delivers TEXCOORD0 as ~0 everywhere
		-- (so a uv-sampling pass reads one corner texel). With the flag the
		-- quad covers 144/144 probe cells and uv ramps a true 0..1.
		kv = {
			["$pixshader"] = pixshader,
			["$vertextransform"] = "1",
			["$ignorez"] = "1",
			["$vertexcolor"] = "0"
		}
	elseif (unit.studio) then
		-- studio model redraw: $softwareskin is what delivers skinned
		-- positions and real vertex normals to a custom VS (measured live;
		-- without it NORMAL reads garbage). unit.vs picks a variant VS.
		kv = {
			["$pixshader"] = pixshader,
			["$vertexshader"] = ix.shader.VertexShader(unit.vs or "gratua_model"),
			["$model"] = "1",
			["$vertexnormal"] = "1",
			["$softwareskin"] = "1",
			["$alpha_blend"] = "1",
			["$ignorez"] = "0"
		}
	elseif (unit.panel) then
		-- vgui surface drawing: the MGFX recipe - surface.* quads carry the
		-- vgui vertex stream, which the stock path drops entirely; the
		-- library VS + $vertextransform is what makes them rasterize
		kv = {
			["$pixshader"] = pixshader,
			["$vertexshader"] = ix.shader.VertexShader(),
			["$vertextransform"] = "1",
			["$vertexcolor"] = "1",
			["$alpha_blend"] = "1",
			["$ignorez"] = "1"
		}
	else
		-- world geometry: the MGFX/RNDX recipe, measured working on this box
		kv = {
			["$pixshader"] = pixshader,
			["$vertexshader"] = ix.shader.VertexShader(unit.vs),
			["$vertextransform"] = "1",
			["$vertexcolor"] = "1",
			["$alpha_blend"] = "1",
			["$ignorez"] = "0"
		}
	end

	-- THE RAMP SAMPLER IS BOUND AT CREATION AND ONLY AT CREATION. Measured
	-- live, twice: a material built without $texture1 never samples a ramp at
	-- all, and one built with a *placeholder* still samples the placeholder
	-- forever - `mat:SetTexture("$texture1", ramp)` afterwards reports success,
	-- GetTexture hands the new texture straight back, and the shader keeps
	-- reading white. Naming the real LUT here is what actually binds it, which
	-- is why the material identity below includes the ramp.
	kv["$texture1"] = rampName or "color/white"

	for key, value in pairs(unit.base or {}) do
		kv[key] = value
	end

	return CreateMaterial(
		"ixShader_" .. ix.shader.packVersion .. "_" .. (suffix or name),
		"screenspace_general", kv)
end

--- The material a unit must use to sample `rampTex`, built once per pairing.
-- Distinct ramps genuinely need distinct materials; there are only ever a
-- handful of LUTs alive, so the cache stays small.
local rampMaterials = {}

function ix.shader.RampMaterial(name, rampTex)
	local key = ix.shader.packVersion .. "|" .. name .. "|" .. rampTex:GetName()
	local mat = rampMaterials[key]

	if (mat) then return mat end

	mat = ix.shader.BuildMaterial(name, rampTex:GetName(),
		name .. "_r" .. util.CRC(rampTex:GetName()))

	rampMaterials[key] = mat

	return mat
end

function ix.shader.IsReady()
	return ix.shader.packMounted == true and ix.shader.packVersion != nil
end

--[[ parameter application --------------------------------------------------]]

local merged = {}

--- Resolves defaults <- preset <- overrides, clamps, writes the constants and
-- the ramp onto the material, and returns the merged special values. The
-- scratch table is reused; copy anything you keep.
function ix.shader.SetParams(name, mat, preset, overrides)
	local unit = ix.shader.units[name]
	if (!unit) then return nil end

	preset = ix.shader.GetPreset(name, preset)

	if (overrides) then
		for key in pairs(overrides) do
			if (!unit.params[key] and !SPECIALS[key]) then
				Warn(key, name)
			end
		end
	end

	-- specials first, so the numeric pass can react to the ramp
	for key in pairs(SPECIALS) do
		local value = overrides and overrides[key]
		if (value == nil and preset) then value = preset[key] end
		if (value == nil) then value = unit.defaults[key] end

		merged[key] = value
	end

	local rampTex = merged.ramp

	-- Colour stops are an ARRAY OF PAIRS, and saying so is what distinguishes
	-- them. Testing istable alone meant any other table shape - including a
	-- texture-like object - was fed to the LUT builder, which then indexed a
	-- stop that was not there.
	if (istable(rampTex) and istable(rampTex[1])) then
		rampTex = ix.shader.Ramp(rampTex)
		merged.ramp = rampTex
	end

	-- Swap to the material built AROUND this ramp (see BuildMaterial): the
	-- sampler cannot be repointed after creation, so the ramp decides which
	-- material we are allowed to draw with. Callers read merged.material.
	if (rampTex) then
		mat = ix.shader.RampMaterial(name, rampTex) or mat
		mat:SetTexture("$texture1", rampTex)
	end

	merged.material = mat

	local compiled = unit.compiled

	for i = 1, #compiled do
		local p = compiled[i]
		local key = p.key

		local value = overrides and overrides[key]
		if (value == nil and preset) then value = preset[key] end

		if (value == nil) then
			if (key == "time") then
				value = CurTime()
			elseif (key == "rampEnable") then
				value = rampTex and 1 or 0
			else
				value = p.default
			end
		end

		if (p.min and value < p.min) then value = p.min end
		if (p.max and value > p.max) then value = p.max end

		mat:SetFloat(p.slot, value)
	end

	return merged
end

--[[ drawing ----------------------------------------------------------------]]

local BLENDS = {
	add = {BLEND_SRC_ALPHA, BLEND_ONE},
	alpha = {BLEND_SRC_ALPHA, BLEND_ONE_MINUS_SRC_ALPHA},
	mul = {BLEND_DST_COLOR, BLEND_ZERO}
}

local white = Color(255, 255, 255)

local function PushDrawState(blend)
	local mode = BLENDS[blend] or BLENDS.add

	render.OverrideBlend(true, mode[1], mode[2], BLENDFUNC_ADD)
	render.OverrideDepthEnable(true, false)
end

local function PopDrawState()
	render.OverrideDepthEnable(false, false)
	render.OverrideBlend(false)
end

local function DrawFieldQuad(mat, pos, normal, size, color, roll)
	render.SetMaterial(mat)
	render.DrawQuadEasy(pos, normal, size, size, color, roll)
end

--- L1: radial field on a ground/facing quad. size is the full quad width in
-- world units; params speak UV space (radius 0.5 touches the quad edge).
function ix.shader.DrawField(pos, normal, size, preset, overrides)
	local mat = ix.shader.GetMaterial("field")
	if (!mat) then return false end

	local spec = ix.shader.SetParams("field", mat, preset, overrides)
	mat = spec.material or mat
	local color, roll = spec.color or white, spec.roll or 0

	PushDrawState(spec.blend)
	local drawn, err = pcall(DrawFieldQuad, mat, pos, normal, size, color, roll)
	PopDrawState()

	if (!drawn) then error(err, 0) end

	return true
end

--- L11: procedural backdrop on a quad - starfield, nebula, hyperspace.
-- Drive offsetX/offsetY per frame from the scene camera for parallax.
-- Defaults to the opaque "alpha" blend: a backdrop replaces what is behind
-- it (space includes its own black); pass blend = "add" for a glow overlay.
function ix.shader.DrawSpace(pos, normal, size, preset, overrides)
	local mat = ix.shader.GetMaterial("space")
	if (!mat) then return false end

	local spec = ix.shader.SetParams("space", mat, preset, overrides)
	mat = spec.material or mat

	PushDrawState(spec.blend or "alpha")
		render.SetMaterial(mat)
		render.DrawQuadEasy(pos, normal, size, size, spec.color or white, spec.roll or 0)
	PopDrawState()

	return true
end

--- L2: cross-profile beam between two points. Billboards toward the eye.
function ix.shader.DrawBeam(startPos, endPos, width, preset, overrides)
	local mat = ix.shader.GetMaterial("beam")
	if (!mat) then return false end

	local dir = endPos - startPos
	local length = dir:Length()
	if (length < 1) then return false end

	dir:Mul(1 / length)

	local mid = (startPos + endPos) * 0.5
	local side = dir:Cross(EyePos() - mid)

	if (side:LengthSqr() < 0.0001) then
		side = dir:Angle():Right()
	end

	side:Normalize()

	overrides = overrides or {}

	if (overrides.length == nil) then
		overrides.length = length
	end

	local spec = ix.shader.SetParams("beam", mat, preset, overrides)
	mat = spec.material or mat
	local col = spec.color or white
	local half = side * (width * 0.5)

	PushDrawState(spec.blend)
		render.SetMaterial(mat)

		local ok = pcall(function()
			mesh.Begin(MATERIAL_QUADS, 1)
				mesh.Position(startPos - half)
				mesh.TexCoord(0, 0, 0)
				mesh.Color(col.r, col.g, col.b, col.a)
				mesh.AdvanceVertex()

				mesh.Position(startPos + half)
				mesh.TexCoord(0, 0, 1)
				mesh.Color(col.r, col.g, col.b, col.a)
				mesh.AdvanceVertex()

				mesh.Position(endPos + half)
				mesh.TexCoord(0, 1, 1)
				mesh.Color(col.r, col.g, col.b, col.a)
				mesh.AdvanceVertex()

				mesh.Position(endPos - half)
				mesh.TexCoord(0, 1, 0)
				mesh.Color(col.r, col.g, col.b, col.a)
				mesh.AdvanceVertex()
			mesh.End()
		end)

		if (!ok) then
			ErrorNoHalt("[ix.shader] beam mesh draw failed\n")
		end
	PopDrawState()

	return true
end

--- L22: thruster exhaust along a chain of gas parcels. samples[1..count] are
-- {pos = Vector, u = age fraction 0..1, alpha = throttle 0..1}, nozzle first;
-- width is the full strip width in world units and the shader shapes the
-- bell inside it. Each link billboards toward the eye, so the chain the
-- caller integrates (emission point, exhaust velocity, drag) is what bends
-- the plume into a trail behind a moving flier.
local plumeSides = {}

function ix.shader.DrawPlume(samples, count, width, preset, overrides)
	local mat = ix.shader.GetMaterial("plume")
	if (!mat or count < 2) then return false end

	local length = 0

	for i = 2, count do
		length = length + samples[i].pos:Distance(samples[i - 1].pos)
	end

	if (length < 1) then return false end

	overrides = overrides or {}

	-- the noise is laid down per world unit, so the shader needs the strip's
	-- proportions; a caller may pin it for a strip whose length breathes
	if (overrides.aspect == nil) then
		overrides.aspect = length / math.max(width, 1)
	end

	local spec = ix.shader.SetParams("plume", mat, preset, overrides)
	mat = spec.material or mat

	local col = spec.color or white
	local eye = EyePos()
	local half = width * 0.5

	for i = 1, count do
		local pos = samples[i].pos
		local tangent = samples[math.min(i + 1, count)].pos - samples[math.max(i - 1, 1)].pos
		local side = tangent:Cross(eye - pos)

		if (side:LengthSqr() < 0.0001) then
			side = tangent:Angle():Right()
		end

		side:Normalize()
		side:Mul(half)
		plumeSides[i] = side
	end

	PushDrawState(spec.blend)
		render.SetMaterial(mat)

		local ok = pcall(function()
			mesh.Begin(MATERIAL_QUADS, count - 1)

			for i = 1, count - 1 do
				local a, b = samples[i], samples[i + 1]
				local sideA, sideB = plumeSides[i], plumeSides[i + 1]
				local alphaA = col.a * (a.alpha or 1)
				local alphaB = col.a * (b.alpha or 1)

				mesh.Position(a.pos - sideA)
				mesh.TexCoord(0, a.u, 0)
				mesh.Color(col.r, col.g, col.b, alphaA)
				mesh.AdvanceVertex()

				mesh.Position(a.pos + sideA)
				mesh.TexCoord(0, a.u, 1)
				mesh.Color(col.r, col.g, col.b, alphaA)
				mesh.AdvanceVertex()

				mesh.Position(b.pos + sideB)
				mesh.TexCoord(0, b.u, 1)
				mesh.Color(col.r, col.g, col.b, alphaB)
				mesh.AdvanceVertex()

				mesh.Position(b.pos - sideB)
				mesh.TexCoord(0, b.u, 0)
				mesh.Color(col.r, col.g, col.b, alphaB)
				mesh.AdvanceVertex()
			end

			mesh.End()
		end)

		if (!ok) then
			ErrorNoHalt("[ix.shader] plume mesh draw failed\n")
		end
	PopDrawState()

	return true
end

-- unit cone: apex at the origin, base ring at x = 1, radius 1; u wraps
-- around, v runs apex -> base. Cached on ix.shader so a refresh reuses it.
local CONE_SEGMENTS = 24

local function GetConeMesh()
	if (ix.shader.coneMesh) then return ix.shader.coneMesh end

	local obj = Mesh()

	local ok = pcall(function()
		mesh.Begin(obj, MATERIAL_TRIANGLES, CONE_SEGMENTS)

		for i = 0, CONE_SEGMENTS - 1 do
			local u0 = i / CONE_SEGMENTS
			local u1 = (i + 1) / CONE_SEGMENTS
			local a0 = u0 * math.pi * 2
			local a1 = u1 * math.pi * 2

			mesh.Position(vector_origin)
			mesh.TexCoord(0, (u0 + u1) * 0.5, 0)
			mesh.Color(255, 255, 255, 255)
			mesh.AdvanceVertex()

			mesh.Position(Vector(1, math.cos(a0), math.sin(a0)))
			mesh.TexCoord(0, u0, 1)
			mesh.Color(255, 255, 255, 255)
			mesh.AdvanceVertex()

			mesh.Position(Vector(1, math.cos(a1), math.sin(a1)))
			mesh.TexCoord(0, u1, 1)
			mesh.Color(255, 255, 255, 255)
			mesh.AdvanceVertex()
		end

		mesh.End()
	end)

	if (!ok) then
		ErrorNoHalt("[ix.shader] cone mesh build failed\n")
		return nil
	end

	ix.shader.coneMesh = obj

	return obj
end

local coneMatrix = Matrix()
local coneExtra = Matrix()
local coneAux = Matrix()

--- L3: volumetric cone from pos along dir. Colour comes from the ramp (the
-- mesh is cached with white vertices), so cone presets should carry one.
function ix.shader.DrawCone(pos, dir, length, radius, preset, overrides)
	local mat = ix.shader.GetMaterial("cone")
	local coneMesh = GetConeMesh()
	if (!mat or !coneMesh) then return false end

	local spec = ix.shader.SetParams("cone", mat, preset, overrides)
	mat = spec.material or mat

	-- The mesh is a hollow surface, so the shader cannot know how much medium
	-- a view ray crossed without being told where the cone actually is. Apex,
	-- axis and eye let it measure that per pixel, which is what gives the
	-- shaft a bright core instead of a uniform cardboard face.
	local axis = dir:GetNormalized()
	local eye = EyePos()

	coneExtra:SetUnpacked(
		pos.x, axis.x, 0, 0,
		pos.y, axis.y, 0, 0,
		pos.z, axis.z, 0, 0,
		radius, length, 0, 0
	)
	mat:SetMatrix("$viewprojmat", coneExtra)

	coneAux:SetUnpacked(
		eye.x, 0, 0, 0,
		eye.y, 0, 0, 0,
		eye.z, 0, 0, 0,
		1, 0, 0, 0
	)
	mat:SetMatrix("$invviewprojmat", coneAux)

	coneMatrix:Identity()
	coneMatrix:SetTranslation(pos)
	coneMatrix:SetAngles(dir:Angle())
	coneMatrix:SetScale(Vector(length, radius, radius))

	PushDrawState(spec.blend)
		render.SetMaterial(mat)

		cam.PushModelMatrix(coneMatrix)
			coneMesh:Draw()
		cam.PopModelMatrix()
	PopDrawState()

	return true
end

-- unit sphere: u wraps longitude, v runs pole -> pole. The shell shader reads
-- the model-space position as its outward normal, so the mesh needs no normal
-- data at all. Cached on ix.shader so a refresh reuses it.
local SPHERE_U, SPHERE_V = 32, 16

local function SphereVertex(u, v)
	local theta = u * math.pi * 2
	local phi = v * math.pi
	local sinPhi = math.sin(phi)

	return Vector(math.cos(theta) * sinPhi, math.sin(theta) * sinPhi, math.cos(phi))
end

local function GetSphereMesh()
	if (ix.shader.sphereMesh) then return ix.shader.sphereMesh end

	local obj = Mesh()

	local ok = pcall(function()
		mesh.Begin(obj, MATERIAL_TRIANGLES, SPHERE_U * SPHERE_V * 2)

		for iu = 0, SPHERE_U - 1 do
			for iv = 0, SPHERE_V - 1 do
				local u0, u1 = iu / SPHERE_U, (iu + 1) / SPHERE_U
				local v0, v1 = iv / SPHERE_V, (iv + 1) / SPHERE_V

				local p00, p10 = SphereVertex(u0, v0), SphereVertex(u1, v0)
				local p01, p11 = SphereVertex(u0, v1), SphereVertex(u1, v1)

				-- two triangles per patch; the pole rows degenerate harmlessly
				local quad = {
					{p00, u0, v0}, {p10, u1, v0}, {p11, u1, v1},
					{p00, u0, v0}, {p11, u1, v1}, {p01, u0, v1}
				}

				for i = 1, 6 do
					local vert = quad[i]

					mesh.Position(vert[1])
					mesh.TexCoord(0, vert[2], vert[3])
					mesh.Color(255, 255, 255, 255)
					mesh.AdvanceVertex()
				end
			end
		end

		mesh.End()
	end)

	if (!ok) then
		ErrorNoHalt("[ix.shader] sphere mesh build failed\n")
		return nil
	end

	ix.shader.sphereMesh = obj

	return obj
end

--[[ shell impacts ----------------------------------------------------------]]

-- newest-first ring of the four hits the shader can carry, weakly keyed so a
-- removed entity drops its list
ix.shader.shellImpacts = ix.shader.shellImpacts or setmetatable({}, {__mode = "k"})

local MAX_IMPACTS = 4

--- Registers a hit on an entity's shell; DrawShell picks the newest four up
-- automatically when drawing that entity. The direction from the shell centre
-- is captured now, so a moving entity keeps the ripple where the hit landed
-- on the surface. bTouch stores a NEGATIVE start time: the shader draws that
-- slot as a crossing contour instead of a ripple.
function ix.shader.ShellImpact(ent, worldPos, bTouch)
	local center = isvector(ent) and ent or ent:WorldSpaceCenter()
	local dir = worldPos - center
	dir:Normalize()

	local list = ix.shader.shellImpacts[ent]

	if (!list) then
		list = {}
		ix.shader.shellImpacts[ent] = list
	end

	table.insert(list, 1, {dir = dir, start = bTouch and -CurTime() or CurTime()})
	list[MAX_IMPACTS + 1] = nil

	return dir
end

local shellMatrix = Matrix()
local impactMatrix = Matrix()
local auxMatrix = Matrix()
local NO_IMPACTS = {}
local SHELL_CONTACT = {
	width = 12,
	maxWidth = 64,
	glitch = 0.85,
	maxGlitch = 2,
	intensity = 1,
	maxIntensity = 4
}

local shellDrawFrame = -2
local shellDepthReady = false

hook.Add("NeedsDepthPass", "ixShaderShellDepth", function()
	if (FrameNumber() - shellDrawFrame <= 1) then
		return true
	end
end)

--- L4: energy shell around an entity, or around a position vector. radius is
-- in world units. The target's ShellImpact list draws automatically (a held
-- vector keys the registry as well as an entity does); impacts may also be
-- passed inline as impacts = {{dir = Vector, start = time}}.
-- The shell and hexleak both read the framebuffer; refresh it once per frame
-- however many of them draw (UpdateScreenEffectTexture is a full-screen copy).
-- Declared HERE, above its first caller: a local defined further down the file
-- is not in scope for an earlier function, which would read as a nil global.
local fbFrame = -1

local function EnsureScreenTexture()
	local frame = FrameNumber()

	if (fbFrame != frame) then
		fbFrame = frame
		render.UpdateScreenEffectTexture()
	end
end

function ix.shader.DrawShell(target, radius, preset, overrides)
	local mat = ix.shader.GetMaterial("shell")
	local sphere = GetSphereMesh()
	if (!mat or !sphere) then return false end

	local frame = FrameNumber()

	if (shellDrawFrame != frame) then
		shellDepthReady = hook.Run("NeedsDepthPass") == true
		shellDrawFrame = frame
	end

	-- the shell refracts what is behind it, so the copy it samples has to be
	-- current; once a frame however many shells draw
	EnsureScreenTexture()

	local pos = isvector(target) and target or target:WorldSpaceCenter()

	local spec = ix.shader.SetParams("shell", mat, preset, overrides)
	mat = spec.material or mat
	local impacts = spec.impacts or ix.shader.shellImpacts[target] or NO_IMPACTS

	-- SetUnpacked is row-major and the register read is column-major, so each
	-- impact is written down a COLUMN: the shader's ExtraParams[k] then reads
	-- impact k as (dir.x, dir.y, dir.z, start) with no swizzling
	local i1, i2, i3, i4 = impacts[1], impacts[2], impacts[3], impacts[4]

	impactMatrix:SetUnpacked(
		i1 and i1.dir.x or 0, i2 and i2.dir.x or 0, i3 and i3.dir.x or 0, i4 and i4.dir.x or 0,
		i1 and i1.dir.y or 0, i2 and i2.dir.y or 0, i3 and i3.dir.y or 0, i4 and i4.dir.y or 0,
		i1 and i1.dir.z or 0, i2 and i2.dir.z or 0, i3 and i3.dir.z or 0, i4 and i4.dir.z or 0,
		i1 and i1.start or 0, i2 and i2.start or 0, i3 and i3.start or 0, i4 and i4.start or 0
	)
	mat:SetMatrix("$viewprojmat", impactMatrix)

	local eye = EyePos()
	local inv = 1 / math.max(radius, 0.001)
	local contactWidth = math.Clamp(tonumber(spec.contactWidth) or SHELL_CONTACT.width, 1, SHELL_CONTACT.maxWidth)
	local contactGlitch = math.Clamp(tonumber(spec.contactGlitch) or SHELL_CONTACT.glitch, 0, SHELL_CONTACT.maxGlitch)
	local contactIntensity = math.Clamp(
		tonumber(spec.contactIntensity) or SHELL_CONTACT.intensity, 0, SHELL_CONTACT.maxIntensity
	)
	local depthReady = shellDepthReady and 1 or 0

	-- The eye goes to the shader UNTOUCHED. An earlier latch quantized its
	-- length near the surface to stop face-swap strobing, but that fought the
	-- Lua-side inside/outside crossfade - parameters blended smoothly while
	-- the shader's geometry stepped. The near-camera fade in the shader is
	-- what actually makes the crossing read right, and it wants the true eye.
	local ex, ey, ez = (eye.x - pos.x) * inv, (eye.y - pos.y) * inv, (eye.z - pos.z) * inv

	auxMatrix:SetUnpacked(
		ex, contactWidth, 0, 0,
		ey, contactGlitch, 0, 0,
		ez, contactIntensity, 0, 0,
		math.max(radius, 1), depthReady, 0, 0
	)
	mat:SetMatrix("$invviewprojmat", auxMatrix)

	shellMatrix:Identity()
	shellMatrix:SetTranslation(pos)
	shellMatrix:SetScale(Vector(radius, radius, radius))

	-- The sphere passes THROUGH world geometry (its lower half is buried, and
	-- a big dome grazes walls), so along every such seam its depth ties the
	-- brush depth and the test resolves the tie differently frame to frame -
	-- chaotic shimmer that is worst at range (less depth precision) and gone
	-- up close. Same class of bug, same fix, as the veil model redraw: pull
	-- our fragments 0.01% nearer so ties resolve our way, every frame.
	render.DepthRange(0, 0.9999)
	PushDrawState(spec.blend)
		render.SetMaterial(mat)

		cam.PushModelMatrix(shellMatrix)
			sphere:Draw()
		cam.PopModelMatrix()
	PopDrawState()
	render.DepthRange(0, 1)

	return true
end

--[[ model units -------------------------------------------------------------]]

local modelAux = Matrix()
local modelExtra = Matrix()

local function DrawModelUnit(name, ent, preset, overrides)
	local mat = ix.shader.GetMaterial(name)
	if (!mat or !IsValid(ent)) then return false end

	local spec = ix.shader.SetParams(name, mat, preset, overrides)
	mat = spec.material or mat

	-- $softwareskin hands the VS WORLD-space skinned vertices (measured: a
	-- chest pixel matched the world-space prediction, not entity-local), so
	-- the eye ships in world space and the entity origin rides ExtraParams
	-- so shaders can anchor scanlines and windows to the model. Both are
	-- written down column 0 like every library matrix constant.
	local eye = EyePos()
	local origin = ent:GetPos()

	modelAux:SetUnpacked(
		eye.x, 0, 0, 0,
		eye.y, 0, 0, 0,
		eye.z, 0, 0, 0,
		1, 0, 0, 0
	)
	mat:SetMatrix("$invviewprojmat", modelAux)

	-- Columns 1 and 2 carry whatever the unit could not fit in its sixteen
	-- constants (holo's wireframe and height gradient); a unit that declares
	-- none of them just gets zeroes and ignores them.
	modelExtra:SetUnpacked(
		origin.x, spec.wireWidth or 0, spec.heightTint or 0, 0,
		origin.y, spec.wireDrift or 0, 0, 0,
		origin.z, spec.wireGain or 0, 0, 0,
		1, spec.wireCells or 0, 0, 0
	)
	mat:SetMatrix("$viewprojmat", modelExtra)

	-- A model unit REDRAWS geometry the engine already drew, at bit-identical
	-- depth, so the two fight for every pixel: the effect comes out shredded
	-- into patches rather than covering the surface, and at normal strength
	-- that fragmentation just reads as noise - which is what "the veil is not
	-- drawing" actually looked like. Compressing the far plane a hair pulls the
	-- redraw in front of its own source and settles it. Same trick a decal uses.
	render.DepthRange(0, 0.9999)

	PushDrawState(spec.blend)
		render.MaterialOverride(mat)
		ent:DrawModel()
		render.MaterialOverride()
	PopDrawState()

	render.DepthRange(0, 1)

	return true
end

local wardExtra = Matrix()
local NO_IMPACT_LIST = {}

--- L15: personal deflector worn ON the model. Unlike DrawShell's bubble this
-- lays the energy over the body itself, so it reads as armour. Impacts come
-- from the same ix.shader.ShellImpact registry (or inline via
-- overrides.impacts) and ripple across the silhouette from where the round
-- actually landed.
function ix.shader.DrawWard(ent, preset, overrides)
	local mat = ix.shader.GetMaterial("ward")
	if (!mat or !IsValid(ent)) then return false end

	local spec = ix.shader.SetParams("ward", mat, preset, overrides)
	mat = spec.material or mat

	local eye = EyePos()

	modelAux:SetUnpacked(
		eye.x, 0, 0, 0,
		eye.y, 0, 0, 0,
		eye.z, 0, 0, 0,
		math.Clamp(spec.base or 0, 0, 1), 0, 0, 0
	)
	mat:SetMatrix("$invviewprojmat", modelAux)

	local origin = ent:GetPos()
	local mins, maxs = ent:GetCollisionBounds()
	local height = math.max(maxs.z - mins.z, 1)

	-- column 0 is the body frame (origin + height); columns 1..3 are the three
	-- newest impacts, each (world unit dir from centre, start time)
	local list = spec.impacts or ix.shader.shellImpacts[ent] or NO_IMPACT_LIST
	local i1, i2, i3 = list[1], list[2], list[3]

	wardExtra:SetUnpacked(
		origin.x, i1 and i1.dir.x or 0, i2 and i2.dir.x or 0, i3 and i3.dir.x or 0,
		origin.y, i1 and i1.dir.y or 0, i2 and i2.dir.y or 0, i3 and i3.dir.y or 0,
		origin.z, i1 and i1.dir.z or 0, i2 and i2.dir.z or 0, i3 and i3.dir.z or 0,
		height, i1 and i1.start or 0, i2 and i2.start or 0, i3 and i3.start or 0
	)
	mat:SetMatrix("$viewprojmat", wardExtra)

	-- Every model unit REDRAWS geometry the engine already drew, at
	-- bit-identical depth, so the two fight for every pixel. This one was the
	-- exception that never took the fix, and it showed as a shredded,
	-- speckled ward rather than as an obvious depth fight - readable only
	-- once the field covered the whole body instead of tracing its outline.
	render.DepthRange(0, 0.9999)

	PushDrawState(spec.blend)
		render.MaterialOverride(mat)
		ent:DrawModel()
		render.MaterialOverride()
	PopDrawState()

	render.DepthRange(0, 1)

	return true
end

local sliceExtra = Matrix()

--- L16: the field's cross-section on a body crossing it. Redraws the entity
-- with only the geometry near the sphere surface lit - energy lines along
-- the cut. centre/radius describe the field in world space; colour rides the
-- ramp (pass one built from the field's tint).
function ix.shader.DrawSlice(ent, centre, radius, preset, overrides)
	local mat = ix.shader.GetMaterial("slice")
	if (!mat or !IsValid(ent)) then return false end

	local spec = ix.shader.SetParams("slice", mat, preset, overrides)
	mat = spec.material or mat

	local eye = EyePos()

	modelAux:SetUnpacked(
		eye.x, 0, 0, 0,
		eye.y, 0, 0, 0,
		eye.z, 0, 0, 0,
		1, 0, 0, 0
	)
	mat:SetMatrix("$invviewprojmat", modelAux)

	local origin = ent:GetPos()

	sliceExtra:SetUnpacked(
		origin.x, centre.x, 0, 0,
		origin.y, centre.y, 0, 0,
		origin.z, centre.z, 0, 0,
		1, math.max(radius, 1), 0, 0
	)
	mat:SetMatrix("$viewprojmat", sliceExtra)

	-- same depth compression as every model redraw (see DrawModelUnit)
	render.DepthRange(0, 0.9999)

	PushDrawState(spec.blend)
		render.MaterialOverride(mat)
		ent:DrawModel()
		render.MaterialOverride()
	PopDrawState()

	render.DepthRange(0, 1)

	return true
end

--- L5: status/silhouette veil - a material-override redraw of the entity.
-- Call from the entity's draw pass (PostPlayerDraw and friends); stacked
-- statuses are stacked calls or summed parameter sets, consumer's choice.
function ix.shader.DrawVeil(ent, preset, overrides)
	return DrawModelUnit("veil", ent, preset, overrides)
end

--- L6: hologram redraw. When the hologram replaces the entity rather than
-- overlaying it, the consumer hides the entity's own draw (SetNoDraw) and
-- calls this from a render hook.
function ix.shader.DrawHolo(ent, preset, overrides)
	return DrawModelUnit("holo", ent, preset, overrides)
end

--- L13: entity glitch - the target redrawn as flowing refraction of the
-- scene behind it, plus ghost echoes that orbit smoothly at world offsets so
-- the glitch leaks outside the silhouette. The vertex field in the VS is
-- STATIC in world space (measured: no material constant reaches a custom
-- VS), so vglitch here sways the render origin through it - that traversal
-- is what animates the geometric shears and spikes. Call from a draw pass;
-- works as an overlay on a visible entity or as the whole body of a
-- SetNoDraw one.
function ix.shader.DrawHexLeak(ent, preset, overrides)
	local mat = ix.shader.GetMaterial("hexleak")
	if (!mat or !IsValid(ent)) then return false end

	EnsureScreenTexture()

	local spec = ix.shader.SetParams("hexleak", mat, preset, overrides)
	mat = spec.material or mat

	local eye = EyePos()
	local origin = ent:GetPos()

	modelAux:SetUnpacked(
		eye.x, 0, 0, 0,
		eye.y, 0, 0, 0,
		eye.z, 0, 0, 0,
		1, 0, 0, 0
	)
	mat:SetMatrix("$invviewprojmat", modelAux)

	modelExtra:SetUnpacked(
		origin.x, 0, 0, 0,
		origin.y, 0, 0, 0,
		origin.z, 0, 0, 0,
		1, 0, 0, 0
	)
	mat:SetMatrix("$viewprojmat", modelExtra)

	local vglitch = mat:GetFloat("$c3_x") or 0
	local swayed = false

	if (vglitch > 0) then
		local t = CurTime()
		local sway = Vector(
			math.sin(t * 2.1) + 0.6 * math.sin(t * 4.7),
			math.sin(t * 1.7 + 1.3) + 0.6 * math.sin(t * 3.9 + 0.7),
			0.7 * math.sin(t * 2.9 + 2.1)
		) * (vglitch * 1.2)

		ent:SetRenderOrigin(origin + sway)
		swayed = true
	end

	PushDrawState(spec.blend)
		render.MaterialOverride(mat)
		ent:DrawModel()
		render.MaterialOverride()
	PopDrawState()

	-- ghost echoes: two additive redraws orbiting the body on smooth curves -
	-- the leak drifts rather than teleporting. The flow anchor stays the true
	-- origin, so the pattern slides over the echoes.
	local ghostDist = mat:GetFloat("$c3_y") or 0

	if (ghostDist > 0) then
		local baseIntensity = mat:GetFloat("$c3_w") or 1
		local t = CurTime()

		PushDrawState("add")
			render.MaterialOverride(mat)

			for g = 1, 2 do
				local ph = g * 2.4
				local off = Vector(
					math.sin(t * 0.9 + ph) + 0.5 * math.sin(t * 2.3 + ph * 1.7),
					math.cos(t * 0.7 + ph) + 0.5 * math.sin(t * 1.9 + ph),
					0.35 * math.sin(t * 1.3 + ph)
				) * (ghostDist * 0.6)

				mat:SetFloat("$c3_w", baseIntensity * 0.3)
				ent:SetRenderOrigin(origin + off)
				ent:DrawModel()
			end

			render.MaterialOverride()
		PopDrawState()

		mat:SetFloat("$c3_w", baseIntensity)
		swayed = true
	end

	if (swayed) then
		ent:SetRenderOrigin(nil)
	end

	return true
end

--[[ placement ghost ---------------------------------------------------------]]

-- L20 ghost is the placement preview. The studio unit shades the body; this
-- helper stacks the passes that turn one model into a spatial read, so a
-- consumer makes ONE call from its entity's RenderOverride:
--   1. depth prepass  - the nearest ghost surface into the scene depth, colour
--                       untouched, so the body can never show its far side
--                       through its near side
--   2. body           - the lit blueprint, depth-tested against that prepass
--                       through the SAME material and vertex path, so its
--                       depth ties the prepass exactly and needs no bias;
--                       every pixel it lands on is marked in the stencil
--   3. x-ray          - a hatched flat fill, depth ignored, ONLY on pixels the
--                       body did not mark: the part of the ghost the world
--                       hides still shows, and shows as hidden
--   4. outline ring   - the model redrawn on top of everything, offset a few
--                       pixels in eight compass directions and kept OUTSIDE
--                       the marked silhouette by the stencil: a crisp,
--                       constant-width edge no model pass could paint alone
--   5. the stencil bit is handed back inside the silhouette
--
-- The bit is 0x80. Against every other user of the buffer (0x60 shadermask,
-- 0x30 ssr, 125 contact shadows, 68 viewmodel, 9 3D2D divider, 1 toolkit and
-- effects) it is the one nobody sets, and the write mask keeps these passes
-- off theirs.
local GHOST_STENCIL = 0x80

-- eight compass taps: dilating in four directions leaves a notch at every
-- corner of the ring; eight closes them
local GHOST_TAPS = {
	{1, 0}, {-1, 0}, {0, 1}, {0, -1},
	{0.7071, 0.7071}, {-0.7071, 0.7071}, {0.7071, -0.7071}, {-0.7071, -0.7071}
}

local ghostExtra = Matrix()

--- L20: the placement preview. Draws `ent` as a solid blueprint with an
-- outline ring and an x-ray fill for whatever the world hides. Call it from
-- the entity's RenderOverride (a translucent ClientsideModel), main pass
-- only. Colour rides the ramp; `outline` (a special, pixels) sets the ring
-- width and 0 drops the ring; `xray` 0 drops the hidden-part fill.
function ix.shader.DrawGhost(ent, preset, overrides)
	local mat = ix.shader.GetMaterial("ghost")
	if (!mat or !IsValid(ent)) then return false end

	-- the seam reads the scene's depth key, so the copy has to predate every
	-- ghost pass; shared with the shell and hexleak refreshes
	EnsureScreenTexture()

	local spec = ix.shader.SetParams("ghost", mat, preset, overrides)
	mat = spec.material or mat

	local eye = EyePos()
	local origin = ent:GetPos()
	local ang = ent:GetAngles()
	local mins, maxs = ent:OBBMins(), ent:OBBMaxs()
	local up, fwd = ang:Up(), ang:Forward()
	local height = math.max(maxs.z - mins.z, 1)

	-- the key light is VIEW-relative, above and left of the camera, so the
	-- form reads the same however the player walks around the ghost
	local view = EyeAngles()
	local light = view:Up() * 0.75 - view:Right() * 0.45 - view:Forward() * 0.5
	light:Normalize()

	modelAux:SetUnpacked(
		eye.x, 0, 0, 0,
		eye.y, 0, 0, 0,
		eye.z, 0, 0, 0,
		1, 0, 0, 0
	)
	mat:SetMatrix("$invviewprojmat", modelAux)

	ghostExtra:SetUnpacked(
		origin.x, up.x, fwd.x, light.x,
		origin.y, up.y, fwd.y, light.y,
		origin.z, up.z, fwd.z, light.z,
		height, mins.z, 0, 0
	)
	mat:SetMatrix("$viewprojmat", ghostExtra)

	local xray = mat:GetFloat("$c2_y") or 0
	local outline = tonumber(spec.outline) or 0
	local bStencil = xray > 0 or outline > 0

	PushDrawState(spec.blend or "alpha")
	render.MaterialOverride(mat)

	render.OverrideDepthEnable(true, true)
	render.OverrideColorWriteEnable(true, false)
		ent:DrawModel()
	render.OverrideColorWriteEnable(false, false)
	render.OverrideDepthEnable(true, false)

	if (bStencil) then
		render.SetStencilEnable(true)
		render.SetStencilWriteMask(GHOST_STENCIL)
		render.SetStencilTestMask(GHOST_STENCIL)
		render.SetStencilReferenceValue(GHOST_STENCIL)
		render.SetStencilFailOperation(STENCILOPERATION_KEEP)
		render.SetStencilZFailOperation(STENCILOPERATION_KEEP)
		render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_ALWAYS)
		render.SetStencilPassOperation(STENCILOPERATION_REPLACE)
	end

	mat:SetFloat("$c2_w", 0)
	ent:DrawModel()

	if (bStencil) then
		-- depth ignored from here on: the first fragment per pixel wins, and
		-- the stencil keeps it off the pixels the body already owns
		render.DepthRange(0, 0)
		render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_NOTEQUAL)

		if (xray > 0) then
			mat:SetFloat("$c2_w", 1)
			ent:DrawModel()
		else
			render.OverrideColorWriteEnable(true, false)
				ent:DrawModel()
			render.OverrideColorWriteEnable(false, false)
		end

		if (outline > 0) then
			render.SetStencilPassOperation(STENCILOPERATION_KEEP)
			mat:SetFloat("$c2_w", 2)

			-- pixels -> world units at the ghost's distance, through the
			-- render view's true horizontal fov (see PrepareRedscape)
			local setup = render.GetViewSetup()
			local dist = math.max(eye:Distance(ent:WorldSpaceCenter()), 1)
			local step = outline * dist * 2 * math.tan(math.rad(setup.fov) * 0.5) / ScrW()
			local right, vup = setup.angles:Right(), setup.angles:Up()

			for t = 1, #GHOST_TAPS do
				local tap = GHOST_TAPS[t]

				ent:SetRenderOrigin(origin + right * (tap[1] * step) + vup * (tap[2] * step))
				ent:DrawModel()
			end

			ent:SetRenderOrigin(nil)
		end

		render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_ALWAYS)
		render.SetStencilPassOperation(STENCILOPERATION_REPLACE)
		render.SetStencilReferenceValue(0)
		render.OverrideColorWriteEnable(true, false)
			ent:DrawModel()
		render.OverrideColorWriteEnable(false, false)

		render.SetStencilEnable(false)
		render.SetStencilWriteMask(0xFF)
		render.SetStencilTestMask(0xFF)
		render.DepthRange(0, 1)
	end

	render.MaterialOverride()
	PopDrawState()

	return true
end

--[[ screen stacks ----------------------------------------------------------]]

-- Grade and signal share one mechanism: callers push named entries with a
-- priority and a fade envelope, the highest-priority entry renders as a
-- full-screen pass, and popped entries fade out before vanishing. Every pass
-- honours ix.shadermask and bails while a focus shell is open. The previous
-- instance's stack survives a Lua refresh.
-- `prepare(mat, entry, scratch)` runs after the constants are written and
-- before the quad goes down, for a unit that needs more than 16 floats - the
-- camera basis, a world direction, anything that has to ride the matrix
-- registers. It is optional; most screen units do not have one.
local function MakeScreenStack(unitName, hookName, previous, prepare)
	local stack = previous and previous.stack or {}
	local api = {stack = stack}

	function api.Push(id, preset, overrides, info)
		info = info or {}

		stack[id] = {
			preset = preset,
			overrides = overrides,
			priority = info.priority or 0,
			fadeIn = info.fadeIn or 0.5,
			fadeOut = info.fadeOut or 0.5,
			-- mask = false is the cinematic form: the pass covers 3D2D
			-- panels too. Default true keeps world UI readable through
			-- status tints and gentler grades.
			mask = info.mask != false,
			start = CurTime()
		}
	end

	function api.Pop(id)
		local entry = stack[id]

		if (entry and !entry.removing) then
			entry.removing = CurTime()
		end
	end

	local function Top()
		local best, bestPriority

		for id, entry in pairs(stack) do
			if (entry.removing and (entry.fadeOut <= 0 or CurTime() - entry.removing >= entry.fadeOut)) then
				stack[id] = nil
			elseif (!best or entry.priority > bestPriority) then
				best = entry
				bestPriority = entry.priority
			end
		end

		return best
	end

	local scratch = {}

	hook.Add("RenderScreenspaceEffects", hookName, function()
		local entry = Top()
		if (!entry) then return end

		if (ix.shadermask and ix.shadermask.Suppressed()) then return end

		local mat = ix.shader.GetMaterial(unitName)
		if (!mat) then return end

		-- envelope: fade in from push, fade out from pop
		local env = 1

		if (entry.fadeIn > 0) then
			env = math.min(1, (CurTime() - entry.start) / entry.fadeIn)
		end

		if (entry.removing) then
			env = env * math.max(0, 1 - (CurTime() - entry.removing) / math.max(entry.fadeOut, 0.001))
		end

		table.Empty(scratch)

		if (entry.overrides) then
			for key, value in pairs(entry.overrides) do
				scratch[key] = value
			end
		end

		scratch.intensity = (scratch.intensity or 1) * env

		render.UpdateScreenEffectTexture()

		local spec = ix.shader.SetParams(unitName, mat, entry.preset, scratch)
		mat = spec.material or mat

		if (prepare) then prepare(mat, spec, entry) end

		local bMasked = entry.mask and ix.shadermask and ix.shadermask.Begin() or false
			render.SetMaterial(mat)
			render.DrawScreenQuad()
		if (bMasked) then ix.shadermask.Finish() end
	end)

	return api
end

-- L7: scenes and statuses push grades (ix.shader.grade.Push/Pop).
-- L8: comlinks, jammers and dying feeds push signal entries the same way;
-- drive quality per frame through the entry's overrides table.
-- L12: slicing sequences, corrupted feeds and vision beats push hexglitch -
-- the live view carved into hex cells that leak, split and posterize, with
-- the CRT tear layer underneath; intensity fades back to the clean frame.
-- L14: the antiforce trip replaces the world outright (ix.shader.redscape) -
-- it generates its own sea and sky and keeps only near geometry, as
-- silhouettes, so intensity is the dissolve INTO somewhere else.
ix.shader.grade = MakeScreenStack("grade", "ixShaderGrade", ix.shader.grade)
ix.shader.signal = MakeScreenStack("signal", "ixShaderSignal", ix.shader.signal)
ix.shader.hexglitch = MakeScreenStack("hexglitch", "ixShaderHexglitch", ix.shader.hexglitch)

-- L14 redscape is the one screen unit that paints a PLACE rather than a
-- treatment, so it needs the camera to be a real camera: the pass hands the
-- shader the view basis and the projection half-extents, and every pixel
-- builds its own world ray from them. That is what makes the sun hold its
-- bearing and the horizon stay level while you look around.
local redscapeExtra = Matrix()

local function PrepareRedscape(mat, spec)
	-- The RENDER view, not EyeAngles(): they agree in normal play, but a
	-- cinematic camera or a vehicle moves this one and leaves eye angles
	-- behind, and the trip is exactly the sort of thing a cutscene drives.
	local view = render.GetViewSetup()
	local ang = view.angles
	local fwd, rgt, up = ang:Forward(), ang:Right(), ang:Up()

	-- view.fov is the TRUE horizontal fov of the frame, already carrying
	-- Source's widescreen correction (measured: an authored 75 arrives here as
	-- 91.3 at 16:9), so no reconstruction from GetFOV() is needed.
	local tanX = math.tan(math.rad(view.fov) * 0.5)
	local tanY = tanX / (view.aspect or (ScrW() / ScrH()))

	local az = math.rad(spec.sunAz or 215)
	local el = math.rad(spec.sunElev or 0)
	local ce = math.cos(el)

	redscapeExtra:SetUnpacked(
		fwd.x, rgt.x, up.x, math.cos(az) * ce,
		fwd.y, rgt.y, up.y, math.sin(az) * ce,
		fwd.z, rgt.z, up.z, math.sin(el),
		tanX, tanY, 0, 0
	)
	mat:SetMatrix("$viewprojmat", redscapeExtra)
end

ix.shader.redscape = MakeScreenStack("redscape", "ixShaderRedscape", ix.shader.redscape, PrepareRedscape)

--[[ heat haze --------------------------------------------------------------]]

-- L16 haze is not a stack: callers register emitters for THIS frame and one
-- pass serves all of them, so a burning barrel, an engine wash and a fresh
-- blast cost a single full-screen draw between them.
--
--     ix.shader.haze.Add(pos, radius, strength)   -- world units, per frame
--     ix.shader.haze.ambient = 0.3                -- whole-frame shimmer
ix.shader.haze = ix.shader.haze or {}
ix.shader.haze.ambient = ix.shader.haze.ambient or 0

local HAZE_MAX = 8

local hazePool = {}
local hazeCount = 0

for i = 1, 32 do hazePool[i] = {} end

--- Registers a heat source for this frame. radius is in world units; the
-- pass projects it to a screen radius so distance falls off naturally.
function ix.shader.haze.Add(pos, radius, strength)
	if (hazeCount >= #hazePool) then return false end

	hazeCount = hazeCount + 1

	local slot = hazePool[hazeCount]
	slot.pos = pos
	slot.radius = radius or 32
	slot.strength = strength or 1

	return true
end

local hazeExtra = Matrix()
local hazeAux = Matrix()
local hazeScratch = {}
local hazePicked = {}

local function HazeScreenRadius(pos, worldRadius, right)
	local a = pos:ToScreen()
	local b = (pos + right * worldRadius):ToScreen()
	local dx, dy = b.x - a.x, b.y - a.y

	return a, math.sqrt(dx * dx + dy * dy)
end

hook.Add("RenderScreenspaceEffects", "ixShaderHaze", function()
	if (ix.shader.haze.enabled == false) then
		hazeCount = 0
		return
	end

	local ambient = math.Clamp(ix.shader.haze.ambient or 0, 0, 1)

	if (hazeCount == 0 and ambient <= 0.001) then return end

	-- no shadermask: heat sits in the air BETWEEN the eye and everything else,
	-- so a 3D2D panel seen through a fire should bend along with the wall
	-- behind it. Masking would leave the panel unnaturally crisp.
	local mat = ix.shader.GetMaterial("haze")

	if (!mat) then
		hazeCount = 0
		return
	end

	-- project this frame's emitters; drop anything behind the eye or too
	-- small on screen to be worth a term
	local right = EyeAngles():Right()
	local picked = 0

	table.Empty(hazePicked)

	for i = 1, hazeCount do
		local slot = hazePool[i]
		local screen, radius = HazeScreenRadius(slot.pos, slot.radius, right)

		if (screen.visible and radius >= 4) then
			picked = picked + 1
			hazePicked[picked] = {screen.x, screen.y, radius, slot.strength}
		end
	end

	hazeCount = 0

	if (picked == 0 and ambient <= 0.001) then return end

	-- strongest first, so a full frame keeps the emitters that matter
	table.sort(hazePicked, function(a, b) return (a[4] * a[3]) > (b[4] * b[3]) end)

	local function Column(k)
		local e = hazePicked[k]
		if (!e) then return 0, 0, 0, 0 end
		return e[1], e[2], e[3], e[4]
	end

	local a1x, a1y, a1r, a1s = Column(1)
	local a2x, a2y, a2r, a2s = Column(2)
	local a3x, a3y, a3r, a3s = Column(3)
	local a4x, a4y, a4r, a4s = Column(4)

	hazeExtra:SetUnpacked(
		a1x, a2x, a3x, a4x,
		a1y, a2y, a3y, a4y,
		a1r, a2r, a3r, a4r,
		a1s, a2s, a3s, a4s
	)
	mat:SetMatrix("$viewprojmat", hazeExtra)

	local b1x, b1y, b1r, b1s = Column(5)
	local b2x, b2y, b2r, b2s = Column(6)
	local b3x, b3y, b3r, b3s = Column(7)
	local b4x, b4y, b4r, b4s = Column(8)

	hazeAux:SetUnpacked(
		b1x, b2x, b3x, b4x,
		b1y, b2y, b3y, b4y,
		b1r, b2r, b3r, b4r,
		b1s, b2s, b3s, b4s
	)
	mat:SetMatrix("$invviewprojmat", hazeAux)

	table.Empty(hazeScratch)

	if (ix.shader.haze.overrides) then
		for key, value in pairs(ix.shader.haze.overrides) do
			hazeScratch[key] = value
		end
	end

	hazeScratch.ambient = ambient
	hazeScratch.count = math.min(picked, HAZE_MAX)

	render.UpdateScreenEffectTexture()
	local _spec = ix.shader.SetParams("haze", mat, ix.shader.haze.preset, hazeScratch)
	mat = _spec.material or mat

	render.SetMaterial(mat)
	render.DrawScreenQuad()
end)

--[[ lens -------------------------------------------------------------------]]

-- L19 lens is water on the viewport. It has no emitters and no stack: one
-- scalar says how wet the glass is, and a splash decays on top of it.
--
--     ix.shader.lens.amount = 0.6          -- standing rain
--     ix.shader.lens.Splash(1, 2.5)        -- a sudden spatter that dries off
--     ix.shader.lens.preset = "blood"
ix.shader.lens = ix.shader.lens or {}
ix.shader.lens.amount = ix.shader.lens.amount or 0

--- A sudden wetting that decays back to the standing amount.
function ix.shader.lens.Splash(amount, duration)
	ix.shader.lens.splashAmount = math.Clamp(amount or 1, 0, 1)
	ix.shader.lens.splashTime = math.max(duration or 2.5, 0.05)
	ix.shader.lens.splashAt = CurTime()
end

local lensScratch = {}

hook.Add("RenderScreenspaceEffects", "ixShaderLens", function()
	local api = ix.shader.lens
	local amount = math.Clamp(api.amount or 0, 0, 1)

	if (api.splashAt) then
		local left = 1 - (CurTime() - api.splashAt) / api.splashTime

		if (left > 0) then
			-- squared so a splash sheets off fast and then lingers thin
			amount = math.max(amount, (api.splashAmount or 0) * left * left)
		else
			api.splashAt = nil
		end
	end

	if (amount <= 0.002) then return end

	-- NO shadermask here, deliberately. The mask exists to keep world-space
	-- 3D2D panels readable through a pass that treats the WORLD. Water is on
	-- the camera itself: it sits in front of everything the camera can see,
	-- panels included, so masking it would carve drop-shaped holes around
	-- floating UI and read as a bug. Same reasoning for impact, scan and haze.
	local mat = ix.shader.GetMaterial("lens")
	if (!mat) then return end

	table.Empty(lensScratch)

	if (api.overrides) then
		for key, value in pairs(api.overrides) do
			lensScratch[key] = value
		end
	end

	lensScratch.amount = amount

	render.UpdateScreenEffectTexture()
	local _spec = ix.shader.SetParams("lens", mat, api.preset, lensScratch)
	mat = _spec.material or mat

	render.SetMaterial(mat)
	render.DrawScreenQuad()
end)

--[[ scanner ----------------------------------------------------------------]]

-- L18 scan is a sonar: a ping expands from a point in the world and the
-- targets it reaches get bracketed on screen, through walls. Lua owns every
-- world measurement - how far the front has travelled, which targets it has
-- crossed - and hands the pass screen coordinates only.
--
--     ix.shader.scan.Ping(origin, speed, range, duration)
--     ix.shader.scan.Mark(pos, strength, worldSize)   -- per frame
ix.shader.scan = ix.shader.scan or {}

local SCAN_MAX = 8
local SCAN_POOL = 48

local scanPool = {}
local scanCount = 0

for i = 1, SCAN_POOL do scanPool[i] = {} end

--- Starts a sweep. speed is world units per second, range where it stops,
-- duration how long the whole ping lives.
function ix.shader.scan.Ping(origin, speed, range, duration)
	if (!isvector(origin)) then return false end

	ix.shader.scan.ping = {
		origin = Vector(origin.x, origin.y, origin.z),
		speed = speed or 900,
		range = range or 2200,
		duration = duration or 2.6,
		start = CurTime()
	}

	return true
end

--- Registers a target for THIS frame. Without a live ping it draws at the
-- given strength (a permanent tag); with one it lights as the front arrives.
function ix.shader.scan.Mark(pos, strength, worldSize)
	if (scanCount >= SCAN_POOL) then return false end

	scanCount = scanCount + 1

	local slot = scanPool[scanCount]
	slot.pos = pos
	slot.strength = strength or 1
	slot.size = worldSize or 26

	return true
end

local scanExtra = Matrix()
local scanAux = Matrix()
local scanScratch = {}
local scanPicked = {}

hook.Add("RenderScreenspaceEffects", "ixShaderScan", function()
	local api = ix.shader.scan
	local ping = api.ping
	local now = CurTime()

	local ringX, ringY, ringRadius, ringFade = 0, 0, 0, 0
	local worldRadius, origin = 0, nil

	if (ping) then
		local age = now - ping.start

		if (age > ping.duration) then
			api.ping = nil
			ping = nil
		else
			origin = ping.origin
			worldRadius = math.min(age * ping.speed, ping.range)
			ringFade = math.Clamp(1 - age / ping.duration, 0, 1)
		end
	end

	if (!ping and scanCount == 0) then return end

	-- camera-space, so no shadermask (see the lens pass for why)
	local mat = ix.shader.GetMaterial("scan")

	if (!mat) then
		scanCount = 0
		return
	end

	local right = EyeAngles():Right()

	if (ping) then
		-- The ring is a UI affordance, not a projection. Projecting a world
		-- radius around a point AT the camera is degenerate - measured, a
		-- self-centred ping reached 16991px on a 2560 screen and left the
		-- frame in a sixth of a second. Instead the front's PROGRESS drives a
		-- screen radius that sweeps out over the ping's life, while targets
		-- still light by true world distance.
		local w, h = ScrW(), ScrH()
		local halfDiag = math.sqrt(w * w + h * h) * 0.5
		local span = ix.shader.units.scan.params.ringSpan[2]

		if (api.preset) then
			local tbl = ix.shader.GetPreset("scan", api.preset)
			span = (tbl and tbl.ringSpan) or span
		end

		ringRadius = (worldRadius / math.max(ping.range, 1)) * halfDiag * span

		-- centre on the source, unless it is effectively where the eye is
		local eye = EyePos()

		if (eye:Distance(origin) < 48) then
			ringX, ringY = w * 0.5, h * 0.5
		else
			local screen = origin:ToScreen()
			ringX, ringY = screen.x, screen.y

			if (!screen.visible) then ringFade = ringFade * 0.35 end
		end
	end

	-- project this frame's targets and let the front decide how lit they are
	local picked = 0
	table.Empty(scanPicked)

	for i = 1, scanCount do
		local slot = scanPool[i]
		local screen = slot.pos:ToScreen()

		if (screen.visible) then
			local strength = slot.strength

			if (ping) then
				-- a sonar reveals on arrival: dark until the front reaches
				-- the target, a flare as it crosses, then a steady fade
				local passed = worldRadius - origin:Distance(slot.pos)

				if (passed < 0) then
					strength = 0
				else
					strength = strength * ringFade * (0.45 + 0.55 * math.max(0, 1 - passed / 140))
				end
			end

			if (strength > 0.01) then
				local far = (slot.pos + right * slot.size):ToScreen()
				local dx, dy = far.x - screen.x, far.y - screen.y
				local radius = math.Clamp(math.sqrt(dx * dx + dy * dy), 10, 90)

				picked = picked + 1
				scanPicked[picked] = {screen.x, screen.y, radius, strength}
			end
		end
	end

	scanCount = 0

	if (picked == 0 and ringFade <= 0.001) then return end

	table.sort(scanPicked, function(a, b) return a[4] > b[4] end)

	local function Column(k)
		local e = scanPicked[k]
		if (!e) then return 0, 0, 0, 0 end
		return e[1], e[2], e[3], e[4]
	end

	local a1x, a1y, a1r, a1s = Column(1)
	local a2x, a2y, a2r, a2s = Column(2)
	local a3x, a3y, a3r, a3s = Column(3)
	local a4x, a4y, a4r, a4s = Column(4)

	scanExtra:SetUnpacked(
		a1x, a2x, a3x, a4x,
		a1y, a2y, a3y, a4y,
		a1r, a2r, a3r, a4r,
		a1s, a2s, a3s, a4s
	)
	mat:SetMatrix("$viewprojmat", scanExtra)

	local b1x, b1y, b1r, b1s = Column(5)
	local b2x, b2y, b2r, b2s = Column(6)
	local b3x, b3y, b3r, b3s = Column(7)
	local b4x, b4y, b4r, b4s = Column(8)

	scanAux:SetUnpacked(
		b1x, b2x, b3x, b4x,
		b1y, b2y, b3y, b4y,
		b1r, b2r, b3r, b4r,
		b1s, b2s, b3s, b4s
	)
	mat:SetMatrix("$invviewprojmat", scanAux)

	table.Empty(scanScratch)
	scanScratch.ringX = ringX
	scanScratch.ringY = ringY
	scanScratch.ringRadius = ringRadius
	scanScratch.ringFade = ringFade
	scanScratch.count = math.min(picked, SCAN_MAX)

	render.UpdateScreenEffectTexture()
	local _spec = ix.shader.SetParams("scan", mat, api.preset, scanScratch)
	mat = _spec.material or mat

	render.SetMaterial(mat)
	render.DrawScreenQuad()
end)

--[[ damage frame -----------------------------------------------------------]]

-- L17 impact tells the player where they are being hit and how close they are
-- to dying, with no HUD widget. Hits are stored as WORLD directions and the
-- compass is recomputed every frame, so a wedge stays pinned to its attacker
-- while the player turns.
--
--     ix.shader.damage.Hit(dirToAttacker, severity)   -- 0..1
--     ix.shader.damage.health = 0.3                   -- drives the vignette
--     ix.shader.damage.Flash(0.8)                     -- a heavy hit
ix.shader.damage = ix.shader.damage or {}
ix.shader.damage.health = ix.shader.damage.health or 1
ix.shader.damage.hits = ix.shader.damage.hits or {}

local DAMAGE_MAX = 4
local FLASH_TIME = 0.18

--- Registers a hit. dir points FROM the player TOWARD the source; severity
-- 0..1 sets how bright and how long the wedge lives.
function ix.shader.damage.Hit(dir, severity)
	if (!isvector(dir)) then return false end

	local copy = Vector(dir.x, dir.y, dir.z)
	copy:Normalize()

	table.insert(ix.shader.damage.hits, 1, {
		dir = copy,
		start = CurTime(),
		severity = math.Clamp(severity or 1, 0, 1)
	})

	ix.shader.damage.hits[DAMAGE_MAX + 1] = nil

	return true
end

--- A brief whole-frame punch, for something that really landed.
function ix.shader.damage.Flash(amount)
	ix.shader.damage.flashAmount = math.Clamp(amount or 1, 0, 1)
	ix.shader.damage.flashAt = CurTime()
end

local damageExtra = Matrix()
local damageScratch = {}

hook.Add("RenderScreenspaceEffects", "ixShaderDamage", function()
	local api = ix.shader.damage
	local health = math.Clamp(api.health or 1, 0, 1)
	local hits = api.hits

	local flash = 0

	if (api.flashAt) then
		flash = math.Clamp(api.flashAmount or 0, 0, 1)
			* math.max(0, 1 - (CurTime() - api.flashAt) / FLASH_TIME)
	end

	-- nothing to say: no live wedge, full health, no flash
	local unit = ix.shader.units.impact
	local lowAt = unit and unit.params.lowAt[2] or 0.45
	local decay = unit and unit.params.decay[2] or 1.2

	if (api.preset) then
		local tbl = ix.shader.GetPreset("impact", api.preset)
		if (tbl) then
			lowAt = tbl.lowAt or lowAt
			decay = tbl.decay or decay
		end
	end

	if (api.overrides) then
		lowAt = api.overrides.lowAt or lowAt
		decay = api.overrides.decay or decay
	end

	local now = CurTime()
	local live = 0

	for i = #hits, 1, -1 do
		if (now - hits[i].start > decay * 1.4 + 0.2) then
			table.remove(hits, i)
		else
			live = live + 1
		end
	end

	if (live == 0 and flash <= 0.001 and health > lowAt) then return end

	-- camera-space, so no shadermask (see the lens pass for why)
	local mat = ix.shader.GetMaterial("impact")
	if (!mat) then return end

	-- world direction -> view compass: ahead is the top of the frame, and a
	-- source to the player's left sits on the left edge
	local viewYaw = EyeAngles().y

	local function Column(k)
		local hit = hits[k]
		if (!hit) then return 0, 0, 0, 0 end

		local rel = math.rad(math.NormalizeAngle(hit.dir:Angle().y - viewYaw))

		return -math.sin(rel), -math.cos(rel), hit.start, hit.severity
	end

	local x1, y1, s1, v1 = Column(1)
	local x2, y2, s2, v2 = Column(2)
	local x3, y3, s3, v3 = Column(3)
	local x4, y4, s4, v4 = Column(4)

	damageExtra:SetUnpacked(
		x1, x2, x3, x4,
		y1, y2, y3, y4,
		s1, s2, s3, s4,
		v1, v2, v3, v4
	)
	mat:SetMatrix("$viewprojmat", damageExtra)

	table.Empty(damageScratch)

	-- consumer overrides (ember, intensity, lowAt...) ride a table on the
	-- manager, since the pass owns the draw and the caller never sees it
	if (api.overrides) then
		for key, value in pairs(api.overrides) do
			damageScratch[key] = value
		end
	end

	damageScratch.health = health
	damageScratch.flash = flash

	render.UpdateScreenEffectTexture()
	local _spec = ix.shader.SetParams("impact", mat, api.preset, damageScratch)
	mat = _spec.material or mat

	render.SetMaterial(mat)
	render.DrawScreenQuad()
end)

--[[ unit registration ------------------------------------------------------]]

ix.shader.Register("field", {
	model = "30",
	params = {
		radius = {"c0x", 0.42, 0, 0.5},
		width = {"c0y", 0.06, 0, 0.5},
		softness = {"c0z", 0.02, 0.0001, 0.5},
		falloff = {"c0w", 2, 0.01, 32},
		arcStart = {"c1x", 0},
		arcSweep = {"c1y", math.pi * 2, 0, math.pi * 2},
		rotate = {"c1z", 0},
		dashCount = {"c1w", 0, 0, 256},
		dashDuty = {"c2x", 0.6, 0, 1},
		noiseAmount = {"c2y", 0, 0, 0.5},
		noiseScale = {"c2z", 6, 0.01, 64},
		pulse = {"c2w", 0, 0, 1},
		fillMode = {"c3x", 0, 0, 1},
		rampEnable = {"c3y", 0, 0, 1},
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 4}
	}
})

ix.shader.Register("beam", {
	model = "30",
	params = {
		coreWidth = {"c0x", 0.25, 0.001, 1},
		coreSharp = {"c0y", 2, 0.01, 32},
		haloExp = {"c0z", 3, 0.01, 32},
		haloGain = {"c0w", 0.5, 0, 4},
		taperHead = {"c1x", 0.05, 0.0001, 1},
		taperTail = {"c1y", 0.05, 0.0001, 1},
		scroll = {"c1z", 2},
		noiseScale = {"c1w", 4, 0.01, 64},
		noiseAmount = {"c2x", 0, 0, 1},
		dashCount = {"c2y", 0, 0, 256},
		dashDuty = {"c2z", 0.6, 0, 1},
		length = {"c2w", 64, 1},
		rampEnable = {"c3x", 0, 0, 1},
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 4}
	}
})

ix.shader.Register("plume", {
	model = "30",
	params = {
		throat = {"c0x", 0.35, 0.02, 1},		-- half-width at the nozzle, fraction of the strip
		flare = {"c0y", 0.3, 0.0001, 1},		-- how far along the run the bell reaches full width
		coreWidth = {"c0z", 0.4, 0.001, 1},		-- hot core half-width, fraction of the bell
		soft = {"c0w", 1, 0.05, 4},				-- cross-section exponent: near 1 a tube of fire, higher a haze of smoke
		noiseScale = {"c1x", 3, 0.01, 64},
		noiseAmount = {"c1y", 0.5, 0, 2},
		scroll = {"c1z", 2.2},					-- u per second the gas travels: 1 / trail life
		aspect = {"c1w", 4, 0.01},				-- strip length / width, set by DrawPlume
		cellCount = {"c2x", 6, 0, 64},			-- shock diamonds along the run; 0 disables
		cellGain = {"c2y", 0.6, 0, 4},
		sparks = {"c2z", 0.6, 0, 4},			-- sputter speck gain; 0 disables
		taper = {"c2w", 0.3, 0, 0.999},			-- where along the run the medium starts dying
		rampEnable = {"c3x", 0, 0, 1},
		cool = {"c3y", 2.5, 0, 16},				-- how fast temperature falls along the run
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 4}
	}
})

ix.shader.Register("cone", {
	model = "30",
	params = {
		axialFalloff = {"c0x", 2, 0, 16},
		edgeSoft = {"c0y", 0.25, 0.0001, 1},
		densityGain = {"c0z", 1, 0, 4},
		noiseAmount = {"c0w", 0.35, 0, 1},
		noiseScaleU = {"c1x", 3, 0.01, 64},
		noiseScaleV = {"c1y", 8, 0.01, 64},
		scroll = {"c1z", 0.6},
		scanDensity = {"c1w", 40, 0, 512},
		scanStrength = {"c2x", 0.25, 0, 1},
		scanScroll = {"c2y", 0.8},
		flickerRate = {"c2z", 14, 0, 120},
		flickerDepth = {"c2w", 0.12, 0, 1},
		rampEnable = {"c3x", 0, 0, 1},
		-- how much of the density comes from the view ray's chord through the
		-- cone rather than from the axial profile: 0 is the old flat shell
		core = {"c3y", 0.7, 0, 1},
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 4}
	}
})

ix.shader.Register("shell", {
	model = "30",
	vs = "gratua_shell",
	defaults = {
		contactWidth = SHELL_CONTACT.width,
		contactGlitch = SHELL_CONTACT.glitch,
		contactIntensity = SHELL_CONTACT.intensity
	},
	base = {
		-- both faces of the bubble draw; depth still tests against the world
		["$nocull"] = "1",
		-- the pass reads back what is already drawn behind the shell so it can
		-- bend it: a field with no refraction reads as a decal stuck to the air
		["$basetexture"] = "_rt_FullFrameFB",
		["$texture2"] = "_rt_resolvedfullframedepth",
		["$linearread_texture2"] = "1"
	},
	params = {
		rimPower = {"c0x", 2.6, 0.05, 16},
		rimBias = {"c0y", 0.06, 0, 1},
		rimInvert = {"c0z", 0, 0, 1},
		-- interference orders across the film's thickness range: how many
		-- fringes the bubble carries, not how many cells
		bandScale = {"c0w", 3, 0, 32},
		bandGain = {"c1x", 0.55, 0, 1},
		rippleSpeed = {"c1y", 3.2, 0.01, 32},	-- radians of arc per second
		rippleWidth = {"c1z", 0.35, 0.01, 3.2},
		sweep = {"c1w", 0, 0, 1},
		sweepDir = {"c2x", 0, -1, 1},
		overload = {"c2y", 0, 0, 1},
		charge = {"c2z", 1, 0, 1},
		-- how hard the surface bends the scene behind it. Grazing angles bend
		-- most, so this reads as a lens rather than a smear.
		refract = {"c2w", 0, 0, 4},
		rampEnable = {"c3x", 0, 0, 1},
		-- prismatic split on the refracted sample: the channels bend by
		-- slightly different amounts
		chroma = {"c3y", 0, 0, 2},
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 4}
	}
})

ix.shader.Register("grade", {
	model = "30",
	screen = true,
	base = {
		["$basetexture"] = "_rt_FullFrameFB"
	},
	params = {
		blackPoint = {"c0x", 0, 0, 0.95},
		contrast = {"c0y", 1, 0.05, 8},
		blend = {"c0z", 1, 0, 1},
		invert = {"c0w", 0, 0, 1},
		vignetteRadius = {"c1x", 2, 0, 2},
		vignetteSoft = {"c1y", 0.3, 0.0001, 2},
		collapse = {"c1z", 0, 0, 0.9},
		hueKeep = {"c1w", 0, 0, 1},
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 1}
	}
})

ix.shader.Register("veil", {
	model = "30",
	studio = true,
	params = {
		rimPower = {"c0x", 2.4, 0.05, 16},
		rimBias = {"c0y", 0.08, 0, 1},
		rimInvert = {"c0z", 0, 0, 1},
		scrollDir = {"c0w", 0, -1, 1},
		noiseScale = {"c1x", 4, 0.01, 64},
		noiseSpeed = {"c1y", 3, 0, 32},
		distortAmount = {"c1z", 0.4, 0, 1},
		pulseRate = {"c1w", 0, 0, 64},
		desat = {"c2x", 0, 0, 1},
		flashDirX = {"c2y", 0, -1, 1},
		flashDirY = {"c2z", 0, -1, 1},
		flashStrength = {"c2w", 0, 0, 2},
		rampEnable = {"c3x", 0, 0, 1},
		-- how much of the effect covers the body rather than only the
		-- silhouette; at 0 the veil is a hairline nobody can see
		bodyFill = {"c3y", 0.28, 0, 1},
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 4}
	}
})

ix.shader.Register("ward", {
	model = "30",
	studio = true,
	defaults = {blend = "add", base = 0.22},
	params = {
		rimPower = {"c0x", 2.4, 0.05, 16},
		-- the glow knob: how far the energy skin opens up face-on. A ray
		-- shield is luminous, so these run far higher than glass would want
		rimBias = {"c0y", 0.16, 0, 1},
		-- interference orders across the film, not cells across the body
		bandScale = {"c0z", 3.2, 0, 32},
		bandGain = {"c0w", 0.7, 0, 1},
		rippleSpeed = {"c1x", 3, 0.01, 32},		-- radians of arc per second
		rippleWidth = {"c1y", 0.5, 0.01, 3.2},
		flare = {"c1z", 1, 0, 4},				-- hot core at the point of contact
		charge = {"c1w", 1, 0, 1},				-- fills the body from the feet up
		sweep = {"c2x", 0, 0, 1},				-- collapses it from the crown down
		overload = {"c2y", 0, 0, 1},
		flow = {"c2z", 0.5, 0, 8},
		dissolve = {"c2w", 0, 0, 1},
		rampEnable = {"c3x", 0, 0, 1},
		impactBoost = {"c3y", 1, 0, 4},			-- ring + whole-body flash gain
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 4}
	}
})

ix.shader.Register("slice", {
	model = "30",
	studio = true,
	defaults = {blend = "add"},
	params = {
		bandWidth = {"c0x", 10, 1, 64},		-- world units either side of the cut
		lineScale = {"c0y", 0.10, 0.005, 2},
		flow = {"c0z", 1.5, 0, 8},
		rimGain = {"c0w", 0.35, 0, 2},
		rampEnable = {"c3x", 0, 0, 1},
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 4}
	}
})

ix.shader.Register("holo", {
	model = "30",
	studio = true,
	base = {
		-- the pass reads back what has already been drawn under it, so a
		-- little of the subject's own colour can bleed into the projection
		["$basetexture"] = "_rt_FullFrameFB"
	},
	-- these ride ExtraParams columns 1-2 rather than the constant registers,
	-- which were already full (see SPECIALS)
	defaults = {
		wireCells = 24,
		wireWidth = 0.9,
		wireDrift = 0,
		wireGain = 0.42,
		heightTint = 0
	},
	params = {
		rimPower = {"c0x", 2.0, 0.05, 16},
		rimBias = {"c0y", 0.15, 0, 1},
		scanDensity = {"c0z", 1.6, 0, 64},
		scanStrength = {"c0w", 0.35, 0, 1},
		noiseScale = {"c1x", 0.5, 0.01, 64},
		noiseAmount = {"c1y", 0.25, 0, 1},
		flickerRate = {"c1z", 17, 0, 120},
		flickerDepth = {"c1w", 0.12, 0, 1},
		glitchRate = {"c2x", 1.4, 0, 30},
		glitchStrength = {"c2y", 0.5, 0, 4},
		-- how much of the subject's own colour bleeds into the projection,
		-- read back from the framebuffer under the pass
		leak = {"c2z", 0.55, 0, 2},
		gradTop = {"c2w", 78},
		rampEnable = {"c3x", 0, 0, 1},
		fringe = {"c3y", 0.35, 0, 1},
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 4}
	}
})

ix.shader.Register("space", {
	model = "30",
	params = {
		starGain = {"c0x", 1, 0, 4},
		twinkle = {"c0y", 0.4, 0, 1},
		nebulaAmount = {"c0z", 0.55, 0, 2},
		nebulaScale = {"c0w", 2.2, 0.05, 32},
		streak = {"c1x", 0, 0, 1},
		streakSpeed = {"c1y", 1.2, 0, 16},
		offsetX = {"c1z", 0},
		offsetY = {"c1w", 0},
		parallax = {"c2x", 0.5, 0, 1},
		seed = {"c2y", 0},
		starSharp = {"c2z", 6, 1, 24},
		rampEnable = {"c3x", 0, 0, 1},
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 4}
	}
})

ix.shader.Register("crt", {
	model = "30",
	panel = true,
	params = {
		grille = {"c0x", 0.35, 0, 1},
		scanDensity = {"c0y", 240, 16, 2048},
		barrel = {"c0z", 0.06, 0, 0.5},
		vignette = {"c0w", 0.35, 0, 2},
		bloomGain = {"c1x", 0.5, 0, 4},
		bloomRadius = {"c1y", 1.5, 0, 8},
		rollStrength = {"c1z", 0.08, 0, 1},
		rollSpeed = {"c1w", 0.25},
		convergence = {"c2x", 0.8, 0, 8},
		quantize = {"c2y", 0, 0, 64},
		-- the ADDITIVE half of the raster, and the only part of this shader
		-- that shows on a dark panel: every other term multiplies the captured
		-- colour, so on a near-black menu they modulate by a couple of levels
		-- and scanPitch makes no visible difference at any value. Took the
		-- `dither` slot, which only mattered alongside `quantize`.
		scanGlow = {"c2z", 0, 0, 0.5},
		texel = {"c2w", 1 / 512, 0.0001, 0.1},
		rampEnable = {"c3x", 0, 0, 1},
		uvInset = {"c3y", 0, 0, 0.25},		-- set per hop by ix.shader.Panel
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 1}
	}
})

ix.shader.Register("persist", {
	model = "30",
	panel = true,
	params = {
		decay = {"c0x", 0.86, 0, 0.999},
		boost = {"c0y", 1, 0, 4},
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 1}
	}
})

ix.shader.Register("signal", {
	model = "30",
	screen = true,
	base = {
		["$basetexture"] = "_rt_FullFrameFB"
	},
	params = {
		quality = {"c0x", 1, 0, 1},
		static = {"c0y", 1, 0, 1},
		tear = {"c0z", 1, 0, 1},
		chroma = {"c0w", 1, 0, 1},
		dropout = {"c1x", 1, 0, 1},
		roll = {"c1y", 1, 0, 1},
		blockScale = {"c1z", 24, 2, 128},
		tearDensity = {"c1w", 24, 1, 256},
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 1}
	}
})

ix.shader.Register("hexglitch", {
	model = "30",
	screen = true,
	base = {
		["$basetexture"] = "_rt_FullFrameFB"
	},
	params = {
		speed = {"c0x", 0.2, 0.001, 4},
		flowScale = {"c0y", 1.6, 0.05, 32},	-- flow-field frequency over the view
		corruption = {"c0z", 0.4, 0, 1},	-- overall melt amount
		chroma = {"c0w", 2, 0, 16},
		staticAmount = {"c1x", 0.4, 0, 4},
		tearAmount = {"c1y", 0.4, 0, 4},
		leak = {"c1z", 0.05, 0, 0.5},		-- max drag, fraction of screen height
		ember = {"c1w", 0.35, 0, 1},		-- red bias in the accents; 0 = pure b/w
		hexAmount = {"c2x", 0.15, 0, 4},	-- the hex accent, wire shimmer only
		hexCells = {"c2y", 5, 0.5, 64},
		smear = {"c2z", 0.7, 0, 1},			-- directional drag vs pure warp
		seam = {"c2w", 0.6, 0, 4},			-- the wandering tear line
		flux = {"c3x", 0.5, 0, 1},			-- choreography modulation depth
		mono = {"c3y", 0.9, 0, 1},			-- desaturation toward the schema greys
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 1}
	}
})

ix.shader.Register("lens", {
	model = "30",
	screen = true,
	base = {
		["$basetexture"] = "_rt_FullFrameFB"
	},
	params = {
		amount = {"c0x", 0, 0, 1},				-- set per frame by the pass
		cells = {"c0y", 9, 1, 64},				-- drops across the short axis
		speed = {"c0z", 0.55, 0, 8},			-- how fast a drop hangs and runs
		dropSize = {"c0w", 0.12, 0.01, 0.5},
		refract = {"c1x", 0.9, 0, 8},			-- how hard a drop bends the frame
		trail = {"c1y", 0.6, 0, 2},				-- beads left behind a running drop
		wetness = {"c1z", 0.5, 0, 1},			-- softening between the drops
		streak = {"c1w", 1, 0, 4},
		tint = {"c2x", 0, 0, 1},				-- stains the water red (blood)
		fog = {"c2y", 0.25, 0, 1},
		grain = {"c2z", 0.4, 0, 2},
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 1}
	}
})

ix.shader.Register("scan", {
	model = "30",
	screen = true,
	base = {
		["$basetexture"] = "_rt_FullFrameFB"
	},
	params = {
		ringWidth = {"c0x", 6, 0.1, 128},		-- sweep front thickness, px
		ringGain = {"c0y", 1, 0, 4},
		markerGain = {"c0z", 1, 0, 4},
		markerRing = {"c0w", 0.06, 0.001, 0.5},	-- bracket line thickness
		ember = {"c1x", 1, 0, 1},				-- 1 = schema red, 0 = bone
		grain = {"c1y", 0.3, 0, 2},
		tintScene = {"c1z", 0.35, 0, 1},		-- sink the world while scanning
		count = {"c1w", 0, 0, 8},				-- set per frame by the pass
		ringX = {"c2x", 0},						-- set per frame by the pass
		ringY = {"c2y", 0},
		ringRadius = {"c2z", 0},
		ringFade = {"c2w", 0, 0, 1},
		coreGain = {"c3x", 0.25, 0, 2},			-- soft fill inside a bracket
		ringSpan = {"c3y", 1.15, 0.05, 4},		-- how far the front sweeps, in
												-- screen half-diagonals
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 1}
	}
})

ix.shader.Register("impact", {
	model = "30",
	screen = true,
	base = {
		["$basetexture"] = "_rt_FullFrameFB"
	},
	params = {
		wedgeWidth = {"c0x", 0.25, 0.001, 1},	-- angular width of a hit wedge
		wedgeGain = {"c0y", 1.4, 0, 4},
		edgeStart = {"c0z", 0.55, 0, 1},		-- centre stays clear below this
		edgeSoft = {"c0w", 0.45, 0.001, 1},
		vignette = {"c1x", 0.8, 0, 2},			-- low-health border
		pulseRate = {"c1y", 3.4, 0, 32},
		desat = {"c1z", 0.5, 0, 1},				-- scene drains as health falls
		flash = {"c1w", 0, 0, 1},				-- set per frame by the pass
		health = {"c2x", 1, 0, 1},				-- set per frame by the pass
		lowAt = {"c2y", 0.45, 0.01, 1},			-- health where the border starts
		grain = {"c2z", 0.5, 0, 2},
		ember = {"c2w", 1, 0, 1},				-- 1 = schema red, 0 = neutral bone
		decay = {"c3x", 1.2, 0.05, 8},			-- wedge lifetime in seconds
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 1}
	}
})

ix.shader.Register("haze", {
	model = "30",
	screen = true,
	base = {
		["$basetexture"] = "_rt_FullFrameFB"
	},
	params = {
		strength = {"c0x", 6, 0, 64},			-- peak displacement in pixels
		scale = {"c0y", 0.012, 0.0001, 1},		-- emitter turbulence, cycles/px
		speed = {"c0z", 1, 0, 16},
		rise = {"c0w", 0.35, 0, 8},				-- upward drift of the field
		ambient = {"c1x", 0, 0, 1},				-- whole-frame shimmer
		ambientScale = {"c1y", 0.004, 0.0001, 1},
		chroma = {"c1z", 0.25, 0, 4},			-- dispersion, not hue
		count = {"c1w", 0, 0, 8},				-- live emitters, set by the pass
		falloff = {"c2x", 1.5, 0.01, 8},
		softness = {"c2y", 0.75, 0.01, 1},
		shimmer = {"c2z", 0.25, 0, 2},			-- luminance ripple
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 1}
	}
})

ix.shader.Register("redscape", {
	model = "30",
	screen = true,
	base = {
		["$basetexture"] = "_rt_FullFrameFB"
	},
	-- sunAz/sunElev are specials: DEGREES in the world, which the pass turns
	-- into a direction vector for the matrix registers. The sun therefore
	-- keeps its bearing as the camera turns instead of riding the screen.
	defaults = {sunAz = 215, sunElev = 1.5},
	params = {
		fog = {"c0x", 0.55, 0, 1},				-- atmospheric haze at the horizon
		fogBank = {"c0y", 0.5, 0, 1},			-- mist rolling on the waterline
		sunSize = {"c0z", 0.10, 0.005, 0.6},	-- ANGULAR radius, radians
		seaScale = {"c0w", 1, 0.05, 8},			-- swell frequency
		cloudAmount = {"c1x", 0.6, 0, 1},
		drift = {"c1y", 1, 0, 8},
		silhouette = {"c1z", 1, 0, 1},			-- how black the near world goes
		silDepth = {"c1w", 0.85, 0, 1},			-- depth key; framebuffer alpha, 1 = far
		flash = {"c2x", 0.5, 0, 1},				-- bone cut-frames
		grain = {"c2y", 0.35, 0, 2},
		vignette = {"c2z", 0.5, 0, 1},
		bands = {"c2w", 0.25, 0, 1},			-- title-card banding
		heat = {"c3x", 0.7, 0, 1},				-- how hard the horizon burns to bone
		rimGlow = {"c3y", 0.6, 0, 2},			-- halo rings + silhouette rim
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 1}
	}
})

ix.shader.Register("hexleak", {
	model = "30",
	studio = true,
	vs = "gratua_leak",
	base = {
		["$basetexture"] = "_rt_FullFrameFB"
	},
	defaults = {blend = "alpha"},
	params = {
		flowScale = {"c0x", 0.12, 0.005, 4},	-- flow frequency per world unit
		bands = {"c0y", 0.3, 0, 8},				-- soft melt bands per unit height
		leak = {"c0z", 16, 0, 128},				-- max drag in pixels
		drift = {"c0w", 1, 0, 16},				-- flow animation speed
		fringe = {"c1x", 2.5, 0, 16},
		ember = {"c1y", 0.35, 0, 1},			-- red bias in the accents; 0 = pure b/w
		rimPower = {"c1z", 2.2, 0.05, 16},
		rimBias = {"c1w", 0.1, 0, 1},
		hexAmount = {"c2x", 0.2, 0, 4},			-- the hex accent, wire shimmer only
		dissolve = {"c2y", 0.25, 0, 1},			-- liquid hole erosion
		mono = {"c2z", 0.9, 0, 1},				-- desaturation toward the schema greys
		energy = {"c2w", 0.35, 0, 4},
		vglitch = {"c3x", 1, 0, 3},				-- vertex glitch: sway vigor through the static VS field
		ghost = {"c3y", 6, 0, 64},				-- Lua-consumed: echo orbit, world units
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 1}
	}
})

ix.shader.Register("ghost", {
	model = "30",
	studio = true,
	base = {
		-- the contact seam compares the scene's depth key (framebuffer alpha)
		-- against the fragment's own eye distance
		["$basetexture"] = "_rt_FullFrameFB"
	},
	defaults = {blend = "alpha", outline = 2},
	params = {
		rimPower = {"c0x", 3.5, 0.05, 16},
		rimBias = {"c0y", 0.05, 0, 1},
		lambert = {"c0z", 0.38, 0, 1},			-- how much the key light shapes the body
		opacity = {"c0w", 0.9, 0, 1},			-- body coverage - the point of the unit
		grid = {"c1x", 0.35, 0, 2},				-- hairline gain
		gridCells = {"c1y", 6, 0.5, 64},		-- cells across the model's height
		seam = {"c1z", 1, 0, 4},				-- contact-line gain
		seamWidth = {"c1w", 6, 0.5, 64},		-- contact-line width, world units
		sweep = {"c2x", 0.35, 0, 2},			-- refresh line gain
		xray = {"c2y", 0.3, 0, 1},				-- hatched fill where the world hides the body
		fill = {"c2z", 0.28, 0, 1},				-- ramp floor for an unlit face
		mode = {"c2w", 0, 0, 2},				-- set per pass by DrawGhost: body, x-ray, ring
		rampEnable = {"c3x", 0, 0, 1},
		flash = {"c3y", 0, 0, 1},				-- validity pulse, driven per frame
		time = {"c3z"},
		intensity = {"c3w", 1, 0, 1}
	}
})
