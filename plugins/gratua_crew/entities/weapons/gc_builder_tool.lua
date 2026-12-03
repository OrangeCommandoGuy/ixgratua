AddCSLuaFile()

SWEP.Base = "weapon_base"
SWEP.PrintName = "Builder Tool"
SWEP.Author = "Naast"
SWEP.Category = "[Gra'tua Cuun] Crews"
SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Slot = 5
SWEP.SlotPos = 1
SWEP.DrawAmmo = false
SWEP.DrawCrosshair = false
SWEP.UseHands = false
SWEP.ViewModel = "models/weapons/star_wars_battlefront/imp_blaster.mdl"
SWEP.WorldModel = "models/weapons/star_wars_battlefront/imp_blaster.mdl"
SWEP.ViewModelFOV = 55
SWEP.HoldType = "ar2"
SWEP.muzzleAttachmentName = "muzzle_flash"
SWEP.Primary = {ClipSize = -1, DefaultClip = -1, Automatic = true, Ammo = "none"}
SWEP.Secondary = {ClipSize = -1, DefaultClip = -1, Automatic = false, Ammo = "none"}
SWEP.WORK_INTERVAL = 0.1
SWEP.MODE_INTERVAL = 0.35

function SWEP:SetupDataTables()
	self:NetworkVar("Bool", 0, "DeconstructMode")
	self:NetworkVar("Entity", 0, "WorkTarget")
end

function SWEP:Initialize()
	self:SetHoldType(self.HoldType)

	if (SERVER) then
		self:SetDeconstructMode(false)
		self:SetWorkTarget(NULL)
	end
end

function SWEP:Deploy()
	self.lastWorkTime = CurTime()
	self.nextWorkThink = 0

	return true
end

function SWEP:PrimaryAttack()
	self:SetNextPrimaryFire(CurTime() + self.WORK_INTERVAL)
end

function SWEP:SecondaryAttack()
	self:SetNextSecondaryFire(CurTime() + self.MODE_INTERVAL)
end

function SWEP:StopBuilding()
	if (!SERVER) then return end

	local target = self:GetWorkTarget()
	if (IsValid(target) and target.StopBuilderWork) then
		target:StopBuilderWork(self.workClient or self:GetOwner())
	end

	self.workClient = nil
	self:SetWorkTarget(NULL)
	self.lastWorkTime = CurTime()
end

function SWEP:CancelBuilderPlacement()
	local owner = self:GetOwner()
	if (SERVER) then
		local session = IsValid(owner) and owner.ixPlacement
		if (session and isstring(session.id) and session.id:sub(1, 14) == "crewStructure:") then
			ix.placement:Cancel(owner)
		end
	elseif (ix.placement.GetSession) then
		local session = ix.placement.GetSession()
		if (session and session.def.inputProfile == "builder") then
			ix.placement.CancelLocal(true)
		end
	end
end

function SWEP:SwitchBuilderMode()
	if (!SERVER) then return false end

	local owner = self:GetOwner()
	local now = CurTime()
	if (!IsValid(owner) or !owner:Alive() or !owner:GetCharacter()
		or !owner:IsWepRaised() or owner:GetActiveWeapon() != self or now < (self.nextModeChange or 0)) then
		return false
	end

	self.nextModeChange = now + self.MODE_INTERVAL
	self:StopBuilding()
	self:CancelBuilderPlacement()
	self.requireRelease = true
	self:SetDeconstructMode(!self:GetDeconstructMode())

	return true
end

function SWEP:Reload()
	if (self.reloadLatched) then return end
	self.reloadLatched = true
	self:SwitchBuilderMode()
end

function SWEP:Think()
	if (CLIENT) then
		self:UpdateBuilderInput()

		return
	end

	local owner = self:GetOwner()
	local now = CurTime()
	if (IsValid(owner) and !owner:KeyDown(IN_RELOAD)) then
		self.reloadLatched = false
	end

	if (!IsValid(owner) or !owner:Alive() or !owner:GetCharacter() or owner:GetActiveWeapon() != self) then
		self:StopBuilding()

		return
	end

	if (!owner:KeyDown(IN_ATTACK)) then
		self.requireRelease = false
		self:StopBuilding()

		return
	end

	if (owner.ixPlacement or owner.ixBuilderMenu or owner:KeyDown(IN_ATTACK2)) then
		self.requireRelease = true
		self:StopBuilding()

		return
	end

	if (self.requireRelease or now < (self.nextWorkThink or 0)) then return end

	self.nextWorkThink = now + self.WORK_INTERVAL
	local delta = math.Clamp(now - (self.lastWorkTime or now), 0, self.WORK_INTERVAL)
	self.lastWorkTime = now
	local target = owner:GetEyeTrace().Entity
	if (!IsValid(target) or !target.AdvanceBuilderWork) then
		self:StopBuilding()

		return
	end

	if (self:GetWorkTarget() != target) then
		self:StopBuilding()
	end

	local ok, reason = target:AdvanceBuilderWork(owner, self, delta)
	if (!ok) then
		self:StopBuilding()
		if (reason and now >= (self.nextBuilderNotice or 0)) then
			self.nextBuilderNotice = now + 1
			owner:NotifyLocalized(reason)
		end

		return
	end

	if (IsValid(target)) then
		self.workClient = owner
		self:SetWorkTarget(target)
	end
end

function SWEP:Holster()
	self:StopBuilding()
	self:CancelBuilderPlacement()

	if (CLIENT) then
		self:CloseBuilderMenu(false)
	end

	local owner = self:GetOwner()
	if (SERVER and IsValid(owner)) then
		owner.ixBuilderMenu = nil
	end

	return true
end

function SWEP:OnRemove()
	self:Holster()
end

function SWEP:OwnerChanged()
	self:Holster()
end

if (CLIENT) then
	function SWEP:GetBuilderMuzzlePos()
		local owner = self:GetOwner()
		if (IsValid(owner) and owner == LocalPlayer() and owner:GetViewEntity() == owner
			and !owner:ShouldDrawLocalPlayer()) then
			local viewmodel = owner:GetViewModel()
			if (IsValid(viewmodel) and viewmodel:GetModel() == self.ViewModel) then
				local attachmentID = viewmodel:LookupAttachment(self.muzzleAttachmentName)
				local attachment = attachmentID > 0 and viewmodel:GetAttachment(attachmentID)

				if (attachment and isvector(attachment.Pos) and attachment.Pos:LengthSqr() > 0) then
					return attachment.Pos
				end
			end
		end

		local attachmentID = self:LookupAttachment(self.muzzleAttachmentName)
		local attachment = attachmentID > 0 and self:GetAttachment(attachmentID)

		if (attachment and isvector(attachment.Pos) and attachment.Pos:LengthSqr() > 0) then
			return attachment.Pos
		end
	end

	function SWEP:CloseBuilderMenu(select)
		if (IsValid(self.builderMenu)) then
			self.builderMenu:Finish(select == true)
		end
	end

	function SWEP:DrawWorldModel(flags)
		self:DrawModel(flags)
	end

	function SWEP:UpdateBuilderInput()
		local owner = self:GetOwner()
		if (!IsValid(owner) or owner != LocalPlayer() or !owner:Alive()
			or !owner:GetCharacter() or owner:GetActiveWeapon() != self) then
			self:CloseBuilderMenu(false)

			return
		end

		local session = ix.placement.GetSession()
		if (session and session.def.inputProfile == "builder") then
			self.requireRelease = true
		elseif (!input.IsMouseDown(MOUSE_LEFT)) then
			self.requireRelease = false
		end

		local reload = input.IsKeyDown(KEY_R)
		local secondary = input.IsMouseDown(MOUSE_RIGHT)
		local menu = IsValid(self.builderMenu)
		local blocked = !menu and ix.gratua.IsInputBlocked()
		if (!blocked and !menu and reload and !self.reloadDown and owner:IsWepRaised()) then
			local session = ix.placement.GetSession()
			if (session and session.def.inputProfile == "builder") then
				self:CloseBuilderMenu(false)
				self:CancelBuilderPlacement()
				netstream.Start("ixCrewBuilderToggle")
			end
		end

		self.reloadDown = reload
		if (!blocked and secondary and !self.secondaryDown and !menu) then
			self:CancelBuilderPlacement()
			self.builderMenu = vgui.Create("ixCrewBuilderMenu")
			self.builderMenu:Setup(self)
		end

		self.secondaryDown = secondary
	end

	local BUILDER_HUD = {
		radius = 28,
		thickness = 1.5,
		shadowOffset = 1,
		nameGap = 16,
		statusGap = 40,
		percentGap = 6,
		nameSize = 18,
		statusSize = 14,
		percentSize = 16,
		arcRotation = -90,
		readoutWidth = 300,
		acquireAlpha = 0.35,
		fadeSpeed = 14,
		trackAlpha = 0.18,
		colorRoles = {
			ink = "ink",
			track = "red",
			accent = "red",
			name = "tx",
			status = "txDim"
		}
	}

	local function BuilderHUDProgress(value, fallback)
		if (type(value) != "number" or value != value or value == math.huge or value == -math.huge) then
			return fallback or 0
		end

		return math.Clamp(value, 0, 1)
	end

	local function DrawBuilderHUD(state, target)
		local GC = ix.gratua
		local cx, cy = ScrW() * 0.5, ScrH() * 0.5
		local radius = GC.Scale(BUILDER_HUD.radius)
		local thickness = math.max(1, GC.Scale(BUILDER_HUD.thickness))
		local shadowOffset = GC.Scale(BUILDER_HUD.shadowOffset)
		local def = target:GetStructureDef()
		local nameFont = GC.GetFont("cond", BUILDER_HUD.nameSize)
		local nameText = L((def and def.name) or "structureUnknown")
		local nameWidth = GC.Scale(BUILDER_HUD.readoutWidth)

		if (state.nameText != nameText or state.nameFont != nameFont or state.nameWidth != nameWidth) then
			state.nameText, state.nameFont, state.nameWidth = nameText, nameFont, nameWidth
			state.name = GC.editor.Ellipsize(nameText, nameFont, nameWidth)
		end

		state.colors = state.colors or {}

		for role, token in pairs(BUILDER_HUD.colorRoles) do
			local base = GC.colors[token]
			local color = state.colors[role] or GC.WithAlpha(base, 0)
			color.r, color.g, color.b = base.r, base.g, base.b
			color.a = (base.a or 255) * state.alpha * (role == "track" and BUILDER_HUD.trackAlpha or 1)
			state.colors[role] = color
		end

		local colors = state.colors
		RNDX().Circle(cx + shadowOffset, cy + shadowOffset, radius * 2)
			:Outline(thickness + shadowOffset * 2):Color(colors.ink):Draw()
		RNDX().Circle(cx, cy, radius * 2)
			:Outline(thickness):Color(colors.track):Draw()

		if (state.progress > 0) then
			RNDX().Circle(cx, cy, radius * 2):Outline(thickness):Rotation(BUILDER_HUD.arcRotation)
				:StartAngle(0):EndAngle(360 * state.progress):Color(colors.accent):Draw()
		end

		GC.DrawShadowText(
			state.name,
			nameFont,
			cx,
			cy + radius + GC.Scale(BUILDER_HUD.nameGap),
			colors.name,
			colors.ink,
			shadowOffset,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_TOP
		)
		GC.DrawShadowText(
			L(state.status),
			GC.GetFont("cond", BUILDER_HUD.statusSize),
			cx,
			cy + radius + GC.Scale(BUILDER_HUD.statusGap),
			colors.status,
			colors.ink,
			shadowOffset,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_TOP
		)
		GC.DrawShadowText(
			L("crewBuilderProgress", math.floor(state.progress * 100)),
			GC.GetFont("disp", BUILDER_HUD.percentSize),
			cx,
			cy - radius - GC.Scale(BUILDER_HUD.percentGap),
			colors.accent,
			colors.ink,
			shadowOffset,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_BOTTOM
		)
	end

	function SWEP:DrawHUD()
		if (!IsValid(self)) then return end

		local client = LocalPlayer()
		local GC = ix.gratua
		if (!IsValid(client) or !GC or !RNDX or self:GetOwner() != client
			or !client:Alive() or !client:GetCharacter() or client:GetActiveWeapon() != self
			or !client:IsWepRaised() or IsValid(self.builderMenu) or IsValid(ix.gui.builderMenu)
			or ix.placement.IsPlacing() or GC.IsInputBlocked()
			or hook.Run("ShouldDrawWeaponHUD", client) == false) then
			self.builderHUD = nil

			return
		end

		local target = client:GetEyeTrace().Entity
		if (!IsValid(target) or !target.GetConstructionProgress or !target.GetDemolitionProgress
			or !target.GetStructureDef or !target.IsBlueprint) then
			self.builderHUD = nil

			return
		end

		local state = self.builderHUD or {}
		self.builderHUD = state
		local frame = FrameNumber()

		if (state.target != target or state.frame != frame) then
			if (state.target != target) then
				state.alpha = BUILDER_HUD.acquireAlpha
			else
				local fraction = 1 - math.exp(-BUILDER_HUD.fadeSpeed * math.max(0, FrameTime()))
				state.alpha = Lerp(fraction, state.alpha, 1)
			end

			state.target, state.frame = target, frame
			local rawConstruction = BuilderHUDProgress(target:GetConstructionProgress())
			local rawDemolition = BuilderHUDProgress(target:GetDemolitionProgress())
			local construction, demolition = rawConstruction, rawDemolition

			if (target.GetBuilderVisualProgress) then
				construction, demolition = target:GetBuilderVisualProgress()
				construction = BuilderHUDProgress(construction, rawConstruction)
				demolition = BuilderHUDProgress(demolition, rawDemolition)
			end

			state.progress = construction
			state.status = "crewBuilderHUDConstruction"

			if (rawDemolition > 0) then
				state.progress = demolition
				state.status = "crewBuilderHUDDemolition"
			elseif (!target:IsBlueprint() and rawConstruction >= 1) then
				state.status = "crewBuilderHUDComplete"
			end
		end

		DrawBuilderHUD(state, target)
	end

	function SWEP:DrawWeaponSelection(x, y, width, height)
		ix.gratua.DrawText(
			L("crewBuilderTool"),
			ix.gratua.GetFont("label", 20),
			x + width * 0.5,
			y + height * 0.5,
			ix.gratua.colors.tx,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end
end
