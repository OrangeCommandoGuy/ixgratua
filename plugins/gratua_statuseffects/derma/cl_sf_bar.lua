DEFINE_BASECLASS("ix3D2DObject")
local PANEL = {}

local blackColor = Color(30, 30, 30, 225)
local mainColor = Color(223, 62, 50, 225)
local backColor = Color(201, 50, 35, 175)
local blackColorOpaque = Color(30, 30, 30, 255)

function PANEL:Init()
	self:Initialize()
end

function PANEL:AddStatusIcon(iconPath, status, dL, dT, dR, dB)
	local effIcon = self.effectIcons[status:GetUniqueID()]
	if (effIcon and IsValid(effIcon)) then
		effIcon:Remove()
	end

	local icon = self:Add("Panel")
	icon:Dock(LEFT)
	icon:SetWide(self:GetTall())
	icon:DockMargin(dL or 64, dT or 0, dR or 0, dB or 0)
	icon.currentValue = 1
	icon.iconPath = iconPath

	icon.Paint = function(s, w, h)
		s:Update()
		s:PaintContent(w, h)
	end

	icon.PaintContent = function(s, w, h)
		surface.SetDrawColor(blackColorOpaque)
		surface.DrawRect(0, 0, w, h)

		surface.SetDrawColor(mainColor)
		surface.DrawRect(0, h, w, h * -s.currentValue)

		surface.SetDrawColor(255, 255, 255, 155)
		surface.SetMaterial(ix.util.GetMaterial(s.iconPath))
		surface.DrawTexturedRect(0, 0, w, h)

		surface.SetDrawColor(blackColorOpaque)
		surface.DrawOutlinedRect(0, 0, w, h, 12)

		surface.SetDrawColor(backColor)
		surface.DrawOutlinedRect(0, 0, w, h, 4)

		local clrB = Color(0, 0, 0, 255 * s.currentValue)
		local clrW = Color(255, 255, 255, 255 * s.currentValue)

		draw.SimpleText(
			status.currentStack,
			"GCCoolTextFont",
			w * 0.5 - 4,
			-h * 0.5 - 8,
			clrB,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
		draw.SimpleText(
			status.currentStack,
			"GCCoolTextFont",
			w * 0.5,
			- h * 0.5,
			clrW,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	icon.Close = function(s)
		if (s.bClosing) then return end

		s.bClosing = true
		s:SizeTo(0, -1, 0.25, 0, nil, function()
			if (IsValid(s)) then
				s:Remove()
			end
		end)
	end

	icon.Update = function(s)
		s.currentValue = (status.taskObj.finishTime - CurTime()) / status.defaultDuration

		if (s.currentValue <= 0) then
			s:Close()
		end
	end

	self.effectIcons[status:GetUniqueID()] = icon

	return icon
end

function PANEL:Initialize()
	self:Baseclass_Init()

	if (ix.gui.sfBar) then
		ix.gui.sfBar:Remove()
	end

	ix.gui.sfBar = self

	self:SetSize(2800, 200)

	self.effectIcons = {}
end

function PANEL:Think()
	if (!IsValid(LocalPlayer())) then return end
end

function PANEL:Paint(w, h)
end

function PANEL:ShouldDrawShaderMask()
	local alpha = self:GetAlpha() / 255

	for _, child in ipairs(self:GetChildren()) do
		if (child:IsVisible() and child:GetWide() > 0 and child:GetAlpha() * alpha > ix.shadermask.MIN_ALPHA) then
			return true
		end
	end

	return false
end

function PANEL:GetShaderMaskBounds()
	local w, h = self:GetSize()

	return 0, -h, w, h * 2
end

function PANEL:PaintShaderMask()
	self.shaderMaskMatrix = self.shaderMaskMatrix or Matrix()

	local matrix = self.shaderMaskMatrix
	local multiplier = surface.GetAlphaMultiplier()

	for _, child in ipairs(self:GetChildren()) do
		if (!child:IsVisible() or child:GetWide() <= 0 or !child.PaintContent) then continue end

		local x, y = child:GetPos()
		local w, h = child:GetSize()

		matrix:SetTranslation(Vector(x, y, 0))
		cam.PushModelMatrix(matrix, true)
		surface.SetAlphaMultiplier(multiplier * child:GetAlpha() / 255)

		local ok, err = pcall(child.PaintContent, child, w, h)

		cam.PopModelMatrix()

		if (!ok) then
			surface.SetAlphaMultiplier(multiplier)
			error(err)
		end
	end

	surface.SetAlphaMultiplier(multiplier)
end

vgui.Register("ixStatusEffectBar", PANEL, "ix3D2DObject")
