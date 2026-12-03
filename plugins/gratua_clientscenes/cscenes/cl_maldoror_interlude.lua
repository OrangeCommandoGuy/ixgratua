local tab = {
	[ "$pp_colour_addr" ] = 0.05,
	[ "$pp_colour_addg" ] = 0,
	[ "$pp_colour_addb" ] = 0,
	[ "$pp_colour_brightness" ] = -0.2,
	[ "$pp_colour_contrast" ] = 2,
	[ "$pp_colour_colour" ] = 1,
	[ "$pp_colour_mulr" ] = 0.02,
	[ "$pp_colour_mulg" ] = 0,
	[ "$pp_colour_mulb" ] = 0
}

local tab2 = {
	[ "$pp_colour_addr" ] = 0,
	[ "$pp_colour_addg" ] = 0,
	[ "$pp_colour_addb" ] = 0,
	[ "$pp_colour_brightness" ] = -999,
	[ "$pp_colour_contrast" ] = 0,
	[ "$pp_colour_colour" ] = 0,
	[ "$pp_colour_mulr" ] = 0,
	[ "$pp_colour_mulg" ] = 0,
	[ "$pp_colour_mulb" ] = 0
}

local fuckedColor = {
	[ "$pp_colour_addr" ] 		= -0.01,
	[ "$pp_colour_addg" ] 		= 0,
	[ "$pp_colour_addb" ] 		= -0.1,
	[ "$pp_colour_brightness" ] = -5,
	[ "$pp_colour_contrast" ]	= 50,
	[ "$pp_colour_colour" ] 	= -50,
	[ "$pp_colour_mulr" ] 		= 90,
	[ "$pp_colour_mulg" ] 		= 0,
	[ "$pp_colour_mulb" ] 		= 0
}

function CSCENE:CreateMaldoror()
	local ent = self:AddEntity("models/player/sw/revan/revan.mdl")
	ent.bIgnoreDepth = true

	function ent:preDrawModel(cscene)
		render.SetStencilWriteMask(0xFF)
		render.SetStencilTestMask(0xFF)
		render.SetStencilReferenceValue(0)
		render.SetStencilFailOperation(STENCIL_KEEP)
		render.SetStencilZFailOperation(STENCIL_KEEP)
		render.ClearStencil()

		render.SetStencilEnable(true)

		render.SetStencilReferenceValue(1)
		render.SetStencilCompareFunction(STENCIL_ALWAYS)
		render.SetStencilPassOperation(STENCIL_REPLACE)
		render.SetStencilFailOperation(STENCILOPERATION_KEEP)
		render.SetStencilZFailOperation(STENCILOPERATION_KEEP)

		render.ClearDepth()
		self:DrawModel()
	end

	function ent:postDrawModel(cscene)
		render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_EQUAL)

		render.DepthRange(0, 0)
			render.SetMaterial(ix.util.GetMaterial("sprites/tp_beam001"))
			render.DrawSprite(self:GetPos() + (self:GetRight() * ( (-15 * self:GetModelScale()) * math.sin(CurTime() * 0.25) * 3)),
			math.max(256 * self:GetModelScale(), (512  * self:GetModelScale()) * (math.sin(CurTime() * 4))),
			512 * self:GetModelScale(),
			Color(255, 255, 255, 255))
		render.DepthRange(1, 0)

		DrawColorModify(fuckedColor)

		render.SetStencilEnable(false)
	end

	function ent:HeadPP()
		local target = self.target
		local headPos = self:GetAttachment(self:LookupAttachment("Eyes")).Pos
		local target_pos = headPos + self:GetAngles():Forward() * 100

		if (IsValid(target)) then
			target_pos = target:GetShootPos()
		end

		local target_angle = (target_pos - headPos):Angle()
		local target_head_angle = target_angle - self:GetAngles()
		target_head_angle:Normalize()

		target_head_angle.yaw = math.Clamp(target_head_angle.yaw, -80, 80)

		self.head_angle = self.head_angle and LerpAngle(FrameTime() * 2, target_head_angle, self.head_angle) or Angle(0, 0, 0)

		self:SetPoseParameter("head_pitch", self.head_angle.pitch)
		self:SetPoseParameter("head_yaw", self.head_angle.yaw)

		self:InvalidateBoneCache()
	end

	function ent:Think()
		self:HeadPP()
	end

	return ent
end

function CSCENE:CreateHunter()
	local ent = self:AddEntity("models/konnie/asapgaming/destiny2/wovenfiresmith.mdl")
	ent.bIgnoreDepth = true
	ent.goalBlend = 1

	function ent:preDrawModel(cscene)
		render.OverrideColorWriteEnable(true, false)
		self:DrawModel()
		render.OverrideColorWriteEnable(false, false)

		self.oldBlend = self.oldBlend or 0
		local lerpedBlend = Lerp(FrameTime() * 2, self.oldBlend, self.goalBlend)
		self.oldBlend = lerpedBlend

		render.SetBlend(lerpedBlend)
	end

	function ent:postDrawModel(cscene)
		render.SetBlend(1)
	end

	function ent:HeadPP()
		local target = self.target
		local headPos = self:GetAttachment(self:LookupAttachment("Eyes")).Pos
		local target_pos = headPos + self:GetAngles():Forward() * 100

		if (IsValid(target)) then
			target_pos = target:GetShootPos()
		end

		local target_angle = (target_pos - headPos):Angle()
		local target_head_angle = target_angle - self:GetAngles()
		target_head_angle:Normalize()

		target_head_angle.yaw = math.Clamp(target_head_angle.yaw, -80, 80)

		self.head_angle = self.head_angle and LerpAngle(FrameTime() * 2, target_head_angle, self.head_angle) or Angle(0, 0, 0)

		self:SetPoseParameter("head_pitch", self.head_angle.pitch)
		self:SetPoseParameter("head_yaw", self.head_angle.yaw)

		self:InvalidateBoneCache()
	end

	function ent:Think()
		self:HeadPP()
	end

	return ent
end

function CSCENE:CreateWatcherMask()
	local ent = self:AddEntity("models/niksacokica/artifacts/artifact_face_mask.mdl")
	ent.bIgnoreDepth = true
	ent.goalBlend = 1

	function ent:preDrawModel(cscene)
		render.OverrideColorWriteEnable(true, false)
		self:DrawModel()
		render.OverrideColorWriteEnable(false, false)

		self.oldBlend = self.oldBlend or 0
		local lerpedBlend = Lerp(FrameTime() * 0.75, self.oldBlend, self.goalBlend)
		self.oldBlend = lerpedBlend

		render.SetBlend(lerpedBlend)
	end

	function ent:postDrawModel(cscene)
		render.SetBlend(1)
	end

	function ent:Think()
		local watchAng = (LocalPlayer():GetPos() - self:GetPos()):Angle()
		self.oldAng = self.oldAng or watchAng

		local lerpedAng = LerpAngle(FrameTime() * 2, self.oldAng, watchAng)

		self:SetAngles(lerpedAng)
		self.oldAng = lerpedAng
	end

	return ent
end

function CSCENE:CreateWitchBox()
	local ent = self:AddEntity("models/niksacokica/items/seed_of_rage_one_piece.mdl")
	ent.bIgnoreDepth = true
	ent.goalBlend = 1
	ent:SetModelScale(90)

	function ent:preDrawModel(cscene)
		render.OverrideColorWriteEnable(true, false)
		self:DrawModel()
		render.OverrideColorWriteEnable(false, false)

		self.oldBlend = self.oldBlend or 0
		local lerpedBlend = Lerp(FrameTime() * 0.75, self.oldBlend, self.goalBlend)
		self.oldBlend = lerpedBlend

		render.SetBlend(lerpedBlend)
	end

	function ent:postDrawModel(cscene)
		render.SetBlend(1)
	end

	function ent:Think()
		local watchAng = (LocalPlayer():GetPos() - self:GetPos()):Angle()
		self.oldAng = self.oldAng or watchAng

		local lerpedAng = LerpAngle(FrameTime() * 2, self.oldAng, watchAng)

		self:SetAngles(lerpedAng)
		self.oldAng = lerpedAng
	end

	return ent
end

function CSCENE:CreateStatue()
	local ent = self:AddEntity("models/niksacokica/temple/temple_bronzium_statue_02_statue.mdl")
	ent.bIgnoreDepth = false
	ent.goalBlend = 1

	function ent:preDrawModel(cscene)
		render.OverrideColorWriteEnable(true, false)
		self:DrawModel()
		render.OverrideColorWriteEnable(false, false)

		self.oldBlend = self.oldBlend or 0
		local lerpedBlend = Lerp(FrameTime() * 0.75, self.oldBlend, self.goalBlend)
		self.oldBlend = lerpedBlend

		render.SetBlend(lerpedBlend)
		self:SetRenderOrigin(self:GetPos() + VectorRand() * 10)
	end

	function ent:postDrawModel(cscene)
		render.SetBlend(1)
	end

	return ent
end

function CSCENE:CreateBurningPlanet()
	local ent = self:AddEntity("models/immigrant/starwars/planet.mdl")
	ent.bIgnoreDepth = false
	ent.goalBlend = 1
	ent:SetSkin(math.random(1, 16))
	ent:SetModelScale(math.random(8, 12))

	function ent:preDrawModel(cscene)
		render.OverrideColorWriteEnable(true, false)
		self:DrawModel()
		render.OverrideColorWriteEnable(false, false)

		self.oldBlend = self.oldBlend or 0
		local lerpedBlend = Lerp(FrameTime(), self.oldBlend, self.goalBlend)
		self.oldBlend = lerpedBlend

		render.SetBlend(lerpedBlend)

		self.basePos = self.basePos or self:GetPos()
		self:SetRenderOrigin(self.basePos + Vector(0, 0, 100 * math.sin(CurTime())))
	end

	function ent:postDrawModel(cscene)
		render.SetBlend(1)
	end

	return ent
end

CSCENE.shots = {
	[1] = {
		onStart = function(self, cscene)
			cscene:Say("A heart of honor and steel suddenly appears. Interesting..", "scenes/maldoror/les chants/va/heartofhonor.wav")

			cscene:Say("I know why you've came here. Perhaps, I owe you an explanation in return for making me free once more.", "scenes/maldoror/les chants/va/explanationinreturn.wav")
		end
	},
	[2] = {
		onStart = function(self, cscene)
			cscene:Say("It is no matter how you have fallen into the The Hand's area of interest, since if you wouldn't be in one - you wouldn't even be here, breaking this cage they've built for me. The only thing that matters is understanding what you're dealing with from now on.", "scenes/maldoror/les chants/va/itisnomatter.wav")
		end,
		flow = function(self, cscene)
			local timeSinceShot = CurTime() - cscene.shotStart
			local appearFactor = math.min(1, timeSinceShot / 5)
			if (timeSinceShot > 15) then
				appearFactor = math.max(0, 1 - (timeSinceShot - 15) / 5)
			end

			render.SetMaterial(ix.util.GetMaterial("gratua/ui_toolkit/factions/hunter_cult_logo_transparent.png"))
			for i = 1, 2 do
				render.DrawSprite(cscene.btVec + cscene.btAng:Forward() * 1200 + cscene.btAng:Right() * ( i == 1 and 650 or -650) + Vector(0, 0, 550),
				521, 814, Color(255, 255, 255, 200 * appearFactor))
			end
		end
	},
	[3] = {
		onStart = function(self, cscene)
			cscene:Say("Therefore, allow me to introduce myself: my name is Maldoror. I have founded The Hand along with my, once upon a time, dearest friend - that was a man you could know as the Hunter.", "scenes/maldoror/les chants/va/introducemyself.wav")

			cscene:Say("The Hunter has introduced me into the secret, which is a deepest knowledge required to understand internal workings of the Anti-Force and Anti-Force as a phenomenon in general.", "scenes/maldoror/les chants/va/thehunterhasintroducedmeto.wav")

			cscene:Say("He did that because we have shared a common view on the world we're living in, as much as we shared our hate for the demiurge, which is the Force.", "scenes/maldoror/les chants/va/hedidthatbecause.wav")

			cscene:Say("However, our paths in dismantling the tyranny of a one-foreseeing God have been separated. That's why you've found me in prison.", "scenes/maldoror/les chants/va/howeverourpaths.wav")
		end
	},
	[4] = {
		onStart = function(self, cscene)
			cscene.statues = {}
			local maxStatues = 64

			for i = 1, maxStatues do
				local statue = cscene:CreateStatue()
				local angle = (i - 1) * (360 / maxStatues)
				local rad = math.rad(angle)
				local pos = cscene.btVec + Vector(math.cos(rad) * 4500, math.sin(rad) * 4500, 0)
				statue:SetPos(pos)
				local watchAng = (LocalPlayer():GetPos() - statue:GetPos()):Angle()
				statue:SetAngles(watchAng)

				cscene.statues[#cscene.statues + 1] = statue
			end

			cscene:Say("Now let me tell you about the Anti-Force. Anti-Force is an independent deviation of the Force itself: a fever, you might call it, but a cancerous one. If the Force has a will and aims to constantly reestablish a cycle of dualism: the order, and the chaos, Anti-Force aims to destroy both the artificial cycle and the puppeteer at once. It's a corrosion gaining momentum since the beginning of the Force, and therefore, we can say for sure that the Force reign isn't natural: it means it wasn't a part of this world initially.", "scenes/maldoror/les chants/va/nowletmetellyou.wav")

			cscene:Say("You can wield the Anti-Force just as you can wield the Force: but wielding the Anti-Force doesn't require you a certain threshold of midi-chlorians to be sensitive enough to channel it. I won't be sharing the Hand's way to wield the Anti-Force, but since you are aware of it's existence, you might figure out how not to be a victim of it's weaponized use. Although, there's no observable way to be safe against someone who wields both the Anti-Force, and the Force at once.", "scenes/maldoror/les chants/va/youcanwield.wav")

			for i = 1, #cscene.statues do
				local statue = cscene.statues[i]
				statue.goalBlend = 0
			end

			coroutine.wait(1.5)

			for i = 1, #cscene.statues do
				local statue = cscene.statues[i]
				statue:Remove()
			end

			cscene.statues = nil

			cscene:Say("Hmh.. There's one more thing you should know: why both of us, me and the Hunter are so sure of that the Force can be killed?", "scenes/maldoror/les chants/va/onemorething.wav")

			cscene.witchBox = cscene:CreateWitchBox()
			cscene.witchBox:SetPos(cscene.btVec + cscene.btAng:Forward() * 700 + Vector(0, 0, 300))

			cscene:Say("We have proof. Hunter always has a little box with him all the time - it works as an Anti-Force amplifier. That's why reality around him can bend on his command. Its called The Witch Box and, as far as we can tell, it has been created BEFORE the existence of the Force. It is a creation of forerunners. I won't be lecturing you on this topic. Dig the Hand's archives, if you dare.", "scenes/maldoror/les chants/va/proof_thewitchbox.wav")

			cscene.witchBox.goalBlend = 0
			coroutine.wait(1.5)
			cscene.witchBox:Remove()
		end,
		postBasicFlow = function(self, cscene)

		end
	},
	[5] = {
		onStart = function(self, cscene)
			local client = LocalPlayer()

			cscene.theHunter = cscene:CreateHunter()
			local giantScale = 65
			local offset = cscene.btVec + cscene.btAng:Forward() * 1200 + cscene.btAng:Right() * -2000 + Vector(0, 0, -3000)
			cscene.theHunter:SetPos(offset)

			local ang = (client:GetPos() - offset):Angle()
			ang.r = 0
			ang.p = 0
			cscene.theHunter:SetAngles(ang)

			cscene.theHunter:SetModelScale(giantScale)
			cscene.theHunter:ResetSequence("idle_suitcase")

			cscene:Say("Now about the Hunter. Listen to me carefully, since I'm going to give you the advice that might save this little life of yours. Never allow yourself to be physically opposed against him. I have lived a life that is almost as long as Hunter's life, and I have seen only a few threats that were able to knock him down. You're not amongst them.", "scenes/maldoror/les chants/va/about_thehunter.wav")

			cscene.theHunter.goalBlend = 0

			cscene:Say("From this very moment you are the enemy of the Hand, and the Hand is everywhere. Your path is the path of deception - a path of sabotage and operational security, never a straight confrontation. You'll have to learn how to hide.", "scenes/maldoror/les chants/va/fromthismoment_enemyofhand.wav")
			cscene.theHunter:Remove()
		end
	},
	[6] = {
		onStart = function(self, cscene)
			cscene:Say("There's only two living things that are able to wield the Force and it's sickness. Me and the Hunter. My first mistake was to think I could either eliminate him, or force him to stand by my side - but the Witch Box have made him overpowered. To understand the Hand it is essential to understand the conflict we've had - since the creation of it we were united in one goal - to destroy life as a concept.", "scenes/maldoror/les chants/va/twolivingthings.wav")

			cscene.bDrawGlitch = true
			cscene:Say({
				{
					text = "You might appear struggling to get it. I understand. Allow me to explain. We understood that Life was as much its opposite as it was its self. That it was like a skin on top of something much larger, and that if you made an incision into that skin, the slightest incision, the tiniest cut, that Death would leak out. Absence. Think of it. You are alive. Alive right now. We can sense the world around us. But yet - the slightest twist of your foot, and you will plummet down to the ground and snap your neck, and you will lie still, and hear nothing.",
					at = 0
				},
				{
					text = "The slightest rise in the chemical balance of your blood, just a few micrograms more of some chemical or other, and your heart will stop beating, and you will die. The slightest change in temperature, just a fraction of a fraction, really - locked in a speeder, say, on a day that is slightly hotter than average - and your brain could stop functioning, and you will no longer exist anywhere as you do at this moment.",
					at = 45
				},
				{
					text = "There is more death than there is life. And it is waiting just below the surface, and it is held back by the thinnest of possible membranes.",
					at = 80
				}
			}, "scenes/maldoror/les chants/va/thinnestmembrane.wav")
			cscene.bDrawGlitch = false

			cscene:Say('The goal of the Hand was to cut this membrane and accept the radical reality of oblivion due to how lacking and failing our other philosophical points were at that moment. It was about setting all living beings, finally, free. Out of this cage, called "life", which is filled with frustration and misery in its pure, decontextualized form.', "scenes/maldoror/les chants/va/thegoalofthehand_tocut.wav")
		end
	},
	[7] = {
		onStart = function(self, cscene)
			cscene.planets = {}
			local maxPlanets = 8

			for i = 1, maxPlanets do
				local planet = cscene:CreateBurningPlanet()
				local angle = (i - 1) * (360 / maxPlanets)
				local rad = math.rad(angle)
				local pos = cscene.btVec + Vector(math.cos(rad) * 3500, math.sin(rad) * 3500, math.random(500, 1200)) + VectorRand(-500, 500)
				planet:SetPos(pos)
				planet:SetAngles(Angle(math.random(-15, 15), math.random(-360, 360), 0))
				planet.basePos = pos

				cscene.planets[#cscene.planets + 1] = planet
			end
			cscene:Say("The Hunter and me by his side, we were deconstructing whole civilizations. Combining our knowledge, we were making whole planets disappear and fall out of world's perception like they never ever were existing. In fact, we were committing an artificial genocide where we could afford it.", "scenes/maldoror/les chants/va/deconstructingcivilizations.wav")

			cscene:PlayOutMusic()

			for i = 1, #cscene.planets do
				local planet = cscene.planets[i]
				planet.goalBlend = 0
			end

			coroutine.wait(1.5)

			for i = 1, #cscene.planets do
				local planet = cscene.planets[i]
				planet:Remove()
			end

			cscene.planets = nil

			cscene:Say("Now, thanks to you, I have another chance to do what is right.", "scenes/maldoror/les chants/va/anotherchance.wav")
		end
	},
	[8] = {
		onStart = function(self, cscene)
			cscene:Say("We're not allies - you should remember that if you would like to cross our paths ever again. What has happened here is my sign of gratitude.", "scenes/maldoror/les chants/va/not_allies.wav")

			cscene:Say("Be careful.", "scenes/maldoror/les chants/va/becareful.wav")

			LocalPlayer():EmitSound("antiforce/effects/slideshow.wav", 100, 100, 0.5)
			coroutine.wait(SoundDuration("antiforce/effects/slideshow.wav") - 0.1)

			cscene:Destroy()
			client:ScreenFade(SCREENFADE.IN, Color(255, 255, 255), 0.3, 1)
		end
	}
}

function CSCENE:OnStart()
	local client = LocalPlayer()
	client:ScreenFade(SCREENFADE.IN, Color(255, 255, 255), 0.3, 1)

	LocalPlayer():EmitSound("antiforce/effects/hit_"..math.random(1, 4)..".wav", 100, 100, 0.1)

	self.bStarted = false

	self.blackMat = Material("color")
	self.blackMat:SetVector("$color", Vector(255, 255, 255))

	self.btVec, self.btAng = client:GetPos(), client:EyeAngles()
	self.btAng.p = 0
	self.btAng.r = 0

	self.maldororModel = self:CreateMaldoror()
	self.maldororModel.bNoDrawModel = true
	local giantScale = 50
	local offset = client:GetPos() + self:GetLocalPlayerSEP() * 2000 + self.maldororModel:GetUp() * (-50 * giantScale)
	self.maldororModel:SetPos(offset)

	local ang = (client:GetPos() - offset):Angle()
	ang.r = 0
	ang.p = 0
	self.maldororModel:SetAngles(ang)

	self.maldororModel:SetModelScale(giantScale)
	self.maldororModel:ResetSequence("idle_all_01")

	self:ScaleDownBones(self.maldororModel,
		{"Forearm", "Spine", "UpperArm", "Clavicle", "Neck", "Head", "Pelvis", "Hand", "Finger"}
	)
	self.maldororModel.target = client

	surface.PlaySound("scenes/maldoror/les chants/LesChants_Impact.wav")
	self.enterMusic = CreateSound(game.GetWorld(), "scenes/maldoror/les chants/LesChants_Enter.wav")
	self.enterMusic:SetSoundLevel(0)
	self.enterMusic:PlayEx(0.9, 100)

	self:Async("loopedChants", function()
		coroutine.wait(22)
		self.music = CreateSound(game.GetWorld(), "scenes/maldoror/les chants/LesChants_Loop.wav")
		self.music:SetSoundLevel(0)
		self.music:PlayEx(0, 100)
		self.music:ChangeVolume(0.9, 4)

		self.bMLoop = true

		local duration = SoundDuration("scenes/maldoror/les chants/LesChants_Loop.wav")
		while (self.bMLoop) do
			coroutine.wait(duration - 0.1)
			self.music:Stop()
			self.music:PlayEx(0.9, 100)
		end
	end)

	self:AddParticle("[7]blizzard_mod")
	self:AddParticle("[3]sakura_env")

	self:Async("init", function()
		coroutine.wait(1)

		self.bStarted = true

		coroutine.wait(5)

		self:SetShot(1)
	end)
end

function CSCENE:BasicDraw()
	render.SetMaterial(self.blackMat)
	render.DrawScreenQuad()
end

function CSCENE:PlayerDraw()
	local client = LocalPlayer()

	render.SetModelLighting(BOX_FRONT, 1, 0.1, 0.1)
	render.SetColorModulation(0.4, 0.4, 0.4)

	render.SetStencilWriteMask(0xFF)
	render.SetStencilTestMask(0xFF)
	render.SetStencilReferenceValue(0)
	render.SetStencilFailOperation(STENCIL_KEEP)
	render.SetStencilZFailOperation(STENCIL_KEEP)
	render.ClearStencil()

	render.SetStencilEnable(true)

	render.SetStencilReferenceValue(4)
	render.SetStencilCompareFunction(STENCIL_ALWAYS)
	render.SetStencilPassOperation(STENCIL_REPLACE)
	render.SetStencilFailOperation(STENCILOPERATION_KEEP)
	render.SetStencilZFailOperation(STENCILOPERATION_KEEP)

	render.ClearDepth()
	client:DrawModel()
	for _, child in ipairs(client:GetChildren()) do
		if (!IsValid(child)) then continue end

		child:DrawModel()
	end

	render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_EQUAL)

	DrawColorModify(tab2)

	render.SetStencilEnable(false)

	local blurFactor = math.max(0.01, 1 - math.max(0, CurTime() - self.startTime - 5))
	local glitchFactor = math.max(0.01, 1 - math.max(0, CurTime() - self.startTime - 8))
	render.DrawMercVHS1(0.1 * glitchFactor, 0.005 * glitchFactor)

	self.oldGlitch = self.oldGlitch or 0
	local lerpedGlitch = self.bDrawGlitch and Lerp(FrameTime() * 0.1, self.oldGlitch, 0.25) or 0
	render.DrawMercVideoGlitch(self.bDrawGlitch and lerpedGlitch or 0)
	self.oldGlitch = lerpedGlitch

	if (blurFactor > 0) then
		render.DrawMercBlur(0.75 * blurFactor)
	end
end

function CSCENE:EndBasicDraw()
	DrawColorModify(tab)
end

function CSCENE:Flow(bDrawingDepth, bDrawingSkybox, isDraw3DSkybox)
	if (!self.bStarted) then
		return true
	end

	self:BasicDraw()

	self:EndBasicDraw()
end

function CSCENE:PlayOutMusic()
	if (self.music) then
		self.music:FadeOut(2)
		self.music = nil
	end

	surface.PlaySound("scenes/maldoror/les chants/LesChants_Exit.wav")
end

function CSCENE:OnEnd()
	if (self.enterMusic) then
		self.enterMusic:FadeOut(2)
		self.enterMusic = nil
	end

	if (self.music) then
		self.music:FadeOut(2)
		self.music = nil
	end
end
