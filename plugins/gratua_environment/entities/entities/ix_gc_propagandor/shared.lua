ENT.Type = "anim"

ENT.PrintName = "Darver Emitter"
ENT.Author = "Naast"
ENT.Category = "[Gra'tua Cuun] Environment"

ENT.Spawnable		= true
ENT.AdminOnly		= true
ENT.PhysgunDisable = true
ENT.PhysgunAllowAdmin = true
ENT.AutomaticFrameAdvance = true

ENT.emitterModel = "models/niksacokica/temple/temple_holodish.mdl"

ENT.darverModel = "models/konnie/asapgaming/destiny2/luxe2.mdl"
ENT.darverHeight = 48
ENT.darverScale = 2
ENT.darverIdleSequence = "idle_suitcase"

ENT.listenRadius = 400
ENT.lookRadius = 900
ENT.lookPoseRate = 70
ENT.speechDelay = {10, 15}
ENT.speechBlendIn = 0.45
ENT.speechBlendOut = 0.75

ENT.speakAnms = {"talk_speaking"}

ENT.idleGestures = {
	"gesture_adjust0",
	"gesture_adjust1",
	"gesture_cold",
	"gesture_hot",
	"gesture_waiting",
	"gesture_looking"
}

ENT.speeches = {
	"darver/darver_propaganda1.wav",
	"darver/darver_propaganda2.wav",
	"darver/darver_propaganda3.wav",
	"darver/darver_propaganda4.wav",
	"darver/darver_propaganda5.wav",
	"darver/darver_propaganda6.wav",
	"darver/darver_propaganda7.wav",
	"darver/darver_propaganda8.wav"
}

ENT.speechText = {
	["darver/darver_propaganda1.wav"] = "darverPropaganda1",
	["darver/darver_propaganda2.wav"] = "darverPropaganda2",
	["darver/darver_propaganda3.wav"] = "darverPropaganda3",
	["darver/darver_propaganda4.wav"] = "darverPropaganda4",
	["darver/darver_propaganda5.wav"] = "darverPropaganda5",
	["darver/darver_propaganda6.wav"] = "darverPropaganda6",
	["darver/darver_propaganda7.wav"] = "darverPropaganda7",
	["darver/darver_propaganda8.wav"] = "darverPropaganda8"
}

ENT.speakerPhrase = "darverSpeaker"

ENT.subtitleRadius = 1600

function ENT:SetupDataTables()
	self:NetworkVar("Entity", 0, "Projection")
	self:NetworkVar("Bool", 0, "Speaking")
end

function ENT:Initialize()
	self:SetModel(self.emitterModel)
	self:PhysicsInit(SOLID_VPHYSICS)
	self:SetSolid(SOLID_VPHYSICS)

	local physObj = self:GetPhysicsObject()

	if (IsValid(physObj)) then
		physObj:EnableMotion(false)
		physObj:Sleep()
	end

	if (SERVER) then
		self:CreateProjection()
	end
end

function ENT:OnRemove()
	if (IsValid(self.darver)) then
		self.darver:Remove()
	end
end

if (!SERVER) then return end

function ENT:CreateProjection()
	local darver = ents.Create("ix_gc_scenic_character")

	if (!IsValid(darver)) then return end

	darver:SetModel(self.darverModel)
	darver:SetPos(self:LocalToWorld(Vector(0, 0, self.darverHeight)))
	darver:SetAngles(self:GetAngles())
	darver:Spawn()
	darver:SetParent(self)
	darver:SetModelScale(self.darverScale)
	darver:ResetSequence(self.darverIdleSequence)

	darver.speakAnms = self.speakAnms
	darver.speeches = self.speeches
	darver.randomIdleAnimations = table.Copy(self.idleGestures)
	darver.lookAtPlayers = true
	darver.lookRadius = self.lookRadius
	darver.lookPoseRate = self.lookPoseRate

	self.darver = darver
	self:SetProjection(darver)

	darver:AddToCoroutine(function()
		self:PropagandaLoop()
	end)

	timer.Simple(0.1, function()
		if (!IsValid(darver)) then return end

		ix.vfx:ToggleVFX("redhologram", darver, true)
	end)
end

function ENT:HasListener()
	local origin = self:GetPos()
	local radiusSqr = self.listenRadius * self.listenRadius

	for _, client in player.Iterator() do
		if (client:GetPos():DistToSqr(origin) <= radiusSqr) then
			return true
		end
	end

	return false
end

function ENT:Speak(speech)
	local darver = self.darver

	local analysis = ix.subtitles.Analyse(speech)
	local duration = (analysis and analysis.duration) or SoundDuration(speech)

	darver:EmitSound(speech, 100, 100, 1, CHAN_VOICE)
	self:SetSpeaking(true)

	local phrase = self.speechText[speech]

	if (phrase) then
		darver:Subtitle(nil, {
			phrase = phrase,
			speakerPhrase = self.speakerPhrase,
			sound = speech,
			range = self.subtitleRadius,
			source = "propagandor"
		})
	end

	darver:PlayGesture(darver.speakAnms[math.random(#darver.speakAnms)], {
		slot = "speech",
		loop = true,
		hold = math.max(duration - self.speechBlendIn, 0),
		blendIn = self.speechBlendIn,
		blendOut = self.speechBlendOut
	})

	return duration + self.speechBlendOut
end

function ENT:PropagandaLoop()
	local darver = self.darver

	coroutine.wait(5)

	while (IsValid(self) and IsValid(darver)) do
		local speech = self:HasListener() and darver:GetRandomSpeech()

		if (!speech) then
			coroutine.wait(1)
			continue
		end

		coroutine.wait(self:Speak(speech))
		self:SetSpeaking(false)

		coroutine.wait(math.random(self.speechDelay[1], self.speechDelay[2]))
	end
end
