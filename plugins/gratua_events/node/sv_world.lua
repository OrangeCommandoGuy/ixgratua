local function NodeSelection(node)
	local sel = node.selection
	if (sel == nil or sel == "") then return node.refs end
	return sel
end

ix.event.nodeTypes.spawnEntities.Run = function(event, node, vars)
	ix.event.SpawnSelection(event, NodeSelection(node))
end

ix.event.nodeTypes.despawn.Run = function(event, node, vars)
	ix.event.DespawnSelection(event, NodeSelection(node))
end

ix.event.nodeTypes.wave.Run = function(event, node, vars)
	local sel = NodeSelection(node)
	ix.event.SpawnSelection(event, sel)

	local waves = math.max(0, math.floor(tonumber(node.waves) or 3))
	local delay = math.max(1, tonumber(node.delay) or 20)
	if (waves == 1) then return end

	event._waveN = (event._waveN or 0) + 1
	local tid = "ixEventWave:"..event.id..":"..event._waveN
	event.waitTimers[#event.waitTimers + 1] = tid

	timer.Create(tid, delay, waves == 0 and 0 or (waves - 1), function()
		if (event.active) then
			ix.event.SpawnSelection(event, sel)
		end
	end)
end

local function FireMapIO(target, input, param, delay)
	for _, ent in ipairs(ix.event.FindTargets(target)) do
		if (IsValid(ent) and ent.Fire) then
			ent:Fire(input, param, delay)
		end
	end
end

ix.event.nodeTypes.mapIO.Run = function(event, node, _, escort)
	local target = node.targetName
	if (!target or target == "") then return end

	local input, param = node.input or "Trigger", node.param or ""
	local delay = math.max(0, tonumber(node.delay) or 0)
	if (escort and delay > 0) then
		event:QueueEscortMapIO(escort, delay, function()
			FireMapIO(target, input, param, 0)
		end)
		return
	end

	FireMapIO(target, input, param, delay)
end

ix.event.nodeTypes.doorControl.Run = function(event, node)
	ix.meta.event.ControlDoor(event, node.targetName or "", node.action)
end

ix.event.nodeTypes.kickPlayers.Run = function(event)
	ix.event.KickArea(event)
end

ix.event.nodeTypes.fireHook.Run = function(event, node, vars)
	if (node.hook and node.hook != "") then
		hook.Run(node.hook, event, node.value)
	end
end

ix.event.nodeTypes.toggleEvent.Run = function(event, node)
	local mode = node.mode

	if (mode == nil or mode == "toggle") then
		event:ControlEvent(node.targetEvent)
	elseif (mode == "on" or mode == "off") then
		event:ControlEvent(node.targetEvent, mode == "on")
	end
end

ix.event.nodeTypes.music.Run = function(event, node, vars)
	local stream = ix.music and ix.music.Soundstream
	if (!stream) then return end

	local fade = tonumber(node.fade) or 2
	if (!node.track or node.track == "") then
		ix.event.StopMusic(event, fade)
		return
	end

	stream:Play(node.track, {fadeIn = fade})

	event._musicOwner = true
	event._musicFade = fade
	event._musicTrack = node.track
end

function ix.event.StopMusic(event, fade)
	return ix.meta.event.StopMusic(event, fade)
end

function ix.event.SuspendMusic(event)
	return ix.meta.event.SuspendMusic(event)
end

function ix.event.RestoreMusic(event)
	return ix.meta.event.RestoreMusic(event)
end

function ix.event.EmitterPos(event, node)
	return ix.meta.event.EmitterPos(event, node)
end

function ix.event.EmitParticle(event, node)
	return ix.meta.event.EmitParticle(event, node)
end

function ix.event.RestoreParticles(event)
	return ix.meta.event.RestoreParticles(event)
end

function ix.event.PlayNodeSound(event, node)
	return ix.meta.event.PlayNodeSound(event, node)
end

ix.event.nodeTypes.particle.Run = function(event, node, vars)
	ix.event.EmitParticle(event, node)
end

ix.event.nodeTypes.sound.Run = function(event, node, vars)
	ix.event.PlayNodeSound(event, node)
end
