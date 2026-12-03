include("shared.lua")

netstream.Hook("ixGcRecoil", function(pitch, yaw)
	local ply = LocalPlayer()

	if (IsValid(ply) and ply.AddLookPunch) then
		ply:AddLookPunch(pitch, yaw)
	end
end)

function SWEP:GetBoneOrientation(basetab, tab, ent, boneOverride)
	return ix.wepModel.GetBoneOrientation(self, basetab, tab, ent, boneOverride)
end

function SWEP:DrawWorldModel()
	ix.wepModel.DrawWorldModel(self)

	ix.wepModel.DrawDual(self)
end

function SWEP:OnDrawWM()
end

function SWEP:CreateModels(tab)
	ix.wepModel.CreateModels(self, tab)
end

function SWEP:UpdateBonePositions(vm)
	ix.wepModel.UpdateBonePositions(self, vm)
end

function SWEP:ResetBonePositions(vm)
	ix.wepModel.ResetBonePositions(vm)
end

local chargeWhines = {}

hook.Add("Think", "ixGcChargeWhineCleanup", function()
	for wep, snd in pairs(chargeWhines) do
		if (!IsValid(wep) or !wep.GetCharging or !wep:GetCharging()) then
			if (snd) then
				snd:Stop()
			end
			chargeWhines[wep] = nil
		end
	end
end)

function SWEP:GetChargeFrac()
	if (!self.charge or !self:GetCharging()) then return 0 end

	return math.Clamp((CurTime() - self:GetChargeStart()) / (self.charge.time or 1), 0, 1)
end

function SWEP:UpdateChargeWhine(frac)
	if (!self.charge or !self.charge.sound) then return end

	local snd = chargeWhines[self]
	if (!snd) then
		snd = CreateSound(self, self.charge.sound)
		if (!snd) then return end

		snd:PlayEx(0.55, 80)
		chargeWhines[self] = snd
	end

	snd:ChangePitch(80 + 80 * frac, 0.05)
	snd:ChangeVolume(0.5 + 0.45 * frac, 0.05)
end

function SWEP:OnRemove()
	local snd = chargeWhines[self]
	if (snd) then
		snd:Stop()
		chargeWhines[self] = nil
	end

	ix.wepModel.RemoveOffhand(self)
end

hook.Add("PostDrawTranslucentRenderables", "ixGcChargeFX", function(bDepth, bSky)
	if (bDepth or bSky or !ix.fx) then return end

	for _, client in ipairs(player.GetAll()) do
		local wep = client:GetActiveWeapon()
		if (IsValid(wep) and wep.DrawChargeFX and wep.charge and wep.GetCharging and wep:GetCharging()) then
			wep:DrawChargeFX()
		end
	end
end)

function SWEP:DrawChargeFX()
	local frac = self:GetChargeFrac()
	local muzzle = self:GetMuzzlePos()
	local c = self:GetBoltColor()
	local col = ix.fx.ToColor(c)

	local grow = ix.fx.Smooth(frac)
	local pulse = 0.82 + 0.18 * math.sin(CurTime() * 18)

	ix.fx.PushAdd()
	ix.fx.Glow(muzzle, (10 + 36 * grow) * pulse, ColorAlpha(col, 70 + 185 * frac))

	ix.fx.Glow(muzzle, (4 + 15 * grow) * pulse, ColorAlpha(ix.fx.Hot(col, 0.7), 110 + 145 * frac))

	ix.fx.Glow(muzzle, (1.5 + 5 * grow) * pulse, ColorAlpha(color_white, 120 + 135 * frac))
	ix.fx.PopAdd()

	if ((self.nextChargeMote or 0) < CurTime()) then
		self.nextChargeMote = CurTime() + 0.03
		ix.fx.ChargeMotes(muzzle, Lerp(frac, 48, 16), col, 1 + math.floor(frac * 3))
	end

	ix.fx.Light(ix.fx.EntityLightKey(self:EntIndex(), ix.fx.LIGHT_CHARGE), muzzle, c,
		60 + 130 * frac, 1 + 2 * frac, 0.08)

	self:UpdateChargeWhine(frac)
end

function SWEP:AdjustMouseSensitivity()
	if (!self:IsAiming()) then return 1 end

	if (self.scope) then
		return math.Clamp((self.scopeFOV or 30) / 75, 0.1, 1)
	end

	return 1 / (self.magnification or 1)
end

function SWEP:DoDrawCrosshair(x, y)
	if (self.scope and self:IsAiming()) then return true end
	if (ix.gcReticle) then
		ix.gcReticle.Draw(self)
	end

	return true
end

function SWEP:TranslateFOV(fov)
	if (!self.scope) then return fov end

	if (self.viewScoped != nil) then
		return self.viewScoped and (self.scopeFOV or 30) or fov
	end

	return self:IsAiming() and (self.scopeFOV or 30) or fov
end

function SWEP:PreDrawViewModel(vm, weapon, client)
	if (self.scope and self.scopeHideViewModel and self:IsAiming()) then
		return true
	end
end

local function FilledCircle(cx, cy, r, segs)
	local poly = {{x = cx, y = cy}}
	for i = 0, segs do
		local a = (i / segs) * math.pi * 2
		poly[#poly + 1] = {x = cx + math.cos(a) * r, y = cy + math.sin(a) * r}
	end

	surface.DrawPoly(poly)
end

function SWEP:DrawScope()
	local w, h = ScrW(), ScrH()
	local cx, cy = w * 0.5, h * 0.5
	local r = math.min(w, h) * 0.46

	render.ClearStencil()
	render.SetStencilEnable(true)
	render.SetStencilWriteMask(0xFF)
	render.SetStencilTestMask(0xFF)
	render.SetStencilReferenceValue(1)
	render.SetStencilFailOperation(STENCIL_KEEP)
	render.SetStencilZFailOperation(STENCIL_KEEP)
	render.SetStencilPassOperation(STENCIL_REPLACE)
	render.SetStencilCompareFunction(STENCIL_ALWAYS)

	render.OverrideColorWriteEnable(true, false)
	draw.NoTexture()
	surface.SetDrawColor(255, 255, 255, 255)
	FilledCircle(cx, cy, r, 96)
	render.OverrideColorWriteEnable(false)

	render.SetStencilCompareFunction(STENCIL_NOTEQUAL)
	surface.SetDrawColor(6, 7, 9, 235)
	surface.DrawRect(0, 0, w, h)

	render.SetStencilEnable(false)

	surface.DrawCircle(cx, cy, r, 0, 0, 0, 255)
	surface.DrawCircle(cx, cy, r - 2, 0, 0, 0, 160)

	surface.SetDrawColor(0, 0, 0, 210)
	surface.DrawLine(cx, cy - r, cx, cy - 16)
	surface.DrawLine(cx, cy + 16, cx, cy + r)
	surface.DrawLine(cx - r, cy, cx - 16, cy)
	surface.DrawLine(cx + 16, cy, cx + r, cy)

	surface.SetDrawColor(255, 60, 50, 230)
	surface.DrawRect(cx - 1, cy - 1, 2, 2)
end

function SWEP:DrawHUD()
end
