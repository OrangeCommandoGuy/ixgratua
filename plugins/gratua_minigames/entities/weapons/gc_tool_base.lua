AddCSLuaFile()

SWEP.PrintName = "Инструмент"
SWEP.Author = "Naast"
SWEP.Category = "[Gra'tua Cuun]"
SWEP.Spawnable = false
SWEP.AdminOnly = true

SWEP.Slot = 1
SWEP.SlotPos = 0
SWEP.DrawAmmo = false
SWEP.DrawCrosshair = true

SWEP.ViewModel = "models/weapons/c_grenade.mdl"
SWEP.WorldModel = "models/weapons/w_grenade.mdl"
SWEP.ShowViewModel = false
SWEP.DrawViewModel = false
SWEP.ShowWorldModel = false
SWEP.UseHands = true
SWEP.HoldType = "pistol"

SWEP.Primary = {ClipSize = -1, DefaultClip = -1, Automatic = false, Ammo = ""}
SWEP.Secondary = {ClipSize = -1, DefaultClip = -1, Automatic = false, Ammo = ""}

SWEP.WElements = {}

SWEP.RANGE = 130
SWEP.ScreenElement = false
SWEP.SCREEN_POS = Vector(0, 0, 24)
SWEP.SCREEN_ANG = Angle(180, 90, -90)
SWEP.SCREEN_RES = 0.01
SWEP.CAM_DIST = 26
SWEP.CAM_FOV = 50
SWEP.CAM_POS_OFFSET = Vector(0, 0, 0)
SWEP.CAM_ANG_OFFSET = Angle(0, 0, 0)
SWEP.SCREEN_SMOOTH = 0.14
SWEP.SCREEN_MAXSPEED = 90
SWEP.SCREEN_MAXSPEED_ANG = 360
SWEP.BLEND = 0.5
SWEP.CAM_ID = "ixToolCam"

SWEP.MinigameHook = "GetToolMinigame"
SWEP.AllowedGames = false
SWEP.ForceSequence = false

SWEP.sndDraw = false
SWEP.sndDetectLoop = false
SWEP.sndMiss = false
SWEP.sndFireLoop = false
SWEP.sndSplineLoop = false
SWEP.FireGlow = 0.9

SWEP.BeamFx = false
SWEP.MuzzleOffset = Vector(0, 0, 0)
SWEP.MuzzleAnchor = false
SWEP.MuzzleElement = false
SWEP.BeamColorHot = Color(120, 225, 255)
SWEP.BeamColorCold = Color(255, 140, 60)
SWEP.BeamWidth = 2.2

function SWEP:CanRunGame(id)
	return ix.minigame:ToolAllows(self.AllowedGames, id)
end

function SWEP:IsToolTarget(ent)
	return IsValid(ent) and ent.minigameType != nil and self:CanRunGame(ent.minigameType)
end

if (SERVER) then
	function SWEP:MgSound(name)
		self:EmitSound(name)
	end

	function SWEP:MgLoop(name, bOn)
		self.mgLoops = self.mgLoops or {}
		local patch = self.mgLoops[name]

		if (bOn) then
			if (patch) then return end
			patch = CreateSound(self, name)
			self.mgLoops[name] = patch
			if (patch) then
				patch:Play()
			end
		elseif (patch) then
			patch:Stop()
			self.mgLoops[name] = nil
		end
	end

	function SWEP:MgStopAllLoops()
		if (!self.mgLoops) then return end

		for _, patch in pairs(self.mgLoops) do
			if (patch) then
				patch:Stop()
			end
		end

		self.mgLoops = {}
	end

	function SWEP:SetCut(level, target)
		level = tonumber(level) or 0

		self:SetNWInt("gcCutLevel", level)
		if (level == 0) then
			self:SetNWEntity("gcCutTarget", NULL)
		elseif (IsValid(target)) then
			self:SetNWEntity("gcCutTarget", target)
		end

		if (isstring(self.sndFireLoop)) then
			self:MgLoop(self.sndFireLoop, level >= 1)
		end

		if (isstring(self.sndSplineLoop)) then
			self:MgLoop(self.sndSplineLoop, level >= 2)
		end
	end

	function SWEP:StopCut()
		self:SetNWInt("gcCutLevel", 0)
		self:SetNWEntity("gcCutTarget", NULL)
		self:SetNWFloat("gcCutU", 0)
		self:SetNWFloat("gcCutV", 0)
		self:MgStopAllLoops()
	end

	function SWEP:SetDeconstruct(progress)
		local node = self:GetNWEntity("gcCutTarget")
		if (IsValid(node)) then
			node:SetNWFloat("gcDeconstruct", math.Clamp(tonumber(progress) or 0, 0, 1))
		end
	end

	netstream.Hook("ixGCMG_Cut", function(client, level, target)
		if (!IsValid(client) or !client:HasMiniGame()) then return end

		local wep = client:GetActiveWeapon()
		if (!IsValid(wep) or !wep.SetCut) then return end

		if (!IsValid(target) or !wep:IsToolTarget(target)
			or client:GetPos():Distance(target:GetPos()) > wep.RANGE * 2) then
			target = nil
		end

		wep:SetCut(math.Clamp(tonumber(level) or 0, 0, 2), target)
	end)

	netstream.Hook("ixGCMG_CutPos", function(client, u, v, progress)
		if (!IsValid(client) or !client:HasMiniGame()) then return end

		local wep = client:GetActiveWeapon()
		if (!IsValid(wep) or !wep.SetDeconstruct) then return end

		wep:SetNWFloat("gcCutU", math.Clamp(tonumber(u) or 0.5, 0, 1))
		wep:SetNWFloat("gcCutV", math.Clamp(tonumber(v) or 0.5, 0, 1))
		wep:SetDeconstruct(progress)
	end)
end

function SWEP:Initialize()
	self:SetHoldType(self.HoldType or "pistol")

	if (CLIENT) then
		self:CreateModels(self.WElements)
	end
end

function SWEP:Deploy()
	if (CLIENT) then
		self:CreateModels(self.WElements)
	elseif (SERVER and isstring(self.sndDraw)) then
		self:MgSound(self.sndDraw)
	end

	return true
end

function SWEP:SecondaryAttack()
end

function SWEP:PrimaryAttack()
	self:SetNextPrimaryFire(CurTime() + 0.5)

	if (CLIENT) then return end

	local owner = self:GetOwner()
	if (!IsValid(owner) or owner:HasMiniGame()) then return end

	local tr = owner:GetEyeTrace()
	local target = tr.Entity
	local valid = tr.Hit and tr.HitPos:Distance(owner:EyePos()) <= self.RANGE
		and IsValid(target) and !target:IsWorld()

	if (!valid) then
		if (isstring(self.sndMiss)) then
			self:MgSound(self.sndMiss)
		end
		return
	end

	local data = self.MinigameHook and hook.Run(self.MinigameHook, owner, target, self) or nil
	local id = data and data.id

	if (!id or !ix.minigame:Get(id) or !self:CanRunGame(id)) then
		if (isstring(self.sndMiss)) then
			self:MgSound(self.sndMiss)
		end
		return
	end

	if (!ix.minigame:Start(owner, id, data and data.onSuccess, data and data.onFail, data and data.context)) then
		if (data and data.onFail) then
			data.onFail()
		end
		return
	end

	netstream.Start(owner, "ixGCMG_Open3D2D", id, target, data and data.context)
end

function SWEP:Holster()
	if (CLIENT) then
		self:EndMinigame()
	elseif (SERVER) then
		self:StopCut()

		self:LeaveToolSequence()

		local owner = self:GetOwner()
		if (IsValid(owner) and owner:HasMiniGame()) then
			ix.minigame:Resolve(owner, false)
		end
	end

	return true
end

function SWEP:OnRemove()
	if (CLIENT) then
		self:EndMinigame()
	elseif (SERVER) then
		self:StopCut()
		self:LeaveToolSequence()
	end
end

function SWEP:EnterToolSequence(time)
	if (!SERVER or !isstring(self.ForceSequence)) then return end

	local owner = self:GetOwner()
	if (!IsValid(owner) or !owner.ForceSequence) then return end
	if (owner:LookupSequence(self.ForceSequence) <= 0) then return end

	owner:ForceSequence(self.ForceSequence, nil, time, true)
	self.ixSeqForced = true
end

function SWEP:LeaveToolSequence()
	if (!SERVER or !self.ixSeqForced) then return end
	self.ixSeqForced = nil

	local owner = self:GetOwner()
	if (IsValid(owner) and owner.LeaveSequence) then
		owner:LeaveSequence()
	end
end

if (SERVER) then return end

SWEP.wRenderOrder = nil

function SWEP:DrawWorldModel()
	if (self.ShowWorldModel == nil or self.ShowWorldModel) then
		self:DrawModel()
	end

	self.fireGlow = Lerp(FrameTime() * 10, self.fireGlow or 0, (self:GetNWInt("gcCutLevel", 0) > 0) and 1 or 0)

	if (!self.WElements) then return end

	if (!self.wRenderOrder) then
		self.wRenderOrder = {}

		for k, v in pairs(self.WElements) do
			if (v.type == "Model") then
				table.insert(self.wRenderOrder, 1, k)
			elseif (v.type == "Sprite" or v.type == "Quad") then
				table.insert(self.wRenderOrder, k)
			end
		end
	end

	local bone_ent
	if (IsValid(self.Owner)) then
		bone_ent = self.Owner
	else
		bone_ent = self
	end

	for _, name in pairs(self.wRenderOrder) do
		local v = self.WElements[name]
		if (!v) then
			self.wRenderOrder = nil

			break
		end

		if (v.hide) then continue end

		local pos, ang

		if (v.bone) then
			pos, ang = self:GetBoneOrientation(self.WElements, v, bone_ent)
		else
			pos, ang = self:GetBoneOrientation(self.WElements, v, bone_ent, "ValveBiped.Bip01_R_Hand")
		end

		if (!pos) then continue end

		local model = v.modelEnt
		local sprite = v.spriteMaterial

		if (v.type == "Model" and IsValid(model)) then
			model:SetPos(pos + ang:Forward() * v.pos.x + ang:Right() * v.pos.y + ang:Up() * v.pos.z)
			ang:RotateAroundAxis(ang:Up(), v.angle.y)
			ang:RotateAroundAxis(ang:Right(), v.angle.p)
			ang:RotateAroundAxis(ang:Forward(), v.angle.r)

			model:SetAngles(ang)
			local matrix = Matrix()
			matrix:Scale(v.size)
			model:EnableMatrix("RenderMultiply", matrix)

			if (v.material == "") then
				model:SetMaterial("")
			elseif (model:GetMaterial() != v.material) then
				model:SetMaterial(v.material)
			end

			if (v.skin and v.skin != model:GetSkin()) then
				model:SetSkin(v.skin)
			end

			if (v.bodygroup) then
				for bgK, bgV in pairs(v.bodygroup) do
					if (model:GetBodygroup(bgK) != bgV) then
						model:SetBodygroup(bgK, bgV)
					end
				end
			end

			if (v.surpresslightning) then
				render.SuppressEngineLighting(true)
			end

			render.SetColorModulation(v.color.r / 255, v.color.g / 255, v.color.b / 255)
			render.SetBlend(v.color.a / 255)
			model:DrawModel()
			render.SetBlend(1)
			render.SetColorModulation(1, 1, 1)

			if (v.surpresslightning) then
				render.SuppressEngineLighting(false)
			end
		elseif (v.type == "Sprite" and sprite) then
			local drawpos = pos + ang:Forward() * v.pos.x + ang:Right() * v.pos.y + ang:Up() * v.pos.z
			render.SetMaterial(sprite)

			local fg = self.fireGlow or 0
			if (fg > 0.001) then
				local sw = 1 + fg * self.FireGlow
				local c = v.color
				render.DrawSprite(drawpos, v.size.x * sw, v.size.y * sw,
					Color(c.r, c.g, c.b, math.min(255, c.a + fg * 110)))
			else
				render.DrawSprite(drawpos, v.size.x, v.size.y, v.color)
			end
		elseif (v.type == "Quad" and v.draw_func) then
			local drawpos = pos + ang:Forward() * v.pos.x + ang:Right() * v.pos.y + ang:Up() * v.pos.z
			ang:RotateAroundAxis(ang:Up(), v.angle.y)
			ang:RotateAroundAxis(ang:Right(), v.angle.p)
			ang:RotateAroundAxis(ang:Forward(), v.angle.r)

			cam.Start3D2D(drawpos, ang, v.size)
				v.draw_func(self)
			cam.End3D2D()
		end
	end

end

function SWEP:DrawScreen()
	if (!self.mgActive or !IsValid(self.mgDevice)) then return end

	local centre, sang = self:GetScreen()
	if (!centre) then return end

	local w, h = self.mgDevice.device:GetSize()
	local origin = centre - sang:Forward() * (w * self.SCREEN_RES * 0.5) + sang:Right() * (h * self.SCREEN_RES * 0.5)
	self.mgDevice:Render3D2D(origin, sang, self.SCREEN_RES)
end

function SWEP:GetBoneOrientation(basetab, tab, ent, bone_override)
	local bone, pos, ang

	if (tab.rel and tab.rel != "") then
		local v = basetab[tab.rel]
		if (!v) then return end

		pos, ang = self:GetBoneOrientation(basetab, v, ent)
		if (!pos) then return end

		pos = pos + ang:Forward() * v.pos.x + ang:Right() * v.pos.y + ang:Up() * v.pos.z
		ang:RotateAroundAxis(ang:Up(), v.angle.y)
		ang:RotateAroundAxis(ang:Right(), v.angle.p)
		ang:RotateAroundAxis(ang:Forward(), v.angle.r)
	else
		bone = ent:LookupBone(bone_override or tab.bone)
		if (!bone) then return end

		pos, ang = Vector(0, 0, 0), Angle(0, 0, 0)
		local m = ent:GetBoneMatrix(bone)
		if (m) then
			pos, ang = m:GetTranslation(), m:GetAngles()
		end

		if (IsValid(self.Owner) and self.Owner:IsPlayer() and
			ent == self.Owner:GetViewModel() and self.ViewModelFlip) then
			ang.r = -ang.r
		end
	end

	return pos, ang
end

function SWEP:CreateModels(tab)
	if (!tab) then return end

	for _, v in pairs(tab) do
		if (v.type == "Model" and v.model and v.model != "" and (!IsValid(v.modelEnt) or v.createdModel != v.model) and
				string.find(v.model, ".mdl") and file.Exists(v.model, "GAME")) then
			v.modelEnt = ClientsideModel(v.model, RENDER_GROUP_VIEW_MODEL_OPAQUE)
			if (IsValid(v.modelEnt)) then
				v.modelEnt:SetPos(self:GetPos())
				v.modelEnt:SetAngles(self:GetAngles())
				v.modelEnt:SetParent(self)
				v.modelEnt:SetNoDraw(true)
				v.createdModel = v.model
			else
				v.modelEnt = nil
			end
		elseif (v.type == "Sprite" and v.sprite and v.sprite != "" and (!v.spriteMaterial or v.createdSprite != v.sprite)
			and file.Exists("materials/"..v.sprite..".vmt", "GAME")) then
			local name = v.sprite.."-"
			local params = {["$basetexture"] = v.sprite}

			local tocheck = {"nocull", "additive", "vertexalpha", "vertexcolor", "ignorez"}
			for _, j in pairs(tocheck) do
				if (v[j]) then
					params["$"..j] = 1
					name = name.."1"
				else
					name = name.."0"
				end
			end

			v.createdSprite = v.sprite
			v.spriteMaterial = CreateMaterial(name, "UnlitGeneric", params)
		end
	end
end

function SWEP:ScreenPlane()
	local el = self.ScreenElement and self.WElements and self.WElements[self.ScreenElement]
	if (!el) then return end

	local owner = self:GetOwner()
	local bone_ent = IsValid(owner) and owner or self

	local pos, ang = self:GetBoneOrientation(self.WElements, el, bone_ent)
	if (!pos) then return end

	pos = pos + ang:Forward() * el.pos.x + ang:Right() * el.pos.y + ang:Up() * el.pos.z
	ang:RotateAroundAxis(ang:Up(), el.angle.y)
	ang:RotateAroundAxis(ang:Right(), el.angle.p)
	ang:RotateAroundAxis(ang:Forward(), el.angle.r)

	local centre = pos + ang:Forward() * self.SCREEN_POS.x + ang:Right() * self.SCREEN_POS.y + ang:Up() * self.SCREEN_POS.z
	ang:RotateAroundAxis(ang:Up(), self.SCREEN_ANG.y)
	ang:RotateAroundAxis(ang:Right(), self.SCREEN_ANG.p)
	ang:RotateAroundAxis(ang:Forward(), self.SCREEN_ANG.r)

	return centre, ang
end

function SWEP:UpdateScreen()
	if (self.smFrame == FrameNumber()) then return end
	self.smFrame = FrameNumber()

	local c, a = self:ScreenPlane()
	if (!c) then return end

	if (!self.smCentre) then
		self.smCentre, self.smAng = c, a
		self.smVel, self.smVelAng = Vector(0, 0, 0), Angle(0, 0, 0)
		return
	end

	local ft = FrameTime()
	self.smCentre, self.smVel = ix.camera.SmoothDampVector(
		self.smCentre,
		c,
		self.smVel,
		self.SCREEN_SMOOTH,
		self.SCREEN_MAXSPEED,
		ft
	)
	self.smAng, self.smVelAng = ix.camera.SmoothDampAngle(
		self.smAng,
		a,
		self.smVelAng,
		self.SCREEN_SMOOTH,
		self.SCREEN_MAXSPEED_ANG,
		ft
	)
end

function SWEP:GetScreen()
	if (self.smCentre) then
		return self.smCentre, self.smAng
	end
	return self:ScreenPlane()
end

function SWEP:Open3D2D(id, target, context)
	self:EndMinigame()

	self.mgDevice = vgui.Create("ixGCMGDevice")
	if (!IsValid(self.mgDevice)) then
		self:EndMinigame()
		return
	end

	self.mgDevice:PresentHosted(self)
	self.mgDevice:LoadGame(id, context)

	if (!IsValid(self.mgDevice)) then return end

	self.mgActive = true
	self.mgTarget = target

	ix.capture:Play({
		id = self.CAM_ID,
		mode = "fixed",
		originFn = function()
			if (!IsValid(self)) then return end
			local c, a = self:GetScreen()
			if (!c) then return end
			return c + a:Up() * self.CAM_DIST
				+ a:Forward() * self.CAM_POS_OFFSET.x + a:Right() * self.CAM_POS_OFFSET.y + a:Up() * self.CAM_POS_OFFSET.z
		end,
		focusFn = function()
			if (!IsValid(self)) then return end
			return (self:GetScreen())
		end,
		fov = self.CAM_FOV,
		angOffset = self.CAM_ANG_OFFSET,
		posSettle = 0.03,
		aimSettle = 0.03,
		blendIn = self.BLEND,
		blendOut = self.BLEND,
		priority = 50,
		parallax = 1
	})

	gui.EnableScreenClicker(true)

end

function SWEP:EndMinigame()
	if (!self.mgDevice and !self.mgActive) then return end

	self.mgActive = false
	self.mgTarget = nil
	gui.EnableScreenClicker(false)
	ix.capture:Stop(self.CAM_ID)

	self.smCentre, self.smAng, self.smVel, self.smVelAng = nil, nil, nil, nil

	local device = self.mgDevice
	self.mgDevice = nil

	if (IsValid(device)) then
		device.host = nil
		device.closing = true
		timer.Simple(self.BLEND + 0.05, function()
			if (IsValid(device)) then
				device:Remove()
			end
		end)
	end
end

function SWEP:Reload()
	if (IsValid(self.mgDevice) and !self.mgDevice.resolved) then
		netstream.Start("ixGCMG_Exit")
	end
end

function SWEP:Think()
	if (SERVER) then
		self:ServerDetect()
		return
	end

	if (!self.mgActive) then return end

	self:UpdateScreen()

	local owner = self:GetOwner()
	if (!IsValid(owner)) then return end

	if (IsValid(self.mgTarget) and owner:GetPos():Distance(self.mgTarget:GetPos()) > self.RANGE * 2) then
		netstream.Start("ixGCMG_Exit")
		self:EndMinigame()
	end
end

function SWEP:ServerDetect()
	if (!isstring(self.sndDetectLoop) or self.sndDetectLoop == "") then return end
	if (CurTime() < (self.nextDetectScan or 0)) then return end
	self.nextDetectScan = CurTime() + 0.3

	local owner = self:GetOwner()
	local near = false

	if (IsValid(owner) and !owner:HasMiniGame()) then
		for _, e in ipairs(ents.FindInSphere(owner:GetPos(), self.RANGE)) do
			if (self:IsToolTarget(e)) then
				near = true

				break
			end
		end
	end

	self:MgLoop(self.sndDetectLoop, near)
end

function SWEP:MuzzleTransform()
	local name = self.MuzzleElement or self.ScreenElement
	local el = name and self.WElements and self.WElements[name]
	if (!el) then return end

	local owner = self:GetOwner()
	local pos, ang = self:GetBoneOrientation(self.WElements, el, IsValid(owner) and owner or self)
	if (!pos) then return end

	pos = pos + ang:Forward() * el.pos.x + ang:Right() * el.pos.y + ang:Up() * el.pos.z

	local elAng = el.angle or angle_zero
	ang:RotateAroundAxis(ang:Up(), elAng.y)
	ang:RotateAroundAxis(ang:Right(), elAng.p)
	ang:RotateAroundAxis(ang:Forward(), elAng.r)

	local mo = self:ResolveMuzzleOffset(el)
	return pos + ang:Forward() * mo.x + ang:Right() * mo.y + ang:Up() * mo.z, ang:Forward()
end

function SWEP:ResolveMuzzleOffset(el)
	local anchor = self.MuzzleAnchor

	if (!istable(anchor) or !el or !IsValid(el.modelEnt)) then
		return self.MuzzleOffset
	end

	local mins, maxs = el.modelEnt:GetRenderBounds()
	local size = isvector(el.size) and el.size or Vector(1, 1, 1)

	local function At(lo, hi, frac)
		return lo + (hi - lo) * (tonumber(frac) or 0.5)
	end

	return Vector(
		At(mins.x, maxs.x, anchor.x) * size.x,
		-At(mins.y, maxs.y, anchor.y) * size.y,
		At(mins.z, maxs.z, anchor.z) * size.z
	)
end
