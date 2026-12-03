local Vector = Vector
local Angle = Angle
local LocalPlayer = LocalPlayer
local IsValid = IsValid
local input_SetCursorPos = input.SetCursorPos
local ScrW = ScrW
local ScrH = ScrH
local math_Clamp = math.Clamp
local input_IsKeyDown = input.IsKeyDown
local RealTime = RealTime
local input_GetCursorPos = input.GetCursorPos
local FrameTime = FrameTime
local hook_Add = hook.Add

ix.cinematic = ix.cinematic or {}
ix.cinematic.flycam = ix.cinematic.flycam or {}

ix.cinematic.flycam.active = ix.cinematic.flycam.active or false
ix.cinematic.flycam.pos = ix.cinematic.flycam.pos or Vector()
ix.cinematic.flycam.ang = ix.cinematic.flycam.ang or Angle()
ix.cinematic.flycam.fov = ix.cinematic.flycam.fov or 75
ix.cinematic.flycam.speed = ix.cinematic.flycam.speed or 600
ix.cinematic.flycam.looking = false
ix.cinematic.flycam.lookKey = KEY_LALT

local LOOK_TAP = 0.2

function ix.cinematic.flycam:IsActive() return self.active end

function ix.cinematic.flycam:IsLooking() return self.looking end

function ix.cinematic.flycam:Activate()
	local ply = LocalPlayer()
	if (IsValid(ply)) then
		self.pos = ply:EyePos()
		self.ang = Angle(ply:EyeAngles().p, ply:EyeAngles().y, 0)
	end

	self.fov = 75
	self.active = true
	self:ResetLook()
end

function ix.cinematic.flycam:Deactivate()
	self.active = false
	self:ResetLook()
end

function ix.cinematic.flycam:ResetLook()
	self.looking = false
	self.lookLatched = false
	self._lookDown = false
	self._lookConsumed = false
end

function ix.cinematic.flycam:SetLooking(b)
	if (b == self.looking) then return end

	self.looking = b

	if (b) then
		input_SetCursorPos(ScrW() * 0.5, ScrH() * 0.5)
	end
end

function ix.cinematic.flycam:GetTransform()
	return Vector(self.pos), Angle(self.ang), self.fov
end

function ix.cinematic.flycam:GetView()
	return {
		origin = Vector(self.pos),
		angles = Angle(self.ang),
		fov = self.fov,
		drawviewer = true
	}
end

function ix.cinematic.flycam:AdjustFOV(delta)
	self.fov = math_Clamp(self.fov + delta, 5, 140)
end

function ix.cinematic.flycam:Update()
	if (!self.active) then return end

	local cx, cy = ScrW() * 0.5, ScrH() * 0.5

	local down = input_IsKeyDown(self.lookKey)
	if (down and !self._lookDown) then
		if (self.looking and self.lookLatched) then
			self:SetLooking(false)
			self._lookConsumed = true
		else
			self:SetLooking(true)
			self.lookLatched = false
			self._lookPressT = RealTime()
			self._lookConsumed = false
		end
	elseif (!down and self._lookDown) then
		if (!self._lookConsumed) then
			if (RealTime() - (self._lookPressT or 0) <= LOOK_TAP) then
				self.lookLatched = true
			else
				self:SetLooking(false)
			end
		end

		self._lookConsumed = false
	end

	self._lookDown = down

	if (!self.looking) then return end

	local mx, my = input_GetCursorPos()
	local sens = 0.022
	self.ang.y = self.ang.y - (mx - cx) * sens
	self.ang.p = math_Clamp(self.ang.p + (my - cy) * sens, -89, 89)
	self.ang.r = 0
	input_SetCursorPos(cx, cy)

	local spd = self.speed * FrameTime()

	if (input_IsKeyDown(KEY_LSHIFT)) then
		spd = spd * 3
	end

	if (input_IsKeyDown(KEY_LCONTROL)) then
		spd = spd * 0.25
	end

	local fwd, right = self.ang:Forward(), self.ang:Right()

	if (input_IsKeyDown(KEY_W)) then
		self.pos = self.pos + fwd * spd
	end

	if (input_IsKeyDown(KEY_S)) then
		self.pos = self.pos - fwd * spd
	end

	if (input_IsKeyDown(KEY_A)) then
		self.pos = self.pos - right * spd
	end

	if (input_IsKeyDown(KEY_D)) then
		self.pos = self.pos + right * spd
	end

	if (input_IsKeyDown(KEY_E)) then
		self.pos = self.pos + Vector(0, 0, spd)
	end

	if (input_IsKeyDown(KEY_Q)) then
		self.pos = self.pos - Vector(0, 0, spd)
	end
end

hook_Add("Think", "ixCinematicFlycam", function()
	if (ix.cinematic.flycam.active) then
		ix.cinematic.flycam:Update()
	end
end)
