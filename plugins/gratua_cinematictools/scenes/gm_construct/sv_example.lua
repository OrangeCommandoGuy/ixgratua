SCENE.name = "The Introduction"
SCENE.description = "Starts a scene."

function SCENE:OnRegister()
	self.shots = {}

	self:AddShot({
		startPos = Vector(261.94595336914, -346.89172363281, -36.82063293457),
		startAng = Angle(0, 176.90005493164, 0),
		startFOV = 55,
		endPos = Vector(807.63360595703, -578.01831054688, 1380.0050048828),
		endAng = Angle(0, -83.881042480469, 0),
		endFOV = 65,

		bFade = {start = true, finish = false},
		fadeType = SCREENFADE.IN,
		fadeColor = Color(8, 8, 8, 255),
		fadeTime = 0.5,
		fadeHoldTime = 1,

		bBezier = true,
		bezierZeroPoint = Vector(-118.71371459961, -19.159313201904, 874.80963134766),

		duration = 2,
		camEaseFunc = "InOutSine",

		bCameraShake = true,
		cameraShakeMultiplier = 2,

		soundstreamSwitch = "scenes/intro/herald_speech.wav",

		seamlessGroupID = 1
	})

	self:AddShot({
		endPos = Vector(1108.9379882813, -1147.0068359375, 1322.6853027344),
		endAng = Vector(-1643.9064941406, -2650.2316894531, 1291.8065185547),
		endFOV = 25,
		duration = 2,
		bCameraShake = true,
		cameraShakeMultiplier = 2,
		camEaseFunc = "InOutSine",

		bFade = {start = false, finish = true},
		fadeType = SCREENFADE.IN,
		fadeColor = Color(8, 8, 8, 255),
		fadeTime = 0.1,
		fadeHoldTime = 0.5,

		bBezier = true,
		bezierZeroPoint = Vector(567.10382080078, -979.35955810547, 1276.4216308594),

		seamlessGroupID = 1,
		hold = 1
	})

	self:AddShot({
		startFunc = function(s, scene, cinemaster)
			local fallingProp = scene:AddEntity("prop_physics", {1, 3}, true)
			fallingProp:SetPos(Vector(-700.52551269531, 190.80430603027, -127.27030944824))
			fallingProp:SetAngles(Angle(0.60849702358246, 2.9069397449493, -0.33767700195313))
			fallingProp:SetModel("models/props_c17/FurnitureWashingmachine001a.mdl")
			fallingProp:Spawn()
			fallingProp:Activate()
		end,

		bFocusBased = true,
		focusBone = "static_prop",
		startPos = Vector(10, 170, 10),
		endPos = Vector(170, 0, 60),
		startFOV = 50,
		endFOV = 35,

		bFade = {start = true, finish = false},
		fadeType = SCREENFADE.IN,
		fadeColor = Color(8, 8, 8, 255),
		fadeTime = 0.1,
		fadeHoldTime = 1,

		duration = 10,
		bCameraShake = true,
		cameraShakeMultiplier = 2,
		camEaseFunc = "InOutSine",

		seamlessGroupID = 2
	})

	self:AddShot({
		endPos = Vector(-959.47723388672, -1490.3426513672, -122.10143280029),
		endAng = Angle(-23.374292373657, 175.00636291504, 0),
		endFOV = 40,
		duration = 8,
		bCameraShake = true,
		cameraShakeMultiplier = 2,
		camEaseFunc = "InOutSine",

		bBezier = true,
		bezierZeroPoint = Vector(-95.065200805664, -1279.5534667969, -123.9334487915),

		bFade = {start = false, finish = true},
		fadeType = SCREENFADE.IN,
		fadeColor = Color(8, 8, 8, 255),
		fadeTime = 0.2,
		fadeHoldTime = 1,

		seamlessGroupID = 2,
		hold = 2
	})

	self:AddShot({
		bFocusBased = true,
		focusBone = "static_prop",
		startPos = Vector(170, 0, 60),
		endPos = Vector(10, 170, 10),
		endFOV = 55,

		bBezier = true,
		bezierZeroPoint = Vector(-413.61666870117, 169.61637878418, -41.124752044678),

		bFade = {start = false, finish = true},
		fadeType = SCREENFADE.IN,
		fadeColor = Color(8, 8, 8, 255),
		fadeTime = 0.1,
		fadeHoldTime = 1,

		duration = 8,
		bCameraShake = true,
		cameraShakeMultiplier = 2,
		camEaseFunc = "InOutSine",

		seamlessGroupID = 2,
		hold = 2,

		bSoundstreamFade = true,
		soundstreamFadeTime = 2
	})
end
