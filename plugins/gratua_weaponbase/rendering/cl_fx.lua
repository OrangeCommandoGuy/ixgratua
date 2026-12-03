ix.fx = ix.fx or {}

ix.fx.mat = ix.fx.mat or {
	glow = Material("sprites/light_glow02_add"),
	glowFade = Material("sprites/light_glow02"),
	spark = Material("effects/spark"),
	laser = Material("trails/laser"),
	sheet = CreateMaterial("ixFxRibbon", "UnlitGeneric", {
		["$basetexture"] = "vgui/white",
		["$vertexcolor"] = "1",
		["$vertexalpha"] = "1",
		["$nocull"] = "1",
		["$model"] = "1",
		["$translucent"] = "1"
	})
}

local mat = ix.fx.mat
local white = Color(255, 255, 255)

function ix.fx.ToColor(v, a)
	if (IsColor(v)) then return a and ColorAlpha(v, a) or v end
	if (isvector(v)) then return Color(v.x, v.y, v.z, a or 255) end

	return Color(255, 70, 40, a or 255)
end

function ix.fx.SafeColor(v, fallback)
	if (isvector(v) and (v.x + v.y + v.z) >= 24) then return Color(v.x, v.y, v.z) end
	if (IsColor(v) and (v.r + v.g + v.b) >= 24) then return v end

	return fallback or Color(255, 70, 40)
end

function ix.fx.Hot(col, frac)
	frac = frac or 0.6

	return Color(Lerp(frac, col.r, 255), Lerp(frac, col.g, 255), Lerp(frac, col.b, 255), col.a)
end

function ix.fx.PushAdd()
	render.OverrideBlend(true, BLEND_SRC_ALPHA, BLEND_ONE, BLENDFUNC_ADD)
end

function ix.fx.PopAdd()
	render.OverrideBlend(false)
end

function ix.fx.Smooth(t)
	t = math.Clamp(t, 0, 1)

	return t * t * (3 - 2 * t)
end

function ix.fx.OutCubic(t)
	t = 1 - math.Clamp(t, 0, 1)

	return 1 - t * t * t
end

local glowScratch = {}
local energyScratch = {}

local HAZE_MIN_SIZE = 64

function ix.fx.Glow(pos, size, col)
	if (ix.shader and ix.shader.IsReady()) then
		if (ix.shader.haze and size >= HAZE_MIN_SIZE) then
			ix.shader.haze.Add(pos, size * 0.55,
				math.Clamp((col and col.a or 255) / 255, 0, 1))
		end

		glowScratch.color = col

		local dir = EyePos() - pos
		dir:Normalize()

		if (ix.shader.DrawField(pos, dir, size, "glow", glowScratch)) then return end
	end

	render.SetMaterial(mat.glow)
	render.DrawSprite(pos, size, size, col)
end

function ix.fx.Energy(from, to, width, col)
	if (ix.shader and ix.shader.IsReady()) then
		energyScratch.color = col
		energyScratch.length = nil

		if (ix.shader.DrawBeam(from, to, width * 3.2, "energy", energyScratch)) then return end
	end

	local alpha = col.a

	render.SetMaterial(mat.glow)
	render.DrawBeam(from, to, width * 3.2, 1, 0, ColorAlpha(col, alpha * 0.26))
	render.DrawBeam(from, to, width * 1.8, 1, 0, ColorAlpha(col, alpha * 0.42))

	render.SetMaterial(mat.spark)
	render.DrawBeam(from, to, width, 1, 0, col)
	render.DrawBeam(from, to, width * 0.34, 1, 0, ColorAlpha(white, alpha))
end

function ix.fx.Bolt(tail, head, width, col)
	local dir = head - tail
	local len = dir:Length()

	if (len < 0.01) then return end

	dir = dir / len

	local centre = (tail + head) * 0.5
	local half = len * 0.5
	local alpha = col.a

	render.SetMaterial(mat.glow)
	render.DrawBeam(centre - dir * half * 4, centre + dir * half * 4, width * 4.4, 1, 0, ColorAlpha(col, alpha * 0.4))

	render.SetMaterial(mat.spark)
	render.DrawBeam(centre - dir * half, centre + dir * half, width, 1, 0, ColorAlpha(col, alpha))
	render.DrawBeam(centre - dir * half, centre + dir * half, width * 0.33, 1, 0, ColorAlpha(white, alpha))

	local axial = math.abs((centre - EyePos()):GetNormalized():Dot(dir))
	local face = axial * axial
	local orb = width * (1.5 + 2.4 * face)

	render.SetMaterial(mat.glow)
	render.DrawSprite(centre, orb, orb, ColorAlpha(col, alpha * (0.35 + 0.65 * face)))
end

function ix.fx.Arc(a, b, col, width, segs, jitter)
	segs = segs or 8
	jitter = jitter or 14
	width = width or 4

	local pts = {a}
	for i = 1, segs - 1 do
		local f = i / segs
		local fall = 1 - math.abs(f - 0.5) * 2
		pts[#pts + 1] = LerpVector(f, a, b) + VectorRand() * (jitter * fall)
	end
	pts[#pts + 1] = b

	local core = ColorAlpha(white, col.a)
	render.SetMaterial(mat.laser)
	for i = 1, #pts - 1 do
		render.DrawBeam(pts[i], pts[i + 1], width, 0, 1, col)
		render.DrawBeam(pts[i], pts[i + 1], width * 0.4, 0, 1, core)
	end

	return pts
end

function ix.fx.Ribbon(samples, col, opts)
	local n = #samples
	if (n < 2) then return end

	opts = opts or {}
	local sheetInner = opts.sheetInner or 26
	local sheetOuter = opts.sheetOuter or 150
	local midF = opts.mid or 0.45
	local edge = opts.edge or 5

	render.SetMaterial(mat.sheet)
	for i = 1, n - 1 do
		local a0, a1 = samples[i], samples[i + 1]
		local f = (a0.fade + a1.fade) * 0.5
		if (f <= 0.01) then continue end

		local m0 = LerpVector(midF, a0.inner, a0.outer)
		local m1 = LerpVector(midF, a1.inner, a1.outer)

		render.DrawQuad(a0.inner, m0, m1, a1.inner, ColorAlpha(col, sheetInner * f))
		render.DrawQuad(m0, a0.outer, a1.outer, m1, ColorAlpha(col, sheetOuter * f))
	end

	render.SetMaterial(mat.spark)
	render.StartBeam(n)
	for i = 1, n do
		local a = samples[i]
		render.AddBeam(a.outer, edge * a.fade + 0.5, i / n, ColorAlpha(col, 255 * a.fade * a.fade))
	end
	render.EndBeam()

	render.StartBeam(n)
	for i = 1, n do
		local a = samples[i]
		render.AddBeam(a.outer, edge * 0.4 * a.fade + 0.25, i / n, ColorAlpha(white, 230 * a.fade * a.fade))
	end
	render.EndBeam()
end

local ringMask = Color(0, 0, 0, 0)
local ringScratch = {}
local ringUp = Vector(0, 0, 1)

function ix.fx.WorldRing(pos, radius, thickness, color, detail)
	local client = LocalPlayer()
	if (!IsValid(client) or radius <= 0) then return end

	detail = detail or 21
	thickness = thickness or 10

	if (ix.shader and ix.shader.IsReady()) then
		local size = radius * 2.3

		ringScratch.color = color
		ringScratch.fillMode = 0
		ringScratch.falloff = 2
		ringScratch.radius = radius / size
		ringScratch.width = math.min(thickness, radius) / size
		ringScratch.softness = 0.02

		if (thickness >= radius * 0.95) then
			ringScratch.fillMode = 1
			ringScratch.falloff = 1.2
		end

		if (ix.shader.DrawField(pos + ringUp, ringUp, size, nil, ringScratch)) then return end
	end

	local outer = radius
	local inner = math.max(radius - thickness, 0)

	render.SetColorMaterial()
	cam.IgnoreZ(false)
	render.SetStencilEnable(true)
	render.SetStencilWriteMask(255)
	render.SetStencilTestMask(255)
	render.ClearStencil()
	render.SetStencilReferenceValue(1)
	render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_ALWAYS)
	render.SetStencilPassOperation(STENCILOPERATION_KEEP)
	render.SetStencilFailOperation(STENCILOPERATION_KEEP)

	render.OverrideColorWriteEnable(true, false)
	render.SetStencilZFailOperation(STENCILOPERATION_REPLACE)
	render.DrawSphere(pos, -outer, detail, detail, ringMask)

	render.SetStencilZFailOperation(STENCILOPERATION_DECR)
	render.DrawSphere(pos, outer, detail, detail, ringMask)

	render.SetStencilZFailOperation(STENCILOPERATION_INCR)
	render.DrawSphere(pos, -inner, detail, detail, ringMask)

	render.SetStencilZFailOperation(STENCILOPERATION_DECR)
	render.DrawSphere(pos, inner, detail, detail, ringMask)
	render.OverrideColorWriteEnable(false)

	render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_EQUAL)

	local camPos = client:EyePos()
	local camAng = client:EyeAngles()
	local fwd = camAng:Forward()

	cam.IgnoreZ(true)
	ix.fx.PushAdd()
	render.DrawQuadEasy(camPos + fwd * 10, -fwd, 10000, 10000, color, camAng.roll)
	ix.fx.PopAdd()
	cam.IgnoreZ(false)

	render.SetStencilEnable(false)
end

local lightKey = 30000

function ix.fx.NextLightKey()
	lightKey = lightKey + 1
	if (lightKey > 30063) then
		lightKey = 30000
	end

	return lightKey
end

function ix.fx.EntityLightKey(index, block)
	return 30064 + (block or 0) * 64 + index % 64
end

ix.fx.LIGHT_MUZZLE = 0
ix.fx.LIGHT_BOLT = 1
ix.fx.LIGHT_CHARGE = 2
ix.fx.LIGHT_STATUS = 3

function ix.fx.Light(key, pos, col, size, brightness, life, style)
	local dl = DynamicLight(key)
	if (!dl) then return end

	dl.pos = pos
	dl.r = col.r or col.x
	dl.g = col.g or col.y
	dl.b = col.b or col.z
	dl.size = size or 200
	dl.brightness = brightness or 2
	dl.decay = 1000
	dl.dietime = CurTime() + (life or 0.1)
	if (style) then
		dl.style = style
	end

	return dl
end

function ix.fx.Sparks(pos, normal, col, opts)
	opts = opts or {}
	local emitter = ParticleEmitter(pos)
	if (!emitter) then return end

	normal = normal or vector_up
	local material = opts.mat or "effects/spark"
	local scale = opts.scale or 1

	for _ = 1, (opts.count or 8) do
		local p = emitter:Add(material, pos + normal * 2)
		if (p) then
			local dir = (normal + VectorRand() * (opts.spread or 0.8)):GetNormalized()
			p:SetVelocity(dir * math.Rand(opts.speedMin or 70, opts.speedMax or 240))
			p:SetDieTime(math.Rand(opts.lifeMin or 0.1, opts.lifeMax or 0.4))
			p:SetStartAlpha(255)
			p:SetEndAlpha(0)
			p:SetStartSize(math.Rand(opts.sizeMin or 1.5, opts.sizeMax or 3.5) * scale)
			p:SetEndSize(0)
			p:SetColor(col.r, col.g, col.b)
			p:SetGravity(Vector(0, 0, opts.gravity or -240))
			p:SetAirResistance(opts.drag or 60)
			p:SetCollide(opts.collide != false)
			p:SetBounce(opts.bounce or 0.25)
			p:SetLighting(false)
			if (opts.stretch) then
				p:SetVelocityScale(true)
			end
		end
	end

	emitter:Finish()
end

function ix.fx.Smoke(pos, normal, opts)
	opts = opts or {}
	local emitter = ParticleEmitter(pos)
	if (!emitter) then return end

	normal = normal or vector_up
	local col = opts.color or Color(40, 40, 40)

	for _ = 1, (opts.count or 3) do
		local p = emitter:Add("particle/smokesprites_000"..math.random(1, 9), pos + VectorRand() * (opts.jitter or 4))
		if (p) then
			p:SetVelocity(normal * math.Rand(opts.speed or 30, (opts.speed or 30) + 40) + VectorRand() * 18)
			p:SetDieTime(math.Rand(opts.lifeMin or 0.4, opts.lifeMax or 0.9))
			p:SetStartAlpha(opts.alpha or 110)
			p:SetEndAlpha(0)
			p:SetStartSize(opts.sizeMin or 6)
			p:SetEndSize(opts.sizeMax or 26)
			p:SetRoll(math.Rand(0, 360))
			p:SetRollDelta(math.Rand(-2, 2))
			p:SetColor(col.r, col.g, col.b)
			p:SetAirResistance(150)
			p:SetGravity(Vector(0, 0, opts.rise or 18))
			p:SetLighting(true)
		end
	end

	emitter:Finish()
end

function ix.fx.ChargeMotes(center, radius, col, count, life)
	local emitter = ParticleEmitter(center)
	if (!emitter) then return end

	for _ = 1, (count or 3) do
		local off = VectorRand()
		off.z = off.z * 0.6
		off:Normalize()

		local spawn = center + off * radius
		local p = emitter:Add("effects/spark", spawn)
		if (p) then
			p:SetVelocity((center - spawn) * math.Rand(3, 5))
			p:SetDieTime(life or math.Rand(0.18, 0.32))
			p:SetStartAlpha(0)
			p:SetEndAlpha(255)
			p:SetStartSize(math.Rand(1.5, 3))
			p:SetEndSize(0)
			p:SetColor(col.r, col.g, col.b)
			p:SetGravity(vector_origin)
			p:SetAirResistance(20)
			p:SetCollide(false)
			p:SetLighting(false)
			p:SetVelocityScale(true)
		end
	end

	emitter:Finish()
end
