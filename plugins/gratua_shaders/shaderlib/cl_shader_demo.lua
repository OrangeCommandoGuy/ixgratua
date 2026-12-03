--[[
	ix_shader_demo - a guided tour of every ix.shader unit, for previewing
	presets and demoing the library without touching gameplay code.

		ix_shader_demo            cycle through every scene, ~9s each
		ix_shader_demo shell      loop one scene (field, beam, plume, cone, shell,
		                          veil, holo, grade, signal, panel, space)
		ix_shader_demo stop       tear everything down

	Everything is anchored where the player stood when the command ran;
	walk around it. Purely clientside.
]]

local DEMO_HOOK = "ixShaderDemo"
local SCENE_TIME = 9

local state

-- The hooks come off before the state check: a live refresh of this file
-- while a demo runs leaves the OLD file's hooks drawing against the old
-- state, and the new file's state is nil - so a guarded remove would keep
-- the orphaned scene on screen forever.
local function StopDemo()
	hook.Remove("PostDrawTranslucentRenderables", DEMO_HOOK)
	hook.Remove("HUDPaint", DEMO_HOOK)
	timer.Remove(DEMO_HOOK)

	if (!state) then return end

	ix.shader.grade.Pop("demo")
	ix.shader.signal.Pop("demo")
	ix.shader.hexglitch.Pop("demo")
	ix.shader.redscape.Pop("demo")

	if (IsValid(state.model)) then state.model:Remove() end
	if (IsValid(state.panel)) then state.panel:Remove() end

	state = nil
end

-- each scene: caption + a per-frame draw(t) with t seconds since scene start
local scenes = {}

scenes[#scenes + 1] = {name = "field", caption = "L1 field — telegraph · impact · glow · shockwave · scan",
	draw = function(t)
		local f = state.floor
		local col = Color(120, 200, 255, 220)

		ix.shader.DrawField(f + Vector(-120, 0, 1), state.up, 120, "telegraph", {color = Color(255, 120, 60, 220), rotate = t * 0.6})
		ix.shader.DrawField(f + Vector(0, 0, 1), state.up, 120, "impact", {color = col})
		ix.shader.DrawField(f + Vector(120, 0, 1), state.up, 120, "glow", {color = Color(140, 255, 170, 200)})
		ix.shader.DrawField(f + Vector(0, 120, 1), state.up, 160, "shockwave", {color = col, pulse = (t * 0.7) % 1})
		ix.shader.DrawField(f + Vector(0, -120, 1), state.up, 140, "scan", {color = Color(255, 200, 90, 190), rotate = t * 2.2})
	end}

scenes[#scenes + 1] = {name = "beam", caption = "L2 beam — energy · laser · tracer · tether",
	draw = function(t)
		local b = state.base
		local r = state.right

		ix.shader.DrawBeam(b - r * 90 + Vector(0, 0, 70), b + r * 90 + Vector(0, 0, 70), 16, "energy", {color = Color(255, 90, 60, 230)})
		ix.shader.DrawBeam(b - r * 90 + Vector(0, 0, 45), b + r * 90 + Vector(0, 0, 45), 8, "laser", {color = Color(120, 255, 140, 230)})
		ix.shader.DrawBeam(b - r * 90 + Vector(0, 0, 20), b + r * 90 + Vector(0, 0, 20), 14, "tracer", {color = Color(120, 200, 255, 230)})
		ix.shader.DrawBeam(b - r * 90 - Vector(0, 0, 5), b + r * 90 - Vector(0, 0, 5), 22, "tether", {color = Color(220, 160, 255, 200)})
	end}

-- L22 plume: a hovering pack drifting in a slow circle, so the chain the
-- jump pack integrates every frame is reproduced here without a player
local DEMO_PLUME_SAMPLES = 16
local DEMO_PLUME_LIFE = 0.45
local DEMO_PLUME_DRAG = 6
local DEMO_PLUME_SPEED = 620
local DEMO_PLUME_BUOYANCY = 60
local demoPlume = {}

for k = 1, DEMO_PLUME_SAMPLES do
	demoPlume[k] = {pos = Vector(), u = 0, alpha = 1}
end

local function DemoNozzle(t)
	return state.base + state.right * (math.cos(t * 0.8) * 26) + state.back * (math.sin(t * 0.8) * 26) + Vector(0, 0, 60)
end

scenes[#scenes + 1] = {name = "plume", caption = "L22 plume - thruster over thruster_smoke, on a pack that drifts",
	draw = function(t)
		local nozzle = DemoNozzle(t)
		local exhaust = Vector(0, 0, -1)

		for k = 1, DEMO_PLUME_SAMPLES do
			local age = (k - 1) / (DEMO_PLUME_SAMPLES - 1) * DEMO_PLUME_LIFE
			local travel = DEMO_PLUME_SPEED * (1 - math.exp(-DEMO_PLUME_DRAG * age)) / DEMO_PLUME_DRAG
			local sample = demoPlume[k]

			sample.pos:Set(DemoNozzle(t - age))
			sample.pos:Add(exhaust * travel)
			sample.pos.z = sample.pos.z + DEMO_PLUME_BUOYANCY * age * age
			sample.u = age / DEMO_PLUME_LIFE
		end

		ix.shader.DrawPlume(demoPlume, DEMO_PLUME_SAMPLES, 20, "thruster_smoke")
		ix.shader.DrawPlume(demoPlume, DEMO_PLUME_SAMPLES, 20, "thruster")

		local toEye = EyePos() - nozzle
		toEye:Normalize()

		ix.shader.DrawField(nozzle + exhaust * 2, toEye, 26, "nozzle")
		ix.shader.haze.Add(nozzle + exhaust * 18, 24, 0.6)
	end}

scenes[#scenes + 1] = {name = "cone", caption = "L3 cone — projector · lightshaft",
	draw = function(t)
		local b = state.base

		ix.shader.DrawCone(b + Vector(-60, 0, 110), Angle(62, 90, 0):Forward(), 130, 46, "projector")
		ix.shader.DrawCone(b + Vector(60, 0, 130), Angle(78, 90, 0):Forward(), 150, 60, "lightshaft")
	end}

scenes[#scenes + 1] = {name = "shell", caption = "L4 shell — idle · impacts · collapse · recharge",
	draw = function(t)
		-- the SAME vector object keys the impact registry and the draw
		local pos = state.shellPos
		local phase = t % 9

		if (phase < 3) then
			ix.shader.DrawShell(pos, 46, "shield_impact")
		elseif (phase < 4.5) then
			ix.shader.DrawShell(pos, 46, "shield_break", {sweep = (phase - 3) / 1.5})
		elseif (phase < 6) then
			ix.shader.DrawShell(pos, 46, "shield_charge", {sweep = 1 - (phase - 4.5) / 1.5})
		else
			ix.shader.DrawShell(pos, 46, "shield_idle", {charge = 0.4 + 0.6 * math.abs(math.sin(t))})
		end
	end,
	think = function(t)
		-- a fresh impact every couple of seconds while the impact phase runs
		if (t % 9 < 3 and (state.lastImpact or 0) + 1.6 < t) then
			state.lastImpact = t
			local dir = Angle(math.Rand(-60, 60), math.Rand(0, 360), 0):Forward()
			ix.shader.ShellImpact(state.shellPos, state.shellPos + dir * 46)
		end
	end}

scenes[#scenes + 1] = {name = "veil", caption = "L5 veil — one shader, ten statuses (constant tables)",
	model = true,
	draw = function(t)
		if (!IsValid(state.model)) then return end

		local list = {"fire", "electricity", "cold", "toxin", "bleeding", "antiforce_aura"}
		local pick = list[math.floor(t / 1.5) % #list + 1]

		state.sub = pick
		ix.shader.DrawVeil(state.model, pick)
	end}

scenes[#scenes + 1] = {name = "holo", caption = "L6 holo — holo_blue · holo_red · ghost · weak_signal",
	model = true,
	holo = true,
	draw = function(t)
		if (!IsValid(state.model)) then return end

		local list = {"holo_blue", "holo_red", "ghost", "weak_signal"}
		local pick = list[math.floor(t / 2.2) % #list + 1]

		state.sub = pick
		ix.shader.DrawHolo(state.model, pick)
	end}

scenes[#scenes + 1] = {name = "grade", caption = "L7 grade — bloodwash, then flashback (full-screen)",
	enter = function()
		ix.shader.grade.Push("demo", "bloodwash", nil, {fadeIn = 1, mask = false})
	end,
	think = function(t)
		if (t > 4.5 and !state.sub) then
			state.sub = "flashback"
			ix.shader.grade.Push("demo", "flashback", nil, {fadeIn = 1, mask = false})
		end
	end,
	exit = function()
		ix.shader.grade.Pop("demo")
	end}

scenes[#scenes + 1] = {name = "signal", caption = "L8 signal — a carrier dying and recovering",
	enter = function()
		state.sigOverrides = {quality = 1}
		ix.shader.signal.Push("demo", nil, state.sigOverrides, {fadeIn = 0.3, mask = false})
	end,
	think = function(t)
		state.sigOverrides.quality = 0.55 + 0.45 * math.cos(t * 0.9)
	end,
	exit = function()
		ix.shader.signal.Pop("demo")
	end}

scenes[#scenes + 1] = {name = "panel", caption = "L9 crt + L10 persist — a diegetic terminal (persist -> crt chain)",
	enter = function()
		local pnl = vgui.Create("DPanel")
		pnl:SetSize(440, 300)
		pnl:SetPos(ScrW() * 0.5 - 220, ScrH() * 0.5 - 320)
		pnl.Paint = function(_, w, h)
			surface.SetDrawColor(12, 8, 4, 255)
			surface.DrawRect(0, 0, w, h)

			draw.SimpleText("GRA'TUA RELAY 7", "DermaLarge", 18, 14, Color(255, 200, 120))
			draw.SimpleText("CARRIER LOCKED // 2187.44 MHz", "DermaDefaultBold", 18, 52, Color(230, 170, 90))

			for row = 0, 6 do
				draw.SimpleText(string.format("%02d  TRANSIT  %04d  ACTIVE", row, 1000 + row * 37), "DermaDefault", 18, 84 + row * 18, Color(200, 150, 80))
			end

			local x = 20 + (math.sin(CurTime() * 2.2) * 0.5 + 0.5) * (w - 80)
			surface.SetDrawColor(255, 230, 160, 255)
			surface.DrawRect(x, h - 52, 40, 26)
		end

		ix.shader.Panel(pnl, {{"persist", "phosphor"}, {"crt", "terminal_amber"}})
		state.panel = pnl
	end,
	exit = function()
		if (IsValid(state.panel)) then state.panel:Remove() end
	end}

scenes[#scenes + 1] = {name = "space", caption = "L11 space — starfield · nebula · hyperspace",
	draw = function(t)
		local list = {"starfield", "nebula", "hyperspace"}
		local pick = list[math.floor(t / 3) % #list + 1]
		local ang = EyeAngles()

		state.sub = pick
		ix.shader.DrawSpace(state.base + Vector(0, 0, 70), state.back, 340, pick, {
			offsetX = ang.y * 0.005,
			offsetY = ang.p * 0.005
		})
	end}

scenes[#scenes + 1] = {name = "hexglitch", caption = "L12 hexglitch — the view liquifying: holonet · meltdown · reverie · ash",
	enter = function()
		state.sub = "holonet"
		ix.shader.hexglitch.Push("demo", "holonet", nil, {fadeIn = 0.6, mask = false})
	end,
	think = function(t)
		local list = {"holonet", "meltdown", "reverie", "ash"}
		local pick = list[math.floor(t / 3) % #list + 1]

		if (state.sub != pick) then
			state.sub = pick
			ix.shader.hexglitch.Push("demo", pick, nil, {fadeIn = 0.4, mask = false})
		end
	end,
	exit = function()
		ix.shader.hexglitch.Pop("demo")
	end}

scenes[#scenes + 1] = {name = "lens", caption = "L19 lens — water on the glass: rain · spray · blood",
	think = function(t)
		local list = {"rain", "spray", "blood"}
		local pick = list[math.floor(t / 3) % #list + 1]

		if (state.sub != pick) then
			state.sub = pick
			-- a splash on every change, so the drops arrive rather than appear
			ix.shader.lens.Splash(1, 2.2)
		end

		ix.shader.lens.preset = pick
		ix.shader.lens.amount = 0.75
	end,
	exit = function()
		ix.shader.lens.amount = 0
		ix.shader.lens.splashAt = nil
		ix.shader.lens.preset = nil
	end}

scenes[#scenes + 1] = {name = "scan", caption = "L18 scan — sonar: a ping, and what it brackets (through walls)",
	enter = function()
		ix.shader.scan.preset = "sonar"
		state.nextPing = 0
	end,
	think = function(t)
		if (t >= (state.nextPing or 0)) then
			state.nextPing = t + 3
			ix.shader.scan.Ping(LocalPlayer():EyePos(), 900, 2200, 2.8)
		end

		-- bracket a ring of points around the demo anchor; they light as the
		-- front reaches them and hold through walls
		for k = 0, 5 do
			local a = math.rad(k * 60 + t * 12)
			ix.shader.scan.Mark(state.base + Vector(math.cos(a), math.sin(a), 0) * 140
				+ Vector(0, 0, 20 + 30 * math.sin(t + k)), 1, 26)
		end
	end,
	exit = function()
		ix.shader.scan.ping = nil
		ix.shader.scan.preset = nil
	end}

scenes[#scenes + 1] = {name = "impact", caption = "L17 impact — the damage frame: wedges, then bleeding out",
	enter = function()
		ix.shader.damage.preset = "standard"
		ix.shader.damage.health = 1
		state.nextHit = 0
	end,
	think = function(t)
		if (t >= (state.nextHit or 0)) then
			state.nextHit = t + 1.1
			local ang = Angle(0, math.Rand(0, 360), 0)
			ix.shader.damage.Hit(ang:Forward(), math.Rand(0.5, 1))
			if (math.random() < 0.35) then ix.shader.damage.Flash(0.7) end
		end

		-- second half of the scene: health falls away
		state.sub = (t > 4.5) and "bleeding out" or "wedges"
		ix.shader.damage.health = (t > 4.5) and math.max(0.05, 1 - (t - 4.5) / 4) or 1
	end,
	exit = function()
		ix.shader.damage.hits = {}
		ix.shader.damage.health = 1
		ix.shader.damage.preset = nil
	end}

scenes[#scenes + 1] = {name = "haze", caption = "L16 haze — refraction: three emitters, then a hot room",
	think = function(t)
		-- emitters are registered per frame; the pass picks the strongest 8
		local b = state.base
		local r = state.right

		state.sub = (t % 9 < 5) and "fire emitters" or "hot room"

		if (t % 9 < 5) then
			ix.shader.haze.preset = "fire"
			ix.shader.haze.ambient = 0
			ix.shader.haze.Add(b - r * 60 + Vector(0, 0, 20), 40, 1)
			ix.shader.haze.Add(b + r * 60 + Vector(0, 0, 20), 40, 1)
			ix.shader.haze.Add(b + Vector(0, 0, 70), 55, 0.8)
		else
			ix.shader.haze.preset = "room"
			ix.shader.haze.ambient = 0.85
		end
	end,
	exit = function()
		ix.shader.haze.ambient = 0
		ix.shader.haze.preset = nil
	end}

scenes[#scenes + 1] = {name = "redscape", caption = "L14 redscape — the antiforce trip: antiforce_trip · terminal · dusk",
	enter = function()
		state.sub = "antiforce_trip"
		ix.shader.redscape.Push("demo", "antiforce_trip", nil, {fadeIn = 1.4, mask = false})
	end,
	think = function(t)
		local list = {"antiforce_trip", "terminal", "dusk"}
		local pick = list[math.floor(t / 3) % #list + 1]

		if (state.sub != pick) then
			state.sub = pick
			ix.shader.redscape.Push("demo", pick, nil, {fadeIn = 0.8, mask = false})
		end
	end,
	exit = function()
		ix.shader.redscape.Pop("demo")
	end}

scenes[#scenes + 1] = {name = "hexleak", caption = "L13 hexleak — an entity leaking: leak · phase · shred",
	model = true,
	draw = function(t)
		if (!IsValid(state.model)) then return end

		local list = {"leak", "phase", "shred"}
		local pick = list[math.floor(t / 3) % #list + 1]

		state.sub = pick
		ix.shader.DrawHexLeak(state.model, pick)
	end}

local function StartScene(index)
	local old = scenes[state.scene or 0]
	if (old and old.exit) then old.exit() end
	if (IsValid(state.model)) then state.model:Remove() end

	state.scene = index
	state.sceneStart = CurTime()
	state.sub = nil
	state.lastImpact = nil

	local scene = scenes[index]

	if (scene.model) then
		local mdl = ClientsideModel("models/police.mdl", RENDERGROUP_OPAQUE)
		mdl:SetNoDraw(true)
		mdl:SetPos(state.floor)
		mdl:SetAngles(Angle(0, state.yaw + 180, 0))
		mdl:ResetSequence(mdl:LookupSequence("idle_all") or 0)
		state.model = mdl
	end

	if (scene.enter) then scene.enter() end
end

concommand.Add("ix_shader_demo", function(_, _, args)
	local pick = args[1] and args[1]:lower() or nil

	StopDemo()
	if (pick == "stop") then return end

	if (!ix.shader.IsReady()) then
		chat.AddText(Color(255, 120, 100), "[ix.shader] pack not mounted - demo unavailable")
		return
	end

	local ply = LocalPlayer()
	local eye = ply:EyePos()
	local ang = ply:EyeAngles()
	local fwd = ang:Forward()
	local tr = util.TraceLine({start = eye, endpos = eye + fwd * 320, filter = ply})
	local base = eye + fwd * math.max(140, tr.Fraction * 320 - 80)

	state = {
		base = base,
		floor = util.TraceLine({start = base, endpos = base - Vector(0, 0, 400), filter = ply}).HitPos,
		up = Vector(0, 0, 1),
		right = ang:Right(),
		back = -fwd,
		yaw = ang.y,
		shellPos = base + Vector(0, 0, 55),
		only = nil
	}

	local index = 1

	if (pick) then
		for i, scene in ipairs(scenes) do
			if (scene.name == pick) then
				index = i
				state.only = i
				break
			end
		end
	end

	StartScene(index)

	hook.Add("PostDrawTranslucentRenderables", DEMO_HOOK, function(bDepth, bSky)
		if (bDepth or !state) then return end

		local scene = scenes[state.scene]
		local t = CurTime() - state.sceneStart

		if (IsValid(state.model)) then
			state.model:FrameAdvance(FrameTime())
			state.model:SetupBones()
		end

		if (scene.think) then scene.think(t) end
		if (scene.draw) then scene.draw(t) end
	end)

	hook.Add("HUDPaint", DEMO_HOOK, function()
		if (!state) then return end

		local scene = scenes[state.scene]
		local caption = scene.caption .. (state.sub and ("   [" .. state.sub .. "]") or "")

		draw.SimpleText(caption, "DermaLarge", ScrW() * 0.5, ScrH() - 120, Color(235, 245, 255, 230), TEXT_ALIGN_CENTER)
		draw.SimpleText("ix_shader_demo <name> to hold a scene · ix_shader_demo stop to end", "DermaDefault", ScrW() * 0.5, ScrH() - 86, Color(160, 180, 195, 200), TEXT_ALIGN_CENTER)
	end)

	timer.Create(DEMO_HOOK, 0.25, 0, function()
		if (!state) then timer.Remove(DEMO_HOOK) return end
		if (state.only) then return end

		if (CurTime() - state.sceneStart > SCENE_TIME) then
			StartScene(state.scene % #scenes + 1)
		end
	end)
end)