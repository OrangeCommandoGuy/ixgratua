local PLUGIN = PLUGIN

function PLUGIN:LoadFonts(font, genericFont)
	surface.CreateFont("GCTitleFont", {
		font = "Sofia Sans",
		extended = true,
		size = SScaleMin(135 / 3),
		weight = 900,
		antialias = true
	})

	surface.CreateFont("GCSubTitleFont", {
		font = "Sofia Sans",
		extended = true,
		size = ScreenScale(48 / 3),
		weight = 900,
		antialias = true
	})

	surface.CreateFont("GCSubTitleFontSmall", {
		font = "Sofia Sans",
		extended = true,
		size = ScreenScale(36 / 3),
		weight = 900,
		antialias = true
	})

	surface.CreateFont("GCCharCreateTitle", {
		font = "Sofia Sans",
		extended = true,
		size = SScaleMin(64 / 3),
		weight = 900,
		antialias = true
	})

	surface.CreateFont("GCCharCreateTitleBiometry", {
		font = "Sofia Sans",
		extended = true,
		size = SScaleMin(84 / 3),
		weight = 900,
		antialias = true
	})

	surface.CreateFont("GCLabelFont", {
		font = "Sofia Sans",
		extended = true,
		size = SScaleMin(48 / 3),
		weight = 600,
		antialias = true
	})

	surface.CreateFont("GCSmallLabelFont", {
		font = "Sofia Sans",
		extended = true,
		size = SScaleMin(18 / 3),
		weight = 200,
		antialias = true
	})

	surface.CreateFont("GCButtonFontBox", {
		font = "Sofia Sans",
		extended = true,
		size = SScaleMin(36 / 3),
		weight = 600,
		antialias = true
	})

	surface.CreateFont("GCButtonFontSmallBox", {
		font = "Sofia Sans",
		extended = true,
		size = SScaleMin(30 / 3),
		weight = 200,
		antialias = true
	})

	surface.CreateFont("GCButtonFont", {
		font = "Sofia Sans SemiBold",
		extended = true,
		size = ScreenScale(84 / 3),
		weight = 900,
		antialias = true
	})

	surface.CreateFont("GCTextEntryFont", {
		font = "Sofia Sans SemiBold",
		extended = true,
		size = ScreenScale(24 / 3),
		weight = 900,
		antialias = true
	})

	surface.CreateFont("GCTextEntryFontItalics", {
		font = font,
		size = ScreenScale(24 / 3),
		extended = true,
		weight = 600,
		antialias = true,
		italic = true
	})

	surface.CreateFont("GCButtonFontSmaller", {
		font = "Sofia Sans SemiBold",
		extended = true,
		size = ScreenScale(78 / 3),
		weight = 900,
		antialias = true
	})

	surface.CreateFont("CharCreationBoldTitle", {
		font = "Jura Extrabold",
		extended = true,
		size = math.Clamp(SScaleMin(12), 26, 36),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("CharCreationBoldTitleNoClamp", {
		font = "Jura Extrabold",
		extended = true,
		size = SScaleMin(36 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WNMenuTitle", {
		font = "Jura Extrabold",
		extended = true,
		size = math.Clamp(SScaleMin(23.333333333333), 0, 70),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WNMenuTitleNoClamp", {
		font = "SF Distant Galaxy",
		extended = true,
		size = SScaleMin(70 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WNBleedingTitle", {
		font = "Jura Extrabold",
		extended = true,
		size = math.Clamp(SScaleMin(24.333333333333), 0, 73),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WNBleedingTitleNoClamp", {
		font = "Jura Extrabold",
		extended = true,
		size = SScaleMin(73 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WNBleedingMinutesBold", {
		font = "Jura Bold",
		extended = true,
		size = math.Clamp(SScaleMin(8), 0, 24),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WNBleedingMinutesBoldNoClamp", {
		font = "Jura Bold",
		extended = true,
		size = SScaleMin(24 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WNBleedingText", {
		font = "Jura",
		extended = true,
		size = math.Clamp(SScaleMin(8.6666666666667), 0, 26),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WNBleedingTextNoClamp", {
		font = "Jura",
		extended = true,
		size = SScaleMin(26 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WNSmallerMenuTitle", {
		font = "Jura Extrabold",
		extended = true,
		size = math.Clamp(SScaleMin(14), 0, 42),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WNSmallerMenuTitleNoClamp", {
		font = "Jura Extrabold",
		extended = true,
		size = SScaleMin(14),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("SkillsTitle", {
		font = "Jura Extrabold",
		extended = true,
		size = SScaleMin(60 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("DebugFixedRadio", {
		font = "Courier New",
		extended = true,
		size = SScaleMin(14 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("SkillsDesc", {
		font = "Jura Bold",
		extended = true,
		size = SScaleMin(36 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WNSmallerMenuTitleNoBold", {
		font = "Jura",
		extended = true,
		size = math.Clamp(SScaleMin(14), 0, 42),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WNSmallerMenuTitleNoBoldNoClamp", {
		font = "Jura",
		extended = true,
		size = SScaleMin(14),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WNMenuSubtitle", {
		font = "Yellowtail",
		size = math.Clamp(SScaleMin(11.333333333333), 0, 34),
		weight = 500,
		antialias = true,
		extended = true
	})

	surface.CreateFont("WNMenuSubtitleNoClamp", {
		font = "Old Republic",
		size = SScaleMin(34 / 3),
		weight = 500,
		antialias = true,
		extended = true
	})

	surface.CreateFont("WNMenuFont", {
		font = "Jura",
		extended = true,
		size = math.Clamp(SScaleMin(6.6666666666667), 18, 20),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WNMenuFontNoClamp", {
		font = "Jura",
		extended = true,
		size = SScaleMin(20 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WNBackFont", {
		font = "Jura",
		extended = true,
		size = math.Clamp(SScaleMin(5.3333333333333), 16, 16),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WNBackFontNoClamp", {
		font = "Jura",
		extended = true,
		size = SScaleMin(5.3333333333333),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WNBackFontBold", {
		font = "Jura Bold",
		extended = true,
		size = math.Clamp(SScaleMin(5.3333333333333), 16, 16),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WNBackFontBoldNoClamp", {
		font = "Jura Bold",
		extended = true,
		size = SScaleMin(5.3333333333333),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("MenuFont", {
		font = "Jura",
		extended = true,
		size = math.Clamp(SScaleMin(6), 14, 18),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("MenuFontNoClamp", {
		font = "Jura",
		extended = true,
		size = SScaleMin(18 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("MenuFontFixed", {
		font = "Jura",
		extended = true,
		size = 18,
		weight = 550,
		antialias = true
	})

	surface.CreateFont("MenuFontOutlined", {
		font = "Jura",
		extended = true,
		size = math.Clamp(SScaleMin(6), 14, 18),
		weight = 550,
		additive = true,
		shadow = true,
		outline = true,
		antialias = true
	})

	surface.CreateFont("MenuFontOutlinedNoClamp", {
		font = "Jura",
		extended = true,
		size = SScaleMin(18 / 3),
		weight = 550,
		additive = true,
		shadow = true,
		outline = true,
		antialias = true
	})

	surface.CreateFont("MenuFontLarger", {
		font = "Jura",
		extended = true,
		size = math.Clamp(SScaleMin(6.3333333333333), 15, 19),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("MenuFontLargerNoClamp", {
		font = "Jura",
		extended = true,
		size = SScaleMin(19 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("MenuFontLargerBold", {
		font = "Jura Bold",
		extended = true,
		size = math.Clamp(SScaleMin(6.3333333333333), 15, 19),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("MenuFontLargerBoldNoFix", {
		font = "Jura Bold",
		extended = true,
		size = SScaleMin(19 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("MenuFontBold", {
		font = "Jura Bold",
		extended = true,
		size = math.Clamp(SScaleMin(6), 14, 18),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("MenuFontBoldNoClamp", {
		font = "Jura Bold",
		extended = true,
		size = SScaleMin(18 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("SubtitleFont", {
		font = "Jura",
		extended = true,
		size = math.Clamp(SScaleMin(4.6666666666667), 0, 14),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("TitlesFont", {
		font = "Jura Bold",
		extended = true,
		size = math.Clamp(SScaleMin(8), 20, 24),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("TitlesFontNoClamp", {
		font = "Jura Bold",
		extended = true,
		size = SScaleMin(24 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("TitlesFontFixed", {
		font = "Jura Bold",
		extended = true,
		size = 24,
		weight = 550,
		antialias = true
	})

	surface.CreateFont("LargerTitlesFont", {
		font = "Jura Bold",
		extended = true,
		size = math.Clamp(SScaleMin(9.3333333333333), 0, 28),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("LargerTitlesFontNoClamp", {
		font = "Jura",
		extended = true,
		size = SScaleMin(22 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("EvenLargerTitlesFontNoClamp", {
		font = "Jura Bold",
		extended = true,
		size = SScaleMin(30 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("LargerTitlesFontFixed", {
		font = "Jura Bold",
		extended = true,
		size = 28,
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WN3D2DLargeText", {
		font = "Jura",
		extended = true,
		size = 36,
		weight = 550,
		antialias = true
	})

	surface.CreateFont("WN3D2DMediumText", {
		font = "Jura",
		extended = true,
		size = 28,
		weight = 550,
		antialias = true
	})

	surface.CreateFont("TitlesFontNoBold", {
		font = "Jura",
		extended = true,
		size = math.Clamp(SScaleMin(7.3333333333333), 20, 22),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("TitlesFontNoBoldNoClamp", {
		font = "Jura",
		extended = true,
		size = SScaleMin(22 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("SmallerTitleFont", {
		font = "Jura Bold",
		extended = true,
		size = math.Clamp(SScaleMin(6.6666666666667), 18, 20),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("SmallerTitleFontNoClamp", {
		font = "Jura Bold",
		extended = true,
		size = SScaleMin(20 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("SmallerTitleFontNoBold", {
		font = "Jura",
		extended = true,
		size = math.Clamp(SScaleMin(6.6666666666667), 16, 20),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("SmallerTitleFontNoBoldNoClamp", {
		font = "Jura",
		extended = true,
		size = SScaleMin(20 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("SmallerTitleFontNoBoldNoClampLessWeight", {
		font = "Jura",
		extended = true,
		size = SScaleMin(20 / 3),
		weight = 400,
		antialias = true
	})

	surface.CreateFont("HUDFontLarge", {
		font = "Jura Bold",
		extended = true,
		size = math.Clamp(SScaleMin(18.666666666667), 0, 56),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("HUDFontLargeNoClamp", {
		font = "Jura Bold",
		extended = true,
		size = SScaleMin(56 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("HUDFontExtraLarge", {
		font = "Jura Bold",
		extended = true,
		size = math.Clamp(SScaleMin(24), 0, 72),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("HUDFontExtraLargeNoClamp", {
		font = "Jura Bold",
		extended = true,
		size = SScaleMin(72 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("CombineMonitor", {
		font = "Courier New",
		extended = false,
		size = SScaleMin(20 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("CombineMonitorLarge", {
		font = "Jura Extrabold",
		extended = true,
		size = SScaleMin(30 / 3),
		weight = 550,
		antialias = true
	})

	surface.CreateFont("gratuaOne", {
		font = "Regular",
		size = 48,
		extended = true,
		weight = 100
	})

	surface.CreateFont("gratuaTwo", {
		font = "Comfortaa Light",
		size = 36,
		extended = true,
		weight = 100
	})

	surface.CreateFont("gratuaThreeSub", {
		font = "Bender",
		size = 36,
		extended = true,
		weight = 100
	})

	surface.CreateFont("gratuaThreeNot", {
		font = "Bender",
		size = 22,
		extended = true,
		weight = 100
	})

	surface.CreateFont("gratuaThreeMini", {
		font = "Bender",
		size = 15,
		extended = true,
		weight = 100
	})

	surface.CreateFont("gratuaThree", {
		font = "Bender",
		size = 48,
		extended = true,
		weight = 100
	})

	surface.CreateFont("gratuaFour", {
		font = "Old Republic",
		size = 48,
		extended = true,
		weight = 100
	})

	surface.CreateFont("gratuaFourMini", {
		font = "Old Republic",
		size = 34,
		extended = true,
		weight = 100
	})

	surface.CreateFont("gratuaFourLarge", {
		font = "Old Republic",
		size = 84,
		extended = true,
		weight = 100
	})
end
