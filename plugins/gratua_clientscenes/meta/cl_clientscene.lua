local ClientsideModel = ClientsideModel
local Vector = Vector
local LocalPlayer = LocalPlayer
local CreateParticleSystem = CreateParticleSystem
local table_insert = table.insert
local ipairs = ipairs
local IsValid = IsValid
local async = async
local hook_Remove = hook.Remove
local ix = ix
local ents_GetAll = ents.GetAll
local CreateSound = CreateSound
local game_GetWorld = game.GetWorld
local SoundDuration = SoundDuration
local coroutine_wait = coroutine.wait
local istable = istable
local tostring = tostring
local CurTime = CurTime
local hook_Add = hook.Add
local render_DepthRange = render.DepthRange

local CSCENE = ix.meta.cscene or {}
CSCENE.__index = CSCENE
CSCENE.id = ""
CSCENE.name = ""
CSCENE.CSEnts = {}
CSCENE.shots = {}
CSCENE.currentShot = 0

function CSCENE:__tostring()
	return "CSCENE-"..self.id
end

function CSCENE:__eq(other)
	return self:GetID() == other:GetID()
end

function CSCENE:AddEntity(mdl, rendergroup)
	local CSEnt = ClientsideModel(mdl, rendergroup)
	self.CSEnts[#self.CSEnts + 1] = CSEnt

	return CSEnt
end

function CSCENE:GetEntities()
	return self.CSEnts
end

function CSCENE:ScaleDownBones(ent, excludedBones)
	ent:SetupBones()

	local nan = 0 / 0
	local nanVector = Vector(nan, nan, nan)

	for i = 0, ent:GetBoneCount() - 1 do
		local boneName = ent:GetBoneName(i)
		if (boneName == "__INVALIDBONE__") then
			continue
		end

		local bIgnore = false
		for i2 = 1, #excludedBones do
			local needle = excludedBones[i2]
			if (boneName:find(needle)) then
				bIgnore = true
				break
			end
		end

		if (bIgnore) then
			continue
		end

		ent:ManipulateBoneScale(i, nanVector)
	end
end

function CSCENE:GetLocalPlayerSEP()
	local ang = LocalPlayer():EyeAngles()
	ang.r = 0
	ang.p = 0

	return ang:Forward()
end

function CSCENE:PreRemove()
end

function CSCENE:AddParticle(particleName, ent, pattach, attNum)
	local particle = CreateParticleSystem(ent or LocalPlayer(), particleName, pattach or PATTACH_POINT_FOLLOW, attNum or 0)

	table_insert(self.particles, particle)

	return particle
end

function CSCENE:ClearParticles()
	for _, v in ipairs(self.particles) do
		if (!IsValid(v)) then continue end
		v:StopEmission(false, true, false)
	end

	self.particles = {}
end

function CSCENE:OnRemove()
	self:PreRemove()

	for _, v in ipairs(self.asyncs) do
		async.Remove(v)
	end

	self:ClearParticles()

	for _, ent in ipairs(self:GetEntities()) do
		if (!IsValid(ent)) then continue end

		ent:Remove()
	end

	self.CSEnts = {}
	hook_Remove("PostDrawTranslucentRenderables", self:GetUniqueID())

	local plugin = ix.plugin.Get("gratua_clientscenes")
	if (plugin) then
		plugin:CSceneEnd(self:GetID(), true)
	end
end

function CSCENE:GetUniqueID()
	return "___CSCENE-"..self:GetID()
end

function CSCENE:HideWorld()
	if (self.bHideWorld == false) then return end

	for _, ent in ipairs(ents_GetAll()) do
		if (ent == LocalPlayer()) then
			continue
		end

		ent.ixCSCENEOldND = ent:GetNoDraw()
		ent:SetNoDraw(true)
	end
end

function CSCENE:UnhideWorld()
	if (self.bHideWorld == false) then return end

	for _, ent in ipairs(ents_GetAll()) do
		if (ent.ixCSCENEOldND == nil) then
			continue
		end

		if (ent:GetNoDraw() != ent.ixCSCENEOldND) then
			ent:SetNoDraw(ent.ixCSCENEOldND)
		end

		ent.ixCSCENEOldND = nil
	end
end

function CSCENE:Destroy()
	self:UnhideWorld()
	self:OnEnd()
	self:OnRemove()
end

function CSCENE:PlayLine(lineStr, volume)
	local line = CreateSound(game_GetWorld(), lineStr)
	line:SetSoundLevel(0)
	line:PlayEx(volume or 0.9, 100)

	return SoundDuration(lineStr), line
end

function CSCENE:PlayLineAndWait(lineStr, volume)
	local sndDur, line = self:PlayLine(lineStr, volume)

	return line, coroutine_wait(sndDur)
end

function CSCENE:Say(text, lineStr, opts)
	opts = opts or {}

	local data = {
		sound = lineStr,
		speaker = opts.speaker,
		colour = opts.colour,
		source = "cscene"
	}

	if (istable(text)) then
		data.blocks = text
	else
		data.text = text
	end

	ix.subtitles.Add(data)

	if (!lineStr) then return end

	local analysis = ix.subtitles.Analyse(lineStr)
	local line = self:PlayLine(lineStr, opts.volume)

	return line, coroutine_wait((analysis and analysis.duration) or SoundDuration(lineStr) or 0)
end

function CSCENE:Async(id, func)
	self.asyncs = self.asyncs or {}

	local uniqueID = tostring(self)..id
	async.Add(uniqueID, func)

	table_insert(self.asyncs, uniqueID)
end

function CSCENE:SetShot(shotID)
	if (self.currentShot) then
		local lastShot = self.shots[self.currentShot]
		if (lastShot and lastShot.onEnd) then
			self:Async(self.currentShot.."onEnd", function()
				lastShot:onEnd(self)
			end)
		end
	end

	local newShot = self.shots[shotID]
	if (newShot and newShot.onStart) then
		self.shotStart = CurTime()
		self:Async(shotID.."onStart", function()
			newShot:onStart(self)
			self:IncrShot()
		end)
	end

	self.currentShot = shotID
end

function CSCENE:IncrShot()
	self:SetShot(self.currentShot + 1)

	return self.shots[self.currentShot + 1] != nil
end

function CSCENE:OnActive()
	self.currentShot = 0
	self.asyncs = {}

	self:HideWorld()

	self.particles = {}
	self.startTime = CurTime()

	self:OnStart()

	hook_Add("PostDrawTranslucentRenderables", self:GetUniqueID(), function(bDrawingDepth, bDrawingSkybox, isDraw3DSkybox)
		local flowResult = self:Flow(bDrawingDepth, bDrawingSkybox, isDraw3DSkybox)

		if (flowResult) then
			return
		end

		if (self.currentShot) then
			local shot = self.shots[self.currentShot]
			if (shot and shot.postBasicFlow) then
				shot:postBasicFlow(self, bDrawingDepth, bDrawingSkybox, isDraw3DSkybox)
			end
		end

		for _, v in ipairs(self:GetEntities()) do
			if (!IsValid(v)) then continue end

			if (v.preDrawModel) then
				v:preDrawModel(self, bDrawingDepth, bDrawingSkybox, isDraw3DSkybox)
			end

			if (!v.bNoDrawModel) then
				if (v.bIgnoreDepth) then
					render_DepthRange(0, 0)
				end

				v:DrawModel()

				if (v.bIgnoreDepth) then
					render_DepthRange(0, 1)
				end
			end

			if (v.postDrawModel) then
				v:postDrawModel(self, bDrawingDepth, bDrawingSkybox, isDraw3DSkybox)
			end

			if (v.Think) then
				v:Think()
			end
		end

		if (self.currentShot) then
			local shot = self.shots[self.currentShot]
			if (shot and shot.flow) then
				shot:flow(self, bDrawingDepth, bDrawingSkybox, isDraw3DSkybox)
			end
		end

		if (self.PlayerDraw) then
			self:PlayerDraw(bDrawingDepth, bDrawingSkybox, isDraw3DSkybox)
		end

		for _, particle in ipairs(self.particles) do
			if (!IsValid(particle)) then continue end

			particle:Render()
		end

		if (self.PostFlow) then
			self:PostFlow(bDrawingDepth, bDrawingSkybox, isDraw3DSkybox)
		end
	end)
end

function CSCENE:Flow(bDrawingDepth, bDrawingSkybox, isDraw3DSkybox)

end

function CSCENE:PostFlow(bDrawingDepth, bDrawingSkybox, isDraw3DSkybox)
end

function CSCENE:OnStart()
end

function CSCENE:OnEnd()
end

function CSCENE:GetID()
	return self.id
end

ix.meta.cscene = CSCENE
