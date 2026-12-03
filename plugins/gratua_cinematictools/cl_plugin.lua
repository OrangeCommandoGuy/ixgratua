local LocalPlayer = LocalPlayer
local CurTime = CurTime
local ipairs = ipairs
local GetNetVar = GetNetVar
local tostring = tostring
local Entity = Entity
local IsValid = IsValid
local pairs = pairs
local coroutine_status = coroutine.status
local Msg = Msg
local coroutine_resume = coroutine.resume
local ErrorNoHalt = ErrorNoHalt
local ix = ix
local Lerp = Lerp
local isvector = isvector
local Vector = Vector
local Angle = Angle
local CreateClientConVar = CreateClientConVar
local LerpAngle = LerpAngle
local next = next
local math_Clamp = math.Clamp
local math_QuadraticBezier = math.QuadraticBezier
local LerpVector = LerpVector
local FrameTime = FrameTime
local ScrW = ScrW
local ScrH = ScrH
local GetConVar = GetConVar
local math_AngleDifference = math.AngleDifference
local math_exp = math.exp
local netstream = netstream
local vgui_Create = vgui.Create

local PLUGIN = PLUGIN

function PLUGIN:HUDShouldDraw()
	if (LocalPlayer().GetScene and LocalPlayer():GetScene()) then
		return false
	end
end

function PLUGIN:GetHookCallPriority(hook)
	if (hook == "CalcView") then
		return 3000
	end
end

function ix.cinematic.UpdateActorAnim(cm)
	local scene = cm and cm.scene
	local tracks = scene and scene.actorTracks
	if (!tracks or #tracks == 0) then return end

	local shot = cm:GetCurrentShot()
	local tlTime = (shot and shot.tStart or 0) + (CurTime() - cm:GetCurrentShotST())
	local id, TL = cm.cinematicID, ix.cinematic.util

	for _, tr in ipairs(tracks) do
		local idx = GetNetVar("ix"..tostring(id)..tostring(tr.target).."Focus")
		local ent = idx and Entity(idx)
		if (IsValid(ent)) then
			TL.ApplyActorTrack(ent, tr.channel, tr.name, tr.kind, TL.SampleTrack(tr, tlTime))
		end
	end
end

function PLUGIN:Think()
	for k, cinemaster in pairs(ix.cinematic.storedCinemasters) do
		if (cinemaster.coroutine) then
			if ( coroutine_status(cinemaster.coroutine) == "dead") then
				ix.cinematic.storedCinemasters[k] = nil
				Msg(self.name, " Warning: one of the stored cinemaster coroutines has finished executing\n")

				continue
			end

			local ok, message = coroutine_resume(cinemaster.coroutine)
			if ( ok == false) then
				ix.cinematic.storedCinemasters[k] = nil
				ErrorNoHalt(self.name, " Error: ", message, "\n")
			end
		end
	end

	if (ix.cinematic.currentCinemaster) then
		ix.cinematic.UpdateActorAnim(ix.cinematic.currentCinemaster)
	end
end

local function GetShotEasedValue(startVal, endVal, easeFunc, progress)
	easeFunc = math["ease"][easeFunc]

	return Lerp(easeFunc and easeFunc(progress) or progress, startVal, endVal)
end

local function ConvertToAngle(pos, pos2)
	return (pos2 - pos):Angle()
end

local function FocusBoneAngle(focusEnt, boneName, viewPos, fallbackAng)
	local bone = boneName and focusEnt:LookupBone(boneName)
	local bonePos = bone and focusEnt:GetBonePosition(bone)
	if (!isvector(bonePos)) then return fallbackAng end

	return ConvertToAngle(viewPos, bonePos)
end

local function GetFocusEntity(cinematicID, shot)
	return GetNetVar("ix"..cinematicID..shot.."Focus")
		and Entity(GetNetVar("ix"..cinematicID..shot.."Focus")) or false
end

local function GetLookAtEntity(cinematicID, id)
	local idx = GetNetVar("ix"..cinematicID..tostring(id).."Focus")

	return idx and Entity(idx) or false
end

local oldPos = Vector()
local oldAng = Angle()
local oldAng2 = Angle()

local smoothPos, smoothAng, smoothFov
local vcamState = {}
CreateClientConVar("ix_cine_smoothing", "0.12", true, false, "Cinematic camera smoothing time constant (seconds); 0 = off")
CreateClientConVar("ix_cine_aimsmooth", "0.05", true, false, "Cinematic look-at aim smoothing (seconds); 0 = off")

local function LerpAngShort(frac, a, b)
	return (ix.cinematic.util and ix.cinematic.util.LerpAngleShort)
		and ix.cinematic.util.LerpAngleShort(frac, a, b) or LerpAngle(frac, a, b)
end

function PLUGIN:CalcView(client, origin, angle, fov, znear, zfar)
	if (!ix.cinematic.currentCinemaster) then
		if (ix.cinematic.view and ix.cinematic.view.session) then return end

		local ed = ix.cinematic.editor
		if (IsValid(ed) and ed.PreviewView) then
			local preview = ed:PreviewView()
			if (preview) then return preview end
		end

		if (ix.cinematic.flycam and ix.cinematic.flycam.active) then
			return ix.cinematic.flycam:GetView()
		end
	end

	local cinemaster = ix.cinematic.currentCinemaster
	if (!cinemaster) then
		if (!oldPos:IsZero()) then
			oldPos = Vector()
		end

		if (!oldAng:IsZero()) then
			oldAng = Angle()
		end

		if (!oldAng2:IsZero()) then
			oldAng2 = Angle()
		end

		smoothPos, smoothAng, smoothFov = nil, nil, nil
		vcamState = {}

		if (ix.cinematic.particles and next(ix.cinematic.particles.active) != nil and !IsValid(ix.cinematic.editor)) then
			ix.cinematic.particles.StopAll()
		end

		if (ix.cinematic.audio and next(ix.cinematic.audio.active) != nil) then
			ix.cinematic.audio.StopAll()
		end

		return
	end

	local cinematicID = cinemaster.cinematicID
	local shotInt = cinemaster.currentShot
	local shot = cinemaster:GetCurrentShot()
	local duration = cinemaster:GetShotDuration(shot)
	local startTime = cinemaster:GetCurrentShotST()
	local bBezier = shot.bBezier
	local bezierZeroPoint = bBezier and shot.bezierZeroPoint

	local shotProgress = duration and math_Clamp((CurTime() - startTime) / duration, 0, 1) or cinemaster:GetShotProgress()
	local shotProgressFOV = duration and math_Clamp((CurTime() - startTime) / (duration + shot.hold), 0, 1) or cinemaster:GetShotFOVProgress()

	local easeCamFunc =	math["ease"][shot.camEaseFunc]

	local prevShot = cinemaster.shots[cinemaster.currentShot - 1]
	local startPos = shot.startPos or (prevShot and !prevShot.bFocusBased and prevShot.endPos)
		or oldPos
	local endPos = shot.endPos
	local startAng = shot.startAng or (prevShot and prevShot.endAng) or (shot.bFocusBased and oldAng2 or oldAng)
	local endAng = shot.endAng

	local newPos
	local newAng

	if (shot.bFocusBased) then
		local shotFocusEntity = GetFocusEntity(cinematicID, shotInt)
		if (!IsValid(shotFocusEntity)) then return end

		newPos = bBezier and math_QuadraticBezier(
			easeCamFunc and easeCamFunc(shotProgress) or shotProgress,
			shot.startPos and shotFocusEntity:LocalToWorld(startPos) or startPos,
			shotFocusEntity:LocalToWorld(bezierZeroPoint),
			shotFocusEntity:LocalToWorld(endPos)
		)
			or LerpVector(
				easeCamFunc and easeCamFunc(shotProgress) or shotProgress,
				shot.startPos and shotFocusEntity:LocalToWorld(startPos) or startPos,
				shotFocusEntity:LocalToWorld(endPos)
			)

		oldPos = newPos

		if (isvector(startAng)) then
			startAng = ConvertToAngle(newPos, startAng)
		end
		if (isvector(endAng)) then
			endAng = ConvertToAngle(newPos, endAng)
		end

		newAng = !endAng and LerpAngShort(
			FrameTime() * 2,
			oldAng,
			FocusBoneAngle(shotFocusEntity, shot.focusBone, newPos, oldAng)
		)
			or LerpAngShort(
				easeCamFunc and easeCamFunc(shotProgress) or shotProgress,
				shot.startAng and shotFocusEntity:LocalToWorldAngles(startAng) or startAng,
				shotFocusEntity:LocalToWorldAngles(endAng)
			)

		oldAng = newAng
	else
		if (shot.bSpline and shot.startTan and shot.endTan) then
			newPos = ix.cinematic.HermiteArc(startPos, shot.startTan, endPos, shot.endTan, shotProgress)
		else
			newPos = bBezier and math_QuadraticBezier(
				easeCamFunc and easeCamFunc(shotProgress) or shotProgress,
				startPos,
				bezierZeroPoint,
				endPos
			)
				or LerpVector(easeCamFunc and easeCamFunc(shotProgress) or shotProgress, startPos, endPos)
		end

		if (isvector(startAng)) then
			startAng = ConvertToAngle(newPos, startAng)
		end
		if (isvector(endAng)) then
			endAng = ConvertToAngle(newPos, endAng)
		end

		local angProgress = shot.bSpline and shotProgress or (easeCamFunc and easeCamFunc(shotProgress) or shotProgress)
		newAng = LerpAngShort(angProgress, startAng, endAng)
		oldAng2 = newAng
	end

	local startFOV = shot.startFOV or (prevShot and prevShot.endFOV) or fov
	local newFov = shot.bSpline and Lerp(shotProgressFOV, startFOV, shot.endFOV)
		or GetShotEasedValue(startFOV, shot.endFOV, shot.fovEaseFunc, shotProgressFOV)

	local bLookActive = false

	if (shot.bLookAt and !shot.bFocusBased) then
		local elapsed = CurTime() - startTime
		local bAbs = shot.lookAtClipStart != nil and shot.lookAtClipEnd != nil and shot.tStart != nil
		local cur = bAbs and (shot.tStart + elapsed) or elapsed
		local from = bAbs and shot.lookAtClipStart or shot.lookAtFrom or 0
		local to = bAbs and shot.lookAtClipEnd or shot.lookAtTo or duration or elapsed
		if (cur >= from - 0.01 and cur <= to + 0.05) then
			bLookActive = true
			local TL = ix.cinematic.util
			local vc = shot.vcam or {}

			local resolved, sumPos = TL.ResolveTargets(
				vc.targets,
				{
					entityRef = shot.lookAtId,
					bone = shot.lookAtBone,
					screenX = vc.screenX,
					screenY = vc.screenY
				},
				function(ref)
					local ent = GetLookAtEntity(cinematicID, ref)

					return IsValid(ent) and ent or nil
				end,
				function(ent, bone) return TL.ResolveAimBase(ent, bone) end,
				function(ent) return ent:GetPos() end
			)

			if (#resolved > 0) then
				local primary = resolved[1]
				local w = ix.cinematic.vcam.EdgeBlend(
					(bAbs or shot.lookAtBlendIn) and (cur - from) or math.huge,
					(bAbs or shot.lookAtBlendOut) and (to - cur) or math.huge,
					shot.lookAtBlend or 0.6
				)
				local radius = (#resolved == 1 and vc.fovFit and vc.fovFit > 0 and primary.ref.BoundingRadius)
					and primary.ref:BoundingRadius() or 0

				newPos, newAng, newFov = ix.cinematic.vcam.SolveOne({
					pos = newPos,
					ang = newAng,
					fov = newFov,
					aimBase = primary.point,
					targets = resolved,
					targetPos = (#resolved > 1) and (sumPos / #resolved) or primary.ref:GetPos(),
					targetAng = primary.ref:GetAngles(),
					radius = radius,
					w = w,
					aspect = ScrW() / ScrH(),
					mode = "engine",
					dt = FrameTime(),
					aimSmooth = GetConVar("ix_cine_aimsmooth"):GetFloat(),
					clip = vc
				}, vcamState)
			end
		else
			vcamState = {}
		end
	end

	if (shot.particles) then
		local list = {}

		for _, pc in ipairs(shot.particles) do
			list[#list + 1] = {
				effect = pc.effect,
				from = pc.from,
				to = pc.to,
				entityRef = pc.entityRef,
				pos = pc.pos
			}
		end

		ix.cinematic.particles.Sync(list, (shot.tStart or 0) + (CurTime() - startTime),
			function(id) return GetLookAtEntity(cinematicID, id) end
		)
	elseif (next(ix.cinematic.particles.active) != nil) then
		ix.cinematic.particles.Sync(nil)
	end

	if (ix.cinematic.audio) then
		if (shot.emitSounds) then
			local alist = {}

			for _, em in ipairs(shot.emitSounds) do
				alist[#alist + 1] = {
					sound = em.sound,
					from = em.from,
					to = em.to,
					entityRef = em.entityRef,
					volume = em.volume,
					pos = em.pos
				}
			end

			ix.cinematic.audio.Sync(alist, (shot.tStart or 0) + (CurTime() - startTime),
				function(id) return GetLookAtEntity(cinematicID, id) end
			)
		elseif (next(ix.cinematic.audio.active) != nil) then
			ix.cinematic.audio.Sync(nil)
		end
	end

	if (cinemaster.localActive) then
		local dyaw = math_AngleDifference(cinemaster.localAnchorYaw or 0, cinemaster.localRefYaw or 0)
		local off = newPos - (cinemaster.localRefPos or vector_origin)
		off:Rotate(Angle(0, dyaw, 0))
		newPos = (cinemaster.localAnchorPos or vector_origin) + off
		newAng = newAng + Angle(0, dyaw, 0)
	end

	if (shot.bCameraShake) then
		local shakeTime = shot.tStart and (shot.tStart + (CurTime() - startTime)) or CurTime()
		local sp, sa = ix.cinematic.runtime.Shake(shakeTime, shot.cameraShakeMultiplier)
		newPos, newAng = newPos + sp, newAng + sa
	end

	local tau = GetConVar("ix_cine_smoothing"):GetFloat()
	if (bLookActive) then
		smoothPos, smoothAng, smoothFov = newPos, newAng, newFov
	elseif (tau and tau > 0) then
		if (!smoothPos) then
			smoothPos, smoothAng, smoothFov = newPos, newAng, newFov
		else
			local a = 1 - math_exp(-FrameTime() / tau)
			smoothPos = LerpVector(a, smoothPos, newPos)
			smoothAng = LerpAngShort(a, smoothAng, newAng)
			smoothFov = Lerp(a, smoothFov, newFov)
		end

		newPos, newAng, newFov = smoothPos, smoothAng, smoothFov
	end

	ix.cinematic.PublishFX(function(n)
		local f = shot.fx and shot.fx[n]
		return f and Lerp(shotProgress, f[1], f[2]) or nil
	end)

	local view = {
		origin = newPos,
		angles = newAng + client:GetViewPunchAngles(),
		fov = newFov,
		drawviewer = true
	}

	return view
end

netstream.Hook("ixCinematicTransition", function(chapter, chapterName, creditsDuration, chapterDuration, snd)
	local chapterTransition = vgui_Create("ixGCChapterAnnounce")
	chapterTransition:SetChapter(chapter:utf8upper())
	chapterTransition:SetChapterName(chapterName:utf8upper())
	chapterTransition:SetCreditsDuration(creditsDuration)
	chapterTransition:SetChapterDuration(chapterDuration)

	if (snd) then
		chapterTransition:StartMusic(snd)
	end

	chapterTransition:Start()
end)
