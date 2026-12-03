local sf = ix.spaceFlights

local keto = sf:RegisterPlanet("keto", "navKeto")
keto:SetSubtitle("KETO · CURRENT POSITION")
keto:SetMapPos(500, 340)
keto:SetStats({
	{"distance", "—", "cyan"},
	{"faction", "navNeutral", "amber"},
	{"threat", "navMedium", "amber"},
	{"cost", "—", "cyan"}
})

if (SERVER) then
	keto:AddSpaceProp({
		class = "prop_effect",
		model = "models/immigrant/starwars/planet.mdl",
		pos = Vector(-4383.3627929688, 645.71643066406, -9458.29296875),
		scale = 65
	})

	function keto:OnArrive()
		for _, client in ipairs(player.GetAll()) do
			client:EmitSound("ambient/atmosphere/cave_hit1.wav", 60, 100, 0.4)
		end
	end
end

local ketoOutpost = sf:RegisterLocation("keto", "keto_outpost", "navKetoOutpost")
ketoOutpost:SetMap("rp_keto_outpost"):SetType("surface")

local mandalore = sf:RegisterPlanet("mandalore", "navMandalore")
mandalore:SetSubtitle("MANDALORE · MANDALORIAN SPACE")
mandalore:SetMapPos(230, 190)
mandalore:SetStats({
	{"distance", "—", "cyan"},
	{"faction", "navMandalorians", "red"},
	{"threat", "navLow", "green"},
	{"cost", "—", "cyan"}
})
mandalore:AddLink("keto", true)

if (SERVER) then
	mandalore:AddSpaceProp({
		class = "prop_effect",
		model = "models/immigrant/starwars/planet.mdl",
		skin = 5,
		pos = Vector(-4383.3627929688, 645.71643066406, -9458.29296875),
		scale = 65
	})
end

sf:RegisterLocation("mandalore", "keldabe", "navKeldabeCity"):SetMap("rp_keldabe"):SetType("city")

local nalhutta = sf:RegisterPlanet("nalhutta", "navNalHutta")
nalhutta:SetSubtitle("NAL HUTTA · HUTT SPACE")
nalhutta:SetMapPos(840, 230)
nalhutta:SetStats({
	{"distance", "—", "cyan"},
	{"faction", "navCartel", "red"},
	{"threat", "navMedium", "amber"},
	{"cost", "—", "cyan"}
})
nalhutta:AddLink("keto")

if (SERVER) then
	nalhutta:AddSpaceProp({
		class = "prop_effect",
		model = "models/immigrant/starwars/planet.mdl",
		skin = 3,
		pos = Vector(-4383.3627929688, 645.71643066406, -9458.29296875),
		scale = 65
	})
end

sf:RegisterLocation("nalhutta", "nalhutta_docks", "navNarShaddaaDocks"):SetMap("rp_narshaddaa"):SetType("city")
