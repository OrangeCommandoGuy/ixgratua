local GC = ix.gratua

local IsValid = IsValid
local LocalPlayer = LocalPlayer
local FrameTime = FrameTime
local RealFrameTime = RealFrameTime
local Lerp = Lerp
local LerpAngle = LerpAngle
local Angle = Angle
local math = math
local render = render
local hook = hook

ix.handWheel = ix.handWheel or {}

local OPEN_KEY = KEY_F1
local GESTURE_SEQ = "omnitool_idle1"
local GESTURE_CYCLE = 0.5

local OPEN_RATE = 14
local LN001 = math.log(0.01)

local DRAW_SCALE = 0.02
local FACE_SETTLE = 0.12

local TILT_MAX_V = 3.5
local TILT_MAX_H = 5.5
local TILT_REACH = 195
local TILT_STRENGTH = 3
local TILT_DAMP = 11
local HAND_FWD = 2
local HAND_UP = 0
local HAND_SIDE = 0

local ANGLE_ZERO = Angle(0, 0, 0)

ix.handWheel.openFrac = ix.handWheel.openFrac or 0
ix.handWheel.tiltFwd = ix.handWheel.tiltFwd or 0
ix.handWheel.tiltRight = ix.handWheel.tiltRight or 0

local EyesTransform = ix.focus.EyesTransform

local function HandAnchor(client)
	local idx = client:LookupAttachment("anim_attachment_LH")

	if (idx and idx > 0) then
		local att = client:GetAttachment(idx)
		if (att) then
			return att.Pos
				+ att.Ang:Forward() * HAND_FWD
				+ att.Ang:Up() * HAND_UP
				+ att.Ang:Right() * HAND_SIDE
		end
	end

	local bone = client:LookupBone("ValveBiped.Bip01_L_Hand")
	if (bone) then
		local pos = client:GetBonePosition(bone)
		if (pos) then return pos end
	end
end

local function FaceAngle(anchor, eyePos)
	local look = anchor - eyePos
	if (look:LengthSqr() < 1) then return nil end

	local ang = look:Angle()
	ang:RotateAroundAxis(ang:Up(), -90)
	ang:RotateAroundAxis(ang:Forward(), 90)

	return ang
end

function ix.handWheel:CreateWheel()
	if (IsValid(self.wheel)) then
		self.wheel:Remove()
	end

	local wheel = vgui.Create("ixWheel")
	wheel.options = {}
	wheel.bShaderMaskIgnoreZ = true

	hook.Run("CreateWheelOptions", wheel)

	wheel.options[#wheel.options + 1] = {
		id = "close",
		text = L("hwClose"),
		accent = GC.colors.redMid,
		clickFunc = function(seg)
			seg.parent:Close()
		end
	}

	wheel:BuildSegments()
	self.wheel = wheel
end

function ix.handWheel:DropWheel()
	self.openFrac = 0
	self.faceAng = nil
	self.tiltFwd = 0
	self.tiltRight = 0

	if (IsValid(self.wheel)) then
		self.wheel:Remove()
	end

	self.wheel = nil
end

ix.handWheel.focus = ix.handWheel.focus or (ix.focus and ix.focus.New({
	key = OPEN_KEY,
	sequence = GESTURE_SEQ,
	cycle = GESTURE_CYCLE,
	lockBody = false,
	hideHead = true,
	OnOpen = function()
		ix.handWheel:CreateWheel()
	end,
	OnCommit = function()
		ix.handWheel.faceAng = nil
		ix.handWheel.tiltFwd = 0
		ix.handWheel.tiltRight = 0
	end,
	OnClosed = function()
		ix.handWheel:DropWheel()
	end
}))

function ix.handWheel:IsOpen()
	return self.focus:IsOpen()
end

function ix.handWheel:IsActive()
	return self.focus:IsActive()
end

function ix.handWheel:Close()
	self.focus:Close()
end

function ix.handWheel:OnButtonDown(button)
	self.focus:OnButtonDown(button)
end

function ix.handWheel:GetView(client, pos, angles, fov)
	return self.focus:GetView(client, pos, angles, fov)
end

function ix.handWheel:Update()
	self.focus:Update()

	local client = LocalPlayer()
	if (!IsValid(client)) then return end

	local dt = FrameTime()
	local active = self.focus:IsActive()

	self.openFrac = Lerp(math.Clamp(dt * OPEN_RATE, 0, 1), self.openFrac, active and 1 or 0)

	if (active) then
		local anchor = HandAnchor(client)

		if (anchor) then
			local targetAng = FaceAngle(anchor, EyesTransform(client))

			if (targetAng) then
				local f = 1 - math.exp(LN001 * RealFrameTime() / FACE_SETTLE)
				self.faceAng = self.faceAng and LerpAngle(f, self.faceAng, targetAng) or targetAng
			end
		end
	end

	local tFwd, tRight = 0, 0

	if (active and IsValid(self.wheel)) then
		local aimX, aimY = self.wheel.aimX, self.wheel.aimY

		if (aimX and aimY) then
			local dist = math.sqrt(aimX * aimX + aimY * aimY)

			if (dist > 1) then
				local strength = math.Clamp(dist / TILT_REACH, 0, 1) * TILT_STRENGTH * self.openFrac
				tFwd = (aimY / dist) * TILT_MAX_V * strength
				tRight = -(aimX / dist) * TILT_MAX_H * strength
			end
		end
	end

	local tf = 1 - math.exp(-TILT_DAMP * RealFrameTime())
	self.tiltFwd = Lerp(tf, self.tiltFwd or 0, tFwd)
	self.tiltRight = Lerp(tf, self.tiltRight or 0, tRight)

	if (IsValid(self.wheel)) then
		self.wheel.openFrac = self.openFrac
	end
end

hook.Add("Think", "ixHandWheelUpdate", function()
	ix.handWheel:Update()
end)

hook.Add("HUDPaint", "ixHandWheelFade", function()
	ix.handWheel.focus:PaintCover()
end)

hook.Add("PostDrawTranslucentRenderables", "ixHandWheelDraw", function(bDepth, bSkybox)
	if (bDepth or bSkybox or !ix.handWheel:IsActive() or !IsValid(ix.handWheel.wheel)) then return end

	local client = LocalPlayer()
	if (!IsValid(client)) then return end

	local anchor = HandAnchor(client)
	if (!anchor) then return end

	local view = render.GetViewSetup()
	local base = ix.handWheel.faceAng or FaceAngle(anchor, EyesTransform(client))
	if (!base) then return end

	local ang = Angle(base.p, base.y, base.r)

	if (ix.handWheel.tiltFwd != 0 or ix.handWheel.tiltRight != 0) then
		local fwd, rgt = ang:Forward(), ang:Right()
		ang:RotateAroundAxis(fwd, ix.handWheel.tiltFwd)
		ang:RotateAroundAxis(rgt, ix.handWheel.tiltRight)
	end

	local viewOrigin = ix.handWheel.focus.viewOrigin
	local bMain = viewOrigin != nil and view.origin:DistToSqr(viewOrigin) < 4 or false
	ix.handWheel.wheel.bAcceptInput = bMain

	if (bMain) then
		local aim = util.IntersectRayWithPlane(view.origin, view.angles:Forward(), anchor, ang:Up())

		if (aim) then
			local lp = WorldToLocal(aim, ANGLE_ZERO, anchor, ang)
			ix.handWheel.wheel.aimX, ix.handWheel.wheel.aimY = lp.x / DRAW_SCALE, -lp.y / DRAW_SCALE
		else
			ix.handWheel.wheel.aimX, ix.handWheel.wheel.aimY = nil, nil
		end
	end

	vgui.Start3D2D(anchor, ang, DRAW_SCALE)
	render.DepthRange(0, 0)
	render.PushFilterMag(TEXFILTER.ANISOTROPIC)
	render.PushFilterMin(TEXFILTER.ANISOTROPIC)
	render.SuppressEngineLighting(true)
	ix.handWheel.wheel:Paint3D2D()
	render.SuppressEngineLighting(false)
	render.PopFilterMag()
	render.PopFilterMin()
	render.DepthRange(0, 1)
	vgui.End3D2D()
end)

hook.Add("CreateMove", "ixHandWheelFreeze", function(cmd)
	ix.handWheel.focus:FreezeCommand(cmd)
end)
