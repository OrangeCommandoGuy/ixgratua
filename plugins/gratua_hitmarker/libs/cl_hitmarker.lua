ix.hitmarker = ix.hitmarker or {}

local DUR       = {hit = 0.42, crit = 0.56, kill = 1.05}
local CORE_DUR  = {hit = 0.42, crit = 0.42, kill = 0.80}
local RING_DUR  = {crit = 0.56, kill = 0.80}
local SIG_DUR   = 0.95

local DMG_DUR    = 0.90
local DMG_MAX    = 14
local TIER = {
	hit  = {len = 16, rad = 14, w = 3},
	crit = {len = 22, rad = 17, w = 5},
	kill = {len = 30, rad = 21, w = 6}
}

local SND_HIT  = "hm/mwhitmarker.ogg"
local SND_KILL = "hm/newkillmarker.ogg"
local SND_CRIT = "hm/headmarker.ogg"

local SHIELD_BLUE = Color(0, 150, 255)

local LAYER_FX = {
	armor = {
		hit = "hm/breakarmorself.ogg",
		broke = "hm/breakarmorr.ogg",
		GetColor = function() return ix.gratua.colors.violet end
	},
	shield = {
		hit = "lvs/shield_deflect.ogg",
		broke = "npcs/droideka/cwfx_ds_droid_shield_off.wav",
		GetColor = function() return SHIELD_BLUE end
	}
}

ix.hitmarker.marker      = ix.hitmarker.marker      or nil
ix.hitmarker.dmgs        = ix.hitmarker.dmgs        or {}
ix.hitmarker.lastKill    = ix.hitmarker.lastKill    or -math.huge
local SIN, COS, RAD = math.sin, math.cos, math.rad
local TICK_ANGLE = {45, 135, 225, 315}

local function Clamp01(x)
	return x < 0 and 0 or (x > 1 and 1 or x)
end

local function EaseOut(t)
	t = 1 - t

	return 1 - t * t * t
end

local function Kf(t, stops)
	if (t <= stops[1][1]) then return stops[1][2] end

	for i = 2, #stops do
		local b = stops[i]
		if (t <= b[1]) then
			local a = stops[i - 1]
			return a[2] + (b[2] - a[2]) * (t - a[1]) / (b[1] - a[1])
		end
	end

	return stops[#stops][2]
end

local function TierColor(kind, layer)
	local fx = layer and LAYER_FX[layer]

	if (fx) then return fx.GetColor() end

	local c = ix.gratua.colors

	if (kind == "hit") then return color_white end
	if (kind == "crit") then return c.amber end
	return c.red
end

local function AlphaCopy(col, a)
	return Color(col.r, col.g, col.b, math.Clamp(a, 0, 255))
end

local function Muted()
	return GetNetVar("muteSound", false) or !ix.option.Get("hmSound", true)
end

local function ResolvePos(pos, cx, cy)
	if (pos and pos != vector_origin) then
		local s = pos:ToScreen()
		if (s.visible) then return s.x, s.y end
	end

	return cx, cy
end

function ix.hitmarker.SpawnDamage(kind, dmg, pos, layer)
	if (!ix.option.Get("hmDamage", true)) then return end
	if (kind != "kill" and dmg <= 0) then return end

	local d = {kind = kind, start = CurTime(), dx = math.Rand(-45, 45), pos = pos, layer = layer}

	if (kind == "kill") then
		d.text, d.sub = L("hmKill"), ""
	elseif (kind == "crit") then
		d.text, d.sub = tostring(dmg), L("hmCrit")
	else
		d.text = tostring(dmg)
	end

	ix.hitmarker.dmgs[#ix.hitmarker.dmgs + 1] = d

	while (#ix.hitmarker.dmgs > DMG_MAX) do
		table.remove(ix.hitmarker.dmgs, 1)
	end
end

function ix.hitmarker.Hit(dmg, head, pos, layer, bBroke)
	if (!ix.option.Get("hmEnabled", true)) then return end

	local kind = head and "crit" or "hit"
	ix.hitmarker.marker = {kind = kind, start = CurTime(), pos = pos, layer = layer}
	ix.hitmarker.SpawnDamage(kind, dmg, pos, layer)

	if (Muted()) then return end

	local fx = layer and LAYER_FX[layer]

	if (fx) then
		surface.PlaySound(bBroke and fx.broke or fx.hit)

		return
	end

	surface.PlaySound(head and SND_CRIT or SND_HIT)
end

function ix.hitmarker.Kill(dmg, head, vic, wpn, pos)
	if (!ix.option.Get("hmEnabled", true)) then return end

	ix.hitmarker.marker = {kind = "kill", start = CurTime(), pos = pos}
	ix.hitmarker.SpawnDamage("kill", dmg, pos)

	if (!Muted()) then
		surface.PlaySound(SND_KILL)
	end

	local client = LocalPlayer()
	if (IsValid(client)) then
		util.ScreenShake(client:GetPos(), 1.4, 12, 0.35, 256)
	end
end

local function DrawCore(cx, cy, tier, scale, rot, col, alpha)
	local GC = ix.gratua
	local w   = GC.Scale(tier.w) * scale
	local len = GC.Scale(tier.len) * scale
	local rad = GC.Scale(tier.rad) * scale
	local pad = GC.Scale(2)

	local bright = AlphaCopy(col, alpha)
	local shadow = Color(0, 0, 0, alpha * 0.55)

	draw.NoTexture()
	for i = 1, 4 do
		local a = TICK_ANGLE[i] + rot
		local ar = RAD(a)
		local px = cx + SIN(ar) * rad
		local py = cy - COS(ar) * rad

		surface.SetDrawColor(shadow)
		surface.DrawTexturedRectRotated(px, py, w + pad, len + pad, -a)

		surface.SetDrawColor(bright)
		surface.DrawTexturedRectRotated(px, py, w, len, -a)
	end
end

local function DrawMarker(cx, cy)
	local m = ix.hitmarker.marker
	if (!m) then return end

	local GC = ix.gratua
	local kind = m.kind
	local elapsed = CurTime() - m.start
	local fadeDur = DUR[kind]

	if (elapsed >= fadeDur) then
		ix.hitmarker.marker = nil
		return
	end

	local tier = TIER[kind]
	local col = TierColor(kind, m.layer)

	cx, cy = ResolvePos(m.pos, cx, cy)

	local fp = Clamp01(elapsed / fadeDur)
	local alpha
	if (kind == "kill") then
		alpha = Kf(fp, {{0, 0}, {0.08, 1}, {0.72, 1}, {1, 0}})
	else
		alpha = Kf(fp, {{0, 0}, {0.12, 1}, {1, 0}})
	end
	alpha = alpha * 255

	if (RING_DUR[kind]) then
		local rp = Clamp01(elapsed / RING_DUR[kind])
		local rad, thick, ra

		if (kind == "kill") then
			rad   = GC.Scale(Lerp(rp, 12, 75))
			thick = GC.Scale(Lerp(rp, 4, 1))
			ra    = 1 - rp
		else
			rad   = GC.Scale(Lerp(rp, 9, 44))
			thick = GC.Scale(3)
			ra    = (1 - rp) * 0.9
		end

		if (ra > 0.01) then
			GC.DrawRing(cx, cy, rad, math.max(1, thick), AlphaCopy(col, ra * 255), 40)
		end
	end

	local cp = Clamp01(elapsed / CORE_DUR[kind])
	local scale, rot
	if (kind == "kill") then
		scale = Kf(cp, {{0, 2.1}, {0.6, 0.92}, {1, 1}})
		rot   = Kf(cp, {{0, -22}, {0.6, 4}, {1, 0}})
	else
		scale = Lerp(EaseOut(cp), 1.7, 1)
		rot   = 0
	end

	DrawCore(cx, cy, tier, scale, rot, col, alpha)

	if (kind == "kill") then
		local sp = Clamp01(elapsed / SIG_DUR)
		local sa = Kf(sp, {{0, 0}, {0.22, 1}, {0.74, 1}, {1, 0}})

		if (sa > 0.01) then
			local ty = Kf(sp, {{0, 14}, {0.22, 0}, {0.74, 0}, {1, -18}})
			local sc = Kf(sp, {{0, 0.5}, {0.22, 1.12}, {0.74, 1}, {1, 1}})
			local sw, sh = GC.Scale(64) * sc, GC.Scale(60) * sc
		end
	end
end

local function DrawDamage(cx, cy)
	local GC = ix.gratua

	for i = #ix.hitmarker.dmgs, 1, -1 do
		local d = ix.hitmarker.dmgs[i]
		local t = (CurTime() - d.start) / DMG_DUR

		if (t >= 1) then
			table.remove(ix.hitmarker.dmgs, i)
		else
			local a = Kf(t, {{0, 0}, {0.14, 1}, {1, 0}}) * 255
			local bx, by = ResolvePos(d.pos, cx, cy)
			local px = bx + GC.ScaleW(d.dx * t)
			local py = by + GC.ScaleH(Lerp(t, -8, -78))

			local size = (d.kind == "crit" and 62) or (d.kind == "kill" and 54) or 46
			local font = GC.GetFont("disp", size)
			local col = TierColor(d.kind, d.layer)

			GC.DrawShadowText(
				d.text,
				font,
				px,
				py,
				AlphaCopy(col, a),
				Color(0, 0, 0, a * 0.85),
				GC.Scale(2),
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)

			if (d.sub) then
				draw.SimpleText(
					d.sub.."!",
					GC.GetFont("disp", size * 0.5),
					px,
					py + GC.Scale(size * 0.42),
					AlphaCopy(col, a),
					TEXT_ALIGN_CENTER,
					TEXT_ALIGN_TOP
				)
			end
		end
	end
end

local function RowWidth(font, text)
	surface.SetFont(font)
	local x = surface.GetTextSize(text)

	return x
end

local function DrawCross(x, y, size, col)
	local t = math.max(1, size * 0.14)
	draw.NoTexture()
	surface.SetDrawColor(col)
	surface.DrawTexturedRectRotated(x, y, t, size, 45)
	surface.DrawTexturedRectRotated(x, y, t, size, -45)
end

function ix.hitmarker.Paint()
	if (!ix.gratua) then return end
	if (!ix.option.Get("hmEnabled", true)) then return end

	local w, h = ScrW(), ScrH()
	local cx, cy = w * 0.5, h * 0.5

	DrawMarker(cx, cy)

	DrawDamage(cx, cy)
end
