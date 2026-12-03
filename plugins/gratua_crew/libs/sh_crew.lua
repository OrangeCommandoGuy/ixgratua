ix.crew = ix.crew or {}
ix.crew.list = ix.crew.list or {}
ix.crew.depotList = ix.crew.depotList or {}

ix.crew.defaultID = ix.crew.defaultID or "gra'tua cuun"

ix.crew.autoAssign = true

ix.crew.DEPOT_TRANSFER_LIMIT = 10

function ix.crew:IsDepotQuantity(value)
	return isnumber(value) and value == value and value > 0 and value < math.huge
		and value == math.floor(value) and value <= self.DEPOT_TRANSFER_LIMIT
end

function ix.crew:CanStoreDepotItemData(data, isBag)
	return !isBag and (data == nil or (istable(data) and !data.equip))
end

function ix.crew:GetXPRequired(crewLevel)
	local base = ix.config.Get("crewXPBase", 500)
	local scaling = ix.config.Get("crewXPScaling", 1.3)

	return math.floor(base * math.pow(scaling, crewLevel - 1) + 0.5)
end

function ix.crew:GetLevelProgress(level, xp)
	if (level >= MAX_CREW_LEVEL) then
		return {
			progress = 1,
			percent = 100,
			xp = xp,
			required = xp
		}
	end

	local required = self:GetXPRequired(level)
	local progress = required > 0 and (xp / required) or 0

	progress = math.Clamp(progress, 0, 1)

	return {
		progress = progress,
		percent = math.floor(progress * 100),
		xp = xp,
		required = required
	}
end

function ix.crew:GetDepotItemCount(depot)
	local count = depot and depot.pendingItems or 0

	if (depot and depot.items) then
		for _ in pairs(depot.items) do
			count = count + 1
		end
	end

	return count
end

function ix.crew:GetDepotItemCountByID(depot, uniqueID)
	local count = 0

	for _, entry in pairs(depot and depot.items or {}) do
		if (entry.uniqueID == uniqueID) then
			count = count + 1
		end
	end

	return count
end

function ix.crew:GetDepotItem(entry)
	if (!istable(entry)) then return end

	local definition = ix.item.list[entry.uniqueID]
	if (!definition) then return end

	return setmetatable({
		id = entry.id,
		uniqueID = entry.uniqueID,
		data = table.Copy(entry.data or {}),
		characterID = entry.characterID,
		playerID = entry.playerID
	}, {__index = definition})
end

ix.crew.PERMISSIONS = {
	"manageMembers",
	"manageItems",
	"callSupport",
	"useResources",
	"manageCrew"
}

ix.crew.OPEN_PERMISSIONS = {
	manageItems = true,
	callSupport = true,
	useResources = true
}

ix.crew.RANK_PHRASES = {
	leader = "gcCrewRankLeader",
	officer = "gcCrewRankOfficer",
	member = "gcCrewRankMember"
}

function ix.crew:IsPermission(perm)
	for i = 1, #ix.crew.PERMISSIONS do
		if (ix.crew.PERMISSIONS[i] == perm) then
			return true
		end
	end

	return false
end

function ix.crew:IsEditableRankPermission(crewID, perm)
	return self:IsPermission(perm) and (crewID != self.defaultID or perm != "manageMembers")
end

function ix.crew:FindStaleMembers(members, alive)
	local stale = {}

	if (!istable(members) or !istable(alive) or !next(alive)) then
		return stale
	end

	for key, member in pairs(members) do
		local id = tonumber(istable(member) and member.characterID) or tonumber(key)

		if (id and !alive[id]) then
			stale[#stale + 1] = key
		end
	end

	return stale
end

local DEFAULT_RANK = "member"

function ix.crew:NormalizeRank(rank)
	if (rank == nil or rank == "" or rank == "none") then
		return DEFAULT_RANK
	end

	return rank
end

function ix.crew:DataRankHasPermission(crewData, rank, perm)
	if (crewData.ranksReady == false or !self:IsPermission(perm)) then return false end
	if (rank == "leader") then return true end

	local bDefault = crewData.id == self.defaultID
	local ranks = istable(crewData.ranks) and crewData.ranks or (bDefault and {} or self:DefaultRanks())
	local def = ranks[self:NormalizeRank(rank)] or ranks[DEFAULT_RANK]

	if (bDefault) then
		local overrides = def and def.basePermissions
		if (istable(overrides) and isbool(overrides[perm])) then
			return overrides[perm]
		end

		return self.OPEN_PERMISSIONS[perm] == true
	end

	return (def and def.permissions and def.permissions[perm]) == true
end

function ix.crew:DataMemberHasPermission(crewData, characterID, perm)
	if (!istable(crewData)) then return false end

	local members = istable(crewData.members) and crewData.members or {}
	local member = members[characterID] or members[tostring(characterID)]

	return self:DataRankHasPermission(crewData, member and member.rank, perm)
end

function ix.crew:DefaultRanks()
	local quota = ix.config.Get("crewDefaultResourceQuota", 250)

	return {
		leader = {
			name = "Leader",
			permissions = {
				manageMembers = true,
				manageItems = true,
				callSupport = true,
				useResources = true,
				manageCrew = true
			},
			resourceLimit = -1
		},
		officer = {
			name = "Officer",
			permissions = {
				manageMembers = true,
				manageItems = true,
				callSupport = true,
				useResources = true,
				manageCrew = false
			},
			resourceLimit = -1
		},
		member = {
			name = "Member",
			permissions = {
				manageMembers = false,
				manageItems = false,
				callSupport = true,
				useResources = true,
				manageCrew = false
			},
			resourceLimit = quota
		}
	}
end

function ix.crew:ValidateCrewName(name)
	if (!isstring(name)) then
		return false, "crewNameInvalid"
	end

	name = name:match("^%s*(.-)%s*$") or ""

	if (#name < 3) then
		return false, "crewNameTooShort"
	end

	if (#name > 32) then
		return false, "crewNameTooLong"
	end

	return true, name
end

local function Slugify(name)
	local slug = string.lower(name)
	slug = string.gsub(slug, "[^%w]+", "_")
	slug = string.gsub(slug, "^_+", "")
	slug = string.gsub(slug, "_+$", "")

	return slug
end

function ix.crew:GenerateCrewID(name, taken)
	local base = Slugify(isstring(name) and name or "")
	if (base == "") then
		base = "crew"
	end

	base = "crew_"..base

	local function IsTaken(id)
		if (isfunction(taken)) then
			return taken(id) and true or false
		end

		if (istable(taken)) then
			return taken[id] != nil
		end

		return false
	end

	if (!IsTaken(base)) then
		return base
	end

	local i = 2

	while (IsTaken(base.."_"..i)) do
		i = i + 1
	end

	return base.."_"..i
end

function ix.crew:GetMaterialCapacity(material, crewLevel)
	local baseCapacity = 0
	local perLevel = 0

	if (material == "rawMaterials") then
		baseCapacity = ix.config.Get("crewBaseRawMaterialCapacity", 500)
		perLevel = ix.config.Get("crewRMPerLevel", 25)
	elseif (material == "materials") then
		baseCapacity = ix.config.Get("crewBaseMaterialCapacity", 200)
		perLevel = ix.config.Get("crewMPerLevel", 15)
	elseif (material == "hqMaterials") then
		baseCapacity = ix.config.Get("crewBaseHQMaterialCapacity", 50)
		perLevel = ix.config.Get("crewHQMPerLevel", 5)
	else
		return 0
	end

	return baseCapacity + (perLevel * (crewLevel - 1))
end
