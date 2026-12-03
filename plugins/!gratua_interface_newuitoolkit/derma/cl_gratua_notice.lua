local animationTime = 0.75

local PANEL = {}
local mainColor = Color(223, 62, 50)

AccessorFunc(PANEL, "padding", "Padding", FORCE_NUMBER)

function PANEL:Init()
	self:SetSize(ScrW() * 0.4, ScrH())
	self:SetPos(ScrW() - ScrW() * 0.4, 0)
	self:SetZPos(-99999)
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)

	self.notices = {}
	self.padding = ix.gratua and ix.gratua.Scale(8) or 8
end

function PANEL:GetAll()
	return self.notices
end

function PANEL:Clear()
	for _, v in ipairs(self.notices) do
		self:RemoveNotice(v)
	end
end

function PANEL:AddNotice(text, bError)
	if (IsValid(ix.gui.characterMenu) and !ix.gui.characterMenu.bClosing) then
		return
	end

	local textLength = text:utf8len()

	local panel = self:Add("ixNotice")
	panel:SetText(text)
	panel:SetError(bError or text:utf8sub(textLength, textLength) == "!")
	panel:SizeToContents()
	panel.currentY = -panel:GetTall()
	panel:SetPos(self.padding, panel.currentY)

	panel:CreateAnimation(ix.option.Get("noticeDuration", 8), {
		index = 2,
		target = {duration = 1},
		bIgnoreConfig = true,

		OnComplete = function(animation, this)
			self:RemoveNotice(this)
		end
	})

	table.insert(self.notices, 1, panel)
	self:Organize()

	if (#self.notices > ix.option.Get("noticeMax", 4)) then
		for i = #self.notices, 1, -1 do
			local notice = self.notices[i]
			if (IsValid(notice) and !notice.bClosing) then
				self:RemoveNotice(notice)

				break
			end
		end
	end

	return panel
end

function PANEL:RemoveNotice(panel)
	panel.bClosing = true
	panel:CreateAnimation(animationTime, {
		index = 3,
		target = {outAnimation = 0},
		easing = "outQuint",

		OnComplete = function(animation, this)
			local toRemove

			for k, v in ipairs(self.notices) do
				if (v == this) then
					toRemove = k

					break
				end
			end

			if (toRemove) then
				table.remove(self.notices, toRemove)
			end

			this:SetText("")
			this:Remove()
		end
	})
end

function PANEL:Organize()
	local currentTarget = self.padding

	for _, v in ipairs(self.notices) do
		local clampY = currentTarget

		v:CreateAnimation(animationTime, {
			index = 1,
			target = {currentY = clampY},
			easing = "outElastic",

			Think = function(animation, panel)
				panel:SetPos(
					self:GetWide() - panel:GetWide() - self.padding,
					math.min(panel.currentY + 1, clampY)
				)
			end
		})

		currentTarget = currentTarget + self.padding + v:GetTall()
	end
end

vgui.Register("ixNoticeManager", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "bError", "Error", FORCE_BOOL)

function PANEL:Init()
	self.text = ""
	self.bError = false
	self.errorAnimation = 0
	self.currentY = 0
	self.duration = 0
	self.outAnimation = 1
	self.alpha = 255
	self.bHovered = false
	self.lines = {}
	self.seq = string.format("0x%02X", math.random(0, 255))
	self:SetDrawOnTop(true)

	LocalPlayer():EmitSound("Helix.Notify")
end

function PANEL:SetText(text) self.text = text or "" end
function PANEL:GetText() return self.text or "" end

function PANEL:SetNoticeType(noticeType)
	self.noticeType = noticeType

	return self
end

function PANEL:SetError(bValue)
	self.bError = tobool(bValue)

	if (bValue) then
		self.errorAnimation = 1

		self:CreateAnimation(animationTime, {
			index = 5,
			target = {errorAnimation = 0},
			easing = "outQuint"
		})
	end
end

function PANEL:GetAccent()
	local GC = ix.gratua
	if (!GC) then return mainColor end
	if (self.noticeType) then return GC.Accent(self.noticeType).main end

	return self.bError and GC.colors.red or GC.colors.cyan
end

function PANEL:SizeToContents()
	local GC = ix.gratua
	local manager = ix.gui.notices
	local maxWidth = IsValid(manager) and (manager:GetWide() - (manager:GetPadding() or 0) * 2) or (ScrW() * 0.3)

	if (!GC) then
		self:SetSize(maxWidth, 64)

		return
	end

	local toastW = math.min(GC.Scale(500), maxWidth)
	local barW, sigW, pad = GC.Scale(6), GC.Scale(70), GC.Scale(16)
	local font = GC.GetFont("cond", 22)
	self.lines = GC.WrapText(self.text, font, toastW - barW - sigW - pad * 2)

	surface.SetFont(font)
	local _, lineH = surface.GetTextSize("A")
	local h = pad + GC.Scale(22) + GC.Scale(8) + #self.lines * lineH + pad
	self:SetSize(toastW, math.max(GC.Scale(60), h))
end

function PANEL:OnMouseHover()
	self:CreateAnimation(animationTime * 0.5, {
		index = 4,
		target = {alpha = 0},
		easing = "outQuint",
		Think = function(animation, panel) panel:SetAlpha(panel.alpha) end
	})
end

function PANEL:OnMouseLeave()
	self:CreateAnimation(animationTime * 0.5, {
		index = 4,
		target = {alpha = 255},
		easing = "outQuint",
		Think = function(animation, panel) panel:SetAlpha(panel.alpha) end
	})
end

function PANEL:Paint(width, height)
	local GC = ix.gratua
	if (!GC) then return end

	local c = GC.colors
	local accent = self:GetAccent()

	if (self.outAnimation < 1) then
		local sx, sy = self:LocalToScreen(0, 0)
		render.SetScissorRect(sx, sy, sx + width, sy + height * self.outAnimation, true)
	end

	local sx, sy = self:LocalToScreen(0, 0)
	local mouseX, mouseY = gui.MousePos()
	if (mouseX >= sx and mouseX <= sx + width and mouseY >= sy and mouseY <= sy + height) then
		if (!self.bHovered) then
			self.bHovered = true
			self:OnMouseHover()
		end
	elseif (self.bHovered) then
		self.bHovered = false
		self:OnMouseLeave()
	end

	ix.util.DrawBlur(self)

	local notch = GC.Notch(GC.Scale(24), "tr")
	GC.DrawNotchedRect(0, 0, width, height, GC.WithAlpha(c.surface, 25), notch)

	local barW, sigW = GC.Scale(6), GC.Scale(70)

	GC.DrawGlow(0, 0, barW, height, GC.WithAlpha(accent, 160), GC.Scale(22))
	surface.SetDrawColor(accent)
	surface.DrawRect(0, 0, barW, height)

	surface.SetDrawColor(GC.WithAlpha(accent, 16))
	surface.DrawRect(barW, 0, sigW, height)

	surface.SetDrawColor(GC.WithAlpha(accent, 60))
	surface.DrawRect(barW + sigW, 0, math.max(1, GC.Scale(1)), height)

	local tallyH = GC.Scale(40)
	local tallyW = tallyH * 120 / 90
	local sigCX = barW + sigW * 0.5
	GC.DrawGlowCircle(sigCX, height * 0.525, GC.Scale(30), GC.WithAlpha(accent, 60), GC.Scale(24))
	GC.DrawTally(sigCX - tallyW * 0.5, height * 0.5 - tallyH * 0.4, tallyW, tallyH, accent)

	local bx = barW + sigW + GC.Scale(18)
	local pad = GC.Scale(16)
	GC.DrawText(
		self.bError and L("gcAlarm") or L("gcSystem"),
		GC.GetFont("label", 15),
		bx,
		pad,
		accent,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		self.seq or "",
		GC.GetFont("aur", 12),
		width - GC.Scale(16),
		pad + GC.Scale(2),
		c.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)

	local font = GC.GetFont("cond", 22)
	surface.SetFont(font)
	local _, lineH = surface.GetTextSize("A")
	local ty = pad + GC.Scale(22) + GC.Scale(8)

	for i, line in ipairs(self.lines or {}) do
		GC.DrawText(line, font, bx, ty, c.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		ty = ty + lineH
	end

	if (GC.DrawNotchedScanlinesOpts) then
		GC.DrawNotchedScanlinesOpts(-400, 0, width + 400, height, notch, {
			color = Color(22, 21, 21, 100),
			gap = GC.Scale(4),
			sweepColor = GC.WithAlpha(accent, 25)
		})
	end

	GC.DrawNotchedBorder(0, 0, width, height, GC.WithAlpha(accent, 120), GC.Scale(2), notch)

	surface.SetDrawColor(GC.WithAlpha(accent, 190))
	surface.DrawRect(0, height - GC.Scale(3), width * (1 - self.duration), GC.Scale(3))

	if (self.errorAnimation > 0) then
		GC.DrawNotchedRect(0, 0, width, height, GC.WithAlpha(c.red, self.errorAnimation * 90), notch)
	end
end

function PANEL:PaintOver(width, height)
	render.SetScissorRect(0, 0, 0, 0, false)
end

vgui.Register("ixNotice", PANEL, "Panel")

if (IsValid(ix.gui.notices)) then
	ix.gui.notices:Remove()
	ix.gui.notices = vgui.Create("ixNoticeManager")
else
	ix.gui.notices = vgui.Create("ixNoticeManager")
end
