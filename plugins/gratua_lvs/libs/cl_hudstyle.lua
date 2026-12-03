ix.lvs = ix.lvs or {}

local FONT_MAP = {
	{
		name = "LVS_VERSION",
		font = "Sofia Sans",
		size = 14,
		weight = 600
	},
	{
		name = "LVS_FONT",
		font = "Sofia Sans SemiBold",
		size = 20,
		weight = 600,
		shadow = true
	},
	{
		name = "LVS_FONT_SWITCHER",
		font = "Sofia Sans SemiBold",
		size = 16,
		weight = 600,
		shadow = true
	},
	{
		name = "LVS_FONT_PANEL",
		font = "Sofia Sans",
		size = 14,
		weight = 500
	},
	{
		name = "LVS_FONT_HUD",
		font = "Sofia Sans SemiBold",
		size = 20,
		weight = 600,
		shadow = true
	},
	{
		name = "LVS_FONT_HUD_LARGE",
		font = "Jura Extrabold",
		size = 38,
		weight = 800,
		shadow = true
	},
	{
		name = "LVS_FONT_HUD_HUMONGOUS",
		font = "Jura Extrabold",
		size = 72,
		weight = 800,
		shadow = true
	}
}

function ix.lvs.RestyleFonts()
	if (!ix.gratua) then return end

	for _, def in ipairs(FONT_MAP) do
		surface.CreateFont(def.name, {
			font = def.font,
			extended = true,
			size = def.size,
			weight = def.weight,
			antialias = true,
			shadow = def.shadow or false
		})
	end
end

local function PaintWeaponSwitcher(_, vehicle, x, y, w, h, scrX, scrY, client)
	local GC = ix.gratua
	if (!GC or !isfunction(client.lvsGetWeaponHandler)) then return end

	local handler = client:lvsGetWeaponHandler()
	if (!IsValid(handler)) then return end

	local pod = client:GetVehicle()
	if (!IsValid(pod)) then return end

	local entTable = vehicle:GetTable()
	local podIndex = handler:GetPodIndex()
	local weapons = istable(entTable.WEAPONS) and entTable.WEAPONS[podIndex] or nil
	if (!istable(weapons)) then return end

	local num = #weapons
	if (num <= 1) then return end

	local centerX = x + w * 0.5
	local bFlat = centerX > scrX * 0.333 and centerX < scrX * 0.666

	local curTime = CurTime()
	local gap = 4
	local sizeY = h - gap

	local selected = handler:GetSelectedWeapon()
	if (selected != entTable._OldSelected) then
		entTable._OldSelected = selected
		pod._SelectActiveTime = curTime + 2
	end

	local targetAlpha = (pod._SelectActiveTime or 0) > curTime and 1 or 0
	local alphaRate = RealFrameTime() * 15

	entTable.smAlphaSW = entTable.smAlphaSW
		and (entTable.smAlphaSW + math.Clamp(targetAlpha - entTable.smAlphaSW, -alphaRate, alphaRate))
		or 0

	if (entTable.smAlphaSW > 0.95) then
		entTable._DisplaySelected = selected
	else
		entTable._DisplaySelected = entTable._DisplaySelected or selected
	end

	local alpha = 255 * entTable.smAlphaSW
	if (alpha < 1) then return end

	local red = GC.colors.red
	local swapY = y < (scrY * 0.5 - h * 0.5) and 1 or 0

	for id = 1, num do
		local bSelected = entTable._DisplaySelected == id
		local slot = num - id
		local xPos = bFlat and x + (w + gap) * (id - 1) - ((w + gap) * 0.5 * num - w * 0.5) or x
		local yPos = bFlat and y - h * math.min(swapY, 0) or y - h * slot + (num - 1) * h * swapY

		local background = bSelected and Color(red.r, red.g, red.b, alpha) or Color(0, 0, 0, alpha)
		local content = bSelected and Color(0, 0, 0, alpha) or Color(red.r, red.g, red.b, alpha)

		surface.SetDrawColor(background)
		surface.DrawRect(xPos, yPos, w, sizeY)

		local icon = weapons[id].Icon
		if (isbool(icon)) then
			vehicle:DrawWeaponIcon(podIndex, id, xPos, yPos, sizeY * 2, sizeY, bSelected, content)
		else
			surface.SetDrawColor(content)
			surface.SetMaterial(icon)
			surface.DrawTexturedRect(xPos, yPos, sizeY * 2, sizeY)
		end

		local ammo = vehicle:GetAmmoID(id)
		if (ammo > -1) then
			draw.DrawText(ammo, "LVS_FONT_HUD", xPos + w - 10, yPos + sizeY * 0.5 - 10, content, TEXT_ALIGN_RIGHT)
		else
			draw.DrawText("O", "LVS_FONT_HUD", xPos + w - 19, yPos + sizeY * 0.5 - 10, content, TEXT_ALIGN_RIGHT)
			draw.DrawText("O", "LVS_FONT_HUD", xPos + w - 10, yPos + sizeY * 0.5 - 10, content, TEXT_ALIGN_RIGHT)
		end
	end
end

local REPLACED = {
	WeaponSwitcher = PaintWeaponSwitcher
}

local function PaintNothing()
end

function ix.lvs.RestyleHudEditors()
	if (!ix.gratua or !istable(LVS) or !istable(LVS.HudEditors)) then return end

	LVS.ThemeColor = ix.gratua.colors.red

	for id, editor in pairs(LVS.HudEditors) do
		if (editor.ixGratuaStyled) then continue end

		editor.ixGratuaStyled = true
		editor.ixGratuaOriginal = editor.func

		if (REPLACED[id]) then
			editor.func = REPLACED[id]
		else
			editor.func = PaintNothing
		end
	end
end
