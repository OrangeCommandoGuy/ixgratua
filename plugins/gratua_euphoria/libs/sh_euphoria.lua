ix.euphoria = ix.euphoria or {}
ix.euphoria.modifiers = ix.euphoria.modifiers or {}

local setmetatable = setmetatable
local isstring = isstring
local ipairs = ipairs
local file = file
local ErrorNoHalt = ErrorNoHalt

function ix.euphoria.GetModifier(id)
	return ix.euphoria.modifiers[id]
end

function ix.euphoria.RegisterModifier(uniqueID, path)
	if (!isstring(uniqueID)) then
		ErrorNoHalt("Attempted to register a euphoria modifier without a valid uniqueID.\n")
		return
	end

	MODIFIER = ix.euphoria.modifiers[uniqueID] or setmetatable({}, ix.meta.euphoriaModifier)
	MODIFIER.id = uniqueID

	if (path) then
		ix.util.Include(path)
	end

	ix.euphoria.modifiers[uniqueID] = MODIFIER
	ix.euphoria.modifierVersion = (ix.euphoria.modifierVersion or 0) + 1
	MODIFIER = nil
end

local function LoadDirectory(directory, prefix, register)
	local files = file.Find(directory.."/"..prefix.."*.lua", "LUA")

	for _, name in ipairs(files) do
		local uniqueID = name:match("^"..prefix.."([_%w]+)%.lua$")

		if (uniqueID) then
			register(uniqueID, directory.."/"..name)
		end
	end
end

function ix.euphoria.LoadModifiers(directory)
	LoadDirectory(directory, "cl_", ix.euphoria.RegisterModifier)
end
