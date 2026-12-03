ix.quest = ix.quest or {}
ix.quest.objectives = ix.quest.objectives or {}

function ix.quest:RegisterObjective(id, data)
	if (!isstring(id) or id == "") then
		ErrorNoHalt("Attempted to register an objective with an invalid ID.\n")

		return
	end

	data.id = id
	data.arguments = data.arguments or {}
	self.objectives[id] = data

	if (isfunction(data.Register)) then
		data:Register()
	end

	return data
end

function ix.quest:GetObjective(id)
	return self.objectives[id]
end

function ix.quest:GetObjectiveSchema()
	local out = {}

	for id, data in pairs(self.objectives) do
		out[id] = {
			id = id,
			name = data.name or id,
			description = data.description or "",
			arguments = data.arguments or {}
		}
	end

	return out
end

local function CoerceArg(argType, value)
	if (value == nil) then
		return nil
	end

	if (argType == "number") then
		return tonumber(value) or value
	elseif (argType == "bool") then
		if (isbool(value)) then return value end
		if (value == "true" or value == 1 or value == "1") then return true end
		if (value == "false" or value == 0 or value == "0" or value == "") then return false end
		return value and true or false
	end

	return value
end

function ix.quest:NormalizeArgs(objectiveID, args)
	local objective = self:GetObjective(objectiveID)
	if (!objective) then
		return args or {}
	end

	local out = {}

	for index, schema in ipairs(objective.arguments) do
		local value = nil

		if (istable(args)) then
			if (args[schema.key] != nil) then
				value = args[schema.key]
			elseif (args[index] != nil) then
				value = args[index]
			end
		end

		if (value == nil) then
			value = schema.default
		end

		out[schema.key] = CoerceArg(schema.type, value)
	end

	return out
end

function ix.quest:GetObjectiveMax(objectiveID, args)
	local objective = self:GetObjective(objectiveID)
	if (!objective) then
		return 1
	end

	args = self:NormalizeArgs(objectiveID, args)

	if (isfunction(objective.GetMax)) then
		return math.max(1, tonumber(objective:GetMax(args)) or 1)
	end

	return 1
end

function ix.quest:GetObjectiveMarker(objectiveID, args)
	local objective = self:GetObjective(objectiveID)
	if (!objective or !isfunction(objective.GetMarker)) then
		return nil
	end

	return objective:GetMarker(self:NormalizeArgs(objectiveID, args))
end

function ix.quest:TryProgressObjective(character, objectiveID, matchFunc, amount)
	if (!character) then
		return false
	end

	local activeIDs = {}

	for questID in pairs(character:GetActiveQuests()) do
		activeIDs[#activeIDs + 1] = questID
	end

	local any = false

	for _, questID in ipairs(activeIDs) do
		local rt = character:GetActiveQuest(questID)
		local nodeID = rt and rt.questID and rt.node
		local node = nodeID and self:GetNode(questID, nodeID)
		if (!node or (node.type or "objective") != "objective") then continue end

		for subIndex, sub in ipairs(self:GetObjectiveList(node)) do
			if (sub.objective != objectiveID) then continue end
			if ((rt.obj and rt.obj[subIndex] or 0) >= self:GetObjectiveMax(objectiveID, sub.args)) then continue end

			local args = self:NormalizeArgs(objectiveID, sub.args)
			if (isfunction(matchFunc) and !matchFunc(args, node, character)) then continue end

			self:AddObjectiveProgress(character, questID, subIndex, amount or 1)
			any = true
			break
		end
	end

	return any
end

function ix.quest:ForEachPlayerCharacter(callback)
	for _, client in player.Iterator() do
		local character = client:GetCharacter()
		if (character) then
			callback(client, character)
		end
	end
end

function ix.quest:LoadObjectives(directory)
	local files = file.Find(directory.."/*.lua", "LUA")

	for _, fileName in ipairs(files) do
		local id = fileName:match("^sv_(.+)%.lua$") or fileName:match("^sh_(.+)%.lua$") or fileName:gsub("%.lua$", "")

		OBJECTIVE = {id = id}
			ix.util.Include(directory.."/"..fileName, "server")
			ix.quest:RegisterObjective(id, OBJECTIVE)
		OBJECTIVE = nil
	end
end
