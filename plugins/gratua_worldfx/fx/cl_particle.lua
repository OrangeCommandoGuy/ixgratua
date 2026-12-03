ix.ambient = ix.ambient or {}
ix.ambient.particle = ix.ambient.particle or {}

local ents = ents
local pairs = pairs
local IsValid = IsValid
local isfunction = isfunction
local CurTime = CurTime

function ix.ambient.particle.ResolveTarget(cfg)
	if (cfg.attach == "world" or cfg.target == "") then return nil end

	local found = ents.FindByName(cfg.target)

	return found and IsValid(found[1]) and found[1] or nil
end

function ix.ambient.particle.ResolvePoint(point, origin, angles)
	if (point.mode == "offset") then
		return origin + LocalToWorld(point.pos, angle_zero, vector_origin, angles)
	end

	return point.pos
end

local function Orient(system, index, ang)
	if (!isfunction(system.SetControlPointOrientation)) then return end

	system:SetControlPointOrientation(index, ang:Forward(), ang:Right(), ang:Up())
end

local function ApplyControlPoints(system, cfg, origin, angles)

	Orient(system, 0, angles)

	for index, point in pairs(cfg.controlPoints or {}) do
		if (point.mode == "ref") then
			local found = ents.FindByName(point.ref)

			if (found and IsValid(found[1]) and isfunction(system.SetControlPointEntity)) then
				system:SetControlPointEntity(index, found[1])
			end
		elseif (isfunction(system.SetControlPoint)) then
			system:SetControlPoint(index, ix.ambient.particle.ResolvePoint(point, origin, angles))
		end

		if (point.ang) then
			Orient(system, index, point.ang)
		end
	end

	if (cfg.scaleCP and cfg.scaleCP > 0 and isfunction(system.SetControlPoint)) then
		local scale = cfg.scale or 1

		system:SetControlPoint(cfg.scaleCP, Vector(scale, scale, scale))
	end
end

function ix.ambient.particle.Live(state)
	local system = state.system

	if (system and !IsValid(system)) then
		state.system = nil
		state.firedAt = nil

		return nil
	end

	return system
end

function ix.ambient.particle.Start(state)
	local cfg = state.cfg

	if (cfg.effect == "" or ix.ambient.particle.Live(state)) then return end
	if (!IsValid(state.entity)) then return end

	PrecacheParticleSystem(cfg.effect)

	local target = ix.ambient.particle.ResolveTarget(cfg) or state.entity

	local bCustom = cfg.attach == "world"
	local mode = bCustom and PATTACH_CUSTOMORIGIN or PATTACH_ABSORIGIN_FOLLOW
	local attachment = 0

	if (cfg.attach == "bone" and cfg.bone != "" and isfunction(target.LookupAttachment)) then
		local index = target:LookupAttachment(cfg.bone)

		if (index and index > 0) then
			mode = PATTACH_POINT_FOLLOW
			attachment = index
		end
	end

	local system = CreateParticleSystem(target, cfg.effect, mode, attachment)
	if (!IsValid(system)) then return end

	local angles = state.mountID and state.entity:GetAngles() or cfg.angles or angle_zero
	ApplyControlPoints(system, cfg, state.pos, angles)

	if (isfunction(system.StartEmission)) then
		system:StartEmission()
	end

	state.system = system
	state.firedAt = CurTime()
	state.custom = bCustom

	ix.ambient.particle.Drive(state)
end

function ix.ambient.particle.Drive(state)
	if (!state.custom) then return end

	local system = ix.ambient.particle.Live(state)
	if (!system) then return end

	local cfg = state.cfg
	local angles = state.mountID and state.entity:GetAngles() or cfg.angles or angle_zero

	if (isfunction(system.SetControlPoint)) then
		system:SetControlPoint(0, state.pos)
	end

	Orient(system, 0, angles)

	for index, point in pairs(cfg.controlPoints or {}) do
		if (index != cfg.scaleCP and point.mode != "ref" and isfunction(system.SetControlPoint)) then
			system:SetControlPoint(index, ix.ambient.particle.ResolvePoint(point, state.pos, angles))
		end
	end
end

function ix.ambient.particle.Stop(state)
	local system = ix.ambient.particle.Live(state)

	state.system = nil
	state.firedAt = nil
	state.custom = nil

	if (!system) then return end

	if (isfunction(system.StopEmission)) then
		system:StopEmission()
	end
end

function ix.ambient.particle.Restart(state)
	ix.ambient.particle.Stop(state)
	ix.ambient.particle.Start(state)
end

function ix.ambient.particle.Tick(state)
	local cfg = state.cfg

	ix.ambient.particle.Drive(state)

	if (!ix.ambient.particle.Live(state) or cfg.loop) then return end

	local interval = cfg.restartInterval or 0
	if (interval <= 0) then return end

	if (CurTime() - (state.firedAt or 0) < interval) then return end

	ix.ambient.particle.Restart(state)
end
