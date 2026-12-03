local ix = ix
local math = math
local netstream = netstream
local Angle = Angle
local FindMetaTable = FindMetaTable
local IsValid = IsValid
local LocalPlayer = LocalPlayer

local PLUGIN = PLUGIN

PLUGIN.name = "«CAPTURE»"
PLUGIN.author = "Naast"
PLUGIN.description = "A modular virtual-camera rig (third-person, orbit, cinematic shots)."

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.IncludeDir(PLUGIN.folder.."/runtime", true)

ix.config.Add("killCamChance", 15, "Chance for killcam to appear.", nil, {
	data = {min = 0, max = 100},
	category = "Camera"
})

ix.config.Add("lookYawRate", 270, "How fast (deg/s) the character's body turns to follow your aim. Lower is heavier; 0 is instant.", nil, {
	data = {min = 0, max = 1080},
	category = "Camera"
})

ix.config.Add("lookPitchRate", 0, "How fast (deg/s) the character's aim pitches up/down. 0 keeps vertical aim instant.", nil, {
	data = {min = 0, max = 1080},
	category = "Camera"
})

ix.config.Add("lookSmoothTime", 0.12, "How smoothly (seconds) the body eases into and out of a turn. Higher is smoother and heavier; 0 is snappiest (still capped by the yaw rate).", nil, {
	data = {min = 0, max = 0.5, decimals = 2},
	category = "Camera"
})

ix.config.Add("aimConvergeTime", 0.09, "How smoothly (seconds) the shot settles onto screen centre when the range under the crosshair changes. Higher hides the jolt of sweeping past a doorway; 0 is exact but snaps.", nil, {
	data = {min = 0, max = 0.4, decimals = 2},
	category = "Camera"
})

ix.option.Add("thirdpersonHorizontalG", ix.type.number, 24, {
	category = "thirdperson",
	min = -30,
	max = 30,
	bNetworked = true
})

if (CLIENT) then
	ix.option.Add("thirdpersonVerticalG", ix.type.number, -45, {
		category = "thirdperson",
		min = -75,
		max = -40
	})

	ix.option.Add("thirdpersonDistanceG", ix.type.number, 81, {
		category = "thirdperson",
		min = 0,
		max = 175
	})

	netstream.Hook("ixKillcam", function(ragdoll)
		local actualTarget = ragdoll.ixCSRagdoll

		ix.capture.cam:Observe("killcam", actualTarget, Angle(), math.random(35, 300), 45, true, true, true, 2, 0)
	end)

	local playerMeta = FindMetaTable("Player")

	function playerMeta:CanOverrideView()
		if (IsValid(ix.gui.characterMenu) and !ix.gui.characterMenu:IsClosing() and ix.gui.characterMenu:IsVisible()) then
			return false
		end

		if (IsValid(ix.gui.menu) and ix.gui.menu:GetCharacterOverview()) then
			return false
		end

		if (
			!IsValid(self:GetVehicle()) and
			(self:GetMoveType() != MOVETYPE_NOCLIP or self.ixTraversal or self:GetNetVar("ixTraversal")) and
			!LocalPlayer():GetNetVar("ixDialogue") and
			!LocalPlayer():GetLocalVar("ixTakedown") and
			IsValid(self) and
			self:GetCharacter()
			) then
			return true
		end
	end

	local nextChange = 0
	local debounce = 0.1

	function PLUGIN:PlayerButtonDown(client, button)
		if (ix.gratua.IsInputBlocked()) then return end

		if (button == KEY_T and CurTime() > nextChange) then
			ix.option.Set("thirdpersonHorizontalG", -ix.option.Get("thirdpersonHorizontalG"))
			nextChange = CurTime() + debounce
		end
	end

	function PLUGIN:ThirdPerson(client, origin, angles, fov)
		client = client or LocalPlayer()

		local rig = ix.camera.GetActiveRig()

		if (!(client:CanOverrideView() and client:GetViewEntity() == client)) then
			rig:Idle(client)

			return
		end

		return rig:Solve(client)
	end

	function PLUGIN:GetLerpedOrigin()
		return ix.camera.GetActiveRig().lerpedOrigin
	end

	function PLUGIN:GetLerpedAngle()
		return ix.camera.GetActiveRig().lerpAng
	end

	function PLUGIN:GetActualFOV()
		return ix.camera.GetActiveRig().baseFOV
	end

	function PLUGIN:SetLerpedOrigin(origin)
		ix.camera.GetActiveRig().lerpedOrigin = origin
	end

	function PLUGIN:SetLerpedAngles(angles)
		ix.camera.GetActiveRig().lerpAng = angles
	end

	function PLUGIN:SetLerpedFOV(fov)
		ix.camera.GetActiveRig().baseFOV = fov
	end

	function PLUGIN:InputMouseApply(cmd, x, y, ang)
		return ix.camera.input:Apply(LocalPlayer(), cmd, x, y)
	end

	function PLUGIN:ShouldHideStatHUD()
		return ix.camera.input.bWasHoldingMMB
	end

	function PLUGIN:ShouldDrawLocalPlayer()
		local client = LocalPlayer()
		local wep = client:GetActiveWeapon()

		if (IsValid(wep) and wep.viewScoped and client:GetViewEntity() == client) then
			return false
		end

		if (client:GetViewEntity() == client and !IsValid(client:GetVehicle())) then
			return client:CanOverrideView()
		end
	end

	function PLUGIN:PrePlayerDraw(client)
		if (client != LocalPlayer()) then return end

		local dialogues = ix.dialogues
		if (dialogues and dialogues.IsCameraSpeaker and dialogues:IsCameraSpeaker(client)) then return end

		if (ix.camera.IsFirstPerson()) then
			return true
		end
	end

	function PLUGIN:ShouldHide3D2DHUD()
		if (ix.camera.IsFirstPerson()) then
			return true
		end
	end

	local baseClient

	local function BaseView()
		return PLUGIN:ThirdPerson(baseClient)
	end

	local lastScopeWep

	function PLUGIN:CalcView(client, pos, angles, fov)
		if (ix.cinematic) then
			if (ix.cinematic.view and ix.cinematic.view.session) then return end

			local FC = ix.cinematic.flycam
			if (FC and FC.active) then return end
		end

		local wep = client:GetActiveWeapon()
		local scoping = client:IsScopeAiming() and client:GetViewEntity() == client

		if (IsValid(wep) and wep.scope) then
			if (wep != lastScopeWep) then
				wep.scopeCover, wep.viewScoped, wep.scopeBlinkAt = 0, false, 0
				lastScopeWep = wep
			end

			local cover, scoped = wep.scopeCover or 0, wep.viewScoped or false
			wep.scopeWideFOV = self:GetActualFOV() or fov

			if (scoping and !scoped) then
				cover = cover + (1 - cover) * math.Clamp(FrameTime() * 26, 0, 1)

				if (cover >= 0.96) then
					scoped, cover, wep.scopeBlinkAt = true, 1, CurTime()
				end
			elseif (scoping) then
				cover = cover * (1 - math.Clamp(FrameTime() * 16, 0, 1))
			elseif (scoped) then
				scoped, cover, wep.scopeBlinkAt = false, 1, CurTime()
			else
				cover = cover * (1 - math.Clamp(FrameTime() * 16, 0, 1))
			end

			wep.scopeCover, wep.viewScoped = cover, scoped

			if (scoped) then
				return {
					origin = client:EyePos(),
					angles = client:EyeAngles(),
					fov = wep.scopeFOV or fov,
					drawviewer = false
				}
			end
		elseif (lastScopeWep) then
			lastScopeWep = nil
		end

		baseClient = client

		return ix.capture:GetView(client, BaseView)
	end
end
