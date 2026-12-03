local GC = ix.gratua

local function BuildModal(title, realH)
	local frame = vgui.Create("EditablePanel")
	frame:SetSize(GC.Scale(620), realH)
	frame:Center()
	frame:MakePopup()
	frame:SetZPos(32767)
	frame.title = tostring(title or "")

	frame.Paint = function(s, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {
			notch = GC.Notch(GC.Scale(16), "trbl"),
			alpha = 252,
			border = GC.colors.red,
			shadow = "overlay"
		})

		local oldClip = DisableClipping(true)
		GC.DrawBrackets(0, 0, w, h, GC.Scale(28), GC.Scale(3), GC.colors.red, "tlbr", GC.Scale(-2))
		DisableClipping(oldClip)

		GC.DrawText(s.title, GC.GetFont("disp", 24), GC.Scale(24), GC.Scale(16), GC.colors.red)
	end

	frame.OnKeyCodePressed = function(s, key)
		if (key == KEY_ESCAPE) then
			s:Remove()
		end
	end

	return frame
end

local function AddButtonRow(frame)
	local row = frame:Add("Panel")
	row:Dock(BOTTOM)
	row:SetTall(GC.Scale(40))
	row:DockMargin(GC.Scale(20), 0, GC.Scale(20), GC.Scale(16))

	return row
end

local function AddRowButton(row, frame, label, bGhost, callback)
	local btn = row:Add("ixGratuaButton")
	if (bGhost) then
		btn:SetButtonStyle("ghost")
	end

	btn:SetActiveText(tostring(label))
	btn:SetTextSizeRef(16)
	btn:SizeToContents()
	btn:Dock(RIGHT)
	btn:DockMargin(GC.Scale(8), 0, 0, 0)

	btn.DoClick = function()
		frame:Remove()

		if (isfunction(callback)) then
			callback()
		end
	end

	return btn
end

function Derma_Query(text, title, ...)
	local args = {...}
	local bodyFont = GC.GetFont("cond", 20)
	local lines = GC.WrapText(tostring(text or ""), bodyFont, GC.Scale(560))
	local lineH = draw.GetFontHeight(bodyFont)

	local frame = BuildModal(title, GC.Scale(64) + #lines * lineH + GC.Scale(72))

	local basePaint = frame.Paint
	frame.Paint = function(s, w, h)
		basePaint(s, w, h)

		for i = 1, #lines do
			GC.DrawText(lines[i], bodyFont, GC.Scale(24), GC.Scale(58) + (i - 1) * lineH, GC.colors.tx)
		end
	end

	local row = AddButtonRow(frame)
	local added = 0

	for i = 1, #args, 2 do
		local label = args[i]
		if (isstring(label)) then
			added = added + 1
			AddRowButton(row, frame, label, added != 1, args[i + 1])
		end
	end

	if (added == 0) then
		AddRowButton(row, frame, L("gcOK"), false)
	end

	return frame
end

function Derma_StringRequest(title, subtitle, default, enterCallback, cancelCallback, buttonText, buttonText2)
	local bodyFont = GC.GetFont("cond", 20)
	local lines = GC.WrapText(tostring(subtitle or ""), bodyFont, GC.Scale(560))
	local lineH = draw.GetFontHeight(bodyFont)
	local textH = #lines * lineH

	local frame = BuildModal(title, GC.Scale(64) + textH + GC.Scale(128))

	local basePaint = frame.Paint
	frame.Paint = function(s, w, h)
		basePaint(s, w, h)

		for i = 1, #lines do
			GC.DrawText(lines[i], bodyFont, GC.Scale(24), GC.Scale(58) + (i - 1) * lineH, GC.colors.tx)
		end
	end

	local entry = frame:Add("ixGratuaEntry")
	entry:Dock(TOP)
	entry:DockMargin(GC.Scale(20), GC.Scale(58) + textH + GC.Scale(8), GC.Scale(20), 0)
	entry:SetTall(GC.Scale(36))
	entry:SetValue(tostring(default or ""))
	entry:RequestFocus()

	local function Commit()
		local value = entry:GetValue()
		frame:Remove()

		if (isfunction(enterCallback)) then
			enterCallback(value)
		end
	end

	entry.OnEnter = Commit

	local row = AddButtonRow(frame)

	AddRowButton(row, frame, buttonText2 or L("gcCancel"), true, function()
		if (isfunction(cancelCallback)) then
			cancelCallback(entry:GetValue())
		end
	end)

	local okBtn = row:Add("ixGratuaButton")
	okBtn:SetActiveText(tostring(buttonText or L("gcOK")))
	okBtn:SetTextSizeRef(16)
	okBtn:SizeToContents()
	okBtn:Dock(RIGHT)
	okBtn:DockMargin(GC.Scale(8), 0, 0, 0)
	okBtn.DoClick = Commit

	return frame
end
