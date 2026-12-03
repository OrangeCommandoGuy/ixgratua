local Vector = Vector
local Angle = Angle
local IsValid = IsValid
local LocalPlayer = LocalPlayer
local CurTime = CurTime
local ClientsideModel = ClientsideModel
local timer = timer
local vgui = vgui
local surface = surface
local helix = GM or GAMEMODE
local PLUGIN = PLUGIN

function PLUGIN:ShouldHideBars()
	return true
end

function PLUGIN:CharacterLoaded(character)
	ix.hudManager:AddObject("charHUD", "ixCharHUD", Vector(-2, 0, 0), Angle(0, 0, 0), true, true)
end

function PLUGIN:UpdateCharHUD()
	ix.hudManager:RemoveObject("charHUD")
	ix.hudManager:AddObject("charHUD", "ixCharHUD", Vector(-2, 0, 0), Angle(0, 0, 0), true, true)
end

netstream.Hook("ixCharHUDUpdate", function()
	PLUGIN:UpdateCharHUD()
end)

local nextScoreboardCheck = 0

function helix:ScoreboardShow()
	if (LocalPlayer():GetCharacter() and CurTime() > nextScoreboardCheck) then
		nextScoreboardCheck = CurTime() + 2
		LocalPlayer():DoGesture(LocalPlayer():IsFemale() and "g_left_openhand" or "g_lefthandmotion", true)

		local datapad = ClientsideModel("models/swcw_items/sw_datapad.mdl")
		datapad:SetPos(LocalPlayer():GetPos())
		local angles = LocalPlayer():GetAngles()
		angles.p = 0
		angles.r = 0
		datapad:SetParent(LocalPlayer(), LocalPlayer():LookupAttachment("anim_attachment_LH"))
		datapad:SetAngles(angles + Angle(-100, 90, 0))
		timer.Simple(1, function()
			vgui.Create("ixMenu")
			timer.Simple(0.25, function()
				datapad:Remove()
			end)
		end)
	end
end

surface.CreateFont("G-3D2D-LargeGlow", {
	font = "Jura",
	extended = true,
	size = 212,
	weight = 550,
	blursize = 2,
	antialias = true,
	outline = true
})

surface.CreateFont("G-3D2D-Large", {
	font = "Jura",
	extended = true,
	size = 212,
	weight = 550,
	antialias = true,
	outline = true
})

surface.CreateFont("G-3D2D-Medium", {
	font = "Sofia Sans",
	extended = true,
	size = 158,
	weight = 550,
	antialias = true,
	outline = true
})

surface.CreateFont("G-3D2D-Small", {
	font = "Jura",
	extended = true,
	size = 100,
	weight = 550,
	antialias = true,
	outline = true
})

surface.CreateFont("G-3D2D-VerySmall", {
	font = "Jura",
	extended = true,
	size = 75,
	weight = 550,
	antialias = true,
	outline = true
})
