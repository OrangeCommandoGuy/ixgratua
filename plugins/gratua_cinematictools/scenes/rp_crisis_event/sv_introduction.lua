SCENE.name = "The Introduction: Gra'tua Cuun"
SCENE.description = "Something happens on Nar-Shadda. What could it be?.."

local function GiveWep(actor, model)
	actor.equippedWeapon = ents.Create("gc_nb_weapon")
	actor.equippedWeapon:SetModel(model)
	actor.equippedWeapon:Spawn()
	actor.equippedWeapon:Activate()
	actor.equippedWeapon:SetWepOwner(actor)
end

function SCENE:OnInit(cinemaster)
	ix.cc:StartColorCorrection("materials/gratua/color/jwick_lut.raw")

	self.cena = self:AddEntity("ix_gc_scenic_character", nil, true)
	self.cena:SetPos(Vector(3457.453369, 847.997253, -2571.100098))
	self.cena:SetAngles(Angle(-0.000000, -4.295200, 0.000000))
	self.cena:SetModel("models/cuun/female_cena.mdl")
	self.cena:Spawn()
	self.cena:SetBodygroup(2, 1)
	self.cena:SetSkin(0)
	self.cena:ResetSequence(self.cena:LookupSequence("pose_sitting4"))
	self.cena:SetPoseParameter("head_yaw", -21.580002)
	self.cena:SetPoseParameter("head_pitch", -19.029999)
	self.cena:SetPoseParameter("head_roll", 6.420000)

	self.cena:AddToCoroutine(function()
		coroutine.wait(1)
		self.cena:DoGesture("g_arlene_postidle_headup")
	end)

	local rifle = self:AddEntity("ix_gc_scenic_character", nil, true)
	rifle:SetPos(Vector(3445.576904, 831.552063, -2559.031494))
	rifle:SetAngles(Angle(12.360197, 93.361717, 73.867805))
	rifle:SetModel("models/weapons/star_wars_battlefront/reb_rifle.mdl")
	rifle:Spawn()
	rifle:SetSkin(0)

	local book = self:AddEntity("ix_gc_scenic_character", nil, true)
	book:SetPos(Vector(3452.473877, 806.661194, -2577.151855))
	book:SetAngles(Angle(-0.177500, -19.800200, -0.009705))
	book:SetModel("models/niksacokica/misc/misc_book_06_open.mdl")
	book:Spawn()
	book:SetSkin(0)

	local warmer = self:AddEntity("ix_gc_scenic_character", nil, true)
	warmer:SetPos(Vector(3498.673340, 820.854919, -2584.096191))
	warmer:SetAngles(Angle(28.027510, 174.126801, -3.719116))
	warmer:SetModel("models/niksacokica/city/city_firebarrel_no_legs.mdl")
	warmer:Spawn()
	warmer:SetSkin(0)

	local scanner = self:AddEntity("ix_gc_scenic_character", nil, true)
	scanner:SetPos(Vector(3559.412842, 785.319641, -2576.909912))
	scanner:SetAngles(Angle(-0.100000, -150.876007, -0.057800))
	scanner:SetModel("models/niksacokica/tech/tech_sonic_device.mdl")
	scanner:Spawn()
	scanner:SetSkin(0)

	local prepTable = self:AddEntity("ix_gc_scenic_character", nil, true)
	prepTable:SetPos(Vector(3461.156738, 917.432129, -2576.671143))
	prepTable:SetAngles(Angle(0.000000, -91.404411, 0.000000))
	prepTable:SetModel("models/niksacokica/republic/rep_peasant_table.mdl")
	prepTable:Spawn()
	prepTable:SetSkin(0)

	local backpack = self:AddEntity("ix_gc_scenic_character", nil, true)
	backpack:SetPos(Vector(3450.231689, 931.570313, -2543.477539))
	backpack:SetAngles(Angle(-0.113500, -149.193604, -0.049896))
	backpack:SetModel("models/niksacokica/misc/misc_backpack_02.mdl")
	backpack:Spawn()
	backpack:SetSkin(0)

	local holo = self:AddEntity("ix_gc_scenic_character", nil, true)
	holo:SetPos(Vector(3477.560547, 926.645569, -2545.152832))
	holo:SetAngles(Angle(-0.003900, 149.991592, 0.033905))
	holo:SetModel("models/niksacokica/temple/temple_holo_pedestal_holotech_device_small.mdl")
	holo:Spawn()
	holo:SetSkin(0)

	local datapad = self:AddEntity("ix_gc_scenic_character", nil, true)
	datapad:SetPos(Vector(3484.075928, 899.918945, -2541.360352))
	datapad:SetAngles(Angle(-29.967903, -103.488693, 0.002090))
	datapad:SetModel("models/niksacokica/tech/tech_triplazer_console.mdl")
	datapad:Spawn()
	datapad:SetSkin(0)

	local chair = self:AddEntity("ix_gc_scenic_character", nil, true)
	chair:SetPos(Vector(3454.497314, 847.037720, -2577.111084))
	chair:SetAngles(Angle(0.040200, -0.241100, 0.000595))
	chair:SetModel("models/niksacokica/republic/rep_peasant_chair.mdl")
	chair:Spawn()
	chair:SetSkin(0)

	local box = self:AddEntity("ix_gc_scenic_character", nil, true)
	box:SetPos(Vector(3498.370605, 851.092224, -2577.110352))
	box:SetAngles(Angle(-0.007497, -69.535851, -0.040558))
	box:SetModel("models/niksacokica/containers/con_treasure_chest_01.mdl")
	box:Spawn()
	box:SetSkin(0)

	local binoculars = self:AddEntity("ix_gc_scenic_character", nil, true)
	binoculars:SetPos(Vector(3604.345215, 909.223816, -2540.625977))
	binoculars:SetAngles(Angle(-0.422451, 157.551544, 0.867813))
	binoculars:SetModel("models/niksacokica/tech/tech_binoculars.mdl")
	binoculars:Spawn()
	binoculars:SetSkin(0)

	local device1 = self:AddEntity("ix_gc_scenic_character", nil, true)
	device1:SetPos(Vector(3603.502686, 870.343567, -2539.806152))
	device1:SetAngles(Angle(5.337270, 170.802704, -0.751343))
	device1:SetModel("models/niksacokica/tech/hand_held_device_generic.mdl")
	device1:Spawn()
	device1:SetSkin(0)

	local device2 = self:AddEntity("ix_gc_scenic_character", nil, true)
	device2:SetPos(Vector(3604.399414, 856.100952, -2540.394775))
	device2:SetAngles(Angle(-3.477503, -109.037605, -5.278412))
	device2:SetModel("models/niksacokica/tech/hand_held_ravager_device.mdl")
	device2:Spawn()
	device2:SetSkin(0)
end

function SCENE:OnRegister()
	self.shots = {}

	self:AddShot({
		startFunc = function(s, scene, cinemaster)
			scene:SetViewPos(Vector(2725.8862304688, 1344.9344482422, -2577.96875))
		end,

		startPos = Vector(2861.4541015625, 552.24157714844, -2569.421875),
		startAng = Angle(-4.9139695167542, 26.106588363647, 0),
		startFOV = 29,
		endPos = Vector(2695.216796875, 810.69470214844, -2570.6076660156),
		endAng = Angle(-6.6250581741333, 3.0189671516418, 0),
		endFOV = 25,

		bBezier = false,
		bezierZeroPoint = Vector(2969.1020507813, 731.21887207031, -2566.5344238281),

		duration = 25,
		camEaseFunc = "InOutSine",

		soundstreamSwitch = "scenes/intro/the killer scene.wav",
		subtitles = {
			{
				text = "Это поразительно: то, как сильно может физически вымотать бездействие.",
				at = 6.85
			},
			{
				text = "Только эта голо-запись сохраняет мой рассудок. Помогает сосредоточиться.",
				at = 12
			},
			{
				text = "Моя сегодняшняя цель — мелкая сошка, платы с контракта по нему едва хватит на приличный ужин.",
				at = 17.57
			},
			{
				text = "Мхм-... Меня здесь вообще не должно быть, поиски объедков — не для меня. Но Шиса сказал что это очень важно.",
				at = 22.92
			},
			{
				text = "Он собрал горстку старых ветеранов протектората и приказал нам — и мне в том числе — встретиться на Нар-Шадда и на время покинуть свои дома.",
				at = 29.71
			},
			{
				text = "Нельзя отказывать манд'алору: уж точно не в подобное нашему время.",
				at = 40.34
			},
			{
				text = "Похоже, нам придется поработать с каким-то зарвавшимся имперским наместником. Детали нам дадут как только все доберемся до координатора.",
				at = 48.1
			},
			{
				text = "Судя по всему, это друг Шисы — или что-то вроде того.",
				at = 54.71
			},

			{
				text = ":-: УВЕДОМЛЕНИЕ: АВТОМАТИЧЕСКАЯ СИСТЕМА РАСПОЗНАВАНИЯ ОБНАРУЖИЛА ЦЕЛЬ. ЭКЗОТ ПРИБЛИЖАЕТСЯ К ДИСТАНЦИИ ПОРАЖЕНИЯ. ПРИБЛИЗИТЕЛЬНОЕ ВРЕМЯ ПРИБЫТИЯ — ДВЕ МИНУТЫ.",
				at = 58.31
			},

			{
				text = "*щелк..*",
				at = 68.14
			},

			{
				text = "Ага.. Что-ж.",
				at = 69.1
			},

			{
				text = "Девушка должна сначала поесть.",
				at = 72.24
			}
		},

		bCameraShake = false,
		cameraShakeMultiplier = 0.25,

		bFade = {start = true, finish = false},
		fadeType = SCREENFADE.IN,
		fadeColor = Color(8, 8, 8, 255),
		fadeTime = 0.5,
		fadeHoldTime = 1
	})

	self:AddShot({
		startPos = Vector(3034.6413574219, 702.92156982422, -2556.5104980469),
		startAng = Angle(-2.0180668830872, 17.420637130737, 0),
		startFOV = 19,
		endPos = Vector(3153.3459472656, 740.17633056641, -2552.1018066406),
		endAng = Angle(-2.0180668830872, 16.420637130737, 0),
		endFOV = 22,

		bBezier = false,
		bezierZeroPoint = Vector(3379.7275390625, 776.63354492188, -2565.0949707031),

		duration = 12,
		camEaseFunc = "InOutSine",

		bCameraShake = false,
		cameraShakeMultiplier = 0.25
	})

	self:AddShot({
		startPos = Vector(3308.2666015625, 799.69659423828, -2543.9392089844),
		startAng = Angle(8.1660213470459, 7.4223127365112, 0),
		startFOV = 22,
		endPos = Vector(3383.0895996094, 689.67364501953, -2570.0129394531),
		endAng = Angle(-7.0856871604919, 59.667087554932, 0),
		endFOV = 28,

		bBezier = true,
		bezierZeroPoint = Vector(3379.7275390625, 776.63354492188, -2565.0949707031),

		duration = 18,
		camEaseFunc = "InOutSine",

		bCameraShake = false,
		cameraShakeMultiplier = 0.25
	})

	self:AddShot({
		startFunc = function(s, scene, cinemaster)
			scene.cena:AddToCoroutine(function()
				coroutine.wait(7)
				scene.cena:DoGesture("hg_headshake", true)

				scene.cena:RegisterPPAnimation({"head_yaw", "head_pitch", "head_roll"}, {
					0, 0, 0
				}, "InOutSine", 2.5, 0.9, 99, function()
				end)
			end)
		end,
		endFunc = function(s, scene, cinemaster)
			scene.cena:SetPos(Vector(3581.442627, 880.972290, -2569.542969))
			scene.cena:SetAngles(Angle(0.000000, 30.011551, 0.000000))
			scene.cena:SetModel("models/cuun/female_cena.mdl")
			scene.cena:SetBodygroup(2, 1)
			scene.cena:SetSkin(0)
			scene.cena:ResetSequence(scene.cena:LookupSequence("cidle_ar2"))
			scene.cena:SetPoseParameter("aim_pitch", 5.900002)
			scene.cena:SetPoseParameter("head_pitch", -14.730000)
			scene.cena:SetPoseParameter("head_roll", 8.719999)

			GiveWep(scene.cena, "models/weapons/star_wars_battlefront/reb_rifle.mdl")
		end,

		startPos = Vector(3395.9743652344, 1122.4721679688, -2293.8615722656),
		startAng = Angle(36.486927032471, -65.816215515137, 0),
		startFOV = 23,
		endPos = Vector(3613.2392578125, 1056.1778564453, -2119.0529785156),
		endAng = Angle(59.153839111328, -126.36972045898, 0),
		endFOV = 28,

		bBezier = true,
		bezierZeroPoint = Vector(3492.4611816406, 1111.4267578125, -2292.517578125),

		duration = 14,
		camEaseFunc = "InOutSine",

		bCameraShake = false,
		cameraShakeMultiplier = 0.25,

		bFade = {start = false, finish = true},
		fadeType = SCREENFADE.IN,
		fadeColor = Color(8, 8, 8, 255),
		fadeTime = 0.5,
		fadeHoldTime = 3
	})

	self:AddShot({
		startFunc = function(s, scene, cinemaster)
			scene.cena:AddToCoroutine(function()
				coroutine.wait(2)
				scene.cena:DoGesture("hg_puncuate_down", true)
			end)
		end,

		startPos = Vector(3693.9689941406, 1000.7793579102, -2541.3679199219),
		startAng = Angle(-2.4880850315094, -130.30032348633, 0),
		startFOV = 12.7,
		endPos = Vector(3693.9689941406, 1000.7793579102, -2541.3679199219),
		endAng = Angle(-2.4880850315094, -130.30032348633, 0),
		endFOV = 16,

		bBezier = false,
		bezierZeroPoint = Vector(3379.7275390625, 776.63354492188, -2565.0949707031),

		duration = 5,
		camEaseFunc = "InOutSine",

		bCameraShake = true,
		cameraShakeMultiplier = 0.1
	})

	self:AddShot({
		startFunc = function(s, scene, cinemaster)
			self:SimpleTimer(7.75, function()
				scene.cena:AddToCoroutine(function()
					scene.cena:DoGesture("range_crossbow", true)
				end)

				local wep = scene.cena.equippedWeapon
				local ef = EffectData()
					ef:SetStart(wep:GetAttachment(1).Pos)
					ef:SetOrigin(wep:GetAttachment(1).Pos + wep:GetAttachment(1).Ang:Forward() * 300)
					ef:SetEntity(wep)
					ef:SetAttachment(1)
				util.Effect("effect_astw2_swbf_laser_red", ef)

				local ef2 = EffectData()
					ef2:SetEntity(wep)
					ef2:SetAttachment(1)
					ef2:SetOrigin(wep:GetAttachment(1).Pos + wep:GetForward() * 2)
					ef2:SetNormal(wep:GetAngles():Forward())
				util.Effect("gc_mf_red", ef2)
			end)
		end,
		endFunc = function(s, scene, cinemaster)
			netstream.Start(player.GetAll(), "ixCinematicTransition", "первый", "лестница к небожителям", "scenes/intro/the killer scene end.wav", 39)
		end,

		startPos = Vector(3515.6179199219, 760.7509765625, -2528.9489746094),
		startAng = Angle(2.4400086402893, 55.32462310791, 0),
		startFOV = 12,
		endPos = Vector(3646.3493652344, 750.96398925781, -2538.9528808594),
		endAng = Angle(-2.3887560367584, 109.55934906006, 0),
		endFOV = 19,

		bBezier = true,
		bezierZeroPoint = Vector(3601.8649902344, 761.35009765625, -2536.9995117188),

		duration = 7,
		camEaseFunc = "InOutSine",
		hold = 1,

		bCameraShake = true,
		cameraShakeMultiplier = 0.1,
		bFade = {start = false, finish = true},
		fadeType = SCREENFADE.IN,
		fadeColor = Color(22, 22, 22),
		fadeTime = 0.5,
		fadeHoldTime = 2.5
	})
end

function SCENE:OnFinish()
	ix.music.Soundstream:StopSound()
	local mapCC = ix.cc.maps[game.GetMap()]
	if (mapCC) then
		ix.cc:StartColorCorrection(mapCC)
	end
end
