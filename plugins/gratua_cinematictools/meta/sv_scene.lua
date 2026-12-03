local SCENE = ix.meta.scene or {}
SCENE.uniqueID = ""
SCENE.name = ""
SCENE.description = ""
SCENE.map = ""
SCENE.storedEntities = {}
SCENE.storedParticles = {}
SCENE.storedEffects = {}
SCENE.clients = {}
SCENE.shots = {}
SCENE.OnInit = false
SCENE.OnRegister = false
SCENE.bDebug = false
SCENE.__index = SCENE

function SCENE:New(uniqueID, map, path)
	local scene = setmetatable({}, self)
	scene.uniqueID = uniqueID
	scene.name = scene.name
	scene.description = scene.description
	scene.map = map
	scene.path = path
	scene.OnInit = scene.OnInit
	scene.shots = {}
	scene.storedEntities = {}
	scene.storedParticles = {}
	scene.storedEffects = {}
	scene.clients = {}

	return scene
end

function SCENE:__tostring()
	return "scene["..self.uniqueID.."]"
end

function SCENE:__eq(other)
	return self:GetID() == other:GetID()
end

function SCENE:GetID()
	return self.uniqueID
end

function SCENE:OverridenShotFinish(shot)

end

function SCENE:AddShot(data)
	self.shots[#self.shots + 1] = {
		startPos = data.startPos or false,
		endPos = data.endPos,
		startAng = data.startAng or false,
		endAng = data.endAng,
		camEaseFunc = data.camEaseFunc or false,

		bBezier = data.bBezier or false,
		bezierZeroPoint = data.bezierZeroPoint or Vector(0, 0, 0),

		startFOV = data.startFOV or false,
		endFOV = data.endFOV,
		fovEaseFunc = data.fovEaseFunc or false,
		fovOverrideFunc =  data.fovOverrideFunc or false,

		duration = data.duration,
		bOverrideDuration = data.bOverrideDuration,
		camFrameTimeMul = data.camFrameTimeMul,

		bFocusBased = data.bFocusBased or false,
		focusEntityFilter = data.focusEntityFilter,
		focusBone = data.focusBone,
		focusDistance = data.focusDistance,
		focusPosOverride = data.focusPosOverride,
		focusAngOverride = data.focusAngOverride,
		focusActionOverride = data.focusActionOverride,

		bFade = data.bFade or false,
		fadeType = data.fadeType,
		fadeColor = data.fadeColor,
		fadeTime = data.fadeTime,
		fadeHoldTime = data.fadeHoldTime,

		bSoundstreamFade = data.bSoundstreamFade or false,
		soundstreamFadeTime = data.soundstreamFadeTime,
		bIsLyricSong = data.bIsLyricSong,
		soundstreamSwitch = data.soundstreamSwitch,

		subtitles = data.subtitles,

		startFunc = data.startFunc or false,
		endFunc = data.endFunc or false,

		bCameraShake = data.bCameraShake or false,
		cameraShakeMultiplier = data.cameraShakeMultiplier,

		hooks = data.hooks or false,

		seamlessGroupID = data.seamlessGroupID or false,
		hold = data.hold or 0,
		bCredits = data.bCredits or false
	}
end

function SCENE:SetViewEntity(ent)
	for _, client in ipairs(self.clients) do
		if (!IsValid(client)) then continue end

		client:SetViewEntity(ent)
	end
end

function SCENE:SetViewPos(pos)
	for _, client in ipairs(self.clients) do
		if (!IsValid(client)) then continue end

		client:SetPos(pos)
	end
end

function SCENE:SetFocusedEntity(ent, focus)
	if (focus) then
		if (istable(focus)) then
			for _, v in pairs(focus) do
				SetNetVar("ix"..self.uniqueID..tostring(v).."Focus", ent:EntIndex())
			end
		else
			SetNetVar("ix"..self.uniqueID..tostring(focus).."Focus", ent:EntIndex())
		end

		ent:CallOnRemove("ixSceneNVAR", function(fEnt)
			if (istable(focus)) then
				for _, v in pairs(focus) do
					SetNetVar("ix"..self.uniqueID..tostring(v).."Focus", nil)
				end
			else
				SetNetVar("ix"..self.uniqueID..tostring(focus).."Focus", nil)
			end
		end)
	end
end

function SCENE:AddEntity(class, focus, bDeleteOnFinish, finishCallback)
	local ent = ents.Create(class)

	if (focus) then
		self:SetFocusedEntity(ent, focus)
	end

	self.storedEntities[#self.storedEntities + 1] = {
		object = ent,
		bDeleteOnFinish = bDeleteOnFinish,
		finishCallback = !bDeleteOnFinish and finishCallback or nil
	}

	return ent
end

function SCENE:GetSceneEntity(id)
	return self.entitiesById and self.entitiesById[id]
end

function SCENE:SetClients(clients)
	self.clients = clients
end

function SCENE:CustomInit(cinemaster, ...)
end

function SCENE:Initialize(...)
	self:Start(...)
end

function SCENE:RunBehaviour(customFunc)
	while (true) do
		customFunc()
		coroutine.yield()
	end
end

function SCENE:CreateCoroutine(customFunc)
	ix.cinematic.sceneCoroutines[self.uniqueID] = coroutine.create(
		function()
			self:RunBehaviour(customFunc)
		end
	)
end

function SCENE:Start(...)
	local cinemaster = ix.cinematic:CreateNewCinemaster(self.uniqueID, self)
	for _, client in pairs(self.clients) do
		client.ixScene = self
		client.ixCinemaster = cinemaster
		client.ixSceneOldPos = client:GetPos()
		client.ixSceneWasInNoclip = client:GetMoveType() == MOVETYPE_NOCLIP
		client:SetLocalVar("ixScene", self:GetID())

		client:SetNoTarget(true)
		client:DrawShadow(false)
		client:SetNoDraw(true)
		client:Flashlight(false)

		netstream.Start(client, "ixStartScene", util.TableToJSON(self))
	end

	self:CustomInit(cinemaster, ...)

	cinemaster:Initialize()

	if (self.OnInit) then
		self:OnInit(cinemaster)
	end

	self:CreateCoroutine(function()
		cinemaster:SceneCoroutine(self)
	end)
end

function SCENE:SimpleTimer(time, callback)
	timer.Simple(time, function()
		if (!ix.cinematic.sceneCoroutines[self:GetID()]) then return end

		callback()
	end)
end

function SCENE:OnFinish()
end

function SCENE:Finish()
	if (self.OnFinish) then
		self:OnFinish()
	end

	for _, client in pairs(self.clients) do
		if (!IsValid(client)) then continue end

		client.ixScene = nil
		client:SetLocalVar("ixScene", nil)
		client.ixCinemaster = nil

		if (client.ixSceneOldPos) then
			client:SetPos(client.ixSceneOldPos)
			client.ixSceneOldPos = nil
		end

		client:SetNoTarget(false)
		client:DrawShadow(true)
		client:SetNoDraw(false)

		client:SetViewEntity(client)

		if (client:IsAdmin() and client.ixSceneWasInNoclip) then
			client:ConCommand("noclip")
		end

		client.ixSceneWasInNoclip = nil

		netstream.Start(client, "ixEndScene", util.TableToJSON(self))
	end

	for k, stored in ipairs(self.storedEntities) do
		if (!IsValid(stored.object)) then
			continue
		end

		if (stored.bDeleteOnFinish) then
			stored.object:Remove()
			continue
		end

		if (stored.finishCallback) then
			stored.finishCallback(stored.object)
		end
	end

	self.storedEntities = {}
	self.storedParticles = {}
	self.storedEffects = {}
	self.clients = {}

	ix.cinematic.sceneCoroutines[self.uniqueID] = nil
end

ix.meta.scene = SCENE
