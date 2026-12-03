ix.lockon = ix.lockon or {}

local BRACKET_MIN   = 26
local BRACKET_MAX   = 190
local BRACKET_ARM   = 9
local BRACKET_THICK = 2
local BRACKET_PAD   = 6
local SNAP_TIME     = 0.12
local SNAP_SCALE    = 1.7
local EDGE_INSET    = 42
local CHEVRON       = 11
local PATH_STEPS    = 90
local PATH_WIDTH    = 2.2
local PATH_FADE     = 0.35

local state = {wep = nil, path = nil, reachable = false}

local function LockColor()
	local GC = ix.gratua

	return (GC and GC.colors.amber) or Color(255, 190, 90)
end

function ix.lockon.HomingDef(wep)
	if (!IsValid(wep) or !ix.projectile) then return nil end

	local kind = wep.projectile

	if (!kind or wep.beam) then return nil end

	if (wep.ixLockKind != kind) then
		wep.ixLockKind = kind

		local def = ix.projectile.Resolve(kind, wep.projectileOverrides)

		wep.ixLockDef = def and def.homing or false
		wep.ixLockSpeed = (def and def.speed) or 2400
	end

	return wep.ixLockDef or nil, wep.ixLockSpeed
end

function ix.lockon.Target()
	return ix.homing and ix.homing.Held(LocalPlayer()) or nil
end

function ix.lockon.Think()
	local client = LocalPlayer()

	if (!IsValid(client) or !client:Alive() or !ix.homing) then
		if (IsValid(client)) then
			client.ixHomingLock = nil
		end

		return
	end

	local wep = client:GetActiveWeapon()

	if (wep != state.wep) then
		state.wep = wep
		client.ixHomingLock = nil
	end

	local homing = ix.lockon.HomingDef(wep)

	if (!homing) then
		client.ixHomingLock = nil

		return
	end

	local locked = ix.homing.Tick(client, homing)

	if (!IsValid(locked)) then
		state.path, state.reachable = nil, false

		return
	end

	local _, speed = ix.lockon.HomingDef(wep)
	local from, dir

	if (wep.GetLaunchRay) then
		from, dir = wep:GetLaunchRay()
	else
		from = client:EyePos()
		_, dir = ix.homing.AimFrom(client)
	end

	state.reachable, state.path = ix.homing.Reachable(from, dir, speed, locked, homing)
end

local function ScreenBounds(ent)
	local mins, maxs = ent:OBBMins(), ent:OBBMaxs()
	local x0, y0, x1, y1
	local anyFront = false

	for i = 0, 7 do
		local corner = ent:LocalToWorld(Vector(
			(i % 2 == 0) and mins.x or maxs.x,
			(math.floor(i / 2) % 2 == 0) and mins.y or maxs.y,
			(i < 4) and mins.z or maxs.z))
		local s = corner:ToScreen()

		if (s.visible) then
			anyFront = true
		end

		x0 = math.min(x0 or s.x, s.x)
		y0 = math.min(y0 or s.y, s.y)
		x1 = math.max(x1 or s.x, s.x)
		y1 = math.max(y1 or s.y, s.y)
	end

	return x0, y0, x1, y1, anyFront
end

local function Corner(x, y, dx, dy, arm, thick, col)
	surface.SetDrawColor(col.r, col.g, col.b, col.a)
	surface.DrawRect(dx > 0 and x or x - arm, y - thick * 0.5, arm, thick)
	surface.DrawRect(x - thick * 0.5, dy > 0 and y or y - arm, thick, arm)
end

local function DrawBracket(ent, col)
	local GC = ix.gratua
	local ss = GC and GC.Scale or function(n) return n end
	local x0, y0, x1, y1, front = ScreenBounds(ent)

	if (!front) then return false end

	local pad = ss(BRACKET_PAD)
	local cx, cy = (x0 + x1) * 0.5, (y0 + y1) * 0.5
	local halfW = math.Clamp((x1 - x0) * 0.5 + pad, ss(BRACKET_MIN) * 0.5, ss(BRACKET_MAX) * 0.5)
	local halfH = math.Clamp((y1 - y0) * 0.5 + pad, ss(BRACKET_MIN) * 0.5, ss(BRACKET_MAX) * 0.5)

	local age = math.Clamp((CurTime() - (LocalPlayer().ixHomingLockAt or 0)) / SNAP_TIME, 0, 1)
	local grow = Lerp(ix.fx and ix.fx.OutCubic(age) or age, SNAP_SCALE, 1)

	halfW, halfH = halfW * grow, halfH * grow

	local arm = ss(BRACKET_ARM)
	local thick = math.max(1, ss(BRACKET_THICK))
	local shade = Color(0, 0, 0, 150 * age)
	local bright = Color(col.r, col.g, col.b, 255 * age)

	for _, c in ipairs({{-1, -1}, {1, -1}, {-1, 1}, {1, 1}}) do
		local px, py = cx + halfW * c[1], cy + halfH * c[2]

		Corner(px + 1, py + 1, -c[1], -c[2], arm, thick, shade)
		Corner(px, py, -c[1], -c[2], arm, thick, bright)
	end

	return true
end

local function DrawChevron(ent, col)
	local s = ent:WorldSpaceCenter():ToScreen()
	local w, h = ScrW(), ScrH()
	local GC = ix.gratua
	local ss = GC and GC.Scale or function(n) return n end
	local inset = ss(EDGE_INSET)
	local dx, dy = s.x - w * 0.5, s.y - h * 0.5

	if (!s.visible) then
		dx, dy = -dx, -dy
	end

	if (dx == 0 and dy == 0) then return end

	local scale = math.min((w * 0.5 - inset) / math.max(math.abs(dx), 0.001),
		(h * 0.5 - inset) / math.max(math.abs(dy), 0.001))
	local px, py = w * 0.5 + dx * scale, h * 0.5 + dy * scale
	local ang = math.atan2(dy, dx)
	local size = ss(CHEVRON)

	local pts = {}

	for i, off in ipairs({0, 2.5, -2.5}) do
		local a = ang + off
		local r = (i == 1) and size or size * 0.8

		pts[i] = {x = px + math.cos(a) * r, y = py + math.sin(a) * r}
	end

	draw.NoTexture()
	surface.SetDrawColor(col.r, col.g, col.b, 235)
	surface.DrawPoly(pts)
end

function ix.lockon.Draw()
	local ent = ix.lockon.Target()

	if (!ent or !state.reachable) then return end
	if (hook.Run("ShouldDrawWeaponHUD", LocalPlayer()) == false) then return end

	local col = LockColor()

	if (!DrawBracket(ent, col)) then
		DrawChevron(ent, col)
	end
end

function ix.lockon.Draw3D(bDepth, bSky)
	if (bDepth or bSky) then return end
	if (!state.reachable or !ix.fx) then return end

	local points = state.path
	local count = points and #points or 0

	if (count < 2) then return end

	local col = LockColor()
	local white = Color(255, 255, 255)

	ix.fx.PushAdd()
	render.SetMaterial(ix.fx.mat.spark)

	render.StartBeam(count)
	for i = 1, count do
		local fade = 1 - (i / count) * PATH_FADE

		render.AddBeam(points[i], PATH_WIDTH, i / count, ColorAlpha(col, 220 * fade))
	end
	render.EndBeam()

	render.StartBeam(count)
	for i = 1, count do
		local fade = 1 - (i / count) * PATH_FADE

		render.AddBeam(points[i], PATH_WIDTH * 0.4, i / count, ColorAlpha(white, 170 * fade))
	end
	render.EndBeam()
	ix.fx.PopAdd()
end
