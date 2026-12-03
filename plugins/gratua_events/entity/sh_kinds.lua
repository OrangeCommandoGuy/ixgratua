local function Prefix(class, p)
	return isstring(class) and class:sub(1, #p) == p
end

if (ix.nbFactions and ix.nbFactions.Register) then
	if (!ix.nbFactions.Exists("hostile")) then
		ix.nbFactions.Register("hostile", {friendly = D_NB_ENEMY})
	end

	if (!ix.nbFactions.Exists("friendly")) then
		ix.nbFactions.Register("friendly", {hostile = D_NB_ENEMY})
	end

	if (!ix.nbFactions.Exists("neutral")) then
		ix.nbFactions.Register("neutral", {}, D_NB_NEUTRAL)
	end
end

ix.event.RegisterKind("prop", {
	arguments = {
		{key = "model", type = "string"},
		{key = "skin", type = "number", default = 0},
		{key = "scale", type = "number", default = 1},
		{key = "frozen", type = "bool", default = true}
	},
	Whitelist = function(class)
		return class == "prop_physics" or class == "prop_dynamic"
	end
})

function ix.event.PostToOrder(post, pos, radius)
	if (post == "hold") then return {type = "hold"} end
	if (post == "defend") then return {type = "defendarea", pos = pos, radius = tonumber(radius) or 400} end
	if (post == "patrol") then return {type = "patrol"} end
	return nil
end

ix.event.RegisterKind("nextbot", {
	arguments = {
		{key = "unitClass", type = "string"},
		{key = "name", type = "string"},
		{key = "health", type = "number"},
		{key = "faction", type = "string"},
		{key = "post", type = "string", default = "hold"},
		{key = "postRadius", type = "number", default = 400}
	},
	Whitelist = function(class)
		if (ix.nbSpawner and ix.nbSpawner.IsNextbotClass) then
			return ix.nbSpawner.IsNextbotClass(class)
		end
		return Prefix(class, "nb_")
	end
})

ix.event.RegisterKind("npc", {
	arguments = {
		{key = "model", type = "string"},
		{key = "weapon", type = "string"},
		{key = "health", type = "number"}
	},
	Whitelist = function(class)
		return Prefix(class, "npc_")
	end
})

ix.event.RegisterKind("sent", {
	arguments = {},
	Whitelist = function(class)
		if (ix.event.sentWhitelist) then return ix.event.sentWhitelist[class] == true end
		return Prefix(class, "gc_")
	end
})

ix.event.RegisterKind("maplogic", {
	arguments = {
		{key = "targetname", type = "string"}
	},
	Whitelist = function(class)
		return Prefix(class, "logic_") or Prefix(class, "info_")
			or Prefix(class, "math_") or Prefix(class, "env_")
	end
})

ix.event.markerStaffSlots = {sit = true, lean = true, work = true, guard = true}
function ix.event.IsStaffSlot(slot)
	return ix.event.markerStaffSlots[slot] == true
end

ix.event.RegisterKind("marker", {
	arguments = {
		{key = "slotType", type = "string", default = "guard"}
	},
	Whitelist = function(class)
		return class == "gc_nb_idlespot"
	end
})
