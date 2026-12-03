local MAX_SURFACE_FLAGS = 4294967295
local EXCLUDED_SURFACES = bit.bor(
	SURF_SKY or 0,
	SURF_SKY2D or 0,
	SURF_NODRAW or 0,
	SURF_SKIP or 0,
	SURF_TRIGGER or 0,
	SURF_WARP or 0,
	SURF_NODECALS or 0,
	SURF_TRANS or 0
)

function ix.surfaceDamage.IsSuitableTrace(trace)
	if (type(trace) != "table" or trace.Hit != true or trace.HitSky
		or trace.StartSolid or trace.AllSolid or trace.HitNoDraw) then
		return false
	end

	local flags = trace.SurfaceFlags

	if (flags == nil) then
		flags = 0
	end

	if (!ix.surfaceDamage.IsFinite(flags) or flags < 0 or flags > MAX_SURFACE_FLAGS
		or flags % 1 != 0 or bit.band(flags, EXCLUDED_SURFACES) != 0) then
		return false
	end

	local materialType = trace.MatType

	if (materialType != nil) then
		if (!ix.surfaceDamage.IsFinite(materialType) or materialType < 0 or materialType % 1 != 0
			or materialType == MAT_FLESH or materialType == MAT_BLOODYFLESH
			or materialType == MAT_ALIENFLESH or materialType == MAT_ANTLION
			or materialType == MAT_SLOSH or materialType == MAT_GLASS) then
			return false
		end
	end

	local position, _, attachment = ix.surfaceDamage.SanitizeContact(trace.HitPos, trace.HitNormal, trace.Entity)
	if (!position) then return false end

	if (attachment and attachment.GetRenderMode and RENDERMODE_NORMAL != nil
		and attachment:GetRenderMode() != RENDERMODE_NORMAL) then
		return false
	end

	return true
end

function ix.surfaceDamage.CreateBlasterImpact(trace, options)
	if (!ix.surfaceDamage.IsSuitableTrace(trace)) then return end

	return ix.surfaceDamage.Impact(trace.HitPos, trace.HitNormal, trace.Entity, options)
end

function ix.surfaceDamage.BeginSaberContact(trace, options)
	if (!ix.surfaceDamage.IsSuitableTrace(trace)) then return end

	return ix.surfaceDamage.BeginTrail(trace.HitPos, trace.HitNormal, trace.Entity, options)
end
