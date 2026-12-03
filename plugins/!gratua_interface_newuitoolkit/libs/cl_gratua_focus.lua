ix.focus = ix.focus or {}

local HOLD_GRACE = 0.22
local COVER_IN = 0.12
local COVER_OUT = 0.2
local GESTURE_BLEND = 0.3
local GESTURE_SLOT = GESTURE_SLOT_SWIM

local CAM_BACK = -1
local CAM_UP = 2
local CAM_FOV = 92
local CAM_ZNEAR = 3

local FADE_COLOR = Color(6, 5, 4)
local OPEN_SOUND = "gratua/bank/cyberpunk/ui_menu_enter.wav"
local CLOSE_SOUND = "gratua/bank/cyberpunk/ui_menu_exit.wav"

local MOVE_KEYS = bit.bor(
	IN_FORWARD,
	IN_BACK,
	IN_MOVELEFT,
	IN_MOVERIGHT,
	IN_JUMP,
	IN_DUCK,
	IN_SPEED,
	IN_WALK
)

local HEAD_BONES = {"ValveBiped.Bip01_Head1", "ValveBiped.Bip01_Neck1"}
local BONE_HIDDEN = Vector(0 / 0, 0 / 0, 0 / 0)
local BONE_DEFAULT = Vector(1, 1, 1)

local FOCUS = {}
FOCUS.__index = FOCUS

local function EyesTransform(client)
	local idx = client:LookupAttachment("eyes")
	if (idx and idx > 0) then
		local att = client:GetAttachment(idx)
		if (att) then return att.Pos, att.Ang end
	end

	return client:EyePos(), client:EyeAngles()
end

ix.focus.EyesTransform = EyesTransform

function ix.focus.New(config)
	local self = setmetatable({}, FOCUS)

	self.key = config.key
	self.sequence = config.sequence
	self.cycle = config.cycle or 0
	self.blend = config.blend or GESTURE_BLEND
	self.camBack = config.camBack or CAM_BACK
	self.camUp = config.camUp or CAM_UP
	self.fov = config.fov or CAM_FOV
	self.znear = config.znear or CAM_ZNEAR

	self.lockBody = config.lockBody == true

	self.yawLimit = config.yawLimit
	self.pitchLimit = config.pitchLimit
	self.hideHead = config.hideHead == true

	self.CanOpenExtra = config.CanOpen
	self.OnOpen = config.OnOpen
	self.OnCommit = config.OnCommit
	self.OnClosed = config.OnClosed

	self.pending = false
	self.opened = false
	self.fadeT = 0

	return self
end

function FOCUS:CanOpen()
	local client = LocalPlayer()
	if (!IsValid(client) or !client:Alive()) then return false end
	if (!client:GetCharacter()) then return false end
	if (client:GetViewEntity() != client) then return false end
	if (client.Get3D2DInteraction and IsValid(client:Get3D2DInteraction())) then return false end
	if (client.CanOverrideView and !client:CanOverrideView()) then return false end

	local current = ix.focus.current
	if (current and current != self and (current:IsOpen() or current:IsActive())) then return false end

	local wep = client:GetActiveWeapon()
	if (IsValid(wep) and wep.scope and client.IsScopeAiming and client:IsScopeAiming()) then return false end

	if (self.CanOpenExtra and self:CanOpenExtra() == false) then return false end

	return true
end

function FOCUS:IsOpen()
	return self.pending == true
end

function FOCUS:IsActive()
	return self.opened == true
end

function FOCUS:CurrentCover()
	if (self.fadePhase == "out") then return self.fadeT end
	if (self.fadePhase == "in") then return 1 - self.fadeT end

	return 0
end

function FOCUS:StartFadeOut()
	self.fadeT = self:CurrentCover()
	self.fadePhase = "out"
end

function FOCUS:Open()
	if (self.pending or !self:CanOpen()) then return end

	self.pending = true
	self.pressTime = CurTime()
	self.holdMode = false

	ix.focus.current = self

	if (self.OnOpen) then
		self:OnOpen()
	end

	self:StartFadeOut()
	surface.PlaySound(OPEN_SOUND)
end

function FOCUS:Close()
	if (!self.pending) then return end

	self.pending = false
	self:StartFadeOut()

	surface.PlaySound(CLOSE_SOUND)
end

function FOCUS:Toggle()
	if (self:IsOpen()) then
		self:Close()
	else
		self:Open()
	end
end

function FOCUS:OnButtonDown(button)
	if (button != self.key) then return end

	self:Toggle()
end

function FOCUS:StartGesture()
	local client = LocalPlayer()
	if (!IsValid(client) or !client.ApplyGestureLayer or !self.sequence) then return end

	local seq = client:LookupSequence(self.sequence)
	if (!seq or seq < 0) then return end

	client:ApplyGestureLayer(seq, false, GESTURE_SLOT, 0, self.cycle, 0)
	client:SetLayerCycle(GESTURE_SLOT, self.cycle)
	client:AddGestureWeightTween(1, GESTURE_SLOT, self.blend, "inOutSine")

	self.gestureActive = true
end

function FOCUS:StopGesture()
	local client = LocalPlayer()
	if (self.gestureActive and IsValid(client) and client.AddGestureWeightTween) then
		client:AddGestureWeightTween(0, GESTURE_SLOT, self.blend, "inOutSine")
	end

	self.gestureActive = false
end

function FOCUS:Commit()
	self.opened = self.pending

	if (self.opened) then
		local client = LocalPlayer()
		if (IsValid(client)) then
			local e = client:EyeAngles()
			self.refAng = Angle(e.p, e.y, e.r)
		end

		self:SetHeadHidden(true)
		self:StartGesture()

		if (self.OnCommit) then
			self:OnCommit()
		end
	else
		self.refAng = nil
		self:SetHeadHidden(false)
		self:StopGesture()
		self:ReleaseCurrent()
	end
end

function FOCUS:ReleaseCurrent()
	if (ix.focus.current == self) then
		ix.focus.current = nil
	end
end

function FOCUS:SetHeadHidden(bHidden)
	if (!self.hideHead) then return end
	if (bHidden == (self.headHidden == true)) then return end

	local client = LocalPlayer()
	if (!IsValid(client) or !client.ManipulateBoneScale) then return end

	for i = 1, #HEAD_BONES do
		local bone = client:LookupBone(HEAD_BONES[i])
		if (bone) then
			client:ManipulateBoneScale(bone, bHidden and BONE_HIDDEN or BONE_DEFAULT)
		end
	end

	self.headHidden = bHidden
end

function FOCUS:ClampLook(client)
	if (!self.refAng) then return end

	local camAng = client.camAng
	if (!camAng) then return end

	if (self.yawLimit) then
		local off = math.NormalizeAngle(camAng.y - self.refAng.y)
		local clamped = math.Clamp(off, -self.yawLimit, self.yawLimit)

		if (off != clamped) then
			camAng.y = math.NormalizeAngle(self.refAng.y + clamped)
		end
	end

	if (self.pitchLimit) then
		local off = math.NormalizeAngle(camAng.p - self.refAng.p)
		local clamped = math.Clamp(off, -self.pitchLimit, self.pitchLimit)

		if (off != clamped) then
			camAng.p = math.Clamp(math.NormalizeAngle(self.refAng.p + clamped), -85, 85)
		end
	end
end

function FOCUS:HardReset()
	self.pending = false
	self.opened = false
	self.fadePhase = nil
	self.fadeT = 0
	self.holdMode = false
	self.refAng = nil

	self:SetHeadHidden(false)
	self:StopGesture()
	self:ReleaseCurrent()

	if (self.OnClosed) then
		self:OnClosed()
	end
end

function FOCUS:GetView(client)
	self:ClampLook(client)

	local ePos = EyesTransform(client)
	local ang = client.camAng or client:EyeAngles()
	local origin = ePos - ang:Forward() * self.camBack + ang:Up() * self.camUp

	self.viewOrigin = origin

	return {
		origin = origin,
		angles = ang,
		fov = self.fov,
		znear = self.znear,
		drawviewer = true
	}
end

function FOCUS:Update()
	local client = LocalPlayer()
	if (!IsValid(client)) then return end

	if ((self.pending or self.opened) and !self:CanOpen()) then
		self:HardReset()
		return
	end

	if (self.pending and self.key) then
		if (!self.holdMode and input.IsKeyDown(self.key) and CurTime() - (self.pressTime or 0) > HOLD_GRACE) then
			self.holdMode = true
		end

		if (self.holdMode and !input.IsKeyDown(self.key)) then
			self:Close()
		end
	end

	local dt = FrameTime()

	if (self.fadePhase == "out") then
		self.fadeT = self.fadeT + dt / COVER_IN

		if (self.fadeT >= 1) then
			self.fadeT = 0
			self:Commit()
			self.fadePhase = "in"
		end
	elseif (self.fadePhase == "in") then
		self.fadeT = self.fadeT + dt / COVER_OUT

		if (self.fadeT >= 1) then
			self.fadeT = 0
			self.fadePhase = nil

			if (!self.opened and self.OnClosed) then
				self:OnClosed()
			end
		end
	end

	if (self.opened) then
		self:ClampLook(client)
	end

	if (self.gestureActive and client.SetLayerCycle) then
		client:SetLayerCycle(GESTURE_SLOT, self.cycle)
	end
end

function FOCUS:PaintCover()
	local cover = self:CurrentCover()
	if (cover <= 0.001) then return end

	surface.SetDrawColor(FADE_COLOR.r, FADE_COLOR.g, FADE_COLOR.b, 255 * math.Clamp(cover, 0, 1))
	surface.DrawRect(0, 0, ScrW(), ScrH())
end

function FOCUS:FreezeCommand(cmd)
	if (!self.opened) then return end

	cmd:ClearMovement()
	cmd:SetButtons(bit.band(cmd:GetButtons(), bit.bnot(MOVE_KEYS)))
	cmd:RemoveKey(IN_ATTACK)
	cmd:RemoveKey(IN_ATTACK2)

	if (self.lockBody and self.refAng) then
		cmd:SetViewAngles(self.refAng)
	end
end
