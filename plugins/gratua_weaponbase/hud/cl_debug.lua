ix.wepDebug = ix.wepDebug or {}

local DEBUG = CreateClientConVar("gc_wep_debug", "0", true, false, "Draw gra'tua weapon base debug visuals")

local colArc = Color(255, 200, 60)
local colMuzzle = Color(255, 140, 50)
local colEye = Color(120, 150, 255)
local bg = Color(0, 0, 0, 180)

local function ActiveBase()
	local client = LocalPlayer()
	if (!IsValid(client) or !client:Alive()) then return end

	local wep = client:GetActiveWeapon()
	if (!IsValid(wep) or !wep.gratuaBase) then return end

	return client, wep
end

function ix.wepDebug.Draw3D(bDepth, bSky)
	if (bDepth or bSky or DEBUG:GetInt() == 0) then return end

	local client, wep = ActiveBase()
	if (!client) then return end

	local aim = client:GetAimVector()
	local muzzle = (wep.GetMuzzlePos and wep:GetMuzzlePos()) or wep:GetPos()

	render.SetColorMaterial()
	render.DrawWireframeBox(muzzle, angle_zero, Vector(-2, -2, -2), Vector(2, 2, 2), colMuzzle, false)
	render.DrawLine(muzzle, muzzle + aim * 96, colMuzzle, false)

	render.DrawLine(client:EyePos(), client:EyePos() + aim * 256, colEye, false)
end

function ix.wepDebug.DrawHUD()
	if (DEBUG:GetInt() == 0) then return end

	local client, wep = ActiveBase()
	if (!client) then return end

	local charging = wep.GetCharging and wep:GetCharging()
	local lines = {
		"GC RANGED DEBUG",
		wep.projectile and ("projectile: "..tostring(wep.projectile)) or (wep.beam and "beam/lance" or "hitscan"),
		charging and string.format("charging %.2f", wep.GetChargeFrac and wep:GetChargeFrac() or 0) or "ready"
	}

	surface.SetFont("DermaDefaultBold")
	local x, y = 24, ScrH() * 0.4
	local w = 0
	for _, l in ipairs(lines) do
		w = math.max(w, surface.GetTextSize(l))
	end

	draw.RoundedBox(4, x - 8, y - 6, w + 16, #lines * 16 + 12, bg)

	for i, l in ipairs(lines) do
		draw.SimpleText(l, "DermaDefaultBold", x, y + (i - 1) * 16, i == 1 and colArc or color_white)
	end
end
