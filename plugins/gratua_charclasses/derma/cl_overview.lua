local GC = ix.gratua

local function Ss(px)
	return ix.gratua.Scale(px)
end

local function Sw(px)
	return ix.gratua.ScaleW(px)
end

local function Sh(px)
	return ix.gratua.ScaleH(px)
end

local PAD = 22
local ROW_TALL = 42
local CARD_GAP = 18
local HEAD_TALL = 40

local SOURCE_KEYS = {
	creation = "progSourceCreation",
	class = "progSourceClass",
	granted = "progSourceGranted",
	quest = "progSourceQuest",
	crew = "progSourceCrew",
	progression = "progSourceProgression"
}

local SOURCE_ACCENT = {
	creation = "cyan",
	class = "amber",
	quest = "green",
	crew = "green",
	progression = "green"
}

local STAT_KEYS = {
	maxHealth = "statMaxHealth",
	moveSpeed = "statMoveSpeed",
	staminaRegen = "statStaminaRegen",
	staminaMax = "statStaminaMax",
	meleeDamage = "statMeleeDamage",
	recoilScale = "statRecoilScale",
	swayScale = "statSwayScale",
	reloadSpeed = "statReloadSpeed",
	cooldownScale = "statCooldownScale",
	damageScale = "statDamageScale"
}

local SLOT_KEYS = {
	first = "progSlotFirst",
	second = "progSlotSecond",
	ultimate = "progSlotUltimate"
}

local INVERTED_STATS = {
	recoilScale = true,
	swayScale = true,
	cooldownScale = true
}

local function SourceBase(src)
	return tostring(src or ""):match("^[^:]+") or ""
end

local function ContentRect()
	local menu = ix.gui.menu

	if (IsValid(menu) and isfunction(menu.GetContentRect)) then
		return menu:GetContentRect()
	end

	local x, y = Sw(486), Sh(150)

	return x, y, ScrW() - Sw(54) - x, ScrH() - Sh(150) - y
end

local function EqualCols(row, gapRef)
	row.PerformLayout = function(self, w, h)
		local kids = self:GetChildren()
		local n = #kids
		if (n == 0) then return end

		local gap = Ss(gapRef or CARD_GAP)
		local cw = (w - gap * (n - 1)) / n

		for i = 1, n do
			kids[i]:SetPos((i - 1) * (cw + gap), 0)
			kids[i]:SetSize(cw, h)
		end
	end
end

local function Unhalo(card)
	card:SetGlow(false)
	card:SetShadow(false)

	return card
end

local function Card(parent, variant)
	local card = parent:Add("ixGratuaPanel")
	card:SetVariant(variant or "panel")
	card:SetNotchSize(22)
	card:SetNotchCorners("tr")
	card:Dock(TOP)
	card:DockMargin(0, 0, Ss(8), Ss(CARD_GAP))

	return Unhalo(card)
end

local function CardBody(card)
	local body = card:Add("EditablePanel")
	body:Dock(FILL)
	body:DockMargin(Ss(PAD), Ss(10), Ss(PAD), Ss(PAD))

	return body
end

local function CardTitle(card, text, aur)
	local title = card:Add("EditablePanel")
	title:Dock(TOP)
	title:SetTall(Ss(HEAD_TALL))
	title:DockMargin(Ss(PAD), Ss(PAD), Ss(PAD), 0)

	title.Paint = function(_, w, h)
		GC.DrawText(
			tostring(text):utf8upper(),
			GC.GetFont("label", 19),
			0,
			h * 0.5,
			GC.colors.red,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		if (aur) then
			GC.DrawAurText(
				aur,
				GC.GetFont("aur", 10),
				w,
				h * 0.5,
				GC.colors.redMid,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)
		end

		GC.DrawTickRail(0, h - Ss(6), w, Ss(6), GC.WithAlpha(GC.colors.redLine, 110))
	end

	return title
end

local function CardChrome()
	return Ss(HEAD_TALL + PAD + 10 + PAD)
end

local function Row(parent, label, value, valueColor, swatchColor)
	local row = parent:Add("EditablePanel")
	row:Dock(TOP)
	row:SetTall(Ss(ROW_TALL))

	row.Paint = function(_, w, h)
		local y = h * 0.5

		GC.DrawText(
			tostring(label):utf8upper(),
			GC.GetFont("cond", 16),
			0,
			y,
			GC.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		local right = w

		if (swatchColor) then
			local box = Ss(15)

			surface.SetDrawColor(swatchColor.r, swatchColor.g, swatchColor.b, 255)
			surface.DrawRect(w - box, y - box * 0.5, box, box)
			surface.SetDrawColor(GC.colors.tx.r, GC.colors.tx.g, GC.colors.tx.b, 90)
			surface.DrawOutlinedRect(w - box, y - box * 0.5, box, box, 1)

			right = w - box - Ss(10)
		end

		GC.DrawText(
			tostring(value),
			GC.GetFont("label", 17),
			right,
			y,
			valueColor or GC.colors.tx,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)

		surface.SetDrawColor(GC.colors.lineRest.r, GC.colors.lineRest.g, GC.colors.lineRest.b, 45)
		surface.DrawRect(0, h - 1, w, 1)
	end

	return row
end

local function Paragraph(parent, getText, minTall, color)
	local body = parent:Add("Panel")
	body:Dock(TOP)
	body:SetTall(Ss(minTall or 28))

	body.Paint = function(s, w, h)
		local font = GC.GetFont("cond", 17)
		local text = tostring(getText() or "")

		if (s.cacheW != w or s.cacheText != text) then
			s.cacheW, s.cacheText = w, text
			s.lines = GC.WrapText(text, font, w - Ss(6))

			local tall = math.max(Ss(minTall or 28), #s.lines * Ss(23) + Ss(4))

			if (s:GetTall() != tall) then
				s:SetTall(tall)
				s:GetParent():InvalidateLayout()
			end
		end

		for i, line in ipairs(s.lines or {}) do
			GC.DrawText(line, font, 0, (i - 1) * Ss(23), color or GC.WithAlpha(GC.colors.tx, 220))
		end
	end

	return body
end

local function BuildDossier(stage)
	local client = LocalPlayer()
	local character = client:GetCharacter()
	if (!character) then return end

	local GEN = Schema.genetics
	local faction = ix.faction.indices and ix.faction.indices[client:Team()]
	local class = ix.charclass.list[character:GetCharClass()]

	local portrait = stage:Add("ixGratuaPanel")
	portrait:SetVariant("clipBoth")
	portrait:Dock(LEFT)
	portrait:SetWide(Ss(330))
	portrait:DockMargin(0, 0, Ss(CARD_GAP), 0)
	portrait:SetBrackets("all")
	portrait:SetBracketColor(GC.colors.red)

	portrait.PaintOver = function(_, w, h)
		local alias = character:GetFakeName()

		GC.DrawText(
			tostring(character:GetName()):utf8upper(),
			GC.GetFont("disp", 25),
			w * 0.5,
			Ss(18),
			GC.colors.red,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_TOP
		)

		GC.DrawText(
			class and class:GetName():utf8upper() or "",
			GC.GetFont("sub", 12),
			w * 0.5,
			Ss(52),
			GC.colors.redDim,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_TOP
		)

		if (alias and alias != "") then
			GC.DrawText(
				L("progIntroducingAs", alias):utf8upper(),
				GC.GetFont("cond", 13),
				w * 0.5,
				Ss(70),
				GC.colors.amber,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_TOP
			)
		end

		GC.DrawTickRail(Ss(16), h - Ss(22), w - Ss(32), Ss(14), GC.WithAlpha(GC.colors.redLine, 120))
	end

	local charFrame = portrait:Add("CharFrame")
	charFrame:Dock(FILL)
	charFrame:DockMargin(0, Ss(92), 0, Ss(30))

	local right = stage:Add("EditablePanel")
	right:Dock(FILL)

	local summary = right:Add("EditablePanel")
	summary:Dock(TOP)
	summary:SetTall(Ss(84))
	summary:DockMargin(0, 0, 0, Ss(CARD_GAP))
	EqualCols(summary, 14)

	local crew = character.GetCrew and character:GetCrew()
	local crewTable = crew and ix.crew and ix.crew.Get and ix.crew.Get(crew)

	local summaryCards = {
		{L("progClass"), class and class:GetName() or "—", "red"},
		{L("progFaction"), faction and L(faction.name) or "—", "cyan"},
		{L("progCrew"), (crewTable and crewTable:GetName()) or (crew != "" and crew) or "—", "amber"}
	}

	for _, entry in ipairs(summaryCards) do
		local card = summary:Add("ixGratuaStatCard")
		card:SetData(entry[1], tostring(entry[2]), entry[3])
	end

	local scroll = right:Add("ixGratuaScroll")
	scroll:Dock(FILL)

	local identity = Card(scroll, "panel")
	CardTitle(identity, L("progIdentity"), "DOSSIER")

	local identityBody = CardBody(identity)

	local alias = identityBody:Add("ixGratuaField")
	alias:Dock(TOP)
	alias:SetLabel(L("progAlias"))
	alias:SetPlaceholder(character:GetName() or "")
	alias:SizeToContents()
	alias:GetEntry():SetText(character:GetFakeName() or "")

	local aliasNote = identityBody:Add("ixGratuaLabel")
	aliasNote:SetPreset("cond")
	aliasNote:SetTextSize(14)
	aliasNote:SetTextColor(GC.colors.txFaint)
	aliasNote:SetText(L("progAliasHint"))
	aliasNote:Dock(TOP)
	aliasNote:SetTall(Ss(24))
	aliasNote:DockMargin(0, Ss(4), 0, Ss(10))

	local field = identityBody:Add("ixGratuaField")
	field:Dock(TOP)
	field:SetLabel(L("progDescription"))
	field:SetMultiline(true, 132)
	field:SizeToContents()
	field:GetEntry():SetText(character:GetDescription() or "")

	local save = identityBody:Add("ixGratuaButton")
	save:Dock(TOP)
	save:SetTall(Ss(42))
	save:DockMargin(0, Ss(12), 0, 0)
	save:SetActiveText(L("progSaveIdentity"))
	save:SetAccent(GC.colors.amber)

	save.DoClick = function()
		local text = field:GetValue() or ""
		local name = alias:GetValue() or ""

		if (text == (character:GetDescription() or "") and name == (character:GetFakeName() or "")) then
			return
		end

		netstream.Start("ixProgIdentity", name, text)
	end

	identity.PerformLayout = function(s)
		s:SetTall(
			CardChrome() + alias:GetTall() + Ss(4) + Ss(24) + Ss(10)
				+ field:GetTall() + Ss(12) + Ss(42)
		)
	end

	if (character:GetBackground() and character:GetBackground() != "") then
		local back = Card(scroll, "panel")
		CardTitle(back, L("progBackground"), "HISTORY")

		local para = Paragraph(CardBody(back), function() return character:GetBackground() end, 40)

		back.PerformLayout = function(s)
			s:SetTall(CardChrome() + para:GetTall())
		end
	end

	local bio = Card(scroll, "panel")
	CardTitle(bio, L("progBiometry"), "GENETICS")
	bio:SetTall(CardChrome() + Ss(ROW_TALL) * 4)

	local bioBody = CardBody(bio)
	Row(bioBody, L("progAge"), character:GetAge())
	Row(bioBody, L("progHeight"), character:GetHeight())
	Row(
		bioBody,
		L("progEyeColor"),
		GEN.Name(GEN.eyeColors, character:GetEyeColor()) or "—",
		nil,
		GEN.Color(GEN.eyeColors, character:GetEyeColor())
	)
	Row(
		bioBody,
		L("progHairColor"),
		GEN.Name(GEN.hairColors, character:GetHairColor()) or "—",
		nil,
		GEN.Color(GEN.hairColors, character:GetHairColor())
	)
end

local function AbilityIcon(x, y, size, icon, alpha)
	if (!icon or icon == "" or !ix.util.GetMaterial) then return end

	local mat = ix.util.GetMaterial(icon)
	if (!mat) then return end

	surface.SetDrawColor(255, 255, 255, alpha or 255)
	surface.SetMaterial(mat)
	surface.DrawTexturedRect(x, y, size, size)
end

local function BuildAbilities(stage)
	local character = LocalPlayer():GetCharacter()
	if (!character) then return end

	local classID = character:GetCharClass()
	local roster = ix.charclass.GetAbilityTable(classID) or {}
	local selected = "first"
	local slotCards, rosterCards = {}, {}

	local slotRow = stage:Add("EditablePanel")
	slotRow:Dock(TOP)
	slotRow:SetTall(Ss(140))
	slotRow:DockMargin(0, 0, 0, Ss(CARD_GAP))
	EqualCols(slotRow, CARD_GAP)

	local hint = stage:Add("ixGratuaLabel")
	hint:SetPreset("cond")
	hint:SetTextSize(16)
	hint:SetWrap(true)
	hint:SetContentAlignment(7)
	hint:Dock(TOP)
	hint:SetTall(Ss(28))
	hint:DockMargin(0, 0, 0, Ss(CARD_GAP))
	hint:SetTextColor(GC.colors.txDim)

	local function Refresh()
		local slots = character:GetAbilitySlots() or {}

		hint:SetText(L("progSelectSlot", L(SLOT_KEYS[selected])))

		for slot, card in pairs(slotCards) do
			local abilityID = slots[slot]

			card.ability = abilityID and ix.charclass.GetAbility(classID, abilityID) or nil
			card.bSelected = (slot == selected)
		end

		for _, card in ipairs(rosterCards) do
			local bEquipped = false

			for _, abilityID in pairs(slots) do
				if (abilityID == card.abilityID) then
					bEquipped = true
				end
			end

			card.bEquipped = bEquipped
			card.bAllowed = (selected == "ultimate") == (card.ability.bUltimate == true)
		end
	end

	for _, slot in ipairs(ix.charclass.slots) do
		local card = slotRow:Add("ixGratuaPanel")
		card:SetVariant("panel")
		card:SetNotchSize(22)
		card:SetNotchCorners("tr")
		card:SetCursor("hand")
		card:SetMouseInputEnabled(true)

		card.PaintOver = function(s, w, h)
			local accent = s.bSelected and GC.colors.amber or GC.colors.redDim

			if (s.bSelected) then
				GC.DrawNotchedBorder(0, 0, w, h, GC.colors.amber, Ss(2), GC.Notch(Ss(22), "tr"))
			end

			GC.DrawText(
				L(SLOT_KEYS[slot]):utf8upper(),
				GC.GetFont("cond", 14),
				Ss(16),
				Ss(14),
				accent,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)

			local ability = s.ability
			if (!ability) then
				GC.DrawText(
					L("progSlotEmpty"),
					GC.GetFont("disp", 19),
					w * 0.5,
					h * 0.58,
					GC.colors.txFaint,
					TEXT_ALIGN_CENTER,
					TEXT_ALIGN_CENTER
				)

				return
			end

			local size = Ss(50)
			local textX = Ss(16) + size + Ss(12)

			AbilityIcon(Ss(16), Ss(42), size, ability.icon, 235)

			GC.DrawText(
				GC.editor.Ellipsize(ability:GetName():utf8upper(), GC.GetFont("disp", 18), w - textX - Ss(14)),
				GC.GetFont("disp", 18),
				textX,
				Ss(46),
				GC.colors.tx,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)

			GC.DrawText(
				L("gcAbilCooldown", ability.cooldown or 0),
				GC.GetFont("cond", 14),
				textX,
				Ss(74),
				GC.colors.txFaint,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)
		end

		card.OnMousePressed = function(s, code)
			if (code == MOUSE_RIGHT) then
				if (!s.ability) then return end

				netstream.Start("ixProgSlot", slot, "")

				return
			end

			selected = slot

			Refresh()
		end

		slotCards[slot] = card
	end

	local scroll = stage:Add("ixGratuaScroll")
	scroll:Dock(FILL)

	local ids = {}

	for abilityID in pairs(roster) do
		ids[#ids + 1] = abilityID
	end

	table.sort(ids)

	if (#ids == 0) then
		Paragraph(scroll, function() return L("progNoAbilities") end, 30, GC.colors.txDim)
	end

	local grid = scroll:Add("EditablePanel")
	grid:Dock(TOP)

	local CARD_TALL = 128

	grid.PerformLayout = function(s, w)
		local cols = 2
		local gap = Ss(CARD_GAP)
		local cw = (w - gap * (cols - 1) - Ss(8)) / cols
		local ch = Ss(CARD_TALL)
		local kids = s:GetChildren()

		for i, kid in ipairs(kids) do
			kid:SetPos(((i - 1) % cols) * (cw + gap), math.floor((i - 1) / cols) * (ch + gap))
			kid:SetSize(cw, ch)
		end

		s:SetTall(math.max(1, math.ceil(#kids / cols)) * (ch + gap))
	end

	for _, abilityID in ipairs(ids) do
		local ability = roster[abilityID]
		local card = grid:Add("ixGratuaPanel")
		card:SetVariant("panel")
		card:SetNotchSize(20)
		card:SetNotchCorners("tr")
		card:SetCursor("hand")
		card:SetMouseInputEnabled(true)
		card.abilityID = abilityID
		card.ability = ability

		Unhalo(card)

		card.PaintOver = function(s, w, h)
			local alpha = s.bAllowed and 255 or 110
			local size = Ss(44)
			local textX = Ss(16) + size + Ss(12)

			AbilityIcon(Ss(16), Ss(16), size, ability.icon, alpha)

			GC.DrawText(
				GC.editor.Ellipsize(ability:GetName():utf8upper(), GC.GetFont("disp", 18), w - textX - Ss(80)),
				GC.GetFont("disp", 18),
				textX,
				Ss(18),
				GC.WithAlpha(GC.colors.tx, alpha),
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)

			local badge = (s.bEquipped and L("progEquipped"))
				or (!s.bAllowed and L("progUltimateOnly"))
				or L("progAssign")
			local badgeColor = (s.bEquipped and GC.colors.green)
				or (!s.bAllowed and GC.colors.txFaint)
				or GC.colors.amber

			GC.DrawText(
				tostring(badge):utf8upper(),
				GC.GetFont("cond", 13),
				w - Ss(16),
				Ss(20),
				badgeColor,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_TOP
			)

			local descY = Ss(16) + size + Ss(10)
			local font = GC.GetFont("cond", 15)

			for _, line in ipairs(GC.WrapText(ability:GetDescription(), font, w - Ss(32))) do
				if (descY + Ss(19) > h - Ss(10)) then break end

				GC.DrawText(line, font, Ss(16), descY, GC.WithAlpha(GC.colors.txDim, alpha))
				descY = descY + Ss(19)
			end

			if (ability.bUltimate) then
				GC.DrawText(
					"ULT",
					GC.GetFont("cond", 12),
					w - Ss(16),
					h - Ss(26),
					GC.colors.redDim,
					TEXT_ALIGN_RIGHT,
					TEXT_ALIGN_TOP
				)
			end
		end

		card.OnMousePressed = function(s, code)
			if (code != MOUSE_LEFT) then return end

			if (!s.bAllowed) then
				hint:SetText(L("progUltimateMismatch"))

				return
			end

			netstream.Start("ixProgSlot", selected, abilityID)
		end

		rosterCards[#rosterCards + 1] = card
	end

	stage.RefreshAbilities = Refresh

	Refresh()
end

local function BuildTraits(stage)
	local character = LocalPlayer():GetCharacter()
	if (!character) then return end

	local scroll = stage:Add("ixGratuaScroll")
	scroll:Dock(FILL)

	local byCategory, categories = {}, {}

	for traitID, info in pairs(character:GetTraits()) do
		local trait = ix.trait.Get(traitID)

		if (trait) then
			if (!byCategory[trait.category]) then
				byCategory[trait.category] = {}
				categories[#categories + 1] = trait.category
			end

			table.insert(byCategory[trait.category], {trait = trait, src = info.src})
		end
	end

	table.sort(categories)

	if (#categories == 0) then
		local empty = Card(scroll, "dashed")
		empty:SetTall(Ss(70))
		empty.PaintOver = function(_, w, h)
			GC.DrawText(
				L("progNoTraits"),
				GC.GetFont("cond", 18),
				w * 0.5,
				h * 0.5,
				GC.colors.txFaint,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)
		end
	end

	for _, category in ipairs(categories) do
		local entries = byCategory[category]

		table.sort(entries, function(a, b) return a.trait.uniqueID < b.trait.uniqueID end)

		local card = Card(scroll, "panel")
		CardTitle(card, category, "PASSIVE")

		local body = CardBody(card)
		local paragraphs = {}

		for _, entry in ipairs(entries) do
			local base = SourceBase(entry.src)

			Row(
				body,
				entry.trait:GetName(),
				L(SOURCE_KEYS[base] or "progSourceGranted"),
				GC.colors[ SOURCE_ACCENT[base] or "txDim" ]
			)

			paragraphs[#paragraphs + 1] = Paragraph(
				body,
				function() return entry.trait:GetDescription() end,
				22,
				GC.WithAlpha(GC.colors.txDim, 215)
			)
		end

		card.PerformLayout = function(s)
			local tall = CardChrome() + #entries * Ss(ROW_TALL)

			for _, para in ipairs(paragraphs) do
				tall = tall + para:GetTall()
			end

			s:SetTall(tall)
		end
	end

	local stats = {}

	for key in pairs(ix.charstat.registry) do
		stats[#stats + 1] = key
	end

	table.sort(stats)

	local shown = {}

	for _, key in ipairs(stats) do
		local def = ix.charstat.registry[key]
		local value = character:GetStat(key)

		if (math.abs(value - def.base) > 0.001) then
			shown[#shown + 1] = {key = key, value = value, base = def.base}
		end
	end

	local statCard = Card(scroll, "panel")
	CardTitle(statCard, L("progStats"), "MODIFIERS")
	statCard:SetTall(CardChrome() + math.max(1, #shown) * Ss(ROW_TALL))

	local statBody = CardBody(statCard)
	if (#shown == 0) then
		Paragraph(statBody, function() return L("progNoStats") end, 26, GC.colors.txFaint)
	end

	for _, entry in ipairs(shown) do
		local delta = entry.value - entry.base
		local bGood = INVERTED_STATS[entry.key] and delta < 0 or (!INVERTED_STATS[entry.key] and delta > 0)

		Row(
			statBody,
			L(STAT_KEYS[entry.key] or entry.key),
			string.format(
				"%s   %s%s",
				tostring(math.Round(entry.value, 2)),
				delta > 0 and "+" or "",
				tostring(math.Round(delta, 2))
			),
			bGood and GC.colors.green or GC.colors.redDim
		)
	end
end

local function BuildProgression(stage)
	local character = LocalPlayer():GetCharacter()
	if (!character) then return end

	local summary = stage:Add("EditablePanel")
	summary:Dock(TOP)
	summary:SetTall(Ss(84))
	summary:DockMargin(0, 0, 0, Ss(CARD_GAP))

	local pointCard = summary:Add("ixGratuaStatCard")
	pointCard:Dock(LEFT)
	pointCard:SetWide(Ss(280))
	pointCard.Think = function(s)
		local char = LocalPlayer():GetCharacter()

		s:SetData(L("progPoints"), tostring((char and char:GetTraitPoints()) or 0), "amber")
	end
	pointCard:Think()

	local class = ix.charclass.list[character:GetCharClass()]
	local classCard = summary:Add("ixGratuaStatCard")
	classCard:Dock(LEFT)
	classCard:SetWide(Ss(280))
	classCard:DockMargin(Ss(14), 0, 0, 0)
	classCard:SetData(L("progClass"), class and class:GetName() or "—", "red")

	local frame = stage:Add("ixGratuaPanel")
	frame:SetVariant("panel")
	frame:SetNotchSize(22)
	frame:SetNotchCorners("tr")
	frame:Dock(FILL)
	frame:SetBrackets("tl br")

	CardTitle(frame, L("progTabProgression"), "SKILL TREE")

	local tree = CardBody(frame):Add("ixGratuaTraitTree")
	tree:Dock(FILL)
end

local TABS = {
	{"progTabDossier", BuildDossier},
	{"progTabAbilities", BuildAbilities},
	{"progTabTraits", BuildTraits},
	{"progTabProgression", BuildProgression}
}

local function BuildOverview(container)
	local x, y, w, h = ContentRect()

	local box = container:Add("EditablePanel")
	box:SetPos(x, y)
	box:SetSize(w, h)

	local client = LocalPlayer()
	local character = client:GetCharacter()
	local faction = ix.faction.indices and ix.faction.indices[client:Team()]

	local head = box:Add("ixGratuaSectionHead")
	head:Dock(TOP)
	head:SetTall(Ss(58))
	head:DockMargin(0, 0, 0, Ss(20))
	head:SetData(
		L("gcTabOverview"),
		"DOSSIER · PROGRESSION",
		faction and L(faction.name):utf8upper() or ""
	)

	if (!character) then
		local warn = box:Add("ixGratuaLabel")
		warn:SetPreset("body")
		warn:SetTextSize(22)
		warn:SetTextColor(GC.colors.txDim)
		warn:SetText(L("progNoCharacter"))
		warn:Dock(TOP)

		return
	end

	local subtabs = box:Add("ixGratuaSubTabs")
	subtabs:Dock(TOP)
	subtabs:SetTall(Ss(48))
	subtabs:DockMargin(0, 0, 0, Ss(24))

	local stage = box:Add("EditablePanel")
	stage:Dock(FILL)

	local bodies = {}

	local function Reveal(index)
		for i, body in ipairs(bodies) do
			body:SetVisible(i == index)
		end

		local body = bodies[index]
		if (body and !body.bBuilt) then
			body.bBuilt = true
			TABS[index][2](body)
		end
	end

	for i = 1, #TABS do
		subtabs:AddTab(L(TABS[i][1]))

		local body = stage:Add("EditablePanel")
		body:Dock(FILL)
		body:SetVisible(false)

		bodies[i] = body
	end

	subtabs.OnChanged = function(_, index)
		Reveal(index)
	end

	box.bodies = bodies
	ix.gui.overview = box

	Reveal(1)
end

hook.Add("CreateMenuButtons", "ixProgressionOverview", function(tabs)
	tabs["gcTabOverview"] = {
		gratuaCuun = true,
		code = "OVRV",
		RowNumber = 2,
		Create = function(_, container)
			BuildOverview(container)
		end
	}
end)

netstream.Hook("ixProgSync", function()
	local box = ix.gui.overview
	if (!IsValid(box)) then return end

	for _, body in ipairs(box.bodies or {}) do
		if (IsValid(body) and body.RefreshAbilities) then
			body.RefreshAbilities()
		end
	end
end)
