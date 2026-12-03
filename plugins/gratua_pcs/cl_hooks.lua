local PLUGIN = PLUGIN

netstream.Hook("ixPCSStart", function(session)
	ix.pcs:StartSession(session)
end)

netstream.Hook("ixPCSEnd", function(session)
	ix.pcs:EndSession()
end)

netstream.Hook("ixPCSStunStart", function()
	surface.PlaySound("pcs_stun_start.wav")
end)

netstream.Hook("ixPCSStunEnd", function()
	surface.PlaySound("pcs_stun_ending.wav")
end)

function PLUGIN:CalcView(client, pos, angles, fov)
end

function PLUGIN:ShouldHideStatHUD()
	return LocalPlayer():GetNetVar("ixPCSStun", nil)
end

local oldAlpha = 0

function PLUGIN:RenderScreenspaceEffects()
	local client = LocalPlayer()
	local pcsChar = client:GetNetVar("ixPCSChar")
	if (!pcsChar) then return end

	local bStun = client:GetNetVar("ixPCSStun", false)
	local alphaGoal = bStun and 1 or 0
	local lerpedAlpha = Lerp(FrameTime() * 5, oldAlpha, alphaGoal)
	oldAlpha = lerpedAlpha

	ix.util.DrawBlurAt(0, 0, ScrW(), ScrH(), 5, 0.2, 255 * alphaGoal)
	DrawMotionBlur(0.5, lerpedAlpha, 0.015)
end
