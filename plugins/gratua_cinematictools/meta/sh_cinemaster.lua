local isvector = isvector
local math_floor = math.floor
local ipairs = ipairs
local math_Clamp = math.Clamp
local LerpVector = LerpVector
local CurTime = CurTime
local pairs = pairs
local netstream = netstream
local LocalPlayer = LocalPlayer
local ix = ix
local coroutine_create = coroutine.create
local coroutine_yield = coroutine.yield

local CINEMASTER = ix.meta.cinemaster or {}
CINEMASTER.cinematicID = ""
CINEMASTER.shots = {}
CINEMASTER.currentShot = 0
CINEMASTER.currentShotStartTime = 0
CINEMASTER.timeSinceShotStart = 0
CINEMASTER.pvsPositions = {}
CINEMASTER.scene = {}
CINEMASTER.seamlessShots = {}
CINEMASTER.coroutine = false
CINEMASTER.bDebug = false
CINEMASTER.__index = CINEMASTER

function CINEMASTER:New(sceneID, sceneData)
	local cinemaster = setmetatable({}, self)
	cinemaster:SetScene(sceneID, sceneData)

	return cinemaster
end

function CINEMASTER:__tostring()
	return "cinemaster["..self.cinematicID.."]"
end

function CINEMASTER:__eq(other)
	return self:GetID() == other:GetID()
end

function CINEMASTER:GetID()
	return self.cinematicID
end

local PVS_MAX = 96

function CINEMASTER:SortPVSPositions()
	local positions, seen = {}, {}

	local function Add(pos)
		if (!isvector(pos) or #positions >= PVS_MAX) then return end
		local k = math_floor(pos.x / 256).."_"..math_floor(pos.y / 256).."_"..math_floor(pos.z / 256)
		if (!seen[k]) then
			seen[k] = true
			positions[#positions + 1] = pos
		end
	end

	for _, shot in ipairs(self.shots) do
		if (#positions >= PVS_MAX) then break end
		local a, b = shot.startPos, shot.endPos
		if (!shot.bFocusBased and isvector(a) and isvector(b)) then
			local steps = math_Clamp(math_floor(a:Distance(b) / 512), 1, 16)

			for i = 0, steps do
				Add(LerpVector(i / steps, a, b))
			end
		else
			Add(a)
			Add(b)
		end
	end

	return positions
end

function CINEMASTER:GetPVSPositions()
	return self.pvsPositions
end

function CINEMASTER:SetScene(sceneID, scene)
	self.cinematicID = sceneID
	self.shots = scene.shots
	self.currentShot = 1
	self.scene = scene
	self.currentShotStartTime = CurTime()
	self.timeSinceShotStart = 0
	self.seamlessShots = {}
	self.pvsPositions = self:SortPVSPositions()
end

function CINEMASTER:GetCurrentShot()
	return self.shots[self.currentShot]
end

local function RunShotAudio(self, shot)
	if (shot.bSoundstreamFade) then
		ix.music.Soundstream:StopSound(shot.soundstreamFadeTime)
	end

	if (shot.soundstreamSwitch) then
		ix.music.Soundstream:PlaySound(
			shot.soundstreamSwitch,
			shot.soundstreamDuration or nil,
			nil,
			nil,
			shot.soundstreamLoop or nil,
			shot.soundstreamFadeIn or nil,
			shot.soundstreamVolume or 1,
			shot.soundstreamFadeTime or nil
		)
	end
end

function CINEMASTER:SwitchShot(shot)
	local newShotIndex = shot or self.currentShot + 1

	if (self.currentShot == shot) then
		return
	end

	local newShot = self.shots[newShotIndex]
	local oldShot = self.shots[self.currentShot]

	if (newShot) then
		if (SERVER) then
			if (oldShot and oldShot.endFunc) then
				oldShot:endFunc(self.scene, self)
			end

			for _, client in pairs(self.scene.clients) do
				netstream.Start(client, "ixSwitchShot", newShotIndex)
			end

			RunShotAudio(self, newShot)
		else
			if (oldShot and oldShot.bFade and oldShot.bFade.finish) then
				LocalPlayer():ScreenFade(oldShot.fadeType, oldShot.fadeColor, oldShot.fadeTime, oldShot.fadeHoldTime)
			end
		end

		self.currentShot = newShotIndex

		if (CLIENT) then
			if (newShot.bFade and newShot.bFade.start) then
				LocalPlayer():ScreenFade(newShot.fadeType, newShot.fadeColor, newShot.fadeTime, newShot.fadeHoldTime)
			end

			if (newShot.subtitles) then
				ix.subtitles.AddList(newShot.subtitles, "cinemaster")
			end
		else
			if (newShot.startFunc) then
				newShot:startFunc(self.scene, self)
			end
		end

		self.timeSinceShotStart = 0
		self.currentShotStartTime = CurTime()
	else
		self:Destroy()
	end
end

function CINEMASTER:GetCurrentShotST()
	return self.currentShotStartTime
end

function CINEMASTER:Initialize()
	if (SERVER) then
		local shot = self:GetCurrentShot()
		if (shot.startFunc) then
			shot:startFunc(self.scene, self)
		end

		RunShotAudio(self, shot)
	end

	if (CLIENT) then
		self:BuildSeamlessShotMap()
		self:Wake()
	end
end

if (CLIENT) then
	function CINEMASTER:BuildSeamlessShotMap()
		local seamlessShots = {}
		for i, shot in ipairs(self.shots) do
			if (shot.seamlessGroupID) then
				if (!seamlessShots[shot.seamlessGroupID]) then
					seamlessShots[shot.seamlessGroupID] = {}
				end

				local seamlessGroup = seamlessShots[shot.seamlessGroupID]
				seamlessGroup[#seamlessGroup + 1] = {
					index = i,
					duration = shot.duration
				}
			end
		end

		self.seamlessShots = seamlessShots
	end

	function CINEMASTER:IsSeamless(shot)
		return shot.seamlessGroupID
	end

	function CINEMASTER:GetShotDuration(shot, bTotal)
		local seamlessID = shot.seamlessGroupID
		if (seamlessID and bTotal) then
			local totalDuration = 0
			for _, seamlessShot in ipairs(self.seamlessShots[seamlessID]) do
				totalDuration = totalDuration + seamlessShot.duration
			end

			return totalDuration
		else
			return shot.duration
		end
	end
end

function CINEMASTER:Destroy()
	local oldShot = self.shots[self.currentShot]

	if (SERVER) then
		self.scene:Finish()

		if (oldShot and oldShot.endFunc) then
			oldShot:endFunc(self.scene, self)
		end
	else
		if (oldShot and oldShot.bFade and oldShot.bFade.finish) then
			LocalPlayer():ScreenFade(oldShot.fadeType, oldShot.fadeColor, oldShot.fadeTime, oldShot.fadeHoldTime)
		end

		ix.subtitles.Clear("cinemaster")
	end

	ix.cinematic.storedCinemasters[self.cinematicID] = nil
	self.coroutine = nil
end

function CINEMASTER:Wake()
	local shot = self:GetCurrentShot()
	if (shot.bFade and shot.bFade.start) then
		LocalPlayer():ScreenFade(shot.fadeType, shot.fadeColor, shot.fadeTime, shot.fadeHoldTime)
	end

	if (shot.subtitles) then
		ix.subtitles.AddList(shot.subtitles, "cinemaster")
	end

	self.coroutine = coroutine_create(function() self:SceneCoroutine() end)
end

function CINEMASTER:GetShotProgress()
	local shot = self:GetCurrentShot()
	local duration = shot and shot.duration
	if (!duration or duration <= 0) then return 0 end

	return math_Clamp((CurTime() - self:GetCurrentShotST()) / duration, 0, 1)
end

function CINEMASTER:GetShotFOVProgress()
	local shot = self:GetCurrentShot()
	local duration = shot and shot.duration
	if (!duration or duration <= 0) then return 0 end

	return math_Clamp((CurTime() - self:GetCurrentShotST()) / (duration + (shot.hold or 0)), 0, 1)
end

if (CLIENT) then
	function CINEMASTER:SceneCoroutine()
		while (true) do
			self.timeSinceShotStart = CurTime() - self:GetCurrentShotST()

			local shot = self:GetCurrentShot()
			if (!shot.bOverrideDuration and self.timeSinceShotStart >= (shot.duration + shot.hold)) then
				self:SwitchShot()
			end

			coroutine_yield()
		end
	end
else
	function CINEMASTER:SceneCoroutine(scene)
		self.timeSinceShotStart = CurTime() - self:GetCurrentShotST()

		if (ix.cinematic.UpdateActorPaths) then
			ix.cinematic.UpdateActorPaths(self)
		end

		local shot = self:GetCurrentShot()
		if (self.timeSinceShotStart >= shot.duration + shot.hold) then
			self:SwitchShot()
		end
	end
end

ix.meta.cinemaster = CINEMASTER
