local PLUGIN = PLUGIN

local LINE_COUNT = 28
local LINE_ALPHA = 15

local FOOT_EFFECTS = {"doom_avile_hand", "hcea_t25p_tracer_charged_sparks", "ds3_watcher_thrust"}
local FOOT_BONES = {"ValveBiped.Bip01_L_Foot", "ValveBiped.Bip01_R_Foot"}

local seeds = {}

for i = 1, LINE_COUNT do
	seeds[i] = math.Rand(0, 1)
end

local footSlides = {}

local function StartSlideFeet(ent)
	ent:SetupBones()

	local list = {}

	for _, boneName in ipairs(FOOT_BONES) do
		local bone = ent:LookupBone(boneName)
		if (!bone) then continue end

		local pos = ent:GetBonePosition(bone)

		for _, name in ipairs(FOOT_EFFECTS) do
			local sys = CreateParticleSystem(ent, name, PATTACH_CUSTOMORIGIN)

			if (sys) then
				if (pos) then
					sys:SetControlPoint(0, pos)
				end
				list[#list + 1] = {sys = sys, bone = bone}
			end
		end
	end

	footSlides[ent] = list
end

local function StopSlideFeet(ent)
	local list = footSlides[ent]
	if (!list) then return end

	for _, p in ipairs(list) do
		if (p.sys and p.sys:IsValid()) then
			p.sys:StopEmission()
		end
	end

	footSlides[ent] = nil
end

local function DrawSpeedLines(client)
	if (client:InVehicle()) then return end

	local vel = client:GetVelocity()
	local speed = Vector(vel.x, vel.y, 0):Length()

	local runSpeed = (client.GetRunSpeed and client:GetRunSpeed()) or 240
	local startAt = runSpeed * 1.05
	if (speed <= startAt) then return end

	local frac = math.Clamp((speed - startAt) / (runSpeed * 2 - startAt), 0, 1)
	if (frac <= 0) then return end

	local w, h = ScrW(), ScrH()
	local cx, cy = w * 0.5, h * 0.5
	local maxR = math.sqrt(cx * cx + cy * cy)
	local t = CurTime()

	surface.SetDrawColor(255, 255, 255, LINE_ALPHA * frac)
	for i = 1, LINE_COUNT do
		local seed = seeds[i]
		local rad = math.rad(seed * 360 + math.sin(t * 0.5 + seed * 6.28) * 6)
		local dx, dy = math.cos(rad), math.sin(rad)

		local phase = (t * (1.5 + frac * 3.5) + seed) % 1
		local inner = Lerp(phase, maxR * 0.35, maxR * 0.95)
		local length = (40 + frac * 90) * math.sin(phase * math.pi)

		surface.DrawLine(cx + dx * inner, cy + dy * inner, cx + dx * (inner + length), cy + dy * (inner + length))
	end
end

function PLUGIN:HUDPaint()
	local client = LocalPlayer()
	if (!IsValid(client) or !client:Alive()) then return end

	DrawSpeedLines(client)
end

function PLUGIN:PreDrawTranslucentRenderables(bDepth, bSkybox)
	if (bSkybox) then return end

	for ent, list in pairs(footSlides) do
		if (!IsValid(ent) or (ent.Alive and !ent:Alive())) then
			StopSlideFeet(ent)
			continue
		end

		ent:SetupBones()

		for _, p in ipairs(list) do
			local pos = ent:GetBonePosition(p.bone)

			if (pos and p.sys and p.sys:IsValid()) then
				p.sys:SetControlPoint(0, pos)
			end
		end
	end
end

function PLUGIN:InitPostEntity()
	local rig = ix.camera and ix.camera.GetActiveRig and ix.camera.GetActiveRig()

	if (rig) then
		rig:AddStage("ixMovementFX")
	end
end

netstream.Hook("ixMovementSlideEffect", function(ent)
	if (!IsValid(ent)) then return end

	ParticleEffectAttach("ins_slide_dirt", PATTACH_POINT_FOLLOW, ent, 0)
	StartSlideFeet(ent)
end)

netstream.Hook("ixMovementSlideStop", function(ent)
	if (IsValid(ent)) then
		ent:StopParticlesNamed("ins_slide_dirt")
	end

	StopSlideFeet(ent)
end)
