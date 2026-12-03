local ABILITY = ABILITY

ABILITY.nameKey = "abilityDeadeye"
ABILITY.descriptionKey = "abilityDeadeyeDesc"
ABILITY.useItem = false
ABILITY.cooldown = 10
ABILITY.gestureSequence = "g_point_l"
ABILITY.activateSound = "everfall/republiccommando/int_gen_selthermdet_01.wav"
ABILITY.reloadSound = "everfall/republiccommando/int_gen_hudhlthchrgd_01.wav"
ABILITY.cancelSound = "everfall/republiccommando/int_gen_button_02.wav"
ABILITY.icon = "hfgjvs/kraken/sith merc arsenal/3119432264_661798460.png"
ABILITY.bUltimate = true

ABILITY.channelTime = 4
ABILITY.lockRange = 1500
ABILITY.lockCone = 0.5
ABILITY.lockInterval = 0.1
ABILITY.lockDamagePerSecond = 90
ABILITY.lockDamageCap = 300
ABILITY.channelSpeed = 80
ABILITY.shotGesture = "gesture_shoot_shotgun"
ABILITY.lockSound = "everfall/republiccommando/int_gen_proxminechirp_01.wav"
ABILITY.fireSound = "everfall/weapons/npc_weapons/wep_gen_dspdcanfire_01.wav"
ABILITY.shotSound = "hfg/weapons/melee/kick4.mp3"
ABILITY.shotInterval = 0.06
ABILITY.homingTurnRate = 8

local function IsLiving(entity)
	return entity:IsPlayer() or entity:IsNPC() or entity:IsNextBot()
end

local function IsAlive(entity)
	return !entity.Alive or entity:Alive()
end

function ABILITY:OnRetrigger(character, client)
	client.ixDeadeyeFire = true
end

function ABILITY:CustomInit(character, client)
	client.ixDeadeyeFire = nil

	client.ixDeadeyeOldWalk = client:GetWalkSpeed()
	client.ixDeadeyeOldRun = client:GetRunSpeed()
	client:SetWalkSpeed(self.channelSpeed)
	client:SetRunSpeed(self.channelSpeed)

	client:SetLocalVar(self:GetVarKey("phase"), "focus")
	client:SetLocalVar(self:GetVarKey("focusEnd"), CurTime() + self.channelTime)
end

function ABILITY:CanLock(client, target)
	if (target == client or !IsLiving(target) or !IsAlive(target)) then
		return false
	end

	local shootPos = client:GetShootPos()
	local diff = target:WorldSpaceCenter() - shootPos

	if (diff:Length() > self.lockRange) then return false end
	if (client:GetAimVector():Dot(diff:GetNormalized()) < self.lockCone) then return false end

	local trace = util.TraceLine({
		start = shootPos,
		endpos = target:WorldSpaceCenter(),
		filter = client,
		mask = MASK_SHOT
	})

	return !trace.Hit or trace.Entity == target
end

function ABILITY:FireVolleyShot(client, weapon, target, damage)
	damage = math.ceil(damage)

	if (IsValid(weapon) and weapons.IsBasedOn(weapon:GetClass(), "gc_base") and ix.projectile) then
		local muzzle = weapon:GetMuzzlePos()
		local dir = (target:WorldSpaceCenter() - muzzle):GetNormalized()

		weapon:EmitSound(
			weapon.sound,
			weapon.soundVol or 100,
			math.random(weapon.soundPitchMin or 95, weapon.soundPitchMax or 110),
			1,
			CHAN_WEAPON
		)
		weapon:MuzzleFlashFX(muzzle, dir)
		client:PlayGestureAnimationEx(weapon.animShoot, true, GESTURE_SLOT_ATTACK_AND_RELOAD, 1)

		if (weapon.beam) then
			local opts = table.Copy(weapon.beam)
			opts.damage = damage
			opts.color = weapon:GetBoltColor()
			opts.weapon = weapon

			ix.projectile.Beam(client, muzzle, dir, opts)
			return
		end

		if (weapon.projectile) then
			local def, overrides = weapon:GetProjectileDef()
			overrides.damage = damage
			overrides.homing = {target = target, turnRate = self.homingTurnRate, radius = math.huge}

			ix.projectile.Fire(client, muzzle, dir, def, overrides)
			return
		end

		client:FireBullets({
			Attacker = client,
			Inflictor = weapon,
			Src = client:GetShootPos(),
			Dir = (target:WorldSpaceCenter() - client:GetShootPos()):GetNormalized(),
			Damage = damage,
			Num = 1,
			spread = vector_origin,
			Force = damage * 0.25,
			Distance = self.lockRange * 1.5,
			HullSize = weapon.bulletSize,
			tracer = 1,
			TracerName = weapon.tracer
		})

		return
	end

	client:PlayGestureAnimationEx(self.shotGesture, true, GESTURE_SLOT_GRENADE)
	client:EmitSound(self.shotSound, 90, math.random(95, 110), 0.9, CHAN_AUTO)

	client:FireBullets({
		Attacker = client,
		Inflictor = IsValid(weapon) and weapon or client,
		Src = client:GetShootPos(),
		Dir = (target:WorldSpaceCenter() - client:GetShootPos()):GetNormalized(),
		Damage = damage,
		Num = 1,
		spread = vector_origin,
		Force = damage * 0.25,
		Distance = self.lockRange * 1.5
	})
end

function ABILITY:CustomHandle(character, client)
	local locks = {}
	local lockCount = 0
	local endTime = CurTime() + self.channelTime

	while (CurTime() < endTime and !client.ixDeadeyeFire and client:Alive()) do
		for _, target in ipairs(ents.FindInSphere(client:GetShootPos(), self.lockRange)) do
			if (self:CanLock(client, target)) then
				if (!locks[target]) then
					client:EmitSound(self.lockSound, 70, 120, 0.5)
				end

				locks[target] = math.min(
					self.lockDamageCap,
					(locks[target] or 0) + self.lockDamagePerSecond * self.lockInterval
				)
			end
		end

		local count = 0

		for target in pairs(locks) do
			if (IsValid(target) and IsAlive(target)) then
				count = count + 1
			end
		end

		if (count != lockCount) then
			lockCount = count
			client:SetLocalVar(self:GetVarKey("locks"), count > 0 and count or nil)
		end

		coroutine.wait(self.lockInterval)
	end

	if (!IsValid(client) or !client:Alive()) then
		return true
	end

	client:SetLocalVar(self:GetVarKey("phase"), "fire")

	client:EmitSound(self.fireSound, 100, 100, 1, CHAN_AUTO)

	local weapon = client:GetActiveWeapon()

	for target, damage in pairs(locks) do
		if (!IsValid(client)) then break end

		if (IsValid(target) and IsAlive(target)) then
			client:ViewPunch(Angle(-2, math.Rand(-1, 1), 0))
			self:FireVolleyShot(client, weapon, target, damage)

			coroutine.wait(self.shotInterval)
		end
	end

	return true
end

function ABILITY:CustomPost(character, client)
	if (IsValid(client)) then
		if (client.ixDeadeyeOldWalk) then
			client:SetWalkSpeed(client.ixDeadeyeOldWalk)
		end

		if (client.ixDeadeyeOldRun) then
			client:SetRunSpeed(client.ixDeadeyeOldRun)
		end

		client:SetLocalVar(self:GetVarKey("locks"), nil)
		client:SetLocalVar(self:GetVarKey("phase"), nil)
		client:SetLocalVar(self:GetVarKey("focusEnd"), nil)
	end

	client.ixDeadeyeOldWalk = nil
	client.ixDeadeyeOldRun = nil
	client.ixDeadeyeFire = nil
end

if (CLIENT) then
	local GC

	local ACQUIRE_TIME = 0.26
	local SNAP_TIME    = 0.22
	local LOST_GRACE   = 0.40
	local DEAD_DUR     = 0.55
	local KILL_STAGGER = 0.15
	local HOLD_AFTER   = 1.50
	local INTRO_DUR    = 0.35
	local OUTRO_DUR    = 0.70
	local SCAN_INTERVAL = 0.08

	local S = {
		phase = "off",
		enterAt = 0,
		outroAt = 0,
		focusEnd = 0,
		fireAt = 0,
		lastDeadAt = 0,
		nextScan = 0,
		flashAt = -1,
		markers = {}
	}

	local function Ca(c, alpha)
		return Color(c.r, c.g, c.b, math.Clamp(alpha, 0, 255))
	end

	local function Clamp01(x)
		return x < 0 and 0 or (x > 1 and 1 or x)
	end

	local function Ease(t)
		t = 1 - t

		return 1 - t * t * t
	end

	local function LerpC(t, a, b)
		return Color(Lerp(t, a.r, b.r), Lerp(t, a.g, b.g), Lerp(t, a.b, b.b), Lerp(t, a.a or 255, b.a or 255))
	end

	local function Diamond(cx, cy, r)
		return {
			{x = cx, y = cy - r, u = 0, v = 0}, {x = cx + r, y = cy, u = 0, v = 0},
			{x = cx, y = cy + r, u = 0, v = 0}, {x = cx - r, y = cy, u = 0, v = 0}
		}
	end

	local function DrawCross(cx, cy, size, t, col)
		draw.NoTexture()
		surface.SetDrawColor(col.r, col.g, col.b, col.a or 255)
		surface.DrawTexturedRectRotated(cx, cy, t, size, 45)
		surface.DrawTexturedRectRotated(cx, cy, t, size, -45)
	end

	local function Callsign(ent)
		if (!IsValid(ent)) then return "TGT" end
		if (ent.ixDeadeyeTag) then return ent.ixDeadeyeTag end

		local base = "TGT"

		if (ent:IsPlayer()) then
			base = ent:Nick()
		elseif (ent.GetClass) then
			local ok, cls = pcall(ent.GetClass, ent)
			if (ok and cls) then
				base = cls
			end
		end

		local code = ix.gratua.Codeify(base, 3, "TGT")
		if (code == "") then
			code = "TGT"
		end

		ent.ixDeadeyeTag = code:upper().."’"..string.format("%02d", ent:EntIndex() % 100)

		return ent.ixDeadeyeTag
	end

	local function DistLabel(units)
		return L("classSm", math.Round(units * 0.019))
	end

	local function FindMarker(ent)
		for _, m in ipairs(S.markers) do
			if (m.ent == ent) then return m end
		end
	end

	local function OverlayAlpha()
		local now = CurTime()
		local a = Clamp01((now - S.enterAt) / INTRO_DUR)

		if (S.phase == "outro") then
			a = a * (1 - Clamp01((now - S.outroAt) / OUTRO_DUR))
		end

		return a
	end

	local OVERLAY = {}

	function OVERLAY.Reset()
		S.phase, S.markers, S.flashAt = "off", {}, -1
		S.focusEnd, S.fireAt, S.lastDeadAt = 0, 0, 0
	end

	function OVERLAY.Scan(client)
		S.nextScan = CurTime() + SCAN_INTERVAL
		local now = CurTime()
		local seen = {}

		for _, ent in ipairs(ents.FindInSphere(client:GetShootPos(), ABILITY.lockRange)) do
			if (ABILITY:CanLock(client, ent)) then
				seen[ent] = true
				local m = FindMarker(ent)

				if (!m) then
					S.markers[#S.markers + 1] = {
						ent = ent,
						acqAt = now,
						locked = false,
						tag = Callsign(ent)
					}
				else
					m.lostAt = nil
				end
			end
		end

		for i = #S.markers, 1, -1 do
			local m = S.markers[i]

			if (!IsValid(m.ent)) then
				if (!m.dead) then
					table.remove(S.markers, i)
				end
			elseif (!seen[m.ent] and !m.dead) then
				m.lostAt = m.lostAt or now
				if (now - m.lostAt > LOST_GRACE) then
					table.remove(S.markers, i)
				end
			end
		end
	end

	function OVERLAY.Promote(now)
		for _, m in ipairs(S.markers) do
			if (!m.locked and !m.dead and (now - m.acqAt) >= ACQUIRE_TIME) then
				m.locked, m.lockAt = true, now
			end
		end
	end

	function OVERLAY.Begin(client)
		OVERLAY.Reset()
		S.phase, S.enterAt, S.nextScan = "focus", CurTime(), 0
		S.focusEnd = client:GetLocalVar(ABILITY:GetVarKey("focusEnd"), CurTime() + ABILITY.channelTime)
	end

	function OVERLAY.BeginFire(client, now)
		OVERLAY.Scan(client)
		OVERLAY.Promote(now)

		S.phase, S.fireAt, S.flashAt = "fire", now, now

		local kills = {}

		for _, m in ipairs(S.markers) do
			if (!m.dead and IsValid(m.ent)) then
				if (!m.locked) then
					m.locked, m.lockAt = true, now
				end
				m._dist = m.ent:WorldSpaceCenter():Distance(client:GetShootPos())
				kills[#kills + 1] = m
			end
		end

		table.sort(kills, function(a, b) return a._dist < b._dist end)

		for k, m in ipairs(kills) do
			m.deadAt = now + KILL_STAGGER * (k - 1) + 0.09
		end

		S.lastDeadAt = (#kills > 0) and (now + KILL_STAGGER * (#kills - 1) + 0.09) or now
	end

	function OVERLAY.ProcessKills(now)
		for _, m in ipairs(S.markers) do
			if (m.deadAt and !m.dead and now >= m.deadAt) then
				m.dead, m.deadStart, S.flashAt = true, now, now
			end
		end

		if (now >= S.lastDeadAt + DEAD_DUR + HOLD_AFTER) then
			S.phase, S.outroAt = "outro", now
		end
	end

	function OVERLAY.Update()
		if (!ix.gratua) then
			S.phase = "off"

			return
		end

		local client = LocalPlayer()
		if (!IsValid(client)) then
			OVERLAY.Reset()

			return
		end

		local performing = ABILITY:IsBeingPerformedBy(client)
		local svPhase = client:GetLocalVar(ABILITY:GetVarKey("phase"), nil)
		local now = CurTime()

		if (S.phase == "off") then
			if (performing and svPhase) then
				OVERLAY.Begin(client)
			end
		elseif (S.phase == "focus") then
			S.focusEnd = client:GetLocalVar(ABILITY:GetVarKey("focusEnd"), S.focusEnd)

			if (svPhase == "fire") then
				OVERLAY.BeginFire(client, now)
			elseif (!performing) then
				S.phase, S.outroAt = "outro", now
			else
				if (now >= S.nextScan) then
					OVERLAY.Scan(client)
				end
				OVERLAY.Promote(now)
			end
		elseif (S.phase == "fire") then
			OVERLAY.ProcessKills(now)
		elseif (S.phase == "outro") then
			if (now - S.outroAt >= OUTRO_DUR) then
				OVERLAY.Reset()
			end
		end
	end

	local lastFrame = -1

	function OVERLAY.Tick()
		local fn = FrameNumber()
		if (lastFrame == fn) then return end
		lastFrame = fn
		OVERLAY.Update()
	end

	function OVERLAY.DrawTint(a)
		local w, h = ScrW(), ScrH()
		local ink = GC.colors.ink

		surface.SetDrawColor(GC.colors.red.r, GC.colors.red.g, GC.colors.red.b, 14 * a)
		surface.DrawRect(0, 0, w, h)
	end

	function OVERLAY.DrawSweep(a)
		if (S.phase != "focus") then return end

		local w, h = ScrW(), ScrH()
		local band = GC.ScaleH(180)
		local sy = ((CurTime() % 2.6) / 2.6) * (h + band) - band
		GC.DrawGradient(0, sy, w, band, Ca(GC.colors.redHot, 34 * a), true)
	end

	function OVERLAY.DrawFlash()
		if (S.flashAt < 0) then return end
		local dt = (CurTime() - S.flashAt) / 0.3
		if (dt >= 1) then return end

		surface.SetDrawColor(255, 240, 235, (1 - dt) * 150)
		surface.DrawRect(0, 0, ScrW(), ScrH())
	end

	function OVERLAY.DeadBurst(m, x, y, scale, a, now)
		local dt = Clamp01((now - (m.deadStart or now)) / DEAD_DUR)
		local da = (1 - dt) * a
		local half = GC.Scale(59) * scale

		GC.DrawRing(
			x,
			y,
			Lerp(dt, half * 0.5, half * 1.85),
			math.max(1, GC.Scale(3) * scale * (1 - dt)),
			Ca(GC.colors.red, 255 * da),
			30
		)

		local ds = (dt < 0.26) and Lerp(dt / 0.26, 1, 1.2) or Lerp((dt - 0.26) / 0.74, 1.2, 0.82)
		local diaR = (half - GC.Scale(36) * scale) * ds
		if (diaR > 1) then
			GC.DrawPoly(Diamond(x, y, diaR), Ca(GC.colors.red, 220 * da))
		end

		DrawCross(x, y, GC.Scale(30) * scale * ds, math.max(2, GC.Scale(3) * scale), Ca(GC.colors.redHot, 255 * da))
	end

	function OVERLAY.MarkerLabel(cx, top, id, st, dist, col, alpha, scale)
		local idFont = GC.GetFont("cond", 17 * scale)
		local stFont = GC.GetFont("cond", 12 * scale)
		local dFont  = GC.GetFont("aur", 11 * scale)
		local distText = GC.AurText(dist)

		surface.SetFont(idFont)
		local iw, ih = surface.GetTextSize(id)

		surface.SetFont(stFont)
		local sw = surface.GetTextSize(st)

		surface.SetFont(dFont)
		local dw = surface.GetTextSize(distText)

		local gap, padX, padY = GC.Scale(9) * scale, GC.Scale(12) * scale, GC.Scale(5) * scale
		local bw = iw + sw + dw + gap * 2 + padX * 2
		local bh = ih + padY * 2
		local x = cx - bw * 0.5
		local n = GC.ScaleNotch(GC.Notch(8 * scale, "tr bl"))

		GC.DrawNotchedPanel(
			x,
			top,
			bw,
			bh,
			Ca(GC.colors.ink, 205 * alpha),
			Ca(col, 235 * alpha),
			math.max(1, GC.Scale(1)),
			n
		)

		local tx, ty = x + padX, top + bh * 0.5
		draw.SimpleText(id, idFont, tx, ty, Ca(GC.colors.tx, 255 * alpha), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		tx = tx + iw + gap
		draw.SimpleText(st, stFont, tx, ty, Ca(col, 255 * alpha), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		tx = tx + sw + gap
		draw.SimpleText(distText, dFont, tx, ty, Ca(GC.colors.txDim, 220 * alpha), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	function OVERLAY.DrawMarker(client, m, now, baseA)
		local x, y, scale

		if (IsValid(m.ent)) then
			local s = m.ent:WorldSpaceCenter():ToScreen()
			if (!s.visible) then return end

			m._dist = m.ent:WorldSpaceCenter():Distance(client:GetShootPos())
			scale = math.Clamp(1.12 - m._dist / ABILITY.lockRange * 0.42, 0.7, 1.14)
			x, y = s.x, s.y
			m.lastX, m.lastY, m.lastScale = x, y, scale
		elseif (m.dead and m.lastX) then
			x, y, scale = m.lastX, m.lastY, m.lastScale or 1
		else
			return
		end

		local half = GC.Scale(59) * scale
		local a = baseA * Clamp01((now - m.acqAt) / 0.22)

		if (m.lostAt and !m.dead) then
			a = a * (1 - Clamp01((now - m.lostAt) / LOST_GRACE))
		end

		if (a <= 0.01) then return end

		if (m.dead) then
			OVERLAY.DeadBurst(m, x, y, scale, a, now)

			OVERLAY.MarkerLabel(
				x,
				y + half + GC.Scale(8) * scale,
				m.tag or "TGT",
				L("deadeyeStDead"),
				DistLabel(m._dist or 0),
				GC.colors.red,
				a,
				scale
			)

			return
		end

		local col, st, snapT

		if (!m.locked) then
			col, st = GC.colors.cyan, L("deadeyeStAcq")
		else
			snapT = Clamp01((now - (m.lockAt or now)) / SNAP_TIME)
			col = (snapT < 1) and LerpC(snapT, GC.colors.amber, GC.colors.red) or GC.colors.red
			st = L("deadeyeStLock")
		end

		local close = m.locked and (GC.Scale(24) * scale * Ease(snapT)) or 0
		local arm = GC.Scale(30) * scale
		local t = math.max(2, GC.Scale(3) * scale)
		local bcol = Ca(col, 255 * a)
		local lft, rgt = x - half + close, x + half - close
		local top2, bot = y - half + close, y + half - close
		GC.DrawBracket(lft, top2, arm, t, bcol, "tl")
		GC.DrawBracket(rgt, top2, arm, t, bcol, "tr")
		GC.DrawBracket(lft, bot, arm, t, bcol, "bl")
		GC.DrawBracket(rgt, bot, arm, t, bcol, "br")

		local diaR = half - GC.Scale(38) * scale
		if (diaR > 2) then
			if (m.locked) then
				GC.DrawPoly(Diamond(x, y, diaR), Ca(GC.colors.red, 90 * a * snapT))
				GC.StrokeClosed(Diamond(x, y, diaR), Ca(GC.colors.red, 255 * a), math.max(1, GC.Scale(2) * scale))
			else
				local br = diaR * (1 + 0.05 * math.sin(now * 5))
				GC.StrokeClosed(Diamond(x, y, br), Ca(GC.colors.cyan, 235 * a), math.max(1, GC.Scale(2) * scale))
			end
		end

		if (m.locked and snapT > 0.15) then
			DrawCross(x, y, GC.Scale(30) * scale, math.max(2, GC.Scale(3) * scale), Ca(GC.colors.red, 255 * a))
		end

		OVERLAY.MarkerLabel(x, y + half + GC.Scale(8) * scale, m.tag or "TGT", st, DistLabel(m._dist or 0), col, a, scale)
	end

	function OVERLAY.DrawBanner(a)
		if (S.phase != "focus") then return end

		local cx = ScrW() * 0.5
		local y = GC.ScaleH(38)
		GC.DrawGlowText(
			L("deadeyeFocusBanner"),
			GC.GetFont("disp", 26),
			GC.GetFont("disp", 26, 5),
			cx,
			y,
			Ca(GC.colors.redHot, 255 * a),
			Ca(GC.colors.redGlow, 220 * a),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_TOP
		)

		local bw = GC.Scale(240)
		local bx, by = cx - bw * 0.5, y + GC.Scale(38)
		surface.SetDrawColor(GC.colors.red.r, GC.colors.red.g, GC.colors.red.b, 46 * a)
		surface.DrawRect(bx, by, bw, GC.Scale(4))

		local sw = bw * 0.4
		local sx = bx + ((CurTime() % 1.8) / 1.8) * (bw + sw) - sw
		local x0, x1 = math.max(bx, sx), math.min(bx + bw, sx + sw)
		if (x1 > x0) then
			surface.SetDrawColor(GC.colors.redHot.r, GC.colors.redHot.g, GC.colors.redHot.b, 230 * a)
			surface.DrawRect(x0, by, x1 - x0, GC.Scale(4))
		end
	end

	function OVERLAY.DrawControl(a, now)
		local cx = ScrW() * 0.5
		local w = GC.Scale(780)
		local y = ScrH() - GC.ScaleH(46) - GC.Scale(40)

		local bx, by = cx - w * 0.5, y + GC.Scale(24)
		local bh = GC.Scale(11)
		surface.SetDrawColor(GC.colors.red.r, GC.colors.red.g, GC.colors.red.b, 18 * a)
		surface.DrawRect(bx, by, w, bh)
		GC.DrawNotchedBorder(bx, by, w, bh, Ca(GC.colors.redLine, 255 * a), math.max(1, GC.Scale(1)))

		local frac = 0
		if (S.phase == "focus" and S.focusEnd > 0) then
			frac = Clamp01((S.focusEnd - now) / math.max(0.1, ABILITY.channelTime))
		end

		if (frac > 0) then
			if (RNDX) then
				GC.DrawGlow(bx, by, w * frac, bh, Ca(GC.colors.redGlow, 140 * a), GC.Scale(10), bh * 0.5)
			end

			surface.SetDrawColor(GC.colors.red.r, GC.colors.red.g, GC.colors.red.b, 235 * a)
			surface.DrawRect(bx, by, w * frac, bh)
		end
	end

	local function GradeTable(g)
		return {
			["$pp_colour_addr"] = 0.02 * g,
			["$pp_colour_addg"] = 0.01 * g,
			["$pp_colour_addb"] = 0,
			["$pp_colour_brightness"] = -0.04 * g,
			["$pp_colour_contrast"] = Lerp(g, 1, 1.15),
			["$pp_colour_colour"] = Lerp(g, 1, 0.25),
			["$pp_colour_mulr"] = 0,
			["$pp_colour_mulg"] = 0,
			["$pp_colour_mulb"] = 0
		}
	end

	hook.Add("RenderScreenspaceEffects", "ixDeadeyeGrade", function()
		OVERLAY.Tick()
		if (S.phase == "off") then return end

		local g = OverlayAlpha()
		if (g <= 0.001) then return end
		DrawColorModify(GradeTable(g))
	end)

	hook.Add("HUDPaint", "ixDeadeyeOverlay", function()
		OVERLAY.Tick()
		if (S.phase == "off" or !ix.gratua) then return end

		local client = LocalPlayer()
		if (!IsValid(client)) then return end

		GC = ix.gratua
		local now = CurTime()
		local a = OverlayAlpha()
		if (a <= 0.001) then return end

		OVERLAY.DrawTint(a)

		OVERLAY.DrawSweep(a)

		for _, m in ipairs(S.markers) do
			OVERLAY.DrawMarker(client, m, now, a)
		end

		OVERLAY.DrawFlash()

		OVERLAY.DrawBanner(a)

		OVERLAY.DrawControl(a, now)
	end)
end
