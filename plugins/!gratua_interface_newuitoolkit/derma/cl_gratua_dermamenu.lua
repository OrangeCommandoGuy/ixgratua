local GC = ix.gratua

local StyleOption

function ix.gratua.StyleDermaMenuOption(option)
	return StyleOption(option)
end

function StyleOption(option)
	if (!IsValid(option) or option.ixGratuaStyled) then return option end
	option.ixGratuaStyled = true

	option:SetFont(ix.gratua.GetFont("label", 17))
	option:SetTall(ix.gratua.Scale(36))
	option:SetTextInset(ix.gratua.Scale(30), 0)
	option:SetTextColor(ix.gratua.colors.txDim)

	if (IsValid(option.m_Image)) then
		option.m_Image:Remove()
	end

	option.m_Image = nil
	option.SetIcon = function() end
	option.SetImage = function() end

	if (IsValid(option.SubMenuArrow)) then
		option.SubMenuArrow:Remove()
		option.SubMenuArrow = nil
	end

	option.hoverFrac = 0
	option.Paint = function(o, w, h)
		o.hoverFrac = GC.Approach(o.hoverFrac, o:IsHovered() and 1 or 0)
		local f = o.hoverFrac

		if (f > 0.01) then
			GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(GC.colors.red, 28 * f), GC.Notch(GC.Scale(6), "tr"))
		end

		local tickH = GC.Scale(6) + GC.Scale(10) * f
		surface.SetDrawColor(GC.WithAlpha(f > 0.5 and GC.colors.redHot or GC.colors.red, 110 + 145 * f))
		surface.DrawRect(GC.Scale(10), h * 0.5 - tickH * 0.5, GC.Scale(4), tickH)

		o:SetTextColor(GC.LerpColor(f, GC.colors.txDim, GC.colors.tx))

		if (o.ixHasSub) then
			local cx = w - GC.Scale(16)
			local size = GC.Scale(5 + f)
			GC.DrawPoly({
				{x = cx - size * 0.5, y = h * 0.5 - size, u = 0, v = 0},
				{x = cx + size * 0.5, y = h * 0.5, u = 0, v = 0},
				{x = cx - size * 0.5, y = h * 0.5 + size, u = 0, v = 0}
			}, GC.WithAlpha(GC.colors.red, 150 + 105 * f))
		end
	end

	local baseEnter = option.OnCursorEntered
	option.OnCursorEntered = function(o)
		ix.gratua.PlayHover()

		if (baseEnter) then
			baseEnter(o)
		end
	end

	local basePressed = option.OnMousePressed
	option.OnMousePressed = function(o, code)
		ix.gratua.PlayPress()

		if (basePressed) then
			basePressed(o, code)
		end
	end

	return option
end

function ix.gratua.StyleDermaMenu(menu)
	if (!IsValid(menu) or menu.ixGratuaStyled) then return menu end
	menu.ixGratuaStyled = true

	menu:SetMinimumWidth(ix.gratua.Scale(196))
	menu:DockPadding(ix.gratua.Scale(12), ix.gratua.Scale(12), ix.gratua.Scale(12), ix.gratua.Scale(12))

	menu.Paint = function(s, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {
			notch = GC.Notch(GC.Scale(10), "trbl"),
			alpha = 251,
			border = GC.colors.red,
			shadow = "overlay"
		})

		GC.DrawDotField(
			w - GC.Scale(64),
			GC.Scale(8),
			GC.Scale(56),
			GC.Scale(6),
			GC.WithAlpha(GC.colors.redMid, 60),
			GC.Scale(9),
			math.max(1, GC.Scale(1.5))
		)
	end

	local baseAddOption = menu.AddOption
	menu.AddOption = function(s, ...)
		return StyleOption(baseAddOption(s, ...))
	end

	local baseAddSubMenu = menu.AddSubMenu
	menu.AddSubMenu = function(s, ...)
		local submenu, option = baseAddSubMenu(s, ...)

		ix.gratua.StyleDermaMenu(submenu)
		StyleOption(option)

		if (IsValid(option)) then
			option.ixHasSub = true

			if (IsValid(option.SubMenuArrow)) then
				option.SubMenuArrow:Remove()
				option.SubMenuArrow = nil
			end
		end

		return submenu, option
	end

	local baseAddSpacer = menu.AddSpacer
	menu.AddSpacer = function(s, ...)
		local spacer = baseAddSpacer(s, ...)
		if (!IsValid(spacer)) then
			local canvas = s.GetCanvas and s:GetCanvas() or s
			local kids = canvas:GetChildren()
			spacer = kids[#kids]
		end

		if (IsValid(spacer)) then
			spacer:SetTall(ix.gratua.Scale(8))
			spacer.Paint = function(_, w, h)
				surface.SetDrawColor(GC.WithAlpha(GC.colors.redLine, 100))
				surface.DrawRect(GC.Scale(10), h * 0.5, w - GC.Scale(20), math.max(1, GC.Scale(1)))
			end
		end

		return spacer
	end

	return menu
end

if (DermaMenu != nil or ix.gratua.baseDermaMenu != nil) then
	ix.gratua.baseDermaMenu = ix.gratua.baseDermaMenu or DermaMenu

	function DermaMenu(bKeepOpen, parent)
		return ix.gratua.StyleDermaMenu(ix.gratua.baseDermaMenu(bKeepOpen, parent))
	end
end

local MENU = vgui.GetControlTable and vgui.GetControlTable("DMenu")
if (MENU and !MENU.ixGratuaOpenHooked) then
	MENU.ixGratuaOpenHooked = true

	local baseOpen = MENU.Open

	function MENU:Open(...)
		ix.gratua.StyleDermaMenu(self)

		local canvas = self.GetCanvas and self:GetCanvas() or self
		if (IsValid(canvas)) then
			for _, child in ipairs(canvas:GetChildren()) do
				if (IsValid(child) and child.SetFont and child.GetDeleteSelf) then
					ix.gratua.StyleDermaMenuOption(child)
				end
			end
		end

		return baseOpen(self, ...)
	end
end
