if (!ix.event or !ix.event.nodeTypes) then return end

local function Target(node)
	return tostring(node.target or ""), ix.actor.SanitiseScope(node.scope)
end

if (ix.event.nodeTypes.actorState) then
	ix.event.nodeTypes.actorState.Run = function(event, node, vars)
		local target, scope = Target(node)

		ix.actor.Dispatch(target, scope, node.state or "on")
	end
end

if (ix.event.nodeTypes.actorKill) then
	ix.event.nodeTypes.actorKill.Run = function(event, node, vars)
		local target, scope = Target(node)

		ix.actor.KillTargets(target, scope)
	end
end

if (ix.event.nodeTypes.actorSpeak) then
	ix.event.nodeTypes.actorSpeak.Run = function(event, node, vars)
		local target, scope = Target(node)
		local line = tonumber(node.line) or 0

		ix.actor.SpeakTargets(target, scope, line > 0 and line or nil)
	end
end

if (ix.event.nodeTypes.actorAnim) then
	ix.event.nodeTypes.actorAnim.Run = function(event, node, vars)
		local target, scope = Target(node)

		ix.actor.PlaySequenceTargets(target, scope, node.sequence, node.gesture == true, node.speed)
	end
end

if (ix.event.nodeTypes.actorDialogue) then
	ix.event.nodeTypes.actorDialogue.Run = function(event, node, vars)
		local target, scope = Target(node)

		ix.actor.BindDialogue(target, scope, node.dialogue)
	end
end

if (!ix.event.entityKinds or !ix.event.entityKinds.actor) then return end

ix.event.entityKinds.actor.Spawn = function(def)
	local params = def.params or {}

	local entity = ix.actor.Spawn(ix.event.DefPos(def), ix.event.DefAng(def), {
		preset = params.preset,
		name = params.name,
		label = params.label,
		health = tonumber(params.health),
		mortal = params.mortal == true,
		dialogueID = params.dialogue,
		useMode = (isstring(params.dialogue) and params.dialogue != "") and "dialogue" or nil
	}, true)

	if (!IsValid(entity)) then return end

	local scale = tonumber(def.scale)

	if (scale and scale != 1) then
		entity:SetModelScale(scale)
	end

	return entity
end
