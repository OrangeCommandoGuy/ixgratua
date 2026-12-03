ix.meta = ix.meta or {}

local AMBIENT = ix.meta.ambient or {}
AMBIENT.__index = AMBIENT

local math = math
local ipairs = ipairs
local tonumber = tonumber

AMBIENT.preset = ""
AMBIENT.region = ""
AMBIENT.enabled = true
AMBIENT.volume = 1
AMBIENT.role = "ambient"
AMBIENT.spatial = "3d"
AMBIENT.order = "strict"
AMBIENT.loop = true
AMBIENT.crossfade = 2
AMBIENT.effect = ""
AMBIENT.attach = "world"
AMBIENT.target = ""
AMBIENT.bone = ""
AMBIENT.restartInterval = 0
AMBIENT.maxDistance = 3000
AMBIENT.scale = 1
AMBIENT.scaleCP = 0

function AMBIENT:__tostring()
	return "ambient["..self.name.."]"
end

function AMBIENT:GetName()
	return self.name
end

function AMBIENT:GetTitle()
	return self.title or self.id or self.name
end

function AMBIENT:IsStored()
	return self.bStored == true
end

function AMBIENT:HasTag(tag)
	for _, entry in ipairs(self.tags or {}) do
		if (entry == tag) then return true end
	end

	return false
end

function AMBIENT:IsMusic()
	return self.role == "music"
end

function AMBIENT:IsSpatial()
	return self.spatial == "3d"
end

function AMBIENT:HasRegion()
	return self.region != ""
end

function AMBIENT:ResolveRegion()
	if (!self:HasRegion() or !ix.region or !ix.region.Get) then return nil end

	return ix.region.Get(self.region)
end

function AMBIENT:EffectiveDistance(listenerPos, emitterPos, region)
	return ix.ambient.EffectiveDistance(self, listenerPos, emitterPos, region or self:ResolveRegion())
end

function AMBIENT:DistanceGain(dist)
	local falloff = self.falloff or {}

	return ix.ambient.Falloff(falloff.inner, falloff.outer, dist)
end

function AMBIENT:Gain(dist, bOccluded)
	return ix.ambient.Gain(self, dist, bOccluded)
end

function AMBIENT:IsOccludable()
	local occlude = self.occlude

	return occlude != nil and occlude.enabled == true
end

function AMBIENT:OcclusionFactor()
	local occlude = self.occlude or {}

	return math.Clamp(tonumber(occlude.factor) or ix.ambient.DEFAULT_OCCLUSION, 0, 1)
end

function AMBIENT:OcclusionSmooth()
	local occlude = self.occlude or {}

	return tonumber(occlude.smooth) or ix.ambient.DEFAULT_SMOOTH
end

function AMBIENT:DuckAmount(presence)
	return ix.ambient.DuckAmount(self, presence)
end

function AMBIENT:DuckStream()
	local duck = self.duck

	return (duck and duck.stream) or ix.ambient.DUCK_ALL
end

function AMBIENT:SequenceEntries()
	return ix.ambient.SequenceEntries(self)
end

function AMBIENT:EntryFade(entry)
	return ix.ambient.EntryFade(entry, self)
end

ix.meta.ambient = AMBIENT
