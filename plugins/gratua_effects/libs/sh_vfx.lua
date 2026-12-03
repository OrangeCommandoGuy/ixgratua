ix.vfx = ix.vfx or {}
ix.vfx.list = ix.vfx.list or {}
ix.vfx.active = ix.vfx.active or {}

local DEFAULT_ORDER = 100
local DEFAULT_MIN_PIXEL_HEIGHT = 24

ix.vfx.orphanScratch = ix.vfx.orphanScratch or setmetatable({}, {
	__index = function() return nil end,
	__newindex = function()
		if (ix.vfx.bRefreshQueued) then
			return
		end

		ix.vfx.bRefreshQueued = true

		timer.Simple(0, function()
			ix.vfx.bRefreshQueued = false
			ix.vfx.RefreshAll()
		end)
	end
})

ix.vfx.DECLARED_FIELDS = {
	"OnStart", "OnEnd",
	"DrawWorld", "DrawMasked", "DrawMaskedPre", "DrawMaskedRaw", "DrawScreen",
	"GetColorModify",
	"colorModify", "colorModifyWeight", "atlas", "statusEffect", "ease", "veil",
	"colorModifyScreen", "colorModifyScreenWeight", "bColorModifyOverAtlas",
	"atlasDirect", "atlasFrameRate", "bIgnoreCulling", "bDrawsHidden",
	"bMasked", "bLocalOnly", "order", "blend", "maskMode", "maskModeSet",
	"maxDistance", "minPixelHeight"
}

function ix.vfx:Register(uniqueID, path)
	if (!uniqueID or type(uniqueID) != "string") then
		ErrorNoHalt("Attempted to register VFX without valid uniqueID.\n")
		return
	end

	if (SERVER) then
		if (path) then
			ix.util.Include(path)
		end

		ix.vfx.list[uniqueID] = true
		return
	end

	VFX = ix.vfx.list[uniqueID] or setmetatable({}, ix.meta.vfx)
	VFX.uniqueID = uniqueID
	VFX.id = uniqueID

	for _, field in ipairs(ix.vfx.DECLARED_FIELDS) do
		VFX[field] = nil
	end

	if (path) then
		ix.util.Include(path)
	end

	VFX.order = rawget(VFX, "order") or DEFAULT_ORDER
	VFX.maxDistance = rawget(VFX, "maxDistance") or 0
	VFX.minPixelHeight = rawget(VFX, "minPixelHeight") or DEFAULT_MIN_PIXEL_HEIGHT
	VFX.blend = VFX.blend or "alpha"
	VFX.colorModifyWeight = VFX.colorModifyWeight or 1
	VFX.maskMode = VFX.maskMode or "inside"
	VFX.maskModeSet = {}

	if (istable(VFX.maskMode)) then
		for _, mode in ipairs(VFX.maskMode) do
			VFX.maskModeSet[mode] = true
		end
	else
		VFX.maskModeSet[VFX.maskMode] = true
	end

	if (VFX.colorModify) then
		VFX.bMasked = true
		VFX.maskModeSet["inside"] = true
	end

	if (VFX.atlas and VFX.atlasDirect and ix.vfx.atlas and ix.vfx.atlas.SetDirect) then
		ix.vfx.atlas.SetDirect(VFX.atlas, VFX.atlasFrameRate)
	end

	ix.vfx.list[uniqueID] = VFX

	VFX = ix.vfx.orphanScratch
end

function ix.vfx.Load(path)
	local uniqueID = path:match("cl_([_%w]+)%.lua")

	if (uniqueID) then
		ix.vfx:Register(uniqueID, path)
	end
end

function ix.vfx.LoadFrom(directory)
	local files = file.Find(directory.."/*", "LUA")

	ix.vfx.directory = directory
	ix.vfx.bRefreshQueued = false

	for _, v in ipairs(files) do
		ix.vfx.Load(directory.."/"..v)
	end
end

function ix.vfx.RefreshAll()
	if (ix.vfx.directory) then
		ix.vfx.LoadFrom(ix.vfx.directory)
	end
end

function ix.vfx.GetActiveIDs(ent)
	if (!IsValid(ent) or !ent.ixVFX) then
		return {}
	end

	local ids = {}

	for id in pairs(ent.ixVFX) do
		ids[#ids + 1] = id
	end

	table.sort(ids)

	return ids
end

if (SERVER) then
	function ix.vfx:ToggleVFX(id, ent, bEnable)
		if (!ix.vfx.list[id] or !IsValid(ent)) then
			return false
		end

		bEnable = bEnable and true or false

		ent.ixVFX = ent.ixVFX or {}

		if ((ent.ixVFX[id] == true) == bEnable) then
			return false
		end

		ent.ixVFX[id] = bEnable or nil

		if (table.IsEmpty(ent.ixVFX)) then
			ix.vfx.active[ent] = nil
		else
			ix.vfx.active[ent] = ent.ixVFX
		end

		netstream.Start(nil, "ixVFXToggle", ent:EntIndex(), id, bEnable)

		return true
	end

	function ix.vfx.ClearEntity(ent)
		if (!ent) then
			return
		end

		ix.vfx.active[ent] = nil
		ent.ixVFX = nil
	end

	function ix.vfx.GetSnapshot()
		local payload = {}

		for ent, set in pairs(ix.vfx.active) do
			if (!IsValid(ent)) then
				ix.vfx.active[ent] = nil
				continue
			end

			local ids = {}

			for id in pairs(set) do
				if (ix.vfx.list[id]) then
					ids[#ids + 1] = id
				end
			end

			if (#ids > 0) then
				table.sort(ids)
				payload[#payload + 1] = {index = ent:EntIndex(), ids = ids}
			end
		end

		return payload
	end
end
