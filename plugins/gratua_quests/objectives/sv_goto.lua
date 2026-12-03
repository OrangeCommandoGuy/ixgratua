OBJECTIVE.name = "questReachAPoint"
OBJECTIVE.description = "questGetNearTheGivenPosition"

OBJECTIVE.arguments = {
	{key = "x", type = "number", name = "X", default = 0},
	{key = "y", type = "number", name = "Y", default = 0},
	{key = "z", type = "number", name = "Z", default = 0},
	{key = "radius", type = "number", name = "questRadius", default = 160}
}

function OBJECTIVE:GetMax()
	return 1
end

function OBJECTIVE:GetMarker(args)
	return {
		pos = {x = tonumber(args.x) or 0, y = tonumber(args.y) or 0, z = tonumber(args.z) or 0},
		radius = tonumber(args.radius) or 160
	}
end

function OBJECTIVE:Register()
	timer.Create("ixQuestObjective_goto", 0.5, 0, function()
		ix.quest:ForEachPlayerCharacter(function(client, character)
			local pos = client:GetPos()
			ix.quest:TryProgressObjective(character, "goto", function(args)
				local dx = pos.x - (tonumber(args.x) or 0)
				local dy = pos.y - (tonumber(args.y) or 0)
				local dz = pos.z - (tonumber(args.z) or 0)
				local r = tonumber(args.radius) or 160

				return (dx * dx + dy * dy + dz * dz) <= r * r
			end, 1)
		end)
	end)
end
