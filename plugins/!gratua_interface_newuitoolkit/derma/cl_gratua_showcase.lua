local function Sw(px) return ix.gratua.ScaleW(px) end
local function Sh(px) return ix.gratua.ScaleH(px) end
local function Ss(px) return ix.gratua.Scale(px) end

local PANEL = {}

function PANEL:Lbl(parent, preset, sizeRef, text, x, y, ax, glow, color)
	local l = parent:Add("ixGratuaLabel")
	l:SetPreset(preset)
	l:SetTextSize(sizeRef)
	l:SetText(text)
	if (glow) then
		l:SetGlowColor(glow)
	end
	l:SizeToContents()

	if (color) then
		l:SetTextColor(color)
	end

	ax = ax or TEXT_ALIGN_LEFT
	if (ax == TEXT_ALIGN_CENTER) then
		x = x - l:GetWide() * 0.5
	elseif (ax == TEXT_ALIGN_RIGHT) then
		x = x - l:GetWide()
	end

	l:SetPos(x, y)

	return l
end

function PANEL:Box(parent, variant, x, y, w, h)
	local p = parent:Add("ixGratuaPanel")
	if (variant) then
		p:SetVariant(variant)
	end
	p:SetPos(x, y)
	p:SetSize(w, h)

	return p
end

function PANEL:DLbl(parent, preset, sizeRef, text, opts)
	opts = opts or {}
	local l = parent:Add("ixGratuaLabel")
	l:SetPreset(preset)
	l:SetTextSize(sizeRef)
	l:SetText(text)

	if (opts.glow) then
		l:SetGlowColor(opts.glow)
	end

	if (opts.color) then
		l:SetTextColor(opts.color)
	end

	if (opts.alignX) then
		l:SetAlignX(opts.alignX)
	end
	l:SizeToContents()
	l:Dock(opts.dock or TOP)
	l:DockMargin(Ss(opts.lm or 0), Ss(opts.t or 0), Ss(opts.rm or 0), Ss(opts.b or 0))

	return l
end

function PANEL:StatRow(parent, keyText, valueText, opts)
	opts = opts or {}

	local row = parent:Add("Panel")
	row:Dock(TOP)
	row:SetTall(Ss(opts.h or 44))
	row:DockMargin(0, Ss(opts.t or 0), 0, Ss(opts.b or 12))
	row.Paint = function(self, w, h)
		surface.SetDrawColor(ix.gratua.colors.redGhost)
		surface.DrawRect(0, h - 1, w, 1)
	end

	local k = row:Add("ixGratuaLabel")
	k:SetPreset("sub")
	k:SetTextSize(opts.keySize or 14)
	k:SetText(keyText)
	k:SetAlignY(TEXT_ALIGN_CENTER)
	k:Dock(LEFT)
	k:SetWide(Ss(opts.keyW or 200))

	local v = row:Add("ixGratuaLabel")
	v:SetPreset("disp")
	v:SetTextSize(opts.valSize or 24)
	v:SetText(valueText)
	v:SetTextColor(opts.valColor or ix.gratua.colors.tx)
	v:SetAlignX(TEXT_ALIGN_RIGHT)
	v:SetAlignY(TEXT_ALIGN_CENTER)
	v:Dock(FILL)

	return v
end

function PANEL:Init()
	if (IsValid(ix.gui.gratuaShowcase)) then
		ix.gui.gratuaShowcase:Remove()
	end

	ix.gui.gratuaShowcase = self

	self:SetSize(ScrW(), ScrH())
	self:MakePopup()

	self.screenOrder = {
		{"menu", "МЕНЮ"},
		{"create", "СОЗДАНИЕ"},
		{"load", "ЗАГРУЗКА"},
		{"hud", "HUD"},
		{"dlg", "ДИАЛОГ"},
		{"map", "КАРТА"},
		{"skills", "УМЕНИЯ"},
		{"vendor", "РЫНОК"},
		{"death", "СМЕРТЬ"},
		{"grand", "ГРАНД"}
	}

	self:BuildSwitcher()
	self:ShowScreen("hud")
end

function PANEL:BuildSwitcher()
	local bar = self:Add("ixGratuaPanel")
	bar:SetVariant("panel")
	bar:SetTall(Ss(46))
	bar:SetZPos(100)
	self.switcher = bar

	self.switchButtons = {}
	local x = Ss(10)

	for i, info in ipairs(self.screenOrder) do
		local key, label = info[1], info[2]

		local btn = bar:Add("ixGratuaButton")
		btn:SetButtonStyle("ghost")
		btn:SetActiveText(label)
		btn:SetTextSizeRef(18)
		btn:SizeToContents()
		btn:SetPos(x, Ss(8))
		btn:SetTall(Ss(30))
		btn.Think = function(s)
			s:GetParent():SetAlpha(s:IsHovered() and 255 or 0)
		end
		btn.DoClick = function() self:ShowScreen(key) end

		self.switchButtons[key] = btn
		x = x + btn:GetWide() + Ss(18)
	end

	local close = bar:Add("ixGratuaButton")
	close:SetActiveText("ВЫХОД")
	close:SetTextSizeRef(18)
	close:SizeToContents()
	close:SetTall(Ss(30))
	close.DoClick = function() self:Remove() end

	bar:SetWide(x + close:GetWide() + Ss(20))
	bar:CenterHorizontal()
	bar:SetY(Ss(8))
	close:SetPos(bar:GetWide() - close:GetWide() - Ss(10), Ss(8))

	bar.Think = function(s)
		s:SetAlpha(bar:IsHovered() and 255 or 0)
	end
end

function PANEL:ShowScreen(key)
	if (IsValid(self.canvas)) then
		self.canvas:Remove()
	end

	for k, btn in pairs(self.switchButtons) do
		btn.bSelected = (k == key)
	end

	local canvas = self:Add("Panel")
	canvas:SetSize(ScrW(), ScrH())
	canvas:SetZPos(0)
	self.canvas = canvas

	local builder = self["Screen"..key:sub(1, 1):upper()..key:sub(2)]

	if (builder) then
		builder(self, canvas)
	end

	self.switcher:MoveToFront()
end

function PANEL:Backdrop(canvas, sceneText)
	local GC = ix.gratua

	if (sceneText) then
		local scene = canvas:Add("ixGratuaImageSlot")
		scene:SetSize(ScrW(), ScrH())
		scene:SetPlaceholder(sceneText)
		scene:SetZPos(-10)
	end

	canvas.Paint = function(self, w, h)
		if (!sceneText) then
			surface.SetDrawColor(15, 13, 12, 175)
			surface.DrawRect(0, 0, w, h)

			surface.SetDrawColor(22, 18, 17, 175)
			GC.DrawScanlines(0, 0, w, h, 34)
		else
			GC.DrawScanlines(0, 0, w, h, 22)
		end
	end
end

function PANEL:OnRemove()
	if (ix.gui.gratuaShowcase == self) then
		ix.gui.gratuaShowcase = nil
	end
end

function PANEL:ScreenHud(canvas)
	local GC = ix.gratua
	self:Backdrop(canvas, "Drop gameplay screenshot")

	local tally = canvas:Add("ixGratuaTally")
	tally:SetPos(Sw(48), Sh(40))
	tally:SetSize(Ss(78), Ss(74))
	tally:SetFlicker(true)

	self:Lbl(canvas, "dispGlow", 48, "RUUSAAN VHETIN", Sw(140), Sh(40), nil, GC.colors.redGlow)
	self:Lbl(canvas, "label", 22, "АВАНГАРД", Sw(140), Sh(96))
	self:Lbl(canvas, "aur", 15, "VANGUARD · CLAN ORDO", Sw(255), Sh(101))

	local rail = canvas:Add("ixGratuaTickRail")
	rail:SetPos(Sw(680), Sh(74))
	rail:SetSize(Sw(560), Ss(18))
	self:Lbl(canvas, "disp", 24, "С", Sw(960), Sh(46), TEXT_ALIGN_CENTER)
	self:Lbl(canvas, "disp", 22, "344°", Sw(960), Sh(94), TEXT_ALIGN_CENTER)

	local obj = self:Box(canvas, "clipBL", Sw(1440), Sh(40), Sw(430), Sh(150))
	obj:SetBrackets("bl")
	self:Lbl(obj, "sub", 16, "ЗАДАЧА · OBJECTIVE", Ss(22), Ss(18))
	self:Lbl(obj, "val", 22, "Защитить ретранслятор", Ss(22), Ss(50))
	self:Lbl(obj, "val", 22, "в секторе Кето", Ss(22), Ss(80))

	local objMeter = obj:Add("ixGratuaMeter")
	objMeter:SetPos(Ss(22), Ss(118))
	objMeter:SetSize(Sw(200), Ss(12))
	objMeter:SetTotal(5)
	objMeter:SetFraction(0.6, true)

	local function Vital(label, accent, frac, total, y, valTxt, valSize)
		self:Lbl(canvas, "sub", 15, label, Sw(48), Sh(y), nil, nil, GC.Accent(accent).main)
		self:Lbl(canvas, "disp", valSize or 30, valTxt, Sw(568), Sh(y - 6), TEXT_ALIGN_RIGHT, nil, GC.Accent(accent).main)

		local m = canvas:Add("ixGratuaMeter")
		m:SetPos(Sw(48), Sh(y + 28))
		m:SetSize(Sw(520), Ss(14))
		m:SetTotal(total)
		m:SetAccent(accent)
		m:SetGlow(true)
		m:SetFraction(frac, true)
	end

	Vital("ЗДОРОВЬЕ", "green", 19 / 24, 24, 905, "186", 34)
	Vital("БРОНЯ · BESKAR", "red", 1, 24, 965, "100", 30)

	self:Lbl(canvas, "sub", 13, "ОСНОВНОЕ ОРУЖИЕ", Sw(960), Sh(958), TEXT_ALIGN_CENTER)
	self:Lbl(canvas, "dispGlow", 36, "WESTAR-M5", Sw(960), Sh(982), TEXT_ALIGN_CENTER, GC.colors.redGlow)

	self:Lbl(canvas, "sub", 14, "ТОПЛИВО · JETPACK", Sw(1392), Sh(886), nil, nil, GC.colors.cyan)
	local jet = canvas:Add("ixGratuaMeter")
	jet:SetPos(Sw(1392), Sh(912))
	jet:SetSize(Sw(480), Ss(14))
	jet:SetAccent("cyan")
	jet:SetFraction(0.88, true)

	self:Lbl(canvas, "dispGlow", 72, "42", Sw(1540), Sh(948), TEXT_ALIGN_RIGHT, GC.colors.redGlow)
	self:Lbl(canvas, "disp", 40, "/210", Sw(1548), Sh(980), TEXT_ALIGN_LEFT, nil, GC.colors.redDim)

	local chev = canvas:Add("ixGratuaChevrons")
	chev:SetSize(Sw(900), Ss(24))
	chev:SetCount(14)
	chev:SetGap(6)
	chev:SetColor(GC.WithAlpha(GC.colors.red, 100))
	chev:SetPos(ScrW() * 0.5 - chev:GetWide() * 0.5, ScrH() - Ss(26))
end

function PANEL:ScreenMenu(canvas)
	local GC = ix.gratua
	self:Backdrop(canvas)

	local left = canvas:Add("Panel")
	left:Dock(LEFT)
	left:SetWide(Sw(840))
	left:DockMargin(Sw(96), Sh(96), Sw(40), Sh(44))

	local footer = left:Add("Panel")
	footer:Dock(BOTTOM)
	footer:SetTall(Sh(44))

	local build = footer:Add("ixGratuaLabel")
	build:SetPreset("sub")
	build:SetTextSize(16)
	build:SetText("СБОРКА "..Schema.ver.." · BUILD "..Schema.state)
	build:SetAlignY(TEXT_ALIGN_CENTER)
	build:Dock(FILL)

	local pillW, pillH = Sw(330), Sh(44)
	local pill = self:Box(canvas, "cyan", ScrW() - pillW - Sw(64), ScrH() - pillH - Sh(44), pillW, pillH)
	pill:SetNotchSize(10)
	pill:SetNotchCorners("trbl")

	local diamond = pill:Add("Panel")
	diamond:SetMouseInputEnabled(false)
	diamond.Paint = function(self2, dw, dh)
		GC.DrawPoly({
			{x = dw * 0.5, y = dh * 0.3, u = 0, v = 0},
			{x = dw * 0.7, y = dh * 0.5, u = 0, v = 0},
			{x = dw * 0.5, y = dh * 0.7, u = 0, v = 0},
			{x = dw * 0.3, y = dh * 0.5, u = 0, v = 0}
		}, GC.colors.cyan)
	end
	diamond:SetSize(Ss(20), pillH)
	diamond:SetPos(Ss(16), 0)

	local pillLbl = pill:Add("ixGratuaLabel")
	pillLbl:SetPreset("label")
	pillLbl:SetTextSize(18)
	pillLbl:SetText(L("gcServerOnline", 0, 0))
	pillLbl:SetTextColor(GC.colors.cyan)
	pillLbl:SetAlignY(TEXT_ALIGN_CENTER)
	pillLbl:SetPos(Ss(40), 0)
	pillLbl:SetTall(pillH)
	pillLbl.Think = function(s)
		s:SetText(L("gcServerOnline", #player.GetAll(), game.MaxPlayers()))
	end

	local logo = left:Add("ixGratuaLogo")
	logo:Dock(TOP)
	logo:SetTall(Sh(150))
	logo:DockMargin(0, 0, 0, Sh(14))

	self:DLbl(left, "aur", 18, "CRY'ESH NAASADE · CHAPTER ONE", {b = 6})
	self:DLbl(left, "dispGlow", 96, "GRA'TUA CUUN", {glow = GC.colors.redGlow, b = 2})
	self:DLbl(left, "label", 30, "АКТ I: ЛЕСТНИЦА К НЕБОЖИТЕЛЯМ", {b = 18})

	local rule = left:Add("ixGratuaTitleRule")
	rule:Dock(TOP)
	rule:SetTall(Sh(16))
	rule:DockMargin(0, 0, Sw(240), Sh(24))

	local menu = {"СОЗДАТЬ ГЕРОЯ", "ПРОДОЛЖИТЬ ПУТЬ", "ЗАГРУЗИТЬ ГЕРОЯ", "КОНТЕНТ", "ВЫЙТИ"}
	for i, label in ipairs(menu) do
		local item = left:Add("ixGratuaNavItem")
		item:SetActiveText(label)
		item:SetTextSizeRef(54)
		item:Dock(TOP)
		item:SetTall(Sh(64))
		item:DockMargin(0, 0, 0, Sh(6))
	end
end

local function ClearCanvas(scroll)
	local canvas = scroll.GetCanvas and scroll:GetCanvas() or scroll

	for i, child in ipairs(canvas:GetChildren()) do
		child:Remove()
	end
end

function PANEL:CatLabel(parent, text, topMargin)
	local l = parent:Add("ixGratuaLabel")
	l:SetPreset("label")
	l:SetTextSize(20)
	l:SetText(text)
	l:SizeToContents()
	l:Dock(TOP)
	l:DockMargin(0, Ss(topMargin or 22), 0, Ss(8))

	return l
end

function PANEL:CatChips(parent, options)
	local g = parent:Add("ixGratuaChipGroup")
	g:Dock(TOP)
	g:SetTall(Ss(54))

	for i, opt in ipairs(options) do
		g:AddChip(opt)
	end

	if (g.chips[1]) then
		g.chips[1]:SetSelected(true)
	end

	return g
end

function PANEL:CatField(parent, label, placeholder, tall)
	local f = parent:Add("ixGratuaField")
	f:Dock(TOP)
	f:DockMargin(0, Ss(16), 0, 0)
	f:SetTall(Ss(tall or 96))
	f:SetLabel(label)
	f:SetPlaceholder(placeholder)

	if (tall and tall > 110) then
		f:SetMultiline(true, tall - 40)
	end

	return f
end

function PANEL:CatProse(parent, text)
	local d = parent:Add("DLabel")
	d:SetFont(ix.gratua.GetFont("body", 21))
	d:SetTextColor(ix.gratua.colors.txDim)
	d:SetWrap(true)
	d:SetAutoStretchVertical(true)
	d:SetContentAlignment(7)
	d:Dock(TOP)
	d:DockMargin(0, Ss(14), 0, 0)
	d:SetText(text)

	return d
end

function PANEL:CatTrait(parent, name, frac)
	local row = parent:Add("Panel")
	row:Dock(TOP)
	row:SetTall(Ss(50))
	row:DockMargin(0, Ss(12), 0, 0)

	local l = row:Add("ixGratuaLabel")
	l:SetPreset("sub")
	l:SetTextSize(15)
	l:SetText(name)
	l:SetAlignY(TEXT_ALIGN_CENTER)
	l:Dock(LEFT)
	l:SetWide(Ss(220))

	local m = row:Add("ixGratuaMeter")
	m:Dock(FILL)
	m:DockMargin(0, Ss(16), 0, Ss(16))
	m:SetTotal(12)
	m:SetAccent("amber")
	m:SetGlow(true)
	m:SetFraction(frac, true)

	return m
end

function PANEL:BuildCreateCategory(scroll, category)
	ClearCanvas(scroll)

	if (category == "ОСНОВНОЕ") then
		self:CatField(scroll, "Имя героя", "Введите позывной…", 96)
		self:CatField(scroll, "Описание", "Краткая история вашего мандалорца…", 150)
		self:CatLabel(scroll, "Пол")
		self:CatChips(scroll, {"Мужской", "Женский", "Не указан"})
		self:CatLabel(scroll, "Фракция")
		self:CatChips(scroll, {"Мандалорец", "Наёмник", "Картель", "Изгой"})
	elseif (category == "ВИД") then
		self:CatLabel(scroll, "Внешний вид", 0)
		self:CatChips(scroll, {"Внешность 1", "Внешность 2", "Внешность 3"})
		self:CatField(scroll, "Возраст", "Введите возраст…", 96)
		self:CatField(scroll, "Рост", "Введите рост…", 96)
		self:CatField(scroll, "Цвет глаз", "Введите цвет глаз вашего героя…", 96)
	elseif (category == "КЛАСС") then
		self:CatLabel(scroll, "Класс", 0)
		self:CatChips(scroll, {"Штурмовик", "Снайпер", "Инженер", "Медик"})
		self:CatProse(scroll, "Штурмовик — авангард клана. Тяжёлая бескар-броня, реактивный ранец и подавляющий огонь. Силён в ближнем бою и штурме укреплений.")
		self:CatTrait(scroll, "БРОНЯ", 0.8)
		self:CatTrait(scroll, "МОБИЛЬНОСТЬ", 0.55)
		self:CatTrait(scroll, "ОГНЕВАЯ МОЩЬ", 0.7)
	elseif (category == "УМЕНИЯ") then
		self:CatLabel(scroll, "Распределение умений · 5 очков", 0)
		self:CatTrait(scroll, "СИЛА", 0.6)
		self:CatTrait(scroll, "ЛОВКОСТЬ", 0.45)
		self:CatTrait(scroll, "ВЫНОСЛИВОСТЬ", 0.7)
		self:CatTrait(scroll, "ИНТЕЛЛЕКТ", 0.3)
		self:CatTrait(scroll, "ХАРИЗМА", 0.5)
		self:CatProse(scroll, "Распределите стартовые очки между характеристиками. Они влияют на здоровье, скорость, точность и взаимодействие с NPC.")
	end
end

function PANEL:ScreenCreate(canvas)
	local GC = ix.gratua
	self:Backdrop(canvas)

	local frame = canvas:Add("ixGratuaHudFrame")
	frame:SetSize(ScrW(), ScrH())

	self:Lbl(canvas, "aur", 14, "CRY'ESH BESKAR · BIOMETRIC INTAKE", Sw(120), Sh(100))
	self:Lbl(canvas, "disp", 34, "ДАННЫЕ ГЕРОЯ", Sw(120), Sh(124))

	local ticks = canvas:Add("ixGratuaTicks")
	ticks:SetPos(Sw(1440), Sh(60))
	ticks:SetSize(Sw(360), Ss(20))

	local nav = canvas:Add("ixGratuaStepNav")
	nav:SetPos(Sw(120), Sh(300))
	nav:SetSize(Sw(380), Sh(560))
	nav:AddStep("01", "ОСНОВНОЕ")
	nav:AddStep("02", "ВИД")
	nav:AddStep("03", "КЛАСС")
	nav:AddStep("04", "УМЕНИЯ")

	self:Lbl(canvas, "dispGlow", 52, "ПАРАМЕТРЫ БИОМЕТРИИ", Sw(560), Sh(196), nil, GC.colors.redGlow)
	local sectionLbl = self:Lbl(canvas, "sub", 15, "SECTION · ОСНОВНОЕ", Sw(560), Sh(256))

	local panel = self:Box(canvas, "clipTR", Sw(560), Sh(294), Sw(800), Sh(586))
	panel:SetBrackets("tlbr")
	panel:SetWorn({seed = "create-detail"})

	local scroll = panel:Add("ixGratuaScroll")
	scroll:Dock(FILL)
	scroll:DockMargin(Ss(32), Ss(26), Ss(20), Ss(26))

	nav.OnChanged = function(_, index, label)
		sectionLbl:SetText("SECTION · "..label)
		sectionLbl:SizeToContents()
		self:BuildCreateCategory(scroll, label)
	end
	nav:SelectIndex(1)

	local back = canvas:Add("ixGratuaButton")
	back:SetActiveText("◂ НАЗАД")
	back:SizeToContents()
	back:SetPos(Sw(560), Sh(905))

	local cont = canvas:Add("ixGratuaButton")
	cont:SetActiveText("ПРОДОЛЖИТЬ ▸")
	cont:SetButtonStyle("solid")
	cont:SizeToContents()
	cont:SetPos(Sw(1360) - cont:GetWide(), Sh(905))

	local preview = self:Box(canvas, "dashed", Sw(1400), Sh(294), Sw(360), Sh(420))
	preview:SetBrackets("all")
	local slot = preview:Add("ixGratuaImageSlot")
	slot:Dock(FILL)
	slot:DockMargin(Ss(6), Ss(6), Ss(6), Ss(6))
	slot:SetPlaceholder("Character render")

	local readout = canvas:Add("Panel")
	readout:SetPos(Sw(1400), Sh(734))
	readout:SetSize(Sw(360), Sh(150))

	for i, s in ipairs({{"РОСТ", "1.86 М"}, {"СЛОЖЕНИЕ", "ТЯЖЁЛОЕ"}, {"ГРУППА КРОВИ", "O-NEG"}}) do
		self:StatRow(readout, s[1], s[2], {keySize = 13, valSize = 22, keyW = 180, h = 40, b = 8})
	end

	local rail = canvas:Add("ixGratuaChevrons")
	rail:SetPos(Sw(42), ScrH() - Ss(40))
	rail:SetSize(Sw(400), Ss(34))
	rail:SetCount(6)
end

function PANEL:ScreenLoad(canvas)
	local GC = ix.gratua
	self:Backdrop(canvas)

	local frame = canvas:Add("ixGratuaHudFrame")
	frame:SetSize(ScrW(), ScrH())

	self:Lbl(canvas, "aur", 14, "CRY'ESH GAI · DATA RETRIEVAL", Sw(120), Sh(100))
	self:Lbl(canvas, "disp", 34, "ЗАГРУЗКА ДАННЫХ", Sw(120), Sh(124))

	self:Lbl(canvas, "label", 30, "ВАШИ ГЕРОИ", Sw(120), Sh(210))
	local roster = canvas:Add("ixGratuaRoster")
	roster:SetPos(Sw(120), Sh(262))
	roster:SetSize(Sw(520), Sh(636))

	local chars = {
		{
			name = "КАРН КАРРАР",
			meta = "МАНДАЛОРЕЦ · ИНЖЕНЕР",
			level = "24",
			gender = "Мужской",
			faction = "Мандалорец",
			class = "Инженер"
		},
		{
			name = "АРО ХИ",
			meta = "МАНДАЛОРЕЦ · СНАЙПЕР",
			level = "17",
			gender = "Женский",
			faction = "Мандалорец",
			class = "Снайпер"
		},
		{
			name = "КВАЗАР",
			meta = "НАЁМНИК · ШТУРМОВИК",
			level = "31",
			gender = "Мужской",
			faction = "Наёмник",
			class = "Штурмовик"
		},
		{
			name = "ВЕ'МО",
			meta = "КАРТЕЛЬ · МЕДИК",
			level = "08",
			gender = "Не указан",
			faction = "Картель",
			class = "Медик"
		}
	}

	for i, c in ipairs(chars) do
		roster:AddCharacter(c)
	end
	roster:AddNewSlot(function() end)

	local detail = self:Box(canvas, "clipTR", Sw(700), Sh(200), Sw(1100), Sh(698))
	detail:SetBrackets("bl")
	self:Lbl(detail, "label", 30, "ВЫБРАННЫЙ ГЕРОЙ", Ss(40), Ss(34))

	local nameLbl = self:Lbl(detail, "dispGlow", 58, "КАРН КАРРАР", Ss(40), Ss(90), nil, GC.colors.redGlow)

	local rowCol = detail:Add("Panel")
	rowCol:SetPos(Ss(40), Ss(176))
	rowCol:SetSize(Ss(560), Ss(240))

	local rows = {}
	for i, def in ipairs({{"ПОЛ", "gender"}, {"ФРАКЦИЯ", "faction"}, {"КЛАСС", "class"}, {"УРОВЕНЬ", "level"}}) do
		rows[ def[2] ] = self:StatRow(rowCol, def[1], "—", {keySize = 15, valSize = 28, keyW = 220, h = 44, b = 10})
	end

	local preview = self:Box(detail, "dashed", Ss(640), Ss(90), Ss(420), Ss(470))
	preview:SetBrackets("all")
	local slot = preview:Add("ixGratuaImageSlot")
	slot:Dock(FILL)
	slot:DockMargin(Ss(6), Ss(6), Ss(6), Ss(6))
	slot:SetPlaceholder("Character render")

	roster.OnSelected = function(self, card, data)
		nameLbl:SetText(data.name)
		nameLbl:SizeToContents()

		for key, lbl in pairs(rows) do
			lbl:SetText(tostring(data[key] or "—"):utf8upper())
		end
	end

	roster:Select(roster.cards[1])

	local cont = detail:Add("ixGratuaButton")
	cont:SetActiveText("ПРОДОЛЖИТЬ ▸")
	cont:SetButtonStyle("solid")
	cont:SizeToContents()
	cont:SetPos(detail:GetWide() - cont:GetWide() - Ss(40), detail:GetTall() - Ss(80))

	local del = detail:Add("ixGratuaButton")
	del:SetActiveText("УДАЛИТЬ")
	del:SetAccent(GC.colors.redMid)
	del:SizeToContents()
	del:SetPos(cont:GetX() - del:GetWide() - Ss(12), detail:GetTall() - Ss(80))
end

function PANEL:ScreenDlg(canvas)
	local GC = ix.gratua
	self:Backdrop(canvas, "Drop scene screenshot")

	local portrait = self:Box(canvas, "cyan", Sw(80), Sh(560), Ss(188), Ss(188))
	portrait:SetNotchSize(26)
	portrait:SetNotchCorners("trbl")
	portrait:SetBrackets("tlbr")
	local pslot = portrait:Add("ixGratuaImageSlot")
	pslot:Dock(FILL)
	pslot:DockMargin(Ss(4), Ss(4), Ss(4), Ss(4))
	pslot:SetPlaceholder("Portrait")

	self:Lbl(canvas, "sub", 16, "ВХОДЯЩАЯ ПЕРЕДАЧА · COMM-LINK", Sw(300), Sh(560), nil, nil, GC.colors.cyan)
	local nameLbl = self:Lbl(canvas, "disp", 60, "ТОРГОВЕЦ ВЕРГО", Sw(300), Sh(590), nil, GC.colors.cyanDim)
	nameLbl:SetTextColor(GC.colors.cyan)
	self:Lbl(canvas, "aur", 15, "VERGO · BROKER · HUTT SPACE", Sw(300), Sh(660), nil, nil, GC.WithAlpha(GC.colors.cyan, 150))

	local body = self:Box(canvas, "cyan", Sw(80), Sh(800), Sw(1760), Sh(216))
	body:SetBrackets("all")

	self:Lbl(body, "aur", 14, "TRANSMISSION 0x7F · DECRYPTED", Ss(40), Ss(24), nil, nil, GC.WithAlpha(GC.colors.cyan, 180))

	local txt = body:Add("DLabel")
	txt:SetFont(GC.GetFont("body", 28))
	txt:SetTextColor(GC.colors.tx)
	txt:SetWrap(true)
	txt:SetAutoStretchVertical(true)
	txt:SetContentAlignment(7)
	txt:SetPos(Ss(40), Ss(54))
	txt:SetWide(Sw(880))
	txt:SetText("Ты вовремя, мандалорец. Имперский конвой проходит через Кето на рассвете — груз бескара, плохо охраняется. Доля пополам. Или ты пришёл просто поглазеть?")

	local choices = {
		"Расскажи о конвое подробнее.",
		"Половина? Я беру три четверти.",
		"Я не работаю на хаттов.",
		"[Уйти]"
	}

	local choiceY = Ss(20)
	for i, text in ipairs(choices) do
		local choice = body:Add("ixGratuaDialogueChoice")
		choice:SetNumber(i)
		choice:SetActiveText(text)
		choice:SetWide(Sw(720))
		choice:SizeToContents()
		choice:SetPos(Sw(1000), choiceY)
		choiceY = choiceY + choice:GetTall() + Ss(6)
	end
end

function PANEL:ScreenMap(canvas)
	local GC = ix.gratua
	self:Backdrop(canvas)

	self:Lbl(canvas, "dispGlow", 56, "КАРТА ГАЛАКТИКИ", Sw(56), Sh(40), nil, GC.colors.redGlow)
	self:Lbl(canvas, "aur", 16, "GALACTIC CHART · OUTER RIM TERRITORIES", Sw(56), Sh(108))

	local field = canvas:Add("ixGratuaDotField")
	field:SetPos(Sw(56), Sh(150))
	field:SetSize(Sw(1180), Sh(870))
	field:SetColor(GC.WithAlpha(GC.colors.cyan, 40))
	field:SetSpacing(46)

	local chart = canvas:Add("ixGratuaMapChart")
	chart:SetPos(Sw(56), Sh(150))
	chart:SetSize(Sw(1180), Sh(870))

	self:Lbl(canvas, "sub", 13, "ПРОКРУТКА · МАСШТАБ      ПЕРЕТАСКИВАНИЕ · ОБЗОР      2×КЛИК · СБРОС",
		Sw(70), Sh(986), nil, nil, GC.WithAlpha(GC.colors.cyan, 140))

	local planets = {
		mandalor = {
			text = "МАНДАЛОР",
			x = 230,
			y = 190,
			state = "normal",
			name = "МАНДАЛОР",
			aur = "MANDALORE · MANDALORIAN SPACE",
			stats = {
				{"РАССТОЯНИЕ", "8.2 ПС", "cyan"},
				{"ФРАКЦИЯ", "МАНДАЛОРЦЫ", "red"},
				{"УГРОЗА", "НИЗКАЯ", "green"},
				{"ТОПЛИВО", "−12%", "cyan"}
			}
		},
		keto = {
			text = "КЕТО · ВЫ ЗДЕСЬ",
			x = 500,
			y = 340,
			state = "here",
			name = "КЕТО",
			aur = "KETO · CURRENT POSITION",
			stats = {
				{"РАССТОЯНИЕ", "0 ПС", "cyan"},
				{"ФРАКЦИЯ", "НЕЙТРАЛ", "amber"},
				{"УГРОЗА", "СРЕДНЯЯ", "amber"},
				{"ТОПЛИВО", "—", "cyan"}
			}
		},
		nalhutta = {
			text = "НАЛ ХАТТА",
			x = 840,
			y = 230,
			state = "normal",
			name = "НАЛ ХАТТА",
			aur = "NAL HUTTA · HUTT SPACE",
			stats = {
				{"РАССТОЯНИЕ", "14.6 ПС", "cyan"},
				{"ФРАКЦИЯ", "КАРТЕЛЬ", "red"},
				{"УГРОЗА", "СРЕДНЯЯ", "amber"},
				{"ТОПЛИВО", "−38%", "cyan"}
			}
		},
		concord = {
			text = "КОНКОРД-ДОН",
			x = 620,
			y = 580,
			state = "normal",
			name = "КОНКОРД-ДОН",
			aur = "CONCORD DAWN · MANDO SECTOR",
			stats = {
				{"РАССТОЯНИЕ", "11.0 ПС", "cyan"},
				{"ФРАКЦИЯ", "МАНДАЛОРЦЫ", "red"},
				{"УГРОЗА", "НИЗКАЯ", "green"},
				{"ТОПЛИВО", "−24%", "cyan"}
			}
		},
		tatooine = {
			text = "ТАТУИН",
			x = 920,
			y = 670,
			state = "dim",
			name = "ТАТУИН",
			aur = "TATOOINE · OUTER RIM",
			stats = {
				{"РАССТОЯНИЕ", "22.4 ПС", "cyan"},
				{"ФРАКЦИЯ", "ХАТТЫ", "red"},
				{"УГРОЗА", "ВЫСОКАЯ", "red"},
				{"ТОПЛИВО", "−61%", "cyan"}
			}
		},
		dxun = {
			text = "ДКСУН",
			x = 990,
			y = 450,
			state = "dim",
			name = "ДКСУН",
			aur = "DXUN · ONDERON SYSTEM",
			stats = {
				{"РАССТОЯНИЕ", "18.9 ПС", "cyan"},
				{"ФРАКЦИЯ", "ДИКАЯ", "amber"},
				{"УГРОЗА", "ВЫСОКАЯ", "red"},
				{"ТОПЛИВО", "−52%", "cyan"}
			}
		},
		orvax = {
			text = "ОРВАКС",
			x = 280,
			y = 500,
			state = "dim",
			name = "ОРВАКС IV",
			aur = "ORVAX IV · SLAVE MARKETS",
			stats = {
				{"РАССТОЯНИЕ", "9.7 ПС", "cyan"},
				{"ФРАКЦИЯ", "КАРТЕЛЬ", "red"},
				{"УГРОЗА", "СРЕДНЯЯ", "amber"},
				{"ТОПЛИВО", "−18%", "cyan"}
			}
		}
	}

	for i, id in ipairs({"mandalor", "keto", "nalhutta", "concord", "tatooine", "dxun", "orvax"}) do
		local p = planets[id]
		p.node = chart:AddNode({id = id, text = p.text, x = p.x, y = p.y, state = p.state})
	end

	chart:AddLink("mandalor", "keto", true)
	chart:AddLink("keto", "nalhutta")
	chart:AddLink("keto", "concord")
	chart:AddLink("concord", "tatooine", true)
	chart:AddLink("nalhutta", "dxun")
	chart:AddLink("mandalor", "orvax", true)

	local panel = self:Box(canvas, "clipTR", Sw(1344), Sh(150), Sw(520), Sh(870))
	panel:SetBrackets("bl")
	self:Lbl(panel, "sub", 14, "ПУНКТ НАЗНАЧЕНИЯ · DESTINATION", Ss(34), Ss(30), nil, nil, GC.colors.cyan)
	local nameLbl = self:Lbl(panel, "disp", 62, "НАЛ ХАТТА", Ss(34), Ss(54))
	local aurLbl = self:Lbl(panel, "aur", 15, "NAL HUTTA · HUTT SPACE", Ss(34), Ss(130))

	local preview = self:Box(panel, "dashed", Ss(34), Ss(170), Ss(452), Ss(170))
	local rslot = preview:Add("ixGratuaImageSlot")
	rslot:Dock(FILL)
	rslot:SetPlaceholder("Planet render")

	local statCol = panel:Add("Panel")
	statCol:SetPos(Ss(34), Ss(376))
	statCol:SetSize(Ss(452), Ss(220))
	local statVals = {}
	for i, key in ipairs({"РАССТОЯНИЕ", "ФРАКЦИЯ", "УГРОЗА", "ТОПЛИВО"}) do
		statVals[i] = self:StatRow(statCol, key, "—", {keySize = 14, valSize = 24, keyW = 260, h = 44, b = 10})
	end

	chart.OnSelected = function(_, node)
		local p = planets[node.nodeID]
		nameLbl:SetText(p.name)
		nameLbl:SizeToContents()
		aurLbl:SetText(p.aur)
		aurLbl:SizeToContents()

		for i, s in ipairs(p.stats) do
			statVals[i]:SetText(s[2])
			statVals[i]:SetTextColor(GC.Accent(s[3]).main)
		end
	end

	chart:Select(planets.nalhutta.node)

	local route = panel:Add("ixGratuaButton")
	route:SetActiveText("ПРОЛОЖИТЬ КУРС")
	route:SetButtonStyle("solid")
	route:SizeToContents()
	route:SetPos(Ss(34), panel:GetTall() - Ss(80))
end

function PANEL:ScreenSkills(canvas)
	local GC = ix.gratua
	self:Backdrop(canvas)

	self:Lbl(canvas, "sub", 16, "КЛАСС · CLASS", Sw(56), Sh(40))
	self:Lbl(canvas, "dispGlow", 64, "ШТУРМОВИК", Sw(56), Sh(60), nil, GC.colors.redGlow)
	self:Lbl(canvas, "aur", 16, "VANGUARD · COMBAT SPECIALIZATION", Sw(56), Sh(154))

	local pointsPanel = self:Box(canvas, "clipTR", Sw(1500), Sh(40), Sw(364), Sh(120))
	pointsPanel:SetBrackets("bl")
	self:Lbl(pointsPanel, "sub", 14, "ОЧКИ УМЕНИЙ · POINTS", Ss(28), Ss(14))
	local pointsLbl = self:Lbl(pointsPanel, "disp", 56, "5", Ss(28), Ss(40), nil, nil, GC.colors.amber)

	local summary = self:Box(canvas, "panel", Sw(56), Sh(200), Sw(430), Sh(820))
	summary:SetBrackets("tlbr")
	local preview = self:Box(summary, "dashed", Ss(30), Ss(28), Ss(370), Ss(230))
	local rslot = preview:Add("ixGratuaImageSlot")
	rslot:Dock(FILL)
	rslot:SetPlaceholder("Class render")

	local statCol = summary:Add("Panel")
	statCol:SetPos(Ss(30), Ss(280))
	statCol:SetSize(Ss(370), Ss(220))

	for i, s in ipairs({{"УРОВЕНЬ", "24"}, {"РЕПУТАЦИЯ", "ВЕРХОВНЫЙ"}, {"ОТКРЫТО", "12 / 21"}}) do
		self:StatRow(statCol, s[1], s[2], {keySize = 15, valSize = 26, keyW = 180, h = 44, b = 12})
	end

	self:Lbl(summary, "aur", 13, "PERK PREVIEW", Ss(30), Ss(560))

	local detail = summary:Add("DLabel")
	detail:SetFont(GC.GetFont("body", 21))
	detail:SetTextColor(GC.colors.txDim)
	detail:SetWrap(true)
	detail:SetContentAlignment(7)
	detail:SetPos(Ss(30), Ss(590))
	detail:SetSize(Ss(370), Ss(200))
	detail:SetText(L("gcNavHint"))

	local tree = canvas:Add("ixGratuaSkillTree")
	tree:SetPos(Sw(520), Sh(200))
	tree:SetSize(Sw(1344), Sh(820))
	tree:SetPoints(5)

	self:Lbl(canvas, "sub", 13, "ПРОКРУТКА · МАСШТАБ      ПЕРЕТАСКИВАНИЕ · ОБЗОР      2×КЛИК · СБРОС",
		Sw(534), Sh(986), nil, nil, GC.WithAlpha(GC.colors.redMid, 220))

	tree.OnPointsChanged = function(self, n)
		pointsLbl:SetText(tostring(n))
		pointsLbl:SizeToContents()
	end

	tree.OnHover = function(self, name, desc)
		detail:SetText((name and (name:utf8upper().."\n") or "")..(desc or ""))
	end

	local treeNodes = {
		{
			id = "root",
			glyph = "7",
			name = "Основа",
			x = 150,
			y = 400,
			state = "owned",
			desc = "Базовая боевая подготовка."
		},
		{
			id = "a1",
			need = "root",
			glyph = "A",
			name = "Реактивный рывок",
			x = 390,
			y = 200,
			state = "owned",
			desc = "Рывок джетпака на 8 метров."
		},
		{
			id = "a2",
			need = "a1",
			glyph = "B",
			name = "Огонь с воздуха",
			x = 660,
			y = 140,
			state = "avail",
			desc = "+25% урона в полёте на джетпаке."
		},
		{
			id = "a3",
			need = "a2",
			glyph = "C",
			name = "Орбитальный удар",
			x = 940,
			y = 200,
			state = "locked",
			desc = "Маркер для обстрела. КД 180 сек."
		},
		{
			id = "b1",
			need = "root",
			glyph = "D",
			name = "Щит",
			x = 390,
			y = 400,
			state = "owned",
			desc = "+50 брони из бескара."
		},
		{
			id = "b2",
			need = "b1",
			glyph = "E",
			name = "Несокрушимость",
			x = 660,
			y = 400,
			state = "avail",
			desc = "Урон ниже 15 игнорируется."
		},
		{
			id = "b3",
			need = "b2",
			glyph = "F",
			name = "Стойкость клана",
			x = 940,
			y = 400,
			state = "locked",
			desc = "Возрождение с 1 HP раз в бой."
		},
		{
			id = "c1",
			need = "root",
			glyph = "G",
			name = "Точный глаз",
			x = 390,
			y = 600,
			state = "owned",
			desc = "+15% к урону в голову."
		},
		{
			id = "c2",
			need = "c1",
			glyph = "H",
			name = "Снайпер",
			x = 660,
			y = 640,
			state = "avail",
			desc = "Снижает разброс на 40%."
		},
		{
			id = "cap",
			need = "b3",
			glyph = "7",
			name = "Мандо'аде",
			x = 1170,
			y = 400,
			state = "locked",
			desc = "УЛЬТИМАТ: 10 сек неуязвимости."
		}
	}

	for i, n in ipairs(treeNodes) do
		tree:AddNode(n)
	end

	local links = {
		{"root", "a1"},
		{"a1", "a2"},
		{"a2", "a3"},
		{"root", "b1"},
		{"b1", "b2"},
		{"b2", "b3"},
		{"root", "c1"},
		{"c1", "c2"},
		{"b3", "cap"}
	}
	for i, l in ipairs(links) do
		tree:AddLink(l[1], l[2])
	end

	tree:InvalidateLayout(true)
end

function PANEL:ScreenVendor(canvas)
	local GC = ix.gratua
	self:Backdrop(canvas)

	self:Lbl(canvas, "dispGlow", 56, "ЧЁРНЫЙ РЫНОК", Sw(56), Sh(40), nil, GC.colors.redGlow)
	self:Lbl(canvas, "aur", 16, "VERGO'S ARMORY · NAL HUTTA", Sw(56), Sh(108))

	local credits = self:Box(canvas, "amber", Sw(1540), Sh(40), Sw(324), Sh(120))
	credits:SetNotchSize(26)
	credits:SetNotchCorners("tr")
	credits:SetBrackets("bl")
	self:Lbl(credits, "sub", 14, "КРЕДИТЫ · CREDITS", Ss(30), Ss(14), nil, nil, GC.colors.amber)
	self:Lbl(credits, "disp", 48, "24 850", Ss(30), Ss(40), nil, nil, GC.colors.amber)

	local cats = {"ОРУЖИЕ", "БРОНЯ", "ДЖЕТПАКИ", "ГРАНАТЫ", "МОДУЛИ"}
	for i, label in ipairs(cats) do
		local item = canvas:Add("ixGratuaNavItem")
		item:SetActiveText(label)
		item:SetTextSizeRef(36)
		item:SetActive(i == 1)
		item:SizeToContents()
		item:SetPos(Sw(56), Sh(210 + (i - 1) * 64))
		item:SetWide(Sw(280))
	end

	local catField = canvas:Add("ixGratuaDotField")
	catField:SetPos(Sw(56), Sh(560))
	catField:SetSize(Sw(260), Sh(360))

	local detail = self:Box(canvas, "amber", Sw(1364), Sh(200), Sw(500), Sh(820))
	detail:SetBrackets("tlbr")
	detail:SetWorn({edgeColor = ix.gratua.WithAlpha(ix.gratua.colors.amber, 70), seed = "shop-card"})

	local preview = self:Box(detail, "dashed", Ss(32), Ss(30), Ss(436), Ss(210))
	local rslot = preview:Add("ixGratuaImageSlot")
	rslot:Dock(FILL)
	rslot:SetPlaceholder("Item render")
	local nameLbl = self:Lbl(detail, "dispGlow", 46, "WESTAR-M5", Ss(32), Ss(262), nil, GC.colors.redGlow)
	local aurLbl = self:Lbl(detail, "aur", 14, "REPEATING BLASTER RIFLE", Ss(32), Ss(322))

	local statCol = detail:Add("Panel")
	statCol:SetPos(Ss(32), Ss(380))
	statCol:SetSize(Ss(436), Ss(230))
	local statKeys = {"УРОН", "СКОРОСТРЕЛЬНОСТЬ", "ДАЛЬНОСТЬ", "МАГАЗИН"}
	local statVals = {}
	for i, key in ipairs(statKeys) do
		statVals[i] = self:StatRow(statCol, key, "—", {keySize = 14, valSize = 22, keyW = 250, h = 44, b = 10})
	end

	local buy = detail:Add("ixGratuaButton")
	buy:SetActiveText("КУПИТЬ")
	buy:SetButtonStyle("solid")
	buy:SetAccent(GC.colors.amber)
	buy:SetAccentHot(GC.colors.amber)
	buy:SizeToContents()
	buy:SetPos(Ss(32), detail:GetTall() - Ss(80))

	local items = {
		{
			name = "WESTAR-M5",
			type = "ВИНТОВКА",
			price = "3 200",
			aur = "REPEATING BLASTER RIFLE · MANDALORIAN",
			stats = {"64", "680/М", "СРЕДНЯЯ", "42"}
		},
		{
			name = "АМБАН",
			type = "СНАЙПЕР",
			price = "8 700",
			aur = "AMBAN PHASE-PULSE RIFLE",
			stats = {"210", "45/М", "ДАЛЬНЯЯ", "6"}
		},
		{
			name = "ВИБРОКЛИНОК",
			type = "БЛИЖНИЙ",
			price = "1 450",
			aur = "MANDALORIAN VIBROBLADE",
			stats = {"95", "—", "БЛИЖНЯЯ", "—"}
		},
		{
			name = "ТЕРМОДЕТОНАТОР",
			type = "x5",
			price = "900",
			aur = "THERMAL DETONATOR · ORDNANCE",
			stats = {"480", "—", "БРОСОК", "5"}
		},
		{
			name = "Z-6 РОТОР",
			type = "ТЯЖЁЛЫЙ",
			price = "12 400",
			aur = "Z-6 ROTARY BLASTER CANNON",
			stats = {"38", "1100/М", "СРЕДНЯЯ", "500"}
		},
		{
			name = "ДИСРАПТОР",
			type = "ЗАПРЕЩЁН",
			price = "15 000",
			aur = "DXR-6 DISRUPTOR RIFLE",
			stats = {"999", "20/М", "ДАЛЬНЯЯ", "4"}
		},
		{
			name = "БЕСКАР-ЩИТ",
			type = "ЩИТ",
			price = "6 800",
			aur = "BESKAR RIOT SHIELD",
			stats = {"—", "—", "—", "—"}
		},
		{
			name = "WHISTLING BIRDS",
			type = "МОДУЛЬ",
			price = "4 100",
			aur = "WRIST MISSILE SYSTEM",
			stats = {"120", "x6", "БЛИЖНЯЯ", "6"}
		}
	}

	local scroll = canvas:Add("ixGratuaScroll")
	scroll:SetPos(Sw(360), Sh(200))
	scroll:SetSize(Sw(980), Sh(820))

	local cardW, cardH = Sw(450), Sh(380)
	local cards = {}

	local function SelectCard(card)
		for i, c in ipairs(cards) do
			c:SetSelected(c == card)
		end

		local d = card.data
		nameLbl:SetText(d.name)
		nameLbl:SizeToContents()
		aurLbl:SetText(d.aur)
		aurLbl:SizeToContents()

		for i = 1, #statKeys do
			statVals[i]:SetText(d.stats[i] or "—")
		end

		buy:SetActiveText("КУПИТЬ · "..d.price)
		buy:SizeToContents()
	end

	local row

	for i, data in ipairs(items) do
		if ((i - 1) % 2 == 0) then
			row = scroll:Add("Panel")
			row:Dock(TOP)
			row:SetTall(cardH)
			row:DockMargin(0, 0, 0, Sh(18))
		end

		local card = row:Add("ixGratuaItemCard")
		card:SetItem(data)
		card:Dock(LEFT)
		card:SetWide(cardW)
		card:DockMargin(0, 0, Sw(18), 0)
		card.data = data
		card.DoClick = function() SelectCard(card) end
		cards[#cards + 1] = card
	end

	SelectCard(cards[1])
end

function PANEL:ScreenDeath(canvas)
	local GC = ix.gratua

	canvas.Paint = function(self, w, h)
		surface.SetDrawColor(6, 4, 3)
		surface.DrawRect(0, 0, w, h)

		GC.DrawScanlines(0, 0, w, h, 30)
	end

	local tally = canvas:Add("ixGratuaTally")
	tally:SetSize(Ss(190), Ss(150))
	tally:SetPos(ScrW() * 0.5 - Ss(95), Sh(120))
	tally:SetFlicker(true)

	self:Lbl(canvas, "aur", 20, "CASUALTY REPORT · KIA", ScrW() * 0.5, Sh(360), TEXT_ALIGN_CENTER)
	self:Lbl(canvas, "dispGlow", 150, "ВЫ ПОГИБЛИ", ScrW() * 0.5, Sh(390), TEXT_ALIGN_CENTER, GC.colors.redGlow)

	local stats = {{"УБИЙСТВА", "13"}, {"ВРЕМЯ ЖИЗНИ", "08:42"}, {"УБИЙЦА", "СНАЙПЕР"}, {"СЕКТОР", "КЕТО"}}
	local total = #stats

	for i, s in ipairs(stats) do
		local x = ScrW() * 0.5 + (i - (total + 1) * 0.5) * Sw(220)
		self:Lbl(canvas, "sub", 14, s[1], x, Sh(620), TEXT_ALIGN_CENTER)
		self:Lbl(canvas, "disp", 36, s[2], x, Sh(645), TEXT_ALIGN_CENTER)
	end

	self:Lbl(canvas, "sub", 16, "ВОЗРОЖДЕНИЕ ЧЕРЕЗ · RESPAWN IN", ScrW() * 0.5, Sh(820), TEXT_ALIGN_CENTER)
	local timerLbl = self:Lbl(canvas, "dispGlow", 80, "07", ScrW() * 0.5, Sh(848), TEXT_ALIGN_CENTER, GC.colors.redGlow)

	local meter = canvas:Add("ixGratuaMeter")
	meter:SetPos(ScrW() * 0.5 - Sw(380), Sh(960))
	meter:SetSize(Sw(760), Ss(12))
	meter:SetTotal(40)
	meter:SetFraction(1, true)

	timerLbl.count = 7
	timerLbl.nextTick = CurTime() + 1
	timerLbl.Think = function(s)
		if (CurTime() >= s.nextTick) then
			s.nextTick = CurTime() + 1
			s.count = (s.count > 0) and (s.count - 1) or 7
			s:SetText(string.format("%02d", s.count))
			s:SizeToContents()
			s:SetPos(ScrW() * 0.5 - s:GetWide() * 0.5, Sh(848))
			meter:SetFraction(s.count / 7)
		end
	end

	local respawn = canvas:Add("ixGratuaButton")
	respawn:SetActiveText("ВОЗРОДИТЬСЯ")
	respawn:SetButtonStyle("solid")
	respawn:SetTextSizeRef(24)
	respawn:SizeToContents()
	respawn:SetPos(ScrW() * 0.5 - respawn:GetWide() - Ss(10), Sh(1010))

	local medbay = canvas:Add("ixGratuaButton")
	medbay:SetActiveText("МЕД-БЕЙ")
	medbay:SetTextSizeRef(24)
	medbay:SizeToContents()
	medbay:SetPos(ScrW() * 0.5 + Ss(10), Sh(1010))

	canvas.PaintOver = function(self, w, h)
		local off, size, t = Ss(30), Ss(60), Ss(3)
		GC.DrawBracket(off, off, size, t, GC.colors.red, "tl")
		GC.DrawBracket(w - off, off, size, t, GC.colors.red, "tr")
		GC.DrawBracket(off, h - off, size, t, GC.colors.red, "bl")
		GC.DrawBracket(w - off, h - off, size, t, GC.colors.red, "br")
	end
end

function PANEL:ScreenGrand(canvas)
	local GC = ix.gratua

	self:Backdrop(canvas, "Drop gameplay screenshot")

	self:Lbl(canvas, "sub", 16, "ГРАНДИОЗНОЕ УВЕДОМЛЕНИЕ · GRAND NOTIFICATION", Sw(56), Sh(40))
	self:Lbl(canvas, "aur", 13, "CINEMATIC MID-TOP TAKEOVER", Sw(56), Sh(70))
	self:Lbl(canvas, "sub", 13, "КОНСОЛЬ · gratua_grandnotify [quest | level | codex | skill]",
		Sw(56), ScrH() - Ss(54), nil, nil, GC.WithAlpha(GC.colors.redMid, 210))

	local function Cycle()
		if (!IsValid(canvas) or !ix.gratua.GrandDemo) then return end

		for _, k in ipairs({"quest", "level", "codex", "skill"}) do
			ix.gratua.GrandNotify(ix.gratua.GrandDemo(k))
		end
	end

	Cycle()

	canvas.Think = function()
		local mgr = ix.gui.gratuaGrand
		if (IsValid(mgr) and !IsValid(mgr.current) and mgr.index >= #mgr.playlist) then
			Cycle()
		end
	end

	canvas.OnRemove = function()
		if (ix.gratua.GrandClear) then
			ix.gratua.GrandClear()
		end
	end
end

PANEL.curMul = 0
PANEL.wishMul = 3
PANEL.nextVarChange = 0

PANEL.vhsX = 0.001
PANEL.vhsY = 0.001
PANEL.videoGlitch = 0.001

function PANEL:PaintOver(w, h)
	local factor = (self:GetAlpha() / 255)

	render.DrawMercFisheye(-0.01 * factor)
	render.DrawMercChromaticAberration(0.04 * factor, true)
	render.DrawMercVHS1(self.vhsX * factor, self.vhsY * factor)
	render.DrawMercVideoGlitch(self.videoGlitch * factor)

	if (self:GetAlpha() != 255) then return end

	if (self.nextVarChange < CurTime()) then
		self.wishMul = math.random(1, 2)
		self.nextVarChange = CurTime() + 0.2
	end

	self.curMul = ix.gratua.Approach(self.curMul, self.wishMul, 3)

	DrawBloom(0.65, self.curMul, self.curMul, self.curMul, self.curMul, 1, 1, 1, 1)

	surface.SetDrawColor(0, 0, 0, 75 * factor)
	for y = 0, h, 6 do
		surface.DrawRect(0, y, w, 2)
	end

	render.DrawMercFilmGrain(3, 2, 0.09, 0, 0.7)
end

vgui.Register("ixGratuaShowcase", PANEL, "EditablePanel")

concommand.Add("gratua_uikit", function()
	vgui.Create("ixGratuaShowcase")
end)
