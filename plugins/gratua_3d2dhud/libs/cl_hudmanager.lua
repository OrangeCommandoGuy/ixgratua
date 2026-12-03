ix.hudManager = ix.hudManager or {}
ix.hudManager.objects = ix.hudManager.objects or {}

if (!ix.hudManager.objectsByID) then
	local objects = {}
	ix.hudManager.objectsByID = {}

	for id, object in pairs(ix.hudManager.objects) do
		object.id = id
		objects[#objects + 1] = object
		ix.hudManager.objectsByID[id] = object
	end

	ix.hudManager.objects = objects
end

local DRAW_SCALE = 0.01

local POS_RATE   = 7
local ANG_RATE   = 16
local GHOST_RATE = 10

local MIN_VIEW_DIST = 75

local FACE_FRACTION = 0.5
local FACE_MAX = 30

local ANGLE_ZERO = Angle(0, 0, 0)

local function SmoothFactor(rate, dt)
	return 1 - math.exp(-rate * dt)
end

function ix.hudManager:AddObject(id, panel, localPos, localAngles, allowLean, bRelyOnThirdperson)
	self:RemoveObject(id)

	local pnl = vgui.Create(panel)
	pnl:SetLocalPos(localPos)
	pnl:SetLocalAngles(localAngles)
	pnl:SetAllowLean(allowLean)
	pnl.bSkip3D2DInput = true
	pnl.bShaderMaskIgnoreZ = true

	local object = {
		id = id,
		pnl = pnl,
		lastPos = Vector(0, 0, 0),
		lastAng = Angle(0, 0, 0),
		thirdPersonOrigin = bRelyOnThirdperson,
		initialized = false
	}

	self.objects[#self.objects + 1] = object
	self.objectsByID[id] = object

	return pnl
end

function ix.hudManager:RemoveObject(id, removedPanel)
	local object = self.objectsByID[id]
	if (!object or (removedPanel and object.pnl != removedPanel)) then return end

	self.objectsByID[id] = nil
	object.removed = true

	local objects = self.objects
	local retained = {}

	for i = 1, #objects do
		if (objects[i] != object) then
			retained[#retained + 1] = objects[i]
		end
	end

	self.objects = retained

	if (!removedPanel and IsValid(object.pnl)) then
		object.pnl:Remove()
	end
end

local function ResolveBone(client, name)
	local cache = client.ixHudBoneCache

	if (!cache or cache.name != name or cache.model != client:GetModel()) then
		cache = {name = name, model = client:GetModel(), index = client:LookupBone(name)}
		client.ixHudBoneCache = cache
	end

	return cache.index
end

function ix.hudManager:GetBoneBasis(client, object)
	local name = object.boneAttach
	if (!name) then return end

	local index = ResolveBone(client, name)
	if (!index) then return end

	local matrix = client:GetBoneMatrix(index)
	if (!matrix) then return end

	local ang = matrix:GetAngles()

	return matrix:GetTranslation(), -ang:Right(), -ang:Up(), ang:Forward()
end

function ix.hudManager:CalculateOrigin(client, object, bRelyOnThirdperson, viewOrigin)
	local lp = object:GetLocalPos()
	local horizontal = math.Clamp(ix.option.Get("thirdpersonHorizontalG"), -1, 1)
	local lateral = bRelyOnThirdperson and (horizontal > 0 and lp.y or -(lp.y * 2.5)) or lp.y

	viewOrigin = viewOrigin or render.GetViewSetup().origin

	local bonePos, forward, right, up = self:GetBoneBasis(client, object)

	if (bonePos) then
		local angles = self:CalculateAngles(client, object, nil, viewOrigin, bonePos, forward, right)
		local w, h = object:GetSize()

		return bonePos
			+ forward * lp.x + right * lp.y + up * lp.z
			- angles:Forward() * (w * 0.5 * DRAW_SCALE)
			- angles:Right() * (h * 0.5 * DRAW_SCALE), angles
	end

	local origin = client:LocalToWorld(client:OBBCenter())
		+ client:GetForward() * lp.x
		+ client:GetRight() * lateral
		+ client:GetUp() * lp.z

	viewOrigin = viewOrigin or render.GetViewSetup().origin

	local toView = origin - viewOrigin
	local dist = toView:Length()

	if (dist > 0 and dist < MIN_VIEW_DIST) then
		origin = viewOrigin + toView * (MIN_VIEW_DIST / dist)
	end

	return origin
end

function ix.hudManager:CalculateAngles(client, object, fromPos, viewOrigin, bonePos, forward, right)
	if (!bonePos) then
		bonePos, forward, right = self:GetBoneBasis(client, object)
	end

	if (bonePos) then
		local _, angles = LocalToWorld(
			vector_origin,
			object:GetLocalAngles(),
			vector_origin,
			right:AngleEx(-forward)
		)

		viewOrigin = viewOrigin or render.GetViewSetup().origin

		local toView = viewOrigin - bonePos
		toView:Normalize()

		local normal = angles:Up()
		local axis = normal:Cross(toView)

		if (axis:Length() > 0.001) then
			axis:Normalize()

			local delta = math.deg(math.acos(math.Clamp(normal:Dot(toView), -1, 1)))
			angles:RotateAroundAxis(axis, math.min(delta * FACE_FRACTION, FACE_MAX))
		end

		return angles
	end

	viewOrigin = viewOrigin or render.GetViewSetup().origin

	local clientAng = (fromPos - viewOrigin):Angle()
	clientAng.p = 0

	local angles = clientAng + object:GetLocalAngles()

	if (object:GetAllowLean()) then
		local horizontal = math.Clamp(ix.option.Get("thirdpersonHorizontalG"), -1, 1)
		angles.y = horizontal > 0 and angles.y - 25 or angles.y + 10
	end

	return angles
end

local GHOST_FAR   = 0.20
local GHOST_NEAR  = 0.05
local GHOST_FLOOR = 0.45

function ix.hudManager:UpdateGhost(object, dt, ghostFactor)
	local pnl = object.pnl

	local fx, fy
	if (pnl.GetGhostFocus) then
		fx, fy = pnl:GetGhostFocus()
	else
		local w, h = pnl:GetSize()
		fx, fy = w * 0.5, h * 0.5
	end

	local localCentre = Vector(fx * DRAW_SCALE, -(fy * DRAW_SCALE), 0)
	local screen = LocalToWorld(localCentre, ANGLE_ZERO, object.lastPos, object.lastAng):ToScreen()

	local target = 1

	if (screen.visible and GHOST_FAR > 0) then
		local far = ScrH() * GHOST_FAR
		local near = ScrH() * math.min(GHOST_NEAR, GHOST_FAR)
		local span = math.max(1, far - near)

		local dx, dy = screen.x - ScrW() * 0.5, screen.y - ScrH() * 0.5
		local distanceSqr = dx * dx + dy * dy

		if (vgui.CursorVisible()) then
			local mx, my = input.GetCursorPos()
			local mdx, mdy = screen.x - mx, screen.y - my
			distanceSqr = math.min(distanceSqr, mdx * mdx + mdy * mdy)
		end

		target = math.Clamp((math.sqrt(distanceSqr) - near) / span, 0, 1)
	end

	target = GHOST_FLOOR + (1 - GHOST_FLOOR) * target
	pnl.ghostAlpha = Lerp(ghostFactor or SmoothFactor(GHOST_RATE, dt), pnl.ghostAlpha or target, target)
end

hook.Add("PostDrawTranslucentRenderables", "!ix.hudManager.DrawObjects", function(bDepth, bSky)
	if (bDepth or bSky) then return end

	local hudManager = ix.hudManager
	local objects = hudManager.objects
	if (#objects == 0) then return end

	local client = LocalPlayer()
	if (!IsValid(client)) then return end
	if (client:GetMoveType() == MOVETYPE_NOCLIP) then return end

	if (hook.Run("ShouldHide3D2DHUD") == true) then return end

	local dt = FrameTime()
	local viewOrigin = render.GetViewSetup().origin
	local positionFactor, angleFactor, ghostFactor

	for i = 1, #objects do
		local object = objects[i]
		local pnl = object.pnl
		if (object.removed or !IsValid(pnl)) then continue end

		local targetPos, targetAng = hudManager:CalculateOrigin(client, pnl, object.thirdPersonOrigin, viewOrigin)

		if (pnl.boneAttach or !object.initialized) then
			object.lastPos = targetPos
			object.lastAng = targetAng or hudManager:CalculateAngles(client, pnl, targetPos, viewOrigin)
			object.initialized = true
		else
			positionFactor = positionFactor or SmoothFactor(POS_RATE, dt)
			angleFactor = angleFactor or SmoothFactor(ANG_RATE, dt)
			object.lastPos = LerpVector(positionFactor, object.lastPos, targetPos)
			object.lastAng = LerpAngle(
				angleFactor,
				object.lastAng,
				hudManager:CalculateAngles(client, pnl, object.lastPos, viewOrigin)
			)
		end

		if (pnl.bGhostTrack) then
			ghostFactor = ghostFactor or SmoothFactor(GHOST_RATE, dt)
			hudManager:UpdateGhost(object, dt, ghostFactor)
		end

		vgui.Start3D2D(object.lastPos, object.lastAng, DRAW_SCALE)
			render.DepthRange(0, 0)
			render.PushFilterMag(TEXFILTER.ANISOTROPIC)
			render.PushFilterMin(TEXFILTER.ANISOTROPIC)
				render.SuppressEngineLighting(true)
					pnl:Paint3D2D()
				render.SuppressEngineLighting(false)
			render.PopFilterMag()
			render.PopFilterMin()
			render.DepthRange(0, 1)
		vgui.End3D2D()
	end
end)
