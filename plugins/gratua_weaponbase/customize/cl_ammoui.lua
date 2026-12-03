ix.ammoUI = ix.ammoUI or {}

local function ScaleSize(n)
	return ix.gratua and ix.gratua.Scale(n) or n
end

local ROW_READOUT = 28
local ROW_SLIDER = 46
local ROW_BUTTONS = 38
local ROW_GAP = 8
local BUTTON_GAP = 10
local READOUT_FONT = 20

local CHROME = 170

function ix.ammoUI.OpenSplit(item)
	if (!IsValid(LocalPlayer())) then return end
	if (IsValid(ix.ammoUI.panel)) then
		ix.ammoUI.panel:Remove()
	end

	local GC = ix.gratua
	local charge = item:GetCharge()
	local total = math.floor(charge * 100 + 0.5)

	if (total < 2) then return end

	local frame = vgui.Create("ixGratuaFrame")
	ix.ammoUI.panel = frame

	frame:SetSize(ScaleSize(420), ScaleSize(CHROME + ROW_READOUT + ROW_SLIDER + ROW_BUTTONS + ROW_GAP * 2))
	frame:Center()
	frame:MakePopup()

	if (frame.SetTitle) then
		frame:SetTitle(L("wepItemSplit"))
	end

	local body = frame:Add("Panel")
	body:Dock(FILL)
	body:DockMargin(ScaleSize(18), ScaleSize(10), ScaleSize(18), ScaleSize(14))

	local readout = body:Add("DLabel")
	readout:Dock(TOP)
	readout:SetTall(ScaleSize(ROW_READOUT))
	readout:SetContentAlignment(5)

	if (GC and GC.GetFont) then
		readout:SetFont(GC.GetFont("cond", READOUT_FONT))
	end

	local share = 50

	local function AmountOf(pct)
		return math.max(1, math.min(total - 1, math.floor(total * pct / 100 + 0.5)))
	end

	local function Refresh()
		local taken = AmountOf(share)

		readout:SetText(L("wepItemSplitKeep", total - taken, taken))
		readout:SetTextColor(GC and GC.colors.tx or color_white)
	end

	local slider = body:Add("ixGratuaNumberSlider")
	slider:Dock(TOP)
	slider:SetTall(ScaleSize(ROW_SLIDER))
	slider:DockMargin(0, ScaleSize(ROW_GAP), 0, ScaleSize(ROW_GAP))
	slider:SetRange(1, 99, 0)
	slider:SetAllowEmpty(false)
	slider:SetValue(share, true)
	slider.OnValueChanged = function(_, v)
		share = math.Clamp(math.floor(tonumber(v) or share), 1, 99)
		Refresh()
	end

	local row = body:Add("Panel")
	row:Dock(BOTTOM)
	row:SetTall(ScaleSize(ROW_BUTTONS))

	local cancel = row:Add("ixGratuaButton")
	cancel:Dock(LEFT)
	cancel:SetActiveText(L("wepItemCancel"))
	cancel:SetTextSizeRef(16)
	cancel.DoClick = function() frame:Remove() end

	local confirm = row:Add("ixGratuaButton")
	confirm:Dock(RIGHT)
	confirm:SetActiveText(L("wepItemConfirm"))
	confirm:SetTextSizeRef(16)
	confirm.DoClick = function()
		netstream.Start("ixAmmoSplit", item:GetID(), share)
		frame:Remove()
	end

	row.PerformLayout = function(_, w)
		local half = math.floor((w - ScaleSize(BUTTON_GAP)) * 0.5)

		cancel:SetWide(half)
		confirm:SetWide(half)
	end

	Refresh()
end
