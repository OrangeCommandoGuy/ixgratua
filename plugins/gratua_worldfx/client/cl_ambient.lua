ix.ambient = ix.ambient or {}
ix.ambient.states = ix.ambient.states or {}
ix.ambient.pending = ix.ambient.pending or {}

local math = math
local pairs = pairs
local istable = istable
local IsValid = IsValid
local Entity = Entity
local EyePos = EyePos
local CurTime = CurTime
local FrameTime = FrameTime

local TRACE_RATE = 0.2
local DEFAULT_FADE = 0.75

local traceData = {mask = MASK_OPAQUE}

local function Occluded(pos, client)
	traceData.start = EyePos()
	traceData.endpos = pos
	traceData.filter = client

	local trace = util.TraceLine(traceData)
	if (!trace) then return false end

	return trace.Hit and trace.Fraction < 0.99
end

local function Destroy(index)
	local state = ix.ambient.states[index]
	if (!state) then return end

	if (state.kind == "particle") then
		ix.ambient.particle.Stop(state)
	else
		ix.ambient.soundscape.Stop(state)
	end

	ix.ambient.states[index] = nil
end

local function MatchesEmitter(entity, kind, mountID)
	if (!ix.ambient.IsEmitter(entity, true)) then return false end

	local class = kind == "particle" and ix.ambient.PARTICLE_CLASS or ix.ambient.SOUND_CLASS
	local currentMount = entity.GetAmbientMountID and entity:GetAmbientMountID() or 0

	return entity:GetClass() == class and currentMount == (mountID or 0)
end

function ix.ambient.Receive(index, kind, cfg, bActive, mountID)
	if (!istable(cfg)) then return end

	local entity = Entity(index)

	if (!MatchesEmitter(entity, kind, mountID)) then
		ix.ambient.pending[index] = {
			kind = kind,
			cfg = cfg,
			active = bActive,
			mountID = mountID
		}

		return
	end

	local previous = ix.ambient.states[index]
	ix.ambient.pending[index] = nil

	if (previous) then
		if (mountID and previous.mountID == mountID and previous.entity == entity) then return end
		Destroy(index)
	end

	ix.ambient.states[index] = {
		entity = entity,
		kind = kind,
		mountID = mountID,
		cfg = setmetatable(cfg, ix.meta.ambient),
		pos = entity:GetPos(),
		active = bActive == true,
		gain = 0,
		presence = 0,
		occlusion = 1,
		nextTrace = 0,
		fade = DEFAULT_FADE,
		beds = {},
		bedFade = {},
		cursor = {},
		nextResume = {},
		bedPendingAt = {},
		scatterNext = {}
	}
end

function ix.ambient.GetState(name)
	for _, state in pairs(ix.ambient.states) do
		if (!state.mountID and state.cfg and state.cfg.name == name) then return state end
	end

	return nil
end

netstream.Hook("ixAmbientSync", function(index, kind, cfg, bActive, mountID)
	ix.ambient.Receive(index, kind, cfg, bActive, mountID)
end)

netstream.Hook("ixAmbientFade", function(index, fade)
	local state = ix.ambient.states[index]

	if (state) then
		state.fade = math.Clamp(tonumber(fade) or 0, 0, ix.ambient.MAX_FADE)
	end
end)

netstream.Hook("ixAmbientRemove", function(index, mountID)
	local state, pending = ix.ambient.states[index], ix.ambient.pending[index]
	if (state and state.mountID == mountID) then
		Destroy(index)
	end

	if (pending and pending.mountID == mountID) then
		ix.ambient.pending[index] = nil
	end
end)

local function EditorPanel()
	if (!vgui.GetControlTable("ixAmbientEditor")) then
		ErrorNoHalt("[ambient] the editor panel is not registered on this client; "..
			"reconnect or changelevel so its files are sent\n")

		return nil
	end

	if (IsValid(ix.ambient.editor)) then
		ix.ambient.editor:Remove()
	end

	ix.ambient.editor = vgui.Create("ixAmbientEditor")

	return ix.ambient.editor
end

netstream.Hook("ixAmbientEditOpen", function(index, payload)
	local panel = EditorPanel()

	if (IsValid(panel)) then
		panel:SetPayload(index, payload)
	end
end)

netstream.Hook("ixAmbientPresets", function(presets)
	if (!IsValid(ix.ambient.editor)) then return end

	ix.ambient.editor.presets = presets or {}
	ix.ambient.editor:Rebuild()
end)

local function ResolvePending()
	for index, entry in pairs(ix.ambient.pending) do
		if (MatchesEmitter(Entity(index), entry.kind, entry.mountID)) then
			ix.ambient.Receive(index, entry.kind, entry.cfg, entry.active, entry.mountID)
		end
	end
end

local function TickSound(state, client, delta)
	local cfg = state.cfg
	local dist = cfg:EffectiveDistance(EyePos(), state.pos)
	local distanceGain = cfg:DistanceGain(dist)
	local now = CurTime()

	if (now >= state.nextTrace) then
		state.nextTrace = now + TRACE_RATE
		state.occluded = cfg:IsOccludable() and Occluded(state.pos, client) or false
	end

	local occlusionTarget = state.occluded and cfg:OcclusionFactor() or 1

	state.occlusion = ix.ambient.Approach(state.occlusion, occlusionTarget, cfg:OcclusionSmooth(), delta)

	local bAudible = state.active and distanceGain > 0
	local base = cfg.volume * state.occlusion

	if (!cfg:IsSpatial() or cfg:HasRegion()) then
		base = base * distanceGain
	end

	local target = bAudible and base or 0

	state.gain = ix.ambient.Approach(state.gain, target, state.fade, delta)
	state.presence = ix.ambient.Approach(state.presence or 0,
		bAudible and cfg.volume * state.occlusion * distanceGain or 0, state.fade, delta)

	if (bAudible and !state.alive) then
		ix.ambient.soundscape.Start(state)
	elseif (!bAudible and state.alive and state.gain <= ix.ambient.MIN_GAIN) then
		ix.ambient.soundscape.Stop(state)
	end

	ix.ambient.soundscape.Tick(state)
end

local duckEntries = {}

function ix.ambient.PushDuck(entries)
	if (!ix.music or !istable(ix.music.streams)) then return end

	local merged = ix.ambient.MergeDucks(entries)

	for id, stream in pairs(ix.music.streams) do
		if (isfunction(stream.SetDuck)) then
			stream:SetDuck(ix.ambient.DUCK_KEY, ix.ambient.DuckFor(merged, id))
		end
	end
end

local function TickParticle(state)
	local cfg = state.cfg
	local dist = EyePos():Distance(state.pos)
	local bVisible = state.active and dist <= cfg.maxDistance
	local system = ix.ambient.particle.Live(state)

	if (bVisible and !system) then
		ix.ambient.particle.Start(state)
	elseif (!bVisible and system) then
		ix.ambient.particle.Stop(state)
	end

	if (state.moved) then
		state.moved = false

		if (!state.mountID and ix.ambient.particle.Live(state)) then
			ix.ambient.particle.Restart(state)
		end
	end

	ix.ambient.particle.Tick(state)
end

hook.Add("Think", "ixAmbientDrive", function()
	local client = LocalPlayer()
	if (!IsValid(client)) then return end

	ResolvePending()

	local delta = FrameTime()
	local duckCount = 0

	for index, state in pairs(ix.ambient.states) do
		local entity = state.entity

		if (!IsValid(entity)) then
			if (state.mountID and !ix.ambient.pending[index]) then
				ix.ambient.pending[index] = {
					kind = state.kind,
					cfg = state.cfg,
					active = state.active,
					mountID = state.mountID
				}
			end

			Destroy(index)
			continue
		end

		state.active = entity:GetActive()

		local pos = entity:GetPos()

		if (pos != state.pos) then
			state.pos = pos
			state.moved = true
		end

		if (state.kind == "particle") then
			TickParticle(state)
		else
			TickSound(state, client, delta)

			local amount = state.cfg:DuckAmount(state.presence)

			if (amount > 0) then
				duckCount = duckCount + 1
				duckEntries[duckCount] = {stream = state.cfg:DuckStream(), amount = amount}
			end
		end
	end

	for i = duckCount + 1, #duckEntries do duckEntries[i] = nil end

	ix.ambient.PushDuck(duckEntries)
end)

timer.Create("ixAmbientRepair", ix.ambient.REPAIR_INTERVAL, 0, function()
	local bOk, err = pcall(function()
		for _, state in pairs(ix.ambient.states) do
			if (state.kind != "particle") then
				ix.ambient.soundscape.Repair(state)
			end
		end
	end)

	if (!bOk) then
		ErrorNoHalt("[ambient repair] "..tostring(err).."\n")
	end
end)

hook.Add("ShutDown", "ixAmbientShutdown", function()
	for index in pairs(ix.ambient.states) do
		Destroy(index)
	end
end)

ix.ambient.LOOK_KEY = KEY_LALT

function ix.ambient.BindLookToggle(panel)
	panel.ixLooking = false

	function panel:SetLooking(bState)
		if (bState == self.ixLooking or !IsValid(self)) then return end

		self.ixLooking = bState

		if (bState) then
			self:SetMouseInputEnabled(false)
			self:SetKeyboardInputEnabled(false)
			gui.EnableScreenClicker(false)
		else
			self:MakePopup()
		end
	end

	function panel:ThinkLook()
		local focus = vgui.GetKeyboardFocus()

		if (IsValid(focus) and focus != self and isfunction(focus.SetCaretPos)) then
			self:SetLooking(false)

			return
		end

		self:SetLooking(input.IsKeyDown(ix.ambient.LOOK_KEY))
	end

	function panel:OnRemoveLook()
		ix.ambient.CancelPick()

		gui.EnableScreenClicker(false)
	end
end

ix.ambient.picking = ix.ambient.picking or nil

function ix.ambient.CancelPick()
	local pick = ix.ambient.picking
	if (!pick) then return end

	ix.ambient.picking = nil

	hook.Remove("CreateMove", "ixAmbientPick")
	hook.Remove("HUDPaint", "ixAmbientPickHUD")

	if (IsValid(pick.panel)) then
		pick.panel:SetLooking(false)
	end
end

function ix.ambient.BeginPick(panel, prompt, onPick)
	ix.ambient.CancelPick()

	local pick = {panel = panel, prompt = prompt, onPick = onPick, armed = false}
	ix.ambient.picking = pick

	if (IsValid(panel)) then
		panel:SetLooking(true)
	end

	hook.Add("CreateMove", "ixAmbientPick", function(cmd)
		if (ix.ambient.picking != pick) then return end

		local bDown = cmd:KeyDown(IN_ATTACK)

		cmd:RemoveKey(IN_ATTACK)
		cmd:RemoveKey(IN_ATTACK2)

		if (!bDown) then
			pick.armed = true

			return
		end

		if (input.IsKeyDown(KEY_ESCAPE)) then
			ix.ambient.CancelPick()

			return
		end

		if (!pick.armed) then return end

		local client = LocalPlayer()
		if (!IsValid(client)) then return end

		local trace = client:GetEyeTrace()

		ix.ambient.CancelPick()

		if (isfunction(onPick)) then
			onPick(trace.HitPos, trace)
		end
	end)

	hook.Add("HUDPaint", "ixAmbientPickHUD", function()
		if (ix.ambient.picking != pick) then return end

		local GC = ix.gratua
		if (!GC) then return end

		local cx, cy = ScrW() * 0.5, ScrH() * 0.5
		local tone = (IsValid(panel) and panel.tone and panel.tone.main) or GC.colors.cyan
		local r = GC.Scale(14)

		surface.SetDrawColor(tone.r, tone.g, tone.b, 235)
		surface.DrawRect(cx - r, cy - 1, r * 0.6, 2)
		surface.DrawRect(cx + r * 0.4, cy - 1, r * 0.6, 2)
		surface.DrawRect(cx - 1, cy - r, 2, r * 0.6)
		surface.DrawRect(cx - 1, cy + r * 0.4, 2, r * 0.6)

		GC.DrawText(prompt, GC.GetFont("disp", 18), cx, cy + GC.Scale(34), tone,
			TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		GC.DrawText(L("ambientPickHint"), GC.GetFont("sub", 12), cx, cy + GC.Scale(56),
			GC.colors.txDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end)
end

function ix.ambient.PickByAim(maxDist, maxRadius)
	local client = LocalPlayer()
	if (!IsValid(client)) then return nil end

	maxDist = maxDist or 2048
	maxRadius = maxRadius or 48

	local eye = client:EyePos()
	local dir = client:GetAimVector()
	local best, bestAlong

	for _, state in pairs(ix.ambient.states) do
		local entity = state.entity
		if (!ix.ambient.IsEmitter(entity)) then continue end

		local delta = entity:WorldSpaceCenter() - eye
		local along = delta:Dot(dir)

		if (along < 0 or along > maxDist) then continue end
		if ((delta - dir * along):Length() > maxRadius) then continue end

		if (!best or along < bestAlong) then
			best, bestAlong = entity, along
		end
	end

	return best
end

local function EmitterHighlight(entity)
	local editor = ix.ambient.editor

	if (IsValid(editor) and editor.index == entity:EntIndex()) then return true end

	return ix.ambient.PickByAim() == entity
end

local function EmitterLabel(entity)
	local state = ix.ambient.states[entity:EntIndex()]

	if (state and state.cfg and state.cfg.name != "") then return state.cfg.name end

	return "—"
end

local function EmitterSub(entity)
	local state = ix.ambient.states[entity:EntIndex()]
	if (!state or !state.cfg) then return nil end

	local cfg = state.cfg

	if (state.kind == "particle") then
		return cfg.effect != "" and cfg.effect or "no effect"
	end

	if (cfg:IsMusic()) then return "music ×"..#(cfg.playlist or {}) end

	local beds, queue = #(cfg.beds or {}), #(cfg.queue or {})

	if (queue == 0) then return "beds ×"..beds end
	if (beds == 0) then return "queue ×"..queue end

	return "beds ×"..beds.." + queue ×"..queue
end

local function EmitterActive(entity)
	return entity:GetActive()
end

local function EmitterUse(entity)
	netstream.Start("ixAmbientEditRequest", entity:EntIndex())
end

ix.esp.Register(ix.ambient.SOUND_CLASS, {
	accent = "cyan",
	offset = Vector(0, 0, 22),
	range = 6144,
	Eligible = ix.ambient.IsEmitter,
	label = EmitterLabel,
	sub = EmitterSub,
	Active = EmitterActive,
	Highlight = EmitterHighlight,
	OnUse = EmitterUse
})

ix.esp.Register(ix.ambient.PARTICLE_CLASS, {
	accent = "violet",
	offset = Vector(0, 0, 22),
	range = 6144,
	Eligible = ix.ambient.IsEmitter,
	label = EmitterLabel,
	sub = EmitterSub,
	Active = EmitterActive,
	Highlight = EmitterHighlight,
	OnUse = EmitterUse
})
