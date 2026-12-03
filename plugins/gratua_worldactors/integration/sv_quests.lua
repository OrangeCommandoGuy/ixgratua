if (!istable(ix.quest) or !istable(ix.quest.actions)) then return end

ix.quest.actions.actorGroup = {
	name = "actorActorsToggleGroup",
	arguments = {
		{key = "target", type = "string", name = "actorTarget"},
		{
			key = "scope",
			type = "enum",
			name = "actorScope",
			default = "prefix",
			options = {"prefix", "name", "tag"}
		},
		{
			key = "state",
			type = "enum",
			name = "actorState",
			default = "on",
			options = {"on", "off", "kill", "revive"}
		}
	},
	Apply = function(_, action, _, _)
		local target = isstring(action.target) and action.target or ""
		if (target == "") then return end

		local scope = ix.actor.SanitiseScope(action.scope)
		local state = isstring(action.state) and action.state or "on"

		if (state == "kill") then
			ix.actor.KillTargets(target, scope)
		elseif (state == "revive") then
			for _, entity in ipairs(ix.actor.Targets(target, scope)) do
				ix.actor.Revive(entity)
				ix.actor.SetEntityActive(entity, true)
			end
		else
			ix.actor.Dispatch(target, scope, state == "off" and "off" or "on")
		end
	end
}

ix.quest.actions.actorSpeak = {
	name = "actorActorsLine",
	arguments = {
		{key = "target", type = "string", name = "actorTarget"},
		{
			key = "scope",
			type = "enum",
			name = "actorScope",
			default = "prefix",
			options = {"prefix", "name", "tag"}
		},
		{key = "line", type = "number", name = "actorLine", default = 0}
	},
	Apply = function(_, action, _, _)
		local target = isstring(action.target) and action.target or ""
		if (target == "") then return end

		local line = math.floor(tonumber(action.line) or 0)

		ix.actor.SpeakTargets(target, ix.actor.SanitiseScope(action.scope),
			line > 0 and line or nil)
	end
}
