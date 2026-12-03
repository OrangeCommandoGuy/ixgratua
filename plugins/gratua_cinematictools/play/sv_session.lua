local ix = ix
local math_max = math.max
local ipairs = ipairs
local IsValid = IsValid
local pairs = pairs
local ErrorNoHalt = ErrorNoHalt
local tostring = tostring
local ents_Create = ents.Create
local Vector = Vector
local player_GetAll = player.GetAll
local netstream = netstream
local ParticleEffectAttach = ParticleEffectAttach
local ParticleEffect = ParticleEffect
local CurTime = CurTime
local select = select
local timer_Create = timer.Create
local timer_Remove = timer.Remove
local util_TableToJSON = util.TableToJSON
local hook_Add = hook.Add
local AddOriginToPVS = AddOriginToPVS
local isstring = isstring
local ents_FindByName = ents.FindByName
local timer_Simple = timer.Simple

ix.cinematic = ix.cinematic or {}

ix.cinematic.session = ix.cinematic.session or {}

ix.cinematic.session.active = ix.cinematic.session.active or {}

ix.cinematic.session.ALLOWED_CLASSES = ix.cinematic.classes.ALLOWED

function ix.cinematic.session.IsAllowedClass(class)
	return ix.cinematic.classes.IsAllowed(class)
end

function ix.cinematic.session.Duration(tl)
	return ix.cinematic.timeline.SceneDuration(tl)
end

ix.cinematic.session.MAX_BOUND_COPIES = 24

local function DressAsPlayer(ent, client)
	ent:SetModel(client:GetModel())
	ent:SetSkin(client:GetSkin() or 0)
	for i = 0, (client:GetNumBodyGroups() or 1) - 1 do
		ent:SetBodygroup(i, client:GetBodygroup(i))
	end
	ent:SetMaterial(client:GetMaterial() or "")
	ent:SetColor(client:GetColor())
end

function ix.cinematic.session.Claim(ent, depth)
	if (!IsValid(ent) or (depth or 0) > 4) then return end

	ent.ixCineDriven = true

	for _, child in ipairs(ent:GetChildren() or {}) do
		ix.cinematic.session.Claim(child, (depth or 0) + 1)
	end
end

local function FinishActor(ent)
	ent:SetMoveType(MOVETYPE_NONE)
	ent:SetSolid(SOLID_NONE)

	if (ent.SetPlaybackRate) then
		ent:SetPlaybackRate(1)
	end

	ix.cinematic.session.Claim(ent)
end

local function ViewerObjectIDs(tl)
	local objects, marked, queue = {}, {}, {}

	for _, obj in ipairs(tl.objects or {}) do
		if (obj.kind == "camera") then continue end

		objects[obj.id] = true
		if (obj.bindPlayer or obj.bindOther) then
			marked[obj.id] = true
			queue[#queue + 1] = obj.id
		end
	end

	if (#queue == 0) then return marked end

	local children = {}
	local events = ix.cinematic.event
	for _, clip in ipairs(events.StartedAll(tl, -math.huge, math.huge)) do
		if (clip.action != "char_parent") then continue end

		local p = events.CleanParams(clip.action, clip.params)
		if (p.detach or !objects[p.parent] or !objects[p.target]) then continue end

		local targets = children[p.parent] or {}
		children[p.parent] = targets
		targets[#targets + 1] = p.target
	end

	for _, parent in ipairs(queue) do
		for _, child in ipairs(children[parent] or {}) do
			if (marked[child]) then continue end

			marked[child] = true
			queue[#queue + 1] = child
		end
	end

	return marked
end

function ix.cinematic.session.SpawnObjects(session, casting)
	local tl = session.timeline
	local perViewer = ViewerObjectIDs(tl)
	session.entities = {}
	session.copies = {}
	session.indexFor = {}

	for _, client in ipairs(session.clients) do
		if (IsValid(client)) then
			session.indexFor[client] = {}
		end
	end

	session.casting = casting or ix.cinematic.casting.SheetsFor(session.clients)
	for _, sheet in pairs(session.casting) do
		sheet.taken = 0
	end

	local function Remember(objectID, ent, owner)
		session.entities[objectID] = session.entities[objectID] or ent

		if (owner) then
			session.copies[objectID] = session.copies[objectID] or {}
			session.copies[objectID][owner] = ent

			if (session.indexFor[owner]) then
				session.indexFor[owner][objectID] = ent:EntIndex()
			end

			return
		end

		for _, index in pairs(session.indexFor) do
			index[objectID] = ent:EntIndex()
		end
	end

	for _, obj in ipairs(tl.objects or {}) do
		if (obj.kind == "camera") then continue end

		local class = obj.class or "prop_physics"
		if (!ix.cinematic.session.IsAllowedClass(class)) then
			ErrorNoHalt("[cinematic] scene '"..tostring(tl.uniqueID)..
				"' skipped disallowed class '"..tostring(class).."'\n")
			continue
		end

		local owners = {false}

		if (perViewer[obj.id]) then
			owners = {}

			for _, client in ipairs(session.clients) do
				if (IsValid(client) and #owners < ix.cinematic.session.MAX_BOUND_COPIES) then
					owners[#owners + 1] = client
				end
			end

			if (#owners == 0) then
				owners = {false}
			end
		end

		for _, owner in ipairs(owners) do
			local ent = ents_Create(class)
			if (!IsValid(ent)) then continue end

			local hide, source

			if (IsValid(owner) and obj.bindPlayer) then
				source = owner
				DressAsPlayer(ent, source)
			elseif (IsValid(owner) and obj.bindOther) then
				local donor = ix.cinematic.casting.Draw(session.casting[owner])

				if (IsValid(donor)) then
					source = donor
					DressAsPlayer(ent, source)
					ent.ixCineDonor = donor
				else
					hide = true

					if (obj.model and obj.model != "") then
						ent:SetModel(obj.model)
					end
				end
			elseif (obj.model and obj.model != "") then
				ent:SetModel(obj.model)
			end

			ent:SetPos(Vector())
			ent:Spawn()
			ent:Activate()

			ix.cinematic.runtime.SeedActorAppearance(ent, source)
			ix.cinematic.runtime.ApplyActorVisual(ent, obj, nil, 0)

			FinishActor(ent)

			if (hide) then
				ent:SetNoDraw(true)
			end

			ent.ixCineOwner = IsValid(owner) and owner or nil
			Remember(obj.id, ent, IsValid(owner) and owner or nil)
		end

		if (obj.bindPlayer) then
			for _, client in ipairs(session.clients) do
				ix.cinematic.session.HidePlayer(session, client)
			end
		end
	end

	ix.cinematic.session.ApplyTransmit(session)

	timer_Simple(0, function()
		if (ix.cinematic.session.active[session.uniqueID] == session) then
			ix.cinematic.session.ApplyTransmit(session)
		end
	end)
end

function ix.cinematic.session.ApplyTransmit(session)
	local watching = {}
	for _, client in ipairs(session.clients or {}) do
		if (IsValid(client)) then
			watching[client] = true
		end
	end

	for objectID, byOwner in pairs(session.copies or {}) do
		local primary = session.entities[objectID]

		for owner, ent in pairs(byOwner) do
			if (!IsValid(ent)) then continue end

			for _, client in ipairs(player_GetAll()) do
				local show = (client == owner) or (ent == primary and !watching[client])
				ent:SetPreventTransmit(client, !show)
			end
		end
	end
end

function ix.cinematic.session.EachEntity(session, objectID, fn)
	local copies = session.copies and session.copies[objectID]

	if (copies) then
		for _, ent in pairs(copies) do
			fn(ent)
		end

		return
	end

	local ent = session.entities and session.entities[objectID]
	if (ent) then
		fn(ent)
	end
end

function ix.cinematic.session.HidePlayer(session, client)
	if (!IsValid(client)) then return end

	session.hidden = session.hidden or {}
	if (session.hidden[client]) then return end

	session.hidden[client] = {
		noDraw = client:GetNoDraw(),
		weapon = IsValid(client:GetActiveWeapon()) and client:GetActiveWeapon():GetClass() or nil
	}

	client:SetNoDraw(true)
	client:DrawWorldModel(false)

	if (client.DrawShadow) then
		client:DrawShadow(false)
	end
end

function ix.cinematic.session.RestorePlayers(session)
	for client, state in pairs(session.hidden or {}) do
		if (IsValid(client)) then
			client:SetNoDraw(state.noDraw == true)
			client:DrawWorldModel(true)

			if (client.DrawShadow) then
				client:DrawShadow(true)
			end
		end
	end
	session.hidden = nil
end

function ix.cinematic.session.Despawn(session)
	for _, ent in pairs(session.entities or {}) do
		if (IsValid(ent)) then
			ent:Remove()
		end
	end

	for _, byOwner in pairs(session.copies or {}) do
		for _, ent in pairs(byOwner) do
			if (IsValid(ent)) then
				ent:Remove()
			end
		end
	end

	session.entities, session.copies, session.indexFor = {}, {}, {}
	session.casting = {}
	session.attachments = nil
end

function ix.cinematic.session.AllCrossings(session, fn, prev, t)
	local out = {}

	for _, doc in ipairs(session.docs or {session.timeline}) do
		for _, clip in ipairs(fn(doc, prev, t)) do
			out[#out + 1] = clip
		end
	end

	return out
end

local MAX_TERMINAL_CUES = 16
local TERMINAL_AUDIO_EXTENSIONS = {wav = true, mp3 = true, ogg = true}

local function SnapshotSoundOrigin(ent)
	if (!IsValid(ent)) then return nil end

	local pos = ent:GetPos()
	return Vector(pos.x, pos.y, pos.z)
end

local function QueueTerminalAudio(session, cues, path, params)
	if (#cues >= MAX_TERMINAL_CUES) then return end
	path = path:gsub("^sound/", "")
	local ext = path:lower():match("[^/]+%.(%w+)$")
	if (!ext or !TERMINAL_AUDIO_EXTENSIONS[ext] or path:find("^%p") or path:find("[:%c<>|?*\"]")) then
		return
	end

	local cue = {path = path, volume = params.volume, pitch = params.pitch, level = params.level}
	if (params.spatial) then
		local copies = session.copies and session.copies[params.target]
		if (copies) then
			cue.origins = {}
			for _, client in ipairs(session.clients) do
				cue.origins[client] = SnapshotSoundOrigin(copies[client]) or false
			end
		else
			cue.origin = SnapshotSoundOrigin(session.entities[params.target])
		end
	end

	cues[#cues + 1] = cue
end

local function PlayTerminalAudio(session, cues)
	if (#cues == 0) then return end
	if (!session.terminalAudioID) then
		local id = (ix.cinematic.session.lastTerminalAudioID or 0) + 1
		ix.cinematic.session.lastTerminalAudioID = id
		session.terminalAudioID = id
	end

	local id = session.terminalAudioID
	for _, cue in ipairs(cues) do
		if (cue.origins) then
			for client, pos in pairs(cue.origins) do
				if (!IsValid(client)) then continue end
				netstream.Start(client, "ixCineTerminalAudio", id, cue.path, cue.volume, cue.pitch, cue.level, pos or nil)
			end
		else
			netstream.Start(session.clients, "ixCineTerminalAudio",
				id, cue.path, cue.volume, cue.pitch, cue.level, cue.origin)
		end
	end
end

function ix.cinematic.session.TickAudio(session, t, terminalCues)
	local A = ix.cinematic.audio
	local prev = session.audioT or -0.0001

	for _, clip in ipairs(ix.cinematic.session.AllCrossings(session, A.StartedAll, prev, t)) do
		local path = A.Sanitise(clip.sound)
		if (!path) then continue end

		local p = A.Params(clip)

		if (terminalCues and clip.t == t) then
			QueueTerminalAudio(session, terminalCues, path, p)
			continue
		end

		local ent = p.spatial and session.entities[p.target]

		if (IsValid(ent)) then
			ent:EmitSound(path, p.level, p.pitch, p.volume)
			session.audioSpatial[#session.audioSpatial + 1] = {ent = ent, path = path}
		else
			netstream.Start(session.clients, "ixCineAudioPlay", path, p.volume, p.pitch)
			session.audioFlat[#session.audioFlat + 1] = path
		end
	end

	session.audioT = t
end

function ix.cinematic.session.PlayVoiceLine(session, params)
	if (!session or !session.timeline or !session.audioFlat or !session.clients or #session.clients == 0) then return end

	local line = ix.cinematic.event.CleanParams("audio_subtitled", params)
	if (!line.sound or line.sound == "") then return end

	local caption = {
		scene = session.uniqueID,
		text = line.caption,
		speaker = line.speaker,
		speakerColor = line.speakerColor
	}

	netstream.Start(
		session.clients,
		"ixCineAudioPlay",
		line.sound,
		line.volume,
		ix.cinematic.audio.DEFAULT_PITCH,
		caption
	)

	session.audioFlat[#session.audioFlat + 1] = line.sound
end

function ix.cinematic.session.TickParticles(session, t)
	local P = ix.cinematic.particle
	local prev = session.fxT or -0.0001
	local tl = session.timeline

	for _, clip in ipairs(ix.cinematic.session.AllCrossings(session, P.StartedAll, prev, t)) do
		local name = P.Sanitise(clip.effect)
		if (!name) then continue end

		local p = P.Params(clip)
		local ent = p.target and session.entities[p.target]

		if (IsValid(ent)) then
			local attach = (p.mode == "origin") and PATTACH_ABSORIGIN or PATTACH_ABSORIGIN_FOLLOW
			ParticleEffectAttach(name, attach, ent, 0)
			if (p.loops) then
				session.fxAttached[#session.fxAttached + 1] = ent
			end
		else
			local pos = ix.cinematic.runtime.EvalActor(tl, p.target, t)
			pos = (pos and pos.pos) or (session.ctx.anchor and session.ctx.anchor.origin) or vector_origin
			ParticleEffect(name, pos, angle_zero, nil)
		end
	end

	for _, clip in ipairs(ix.cinematic.session.AllCrossings(session, P.Ended, prev, t)) do
		local p = P.Params(clip)
		local ent = p.target and session.entities[p.target]
		if (IsValid(ent)) then
			ent:StopParticles()
		end
	end

	session.fxT = t
end

ix.cinematic.session.STATE_ACTIONS = {
	char_gesture = true,
	char_sequence = true,
	char_moveto = true,
	char_face = true,
	char_poseparam = true,
	char_setpose = true,
	char_eyelook = true,
	char_flex = true,
	char_bodygroup = true,
	char_skin = true,
	char_scale = true,
	char_color = true,
	char_freeze_pose = true,
	char_remove = true,
	char_parent = true,
	char_input = true
}

function ix.cinematic.session.CopyView(session, owner)
	session.views = session.views or {}

	if (!session.views[owner]) then
		session.views[owner] = setmetatable({
			entities = setmetatable({}, {__index = function(_, id)
				local copies = session.copies and session.copies[id]
				if (copies) then return copies[owner] end

				return session.entities and session.entities[id]
			end})
		}, {__index = session})
	end

	return session.views[owner]
end

local function ClearBoneFollow(ent)
	if (ent:IsEffectActive(EF_FOLLOWBONE)) then
		ent:FollowBone(NULL, 0)
	end
end

local function ResetAttachments(session)
	for ent, parent in pairs(session.attachments or {}) do
		if (!IsValid(ent) or ent:GetParent() != parent) then continue end

		ClearBoneFollow(ent)
		ix.cinematic.DetachEntity(ent)
	end

	session.attachments = nil
end

local function RunSessionAction(session, view, action, params)
	if (action != "char_parent") then
		ix.cinematic.RunAction(action, view, nil, params)
		return
	end

	local ent = view.entities[params.target]
	if (!IsValid(ent)) then return end

	if (params.detach) then
		ClearBoneFollow(ent)
	end

	ix.cinematic.RunAction(action, view, nil, params)
	if (!session.loop) then return end

	if (params.detach) then
		if (session.attachments) then
			session.attachments[ent] = nil
		end

		return
	end

	local parent = view.entities[params.parent]
	if (IsValid(parent) and ent:GetParent() == parent) then
		session.attachments = session.attachments or {}
		session.attachments[ent] = parent
	end
end

function ix.cinematic.session.TickEvents(session, t)
	local E = ix.cinematic.event
	local prev = session.eventT or -0.0001

	for _, clip in ipairs(E.StartedAll(session.timeline, prev, t)) do
		local params = E.CleanParams(clip.action, clip.params)
		local runtime = ix.cinematic.runtime
		if (runtime.IsVisualAction(clip.action)) then
			local object = ix.cinematic.timeline.GetObject(session.timeline, params.target)
			if (object and object.kind != "camera") then continue end

			if (clip.action == "char_scale") then
				params.scale = runtime.ClampActorScale(params.scale)
			end
		end

		local copies = ix.cinematic.session.STATE_ACTIONS[clip.action] and params and params.target
			and session.copies and session.copies[params.target]

		if (session.loop and clip.action == "char_remove" and (copies or session.entities[params.target])) then
			session.castRemoved = true
		end

		if (copies) then
			for owner in pairs(copies) do
				local view = ix.cinematic.session.CopyView(session, owner)
				RunSessionAction(session, view, clip.action, params)
			end
		else
			RunSessionAction(session, session, clip.action, params)
		end
	end

	session.eventT = t
end

function ix.cinematic.session.StopParticles(session)
	for _, ent in ipairs(session.fxAttached or {}) do
		if (IsValid(ent)) then
			ent:StopParticles()
		end
	end
	session.fxAttached = {}
end

function ix.cinematic.session.StopAudio(session)
	for _, entry in ipairs(session.audioSpatial or {}) do
		if (IsValid(entry.ent)) then
			entry.ent:StopSound(entry.path)
		end
	end

	if (#(session.audioFlat or {}) > 0) then
		netstream.Start(session.clients, "ixCineAudioStop", session.audioFlat, session.uniqueID)
	end

	session.audioSpatial, session.audioFlat = {}, {}
end

ix.cinematic.session.SEQUENCE_DRIFT = 0.35
local HELD_CYCLE_EPSILON = 1 / 65536

function ix.cinematic.session.SyncSequences(session, t, wrapped)
	local tl = session.timeline
	local runtime = ix.cinematic.runtime
	local restart = wrapped or (session.sequenceT and t < session.sequenceT)
	session.sequenceT = t

	for _, obj in ipairs(tl.objects or {}) do
		if (obj.kind == "camera") then continue end

		ix.cinematic.session.EachEntity(session, obj.id, function(ent)
			if (!IsValid(ent) or !ent.GetSequence or !ent.ResetSequence) then return end
			if (ent.moveGoal) then
				ent.ixCineSequenceSource = nil
				return
			end

			local source, index, cycle, speed, duration, loops, authored = runtime.SampleActorSequence(tl, obj, t, ent)
			local current = ent:GetSequence()
			local old = ent.ixCineSequenceSource
			if (!index and !old) then return end

			if (obj.kind != "actor" and !authored and !duration and (!old or old == source)) then
				if (current != index and index) then
					ent:ResetSequence(index)
					ent:SetPlaybackRate(1)
				end
				ent.ixCineSequenceSource = source
				return
			end

			index = index or 0
			local reset = restart or old != source or current != index
			ent.ixCineSequenceSource = source
			if (current != index) then
				ent:ResetSequence(index)
			end

			if (ent:GetPlaybackRate() != speed) then
				ent:SetPlaybackRate(speed)
			end

			local drift = math.abs(ent:GetCycle() - cycle)
			if (loops) then
				drift = math.min(drift, 1 - drift)
			end

			if (reset or (speed == 0 and drift > HELD_CYCLE_EPSILON)
				or (authored and duration and drift * duration > ix.cinematic.session.SEQUENCE_DRIFT)) then
				ent:SetCycle(cycle)
			end
		end)
	end
end

local function SendStart(session)
	local tl = session.timeline
	local subs = {}

	for i = 2, #session.docs do
		subs[#subs + 1] = session.docs[i]
	end

	local json = ix.cinematic.timeline.ToJSON(tl)
	local subsJSON = (#subs > 0) and util_TableToJSON(subs) or nil

	for _, client in ipairs(session.clients) do
		if (!IsValid(client)) then continue end

		netstream.Start(client, "ixCineSceneStart", {
			json = json,
			subs = subsJSON,
			index = session.indexFor[client] or {},
			duration = session.duration,
			loop = session.loop,
			anchor = session.ctx.anchor,
			bars = tl.bars == true,
			start = session.startTime
		})
	end
end

local function RebuildCast(session)
	local casting = session.casting

	ix.cinematic.session.Despawn(session)
	ix.cinematic.session.SpawnObjects(session, casting)
	session.castRemoved = nil
	session.viewState = nil
	SendStart(session)
end

function ix.cinematic.session.Tick(session)
	local tl = session.timeline
	local elapsed = math_max(0, CurTime() - session.startTime)
	local t = elapsed
	local wrapped = false

	if (session.loop) then
		local loopPass = math.floor(elapsed / session.duration)
		t = math_max(0, elapsed - loopPass * session.duration)
		wrapped = loopPass > (session.loopPass or 0)
		session.loopPass = loopPass
	end

	if (wrapped or t >= session.duration) then
		local terminalCues = {}
		ix.cinematic.session.TickAudio(session, session.duration, terminalCues)
		ix.cinematic.session.TickEvents(session, session.duration)
		if (ix.cinematic.session.active[session.uniqueID] != session) then return end

		if (session.loop) then
			ix.cinematic.session.StopAudio(session)
			ix.cinematic.session.StopParticles(session)

			session.audioT, session.fxT, session.eventT = -0.0001, -0.0001, -0.0001

			if (session.castRemoved) then
				RebuildCast(session)
			else
				ResetAttachments(session)
			end
		else
			ix.cinematic.session.Stop(session.uniqueID, true)
		end

		PlayTerminalAudio(session, terminalCues)
		if (!session.loop) then return end
	end

	ix.cinematic.session.TickAudio(session, t)
	ix.cinematic.session.TickParticles(session, t)
	ix.cinematic.session.TickEvents(session, t)

	if ((session.nextTransmit or 0) <= CurTime()) then
		session.nextTransmit = CurTime() + 1
		ix.cinematic.session.ApplyTransmit(session)

		for id in pairs(session.entities or {}) do
			ix.cinematic.session.EachEntity(session, id, ix.cinematic.session.Claim)
		end
	end

	ix.cinematic.session.SyncSequences(session, t, wrapped)

	local runtime = ix.cinematic.runtime
	local states = runtime.EvalAllActors(tl, t, session.ctx)
	local visualEvents = runtime.ActorVisualEvents(tl, t)
	for _, obj in ipairs(tl.objects or {}) do
		if (obj.kind == "camera") then continue end

		ix.cinematic.session.EachEntity(session, obj.id, function(ent)
			runtime.ApplyActorVisual(ent, obj, visualEvents[obj.id], t)
			runtime.ApplyActor(ent, states[obj.id])
		end)
	end

	session.viewPos = select(1, ix.cinematic.runtime.EvalView(tl, t, session.ctx, session.viewState))
end

function ix.cinematic.session.Start(tl, clients, options)
	if (!tl or !tl.uniqueID) then return nil, "no timeline" end
	options = options or {}

	ix.cinematic.session.Stop(tl.uniqueID)

	local session = {
		uniqueID = tl.uniqueID,
		timeline = tl,
		duration = ix.cinematic.session.Duration(tl),
		startTime = CurTime(),
		loop = options.loop == true,
		clients = {},
		audioT = -0.0001,
		audioSpatial = {},
		audioFlat = {},
		fxT = -0.0001,
		fxAttached = {},
		eventT = -0.0001,
		docs = {tl},
		ctx = {anchor = options.anchor, ObjectTransform = options.ObjectTransform}
	}

	if (session.duration <= 0) then return nil, "zero duration" end

	session.ctx.RootBone = function(objectID)
		local ent = session.entities and session.entities[objectID]
		if (!IsValid(ent)) then return nil end
		if (ent.ixCineRootBone != nil) then return ent.ixCineRootBone or nil end

		local count = ent:GetBoneCount() or 0
		if (count <= 0) then return nil end

		for i = 0, count - 1 do
			local parent = ent:GetBoneParent(i)
			if (!parent or parent < 0) then
				ent.ixCineRootBone = ent:GetBoneName(i)
				return ent.ixCineRootBone
			end
		end

		ent.ixCineRootBone = false
		return nil
	end

	local docs, problems = ix.cinematic.subscene.Flatten(tl, function(id)
		return ix.cinematic.store and ix.cinematic.store.Get(id) or nil
	end)
	session.docs = docs

	for _, problem in ipairs(problems) do
		ErrorNoHalt("[cinematic] "..tl.uniqueID..": "..
			ix.cinematic.subscene.Describe(problem).."\n")
	end

	for _, client in ipairs(clients or player_GetAll()) do
		if (IsValid(client)) then
			session.clients[#session.clients + 1] = client
		end
	end

	ix.cinematic.session.SpawnObjects(session)
	ix.cinematic.session.active[tl.uniqueID] = session

	timer_Create("ixCineScene_"..tl.uniqueID, 0, 0, function()
		local live = ix.cinematic.session.active[tl.uniqueID]
		if (!live) then
			timer_Remove("ixCineScene_"..tl.uniqueID)

			return
		end
		ix.cinematic.session.Tick(live)
	end)

	SendStart(session)

	return session
end

hook_Add("SetupPlayerVisibility", "ixCineScenePVS", function(client)
	for _, session in pairs(ix.cinematic.session.active) do
		local watching = false
		for _, viewer in ipairs(session.clients or {}) do
			if (viewer == client) then
				watching = true

				break
			end
		end

		if (!watching) then continue end

		if (session.viewPos) then
			AddOriginToPVS(session.viewPos)
		end

		for _, ent in pairs(session.entities or {}) do
			if (IsValid(ent)) then
				AddOriginToPVS(ent:GetPos())
			end
		end

		for _, byOwner in pairs(session.copies or {}) do
			for _, ent in pairs(byOwner) do
				if (IsValid(ent)) then
					AddOriginToPVS(ent:GetPos())
				end
			end
		end
	end
end)

function ix.cinematic.session.Stop(uniqueID, naturalEnd)
	local session = ix.cinematic.session.active[uniqueID]
	if (!session) then return false end

	timer_Remove("ixCineScene_"..uniqueID)

	ix.cinematic.session.StopAudio(session)
	ix.cinematic.session.StopParticles(session)
	ix.cinematic.session.Despawn(session)
	ix.cinematic.session.RestorePlayers(session)
	ix.cinematic.session.active[uniqueID] = nil

	netstream.Start(session.clients, "ixCineSceneStop", uniqueID, !naturalEnd and session.terminalAudioID or nil)
	return true
end

function ix.cinematic.session.StopAll()
	for id in pairs(ix.cinematic.session.active) do
		ix.cinematic.session.Stop(id)
	end
end

netstream.Hook("ixCinePlayTest", function(client, json)
	if (!ix.cinematic.CanManage or !ix.cinematic.CanManage(client)) then return end
	if (!isstring(json) or #json > 2 * 1024 * 1024) then return end

	local tl = ix.cinematic.timeline.FromJSON(json)
	if (!tl) then return end

	local result = ix.cinematic.timeline.Validate(tl)
	if (!result.ok) then
		client:ChatPrint(L("cineError", client, result.errors[1] or L("cineInvalidTimeline", client)))
		return
	end

	local session, err = ix.cinematic.session.Start(tl, {client}, {
		anchor = ix.cinematic.runtime.NewAnchor(client:GetPos(), client:EyeAngles()),
		ObjectTransform = function(name)
			local ent = ents_FindByName(name)[1]
			if (IsValid(ent)) then return ent:GetPos(), ent:GetAngles() end
		end
	})

	if (!session) then
		client:ChatPrint(L("cinePlayTestRefused", client, tostring(err)))
	end
end)

netstream.Hook("ixCineSceneStopTest", function(client, uniqueID)
	if (!ix.cinematic.CanManage or !ix.cinematic.CanManage(client)) then return end

	if (!ix.cinematic.session.Stop(uniqueID)) then
		netstream.Start(client, "ixCineSceneStop", uniqueID)
	end
end)

hook_Add("ShutDown", "ixCineCleanup", function() ix.cinematic.session.StopAll() end)

hook_Add("PlayerSpawn", "ixCineUnhide", function(client)
	for _, session in pairs(ix.cinematic.session.active or {}) do
		if (session.hidden and session.hidden[client]) then
			session.hidden[client] = nil
		end
	end

	if (IsValid(client)) then
		client:DrawWorldModel(true)

		if (client.DrawShadow) then
			client:DrawShadow(true)
		end
	end
end)

hook_Add("PlayerInitialSpawn", "ixCineSceneTransmit", function(client)
	timer_Simple(0, function()
		if (!IsValid(client)) then return end

		for _, session in pairs(ix.cinematic.session.active) do
			ix.cinematic.session.ApplyTransmit(session)
		end
	end)
end)

hook_Add("PlayerSpawn", "ixCineSceneTransmit", function(client)
	timer_Simple(0, function()
		if (!IsValid(client)) then return end

		for _, session in pairs(ix.cinematic.session.active) do
			ix.cinematic.session.ApplyTransmit(session)
		end
	end)
end)

hook_Add("PlayerDisconnected", "ixCineUnhide", function(client)
	for _, session in pairs(ix.cinematic.session.active or {}) do
		if (session.hidden) then
			session.hidden[client] = nil
		end
	end
end)
