local PANEL = {}

local blackClr = Color(30, 30, 30, 255)
local length = 450

PANEL.pendingCredits = {}

function PANEL:SetCredit(name, description, time, x, y, align)
	local panel = self:Add("Panel")
	panel:SetSize(SScaleMin(length / 3), SScaleMin(75 / 3))
	panel:SetPos(x, y)
	panel:SetAlpha(0)
	panel:AlphaTo(255, 0.25, 0)
	panel:AlphaTo(0, 0.25, time - 0.35, function(_, s)
		table.remove(self.pendingCredits, 1)

		s:Remove()

		if (#self.pendingCredits == 0 and table.IsEmpty(self:GetChildren())) then
			self:Remove()
		end
	end)

	panel.Paint = function(s, w, h)
		surface.SetDrawColor(blackClr)
		surface.DrawRect(0, 0, w, h)

		local clr = Color(223, 62, 50)
		clr.a = s:GetAlpha()

		local bClr = Color(201, 50, 35)
		bClr.a = s:GetAlpha()

		ix.gratuaDraw.TitleText(
			name:utf8upper(),
			2,
			"GCSubTitleFont",
			align == TEXT_ALIGN_RIGHT and w - 5 or 5,
			0,
			clr,
			bClr,
			align
		)
		ix.gratuaDraw.TitleText(
			description:utf8upper(),
			1,
			"GCSubTitleFontSmall",
			align == TEXT_ALIGN_RIGHT and w - 10 or 10,
			h * 0.5,
			clr,
			bClr,
			align
		)
	end
end

function PANEL:AddCreditToQueue(name, description, time, x, y, align)
	table.insert(self.pendingCredits, 1, {
		name = name,
		description = description,
		time = time,
		x = x,
		y = y,
		align = align
	})
end

function PANEL:Init()
	if (ix.gui.cinematicCredits) then
		ix.gui.cinematicCredits:Remove()
	end

	ix.gui.cinematicCredits = self

	self:ParentToHUD()
	self:SetSize(ScrW(), ScrH())

	timer.Simple(3, function()
		if (!IsValid(self)) then return end

		self:AddCreditToQueue(
			"gunter",
			L("cineHelpWithTheNarrative"),
			5,
			ScrW() - SScaleMin(length / 3),
			ScrH() * 0.25,
			TEXT_ALIGN_LEFT
		)

		self:AddCreditToQueue(
			L("cineEihanChildrenOfMandalore"),
			L("cineMaterialsOnTheDiscordServer"),
			5,
			0,
			ScrH() * 0.25,
			TEXT_ALIGN_RIGHT
		)

		self:AddCreditToQueue(
			"willard networks",
			L("cineRadioWorkAndSupport"),
			5,
			ScrW() - SScaleMin(length / 3),
			ScrH() * 0.25,
			TEXT_ALIGN_LEFT
		)

		self:AddCreditToQueue(
			L("cineZvezdachEu"),
			L("cineHelpWithTheStory"),
			5,
			0,
			ScrH() * 0.25,
			TEXT_ALIGN_RIGHT
		)

		self:AddCreditToQueue(
			"the immortal",
			L("cineHelpWithTheNarrative"),
			5,
			ScrW() - SScaleMin(length / 3),
			ScrH() * 0.25,
			TEXT_ALIGN_LEFT
		)

		self:AddCreditToQueue(
			"z1kk0",
			L("cineLevelDesignHubMap"),
			5,
			0,
			ScrH() * 0.25,
			TEXT_ALIGN_RIGHT
		)

		self:AddCreditToQueue(
			"cena",
			L("cineLevelDesignHubMap"),
			5,
			ScrW() - SScaleMin(length / 3),
			ScrH() * 0.25,
			TEXT_ALIGN_LEFT
		)

		self:AddCreditToQueue(
			"fless",
			L("cine3dWorkGeneralistCook"),
			5,
			0,
			ScrH() * 0.25,
			TEXT_ALIGN_RIGHT
		)

		self:AddCreditToQueue(
			"legaz",
			L("cineHelpWithCodeBots"),
			5,
			ScrW() - SScaleMin(length / 3),
			ScrH() * 0.25,
			TEXT_ALIGN_LEFT
		)

		self:AddCreditToQueue(
			"naast",
			L("cineCodeSoundStoryStyleAnd"),
			5,
			0,
			ScrH() * 0.25,
			TEXT_ALIGN_RIGHT
		)
	end)
end

PANEL.nextCredit = 0

function PANEL:Think()
	if (CurTime() > self.nextCredit and #self.pendingCredits > 0) then
		local credit = self.pendingCredits[1]
		self.nextCredit = CurTime() + credit.time

		self:SetCredit(credit.name, credit.description, credit.time, credit.x, credit.y, credit.align)
	end
end

vgui.Register("ixGCCredits", PANEL, "Panel")
