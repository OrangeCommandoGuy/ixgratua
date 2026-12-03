local function Sw(px) return ix.gratua.ScaleW(px) end
local function Sh(px) return ix.gratua.ScaleH(px) end
local function Ss(px) return ix.gratua.Scale(px) end

local function ContentRect()
	local menu = ix.gui.menu
	if (IsValid(menu) and isfunction(menu.GetContentRect)) then
		return menu:GetContentRect()
	end

	local x, y = Sw(486), Sh(150)

	return x, y, ScrW() - Sw(54) - x, ScrH() - Sh(150) - y
end

local function MakeBox(container)
	local x, y, w, h = ContentRect()
	local box = container:Add("EditablePanel")
	box:SetPos(x, y)
	box:SetSize(w, h)

	return box
end

local function MakeHead(box, heading, aur, right)
	local head = box:Add("ixGratuaSectionHead")
	head:Dock(TOP)
	head:SetTall(Ss(58))
	head:DockMargin(0, 0, 0, Ss(24))
	head:SetData(heading, aur, right)

	return head
end

local function Label(parent, preset, size, text, dock, color)
	local l = parent:Add("ixGratuaLabel")
	l:SetPreset(preset)
	l:SetTextSize(size)
	l:SetText(text)

	if (color) then
		l:SetTextColor(color)
	end

	l:SizeToContents()

	if (dock) then
		l:Dock(dock)
	end

	return l
end

local function EqualCols(row, gapRef)
	row.PerformLayout = function(self, w, h)
		local kids = self:GetChildren()
		local n = #kids
		if (n == 0) then return end

		local gap = Ss(gapRef or 16)
		local cw = (w - gap * (n - 1)) / n

		for i = 1, n do
			kids[i]:SetPos((i - 1) * (cw + gap), 0)
			kids[i]:SetSize(cw, h)
		end
	end
end

local function BuildCharacter(info, container)
	local GC = ix.gratua
	local box = MakeBox(container)

	local client = LocalPlayer()
	local char = client and client.GetCharacter and client:GetCharacter()
	local inventory = char and char.GetInventory and char:GetInventory()
	local faction = client and ix.faction and ix.faction.indices and ix.faction.indices[client:Team()]
	local classData = char and char.GetClass and ix.class and ix.class.list and ix.class.list[char:GetClass()]
	local headRight = (classData and L("gcClassOf", tostring(classData.name):utf8upper()))
		or (faction and L(faction.name):utf8upper()) or ""

	MakeHead(box, L("ПЕРСОНАЖ"), "LOADOUT · BIOMETRICS", headRight)

	if (!inventory) then
		Label(box, "body", 22, L("gcInvUnavailable"), TOP, GC.colors.txDim)
		return
	end

	local body = box:Add("EditablePanel")
	body:Dock(FILL)

	local equipInvID = char.GetEquipInventory and char:GetEquipInventory()
	local equipInv = equipInvID and ix.item.inventories[equipInvID]
	if (equipInv) then
		local doll = body:Add("EditablePanel")
		doll:Dock(LEFT)
		doll:SetWide(Ss(700))

		if (ix.gratua.EnsureEquipSlots and !(vgui.GetControlTable and vgui.GetControlTable("ixGratuaEquipSlots"))) then
			ix.gratua.EnsureEquipSlots()
		end

		local equipClass = (vgui.GetControlTable and vgui.GetControlTable("ixGratuaEquipSlots"))
			and "ixGratuaEquipSlots" or "ixEquipSlots"

		local equipSlots = doll:Add(equipClass)
		equipSlots:SetInventory(equipInv)
		equipSlots:Dock(FILL)
		equipSlots:DockMargin(0, Ss(10), 0, Ss(10))
		equipSlots:PaintParts()
		equipSlots.Paint = function() end

		if (equipSlots.ReceiveDrop and equipSlots.Receiver) then
			equipSlots:Receiver("ixInventoryItem", equipSlots.ReceiveDrop)
		end

		ix.gui.equipSlots = equipSlots
		ix.gui["inv"..equipInvID] = equipSlots

		local modelW = Ss(290)
		local modelFrame = doll:Add("EditablePanel")
		modelFrame:SetSize(modelW, Ss(660))
		doll.PerformLayout = function(_, w, h)
			modelFrame:SetPos((w - modelW) * 0.5, 0)
		end

		modelFrame.charName = (char and char.GetName and tostring(char:GetName()):utf8upper()) or ""
		modelFrame.charSub = (classData and tostring(classData.name):utf8upper() or "")
			..(faction and (" · "..L(faction.name):utf8upper()) or "")

		modelFrame.Paint = function(_, w, h)
			GC.DrawSurfacePanel(0, 0, w, h, {notch = GC.Notch(GC.Scale(26), "tr bl"), alpha = 230, border = false})
		end

		modelFrame.PaintOver = function(s, w, h)
			local n = GC.Notch(GC.Scale(26), "tr bl")
			GC.DrawNotchedBorder(0, 0, w, h, GC.colors.lineRest, GC.Scale(2), n)
			GC.DrawBrackets(0, 0, w, h, GC.Scale(30), GC.Scale(3), GC.colors.red, "all", GC.Scale(-2))

			GC.DrawTickRail(0, h - GC.Scale(16), w, GC.Scale(16), GC.WithAlpha(GC.colors.redLine, 120))

			GC.DrawText(
				s.charName,
				GC.GetFont("disp", 26),
				w * 0.5,
				GC.Scale(14),
				GC.colors.red,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_TOP
			)

			GC.DrawText(
				s.charSub,
				GC.GetFont("sub", 12),
				w * 0.5,
				GC.Scale(48),
				GC.colors.redDim,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_TOP
			)
		end

		local charFrame = modelFrame:Add("CharFrame")
		charFrame:Dock(FILL)
	end

	local invFrame = body:Add("EditablePanel")
	invFrame:Dock(FILL)
	invFrame:DockMargin(Ss(34), 0, 0, 0)

	local function InvUsage()
		local iw, ih = inventory:GetSize()
		local total = math.max(1, (iw or 0) * (ih or 0))
		local used = 0
		for _, it in pairs(inventory:GetItems() or {}) do
			used = used + (it.width or 1) * (it.height or 1)
		end

		return math.min(used, total), total
	end

	local invHead = invFrame:Add("EditablePanel")
	invHead:Dock(TOP)
	invHead:SetTall(Ss(40))
	invHead:DockMargin(0, 0, 0, Ss(14))
	invHead.Paint = function(_, w, h)
		GC.DrawText(L("gcBackpack"), GC.GetFont("label", 22), 0, h * 0.5, GC.colors.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		local used, total = InvUsage()
		GC.DrawText(L("gcCapacity", used, total), GC.GetFont("cond", 15), w, h * 0.5,
			GC.colors.txDim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end

	local backpacks = invFrame:Add("Panel")
	backpacks:Dock(BOTTOM)
	backpacks:SetTall(Ss(140))
	ix.gui.menuInventoryParent = body

	local meter = invFrame:Add("ixGratuaMeter")
	meter:Dock(BOTTOM)
	meter:SetTall(Ss(14))
	meter:DockMargin(0, Ss(14), 0, Ss(4))
	meter.Think = function(s)
		local used, total = InvUsage()
		s:SetTotal(total)
		s:SetFraction(used / total)
	end

	local canvas = invFrame:Add("DTileLayout")
	canvas:SetBorder(0)
	canvas:SetSpaceX(2)
	canvas:SetSpaceY(2)
	canvas:Dock(FILL)
	ix.gui.menuInventorynewCont = canvas

	if (IsValid(ix.gui.inv1)) then
		ix.gui.inv1:Remove()
	end

	local panel = canvas:Add("ixGratuaInventory")
	panel.bNoBackgroundBlur = true
	panel.childPanels = {}
	panel:SetInventory(inventory)
	ix.gui.inv1 = panel
	ix.gui["inv"..inventory:GetID()] = panel

	ix.gui.inv1:UpdateNoSlots()

	for _, item in SortedPairsByMemberValue(inventory:GetItemsByBase("base_containerbags", true), "id") do
		local skip = (item.invID and char.GetEquipInventory and item.invID != char:GetEquipInventory())
		if (!skip and item.isBag and item.functions and item.functions.View) then
			item.functions.View.OnClick(item)
		end
	end

	canvas:Layout()
end

local function BuildPlayers(info, container)
	local box = MakeBox(container)
	local head = MakeHead(box, L("ИГРОКИ"), "ACTIVE ROSTER", "")

	local list = box:Add("ixGratuaScroll")
	list:Dock(FILL)

	local rows = {}

	local function Refresh()
		local players = player.GetAll()
		head:SetData(L("ИГРОКИ"), "ACTIVE ROSTER", L("gcOnlineCount", #players, game.MaxPlayers()))

		local seen = {}

		for i = 1, #players do
			local ply = players[i]
			if (IsValid(ply)) then
				seen[ply] = true
				local row = rows[ply]

				if (!IsValid(row)) then
					row = list:Add("ixGratuaPlayerRow")
					row:Dock(TOP)
					row:SetTall(Ss(86))
					row:DockMargin(0, 0, Ss(6), Ss(13))
					rows[ply] = row
				end

				row:SetPlayer(ply)
			end
		end

		for ply, row in pairs(rows) do
			if (!seen[ply]) then
				if (IsValid(row)) then
					row:Remove()
				end

				rows[ply] = nil
			end
		end
	end

	Refresh()

	box.nextRefresh = CurTime() + 2
	box.Think = function(self)
		if (CurTime() >= self.nextRefresh) then
			self.nextRefresh = CurTime() + 2
			Refresh()
		end
	end
end

local HELP_KEYS = {
	{"F1", "gcHelpHandWheel"},
	{"F2", "gcHelpWeaponMods"},
	{"X", "gcHelpMelee"},
	{"G", "gcHelpAbilityFirst"},
	{"H", "gcHelpAbilitySecond"},
	{"N", "gcHelpAbilityUltimate"},
	{"T", "gcHelpShoulder"},
	{"R", "gcHelpSelfRevive"},
	{"SHIFT", "gcHelpLeaveMinigame"}
}

local function BuildHelp(info, container)
	local GC = ix.gratua
	local box = MakeBox(container)
	MakeHead(box, L("ПОМОЩЬ"), "CONTROLS · COMMANDS", L("gcHelpRight"))

	local cols = box:Add("EditablePanel")
	cols:Dock(FILL)
	EqualCols(cols, 48)

	local lcol = cols:Add("EditablePanel")
	Label(lcol, "label", 24, L("gcControls"), TOP, GC.colors.red):DockMargin(0, 0, 0, Ss(14))

	for i = 1, #HELP_KEYS do
		local r = lcol:Add("ixGratuaHelpRow")
		r:Dock(TOP)
		r:SetData(HELP_KEYS[i][1], L(HELP_KEYS[i][2]), GC.colors.red)
	end

	local rcol = cols:Add("EditablePanel")
	Label(rcol, "label", 24, L("gcChatCommands"), TOP, GC.colors.cyan):DockMargin(0, 0, 0, Ss(14))

	local support = rcol:Add("ixGratuaPanel")
	support:SetVariant("cyan")
	support:SetBrackets("tlbr")
	support:Dock(BOTTOM)
	support:SetTall(Ss(118))
	support:DockMargin(0, Ss(18), 0, 0)
	support:DockPadding(Ss(24), Ss(18), Ss(24), Ss(18))
	Label(support, "sub", 13, L("gcSupport"), TOP, GC.colors.cyan)

	local txt = support:Add("DLabel")
	txt:SetFont(GC.GetFont("val", 19))
	txt:SetTextColor(GC.colors.tx)
	txt:SetWrap(true)
	txt:SetAutoStretchVertical(true)
	txt:SetContentAlignment(7)
	txt:Dock(TOP)
	txt:DockMargin(0, Ss(8), 0, 0)
	txt:SetText(L("gcReportHint"))

	local scroll = rcol:Add("ixGratuaScroll")
	scroll:Dock(FILL)

	local seen, cmds = {}, {}
	for name, cmd in pairs((ix.command and ix.command.list) or {}) do
		if (istable(cmd) and !seen[cmd]) then
			seen[cmd] = true
			local desc = cmd.description or ""
			if (desc:sub(1, 1) == "@") then
				desc = L(desc:sub(2))
			end

			cmds[#cmds + 1] = {name = cmd.name or name, desc = desc}
		end
	end

	table.sort(cmds, function(a, b) return tostring(a.name):lower() < tostring(b.name):lower() end)

	for i = 1, #cmds do
		local r = scroll:Add("ixGratuaHelpRow")
		r:Dock(TOP)
		r:SetData("/"..cmds[i].name, cmds[i].desc, GC.colors.cyan)
	end
end

local MAT_TIERS = {
	{
		key = "rawMaterials",
		num = "I",
		title = "gcTierRaw",
		aur = "RAW MATERIALS",
		accent = "red"
	},
	{
		key = "materials",
		num = "II",
		title = "gcTierRefined",
		aur = "REFINED",
		accent = "cyan"
	},
	{
		key = "hqMaterials",
		num = "III",
		title = "gcTierHQ",
		aur = "HIGH-GRADE",
		accent = "amber"
	}
}

local function CrewMemberCount(crew)
	local n = 0

	if (istable(crew.members)) then
		for _ in pairs(crew.members) do
			n = n + 1
		end
	end

	return n
end

local function CrewItemCount(depot)
	return (ix.crew and ix.crew.GetDepotItemCount and ix.crew:GetDepotItemCount(depot)) or 0
end

local function CrewOverview(parent, crew, depot)
	local GC = ix.gratua
	local c = GC.colors
	local maxLevel = MAX_CREW_LEVEL or 50

	local ident = parent:Add("EditablePanel")
	ident:Dock(TOP)
	ident:SetTall(Ss(78))
	ident:DockMargin(0, 0, 0, Ss(20))
	ident.Paint = function(_, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {alpha = 230, border = GC.WithAlpha(c.red, 150)})

		surface.SetDrawColor(c.red)
		surface.DrawRect(0, 0, GC.Scale(5), h)

		GC.DrawText(tostring(crew.name or crew.id):utf8upper(), GC.GetFont("disp", 32),
			GC.Scale(20), GC.Scale(16), c.red, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		GC.DrawAurText("CREW REGISTRY", GC.GetFont("aur", 12), GC.Scale(22), GC.Scale(52),
			c.redDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

		GC.DrawText(L("gcLevelOf", crew.level or 1, maxLevel), GC.GetFont("disp", 26),
			w - GC.Scale(20), h * 0.5, c.amber, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end

	Label(parent, "label", 16, L("gcCrewXPBar"), TOP, c.red):DockMargin(0, 0, 0, Ss(10))

	local xpBar = parent:Add("ixGratuaBigBar")
	xpBar:Dock(TOP)
	xpBar:SetTall(Ss(34))
	xpBar:DockMargin(0, 0, 0, Ss(26))

	local cards = parent:Add("EditablePanel")
	cards:Dock(TOP)
	cards:SetTall(Ss(86))
	EqualCols(cards, 16)

	local memberCard = cards:Add("ixGratuaStatCard")
	local structureCard = cards:Add("ixGratuaStatCard")
	local supportCard = cards:Add("ixGratuaStatCard")

	local function Refresh()
		local progress = (ix.crew.GetLevelProgress and ix.crew:GetLevelProgress(crew.level, crew.xp))
			or {progress = 0, xp = crew.xp or 0, required = 0}

		xpBar:SetFraction(math.Clamp(progress.progress or 0, 0, 1))
		xpBar:SetText(L("gcXPOf", progress.xp or crew.xp or 0, progress.required or 0))

		local online = 0

		for _, member in pairs(crew.members or {}) do
			if (member.steamID and IsValid(player.GetBySteamID64(member.steamID))) then
				online = online + 1
			end
		end

		memberCard:SetData(L("gcFighters"), online.." / "..CrewMemberCount(crew), "green")

		local placed = 0

		for _ in pairs(ix.crew:GetPlacedStructures(crew)) do
			placed = placed + 1
		end

		structureCard:SetData(L("gcCrewTabStructures"), tostring(placed), "cyan")

		local bSupport = ix.crew:IsSupportAvailable()
		supportCard:SetData(L("gcSupportPoints"),
			bSupport and tostring(ix.crew:GetSupportPoints(crew)) or L("placeOff"),
			bSupport and "amber" or "red")
	end

	Refresh()

	parent.nextRefresh = RealTime() + 0.5
	parent.Think = function(s)
		if (RealTime() < s.nextRefresh) then return end

		s.nextRefresh = RealTime() + 0.5
		Refresh()
	end
end

local function CrewResources(parent, crew, depot)
	local GC = ix.gratua
	local cap = (ix.config and ix.config.Get and ix.config.Get("crewItemCapacity", 100)) or 100

	Label(parent, "label", 22, L("gcCrewDepot"), TOP):DockMargin(0, 0, 0, Ss(16))

	local summary = parent:Add("EditablePanel")
	summary:Dock(TOP)
	summary:SetTall(Ss(86))
	summary:DockMargin(0, 0, 0, Ss(18))
	EqualCols(summary, 16)

	local creditCard = summary:Add("ixGratuaStatCard")
	local itemCard = summary:Add("ixGratuaStatCard")

	Label(parent, "label", 16, L("gcCrewDepotBar"), TOP, GC.colors.red):DockMargin(0, 0, 0, Ss(10))

	local fillBar = parent:Add("ixGratuaBigBar")
	fillBar:Dock(TOP)
	fillBar:SetTall(Ss(34))
	fillBar:DockMargin(0, 0, 0, Ss(22))

	local chain = parent:Add("EditablePanel")
	chain:Dock(TOP)
	chain:SetTall(Ss(300))
	EqualCols(chain, 18)

	local tiers = {}
	for i = 1, #MAT_TIERS do
		tiers[i] = chain:Add("ixGratuaResTier")
	end

	Label(parent, "sub", 14, L("gcRefineHint"), TOP, GC.colors.txDim):DockMargin(0, Ss(20), 0, 0)

	local function Refresh()
		local credits = tonumber(depot.credits) or 0
		local items = CrewItemCount(depot)

		creditCard:SetData(L("gcCredits"),
			(ix.currency and ix.currency.Get and ix.currency.Get(credits)) or tostring(credits), "amber")
		itemCard:SetData(L("gcItems"), items.." / "..cap, "cyan")

		fillBar:SetFraction(math.Clamp(items / math.max(1, cap), 0, 1))
		fillBar:SetText(L("gcItemsOf", items, cap))

		for i = 1, #MAT_TIERS do
			local t = MAT_TIERS[i]
			local amount = depot[t.key] or 0
			local capacity = (ix.crew.GetMaterialCapacity and ix.crew:GetMaterialCapacity(t.key, crew.level)) or 0
			local frac = (capacity > 0) and (amount / capacity * 100) or 0

			tiers[i]:SetTier(t.num, L(t.title), t.aur, {{L("gcInStock"), amount.." / "..capacity, frac}}, t.accent)
		end
	end

	Refresh()

	parent.nextRefresh = RealTime() + 0.5
	parent.Think = function(s)
		if (RealTime() < s.nextRefresh) then return end

		s.nextRefresh = RealTime() + 0.5
		Refresh()
	end
end

local function CrewCart(parent, crew, depot)
	local GC = ix.gratua
	if (depot.ready == false) then
		Label(parent, "body", 22, L("depotSyncing"), TOP, GC.colors.txDim)

		return
	end

	local head = parent:Add("EditablePanel")
	head:Dock(TOP)
	head:SetTall(Ss(28))
	head:DockMargin(0, 0, 0, Ss(14))
	Label(head, "label", 22, L("gcDepotContents"), LEFT)
	Label(head, "sub", 13, L("gcCartHint"), RIGHT)

	local list = parent:Add("ixGratuaScroll")
	list:Dock(FILL)

	local cart = LocalPlayer().ixCrewItemCart or {}
	local any = false

	for _, data in SortedPairs(depot.items or {}) do
		local item = ix.crew:GetDepotItem(data)
		if (item) then
			local itemID = tostring(math.floor(item.id))
			local selected = (cart[itemID] or cart[item.id] or 0) > 0

			any = true

			local row = list:Add("ixGratuaCartRow")
			row:Dock(TOP)
			row:SetTall(Ss(74))
			row:DockMargin(0, 0, Ss(6), Ss(12))
			row:SetData({
				name = item:GetName(),
				code = L("depotItemID", item.id),
				stock = 1,
				qty = selected and 1 or 0
			})

			row.OnQty = function(s, qty)
				LocalPlayer().ixCrewItemCart = LocalPlayer().ixCrewItemCart or {}
				LocalPlayer().ixCrewItemCart[item.id] = nil
				LocalPlayer().ixCrewItemCart[itemID] = qty > 0 and 1 or nil
				s.qty = qty > 0 and 1 or 0
			end
		end
	end

	if (!any) then
		Label(list, "body", 22, L("gcDepotEmpty"), TOP, GC.colors.txDim)
	end
end

local function FmtCooldown(sec)
	sec = math.ceil(sec)

	return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

local function CrewSupport(parent)
	local GC = ix.gratua
	local c = GC.colors
	local client = LocalPlayer()
	local char = client and client.GetCharacter and client:GetCharacter()
	local order = (ix.crew and ix.crew.orbitalOrder) or {}

	local function LiveCrew()
		local cid = char and char.GetCrew and char:GetCrew()

		return cid and ix.crew.list and ix.crew.list[cid]
	end

	local bAvailable, unavailable = ix.crew:IsSupportAvailable()
	if (!bAvailable) then
		Label(parent, "body", 22, L(unavailable), TOP, c.txDim)
		return
	end

	local head = parent:Add("EditablePanel")
	head:Dock(TOP)
	head:SetTall(Ss(44))
	head:DockMargin(0, 0, 0, Ss(16))
	head.Paint = function(_, w, h)
		local cy = h * 0.5
		GC.DrawText(L("gcOrbital"), GC.GetFont("label", 22), 0, cy, c.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		local lc = LiveCrew()
		local max = ix.crew:GetMaxSupportPoints()
		local cur = lc and ix.crew:GetSupportPoints(lc) or max

		local pip, gap = GC.Scale(15), GC.Scale(5)
		local x = w

		for i = max, 1, -1 do
			x = x - pip
			surface.SetDrawColor((i <= cur) and c.amber or GC.WithAlpha(c.redDim, 110))
			surface.DrawRect(x, cy - GC.Scale(9), pip, GC.Scale(18))
			x = x - gap
		end

		x = x - GC.Scale(6)
		local cf = GC.GetFont("disp", 24)
		local cnt = cur.." / "..max
		GC.DrawText(cnt, cf, x, cy, c.amber, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		surface.SetFont(cf)
		GC.DrawText(L("gcSupportPoints"), GC.GetFont("sub", 13), x - surface.GetTextSize(cnt) - GC.Scale(12), cy,
			c.txDim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end

	if (#order == 0) then
		Label(parent, "body", 22, L("gcOrbitalUnavailable"), TOP, c.txDim)
		return
	end

	local scroll = parent:Add("ixGratuaScroll")
	scroll:Dock(FILL)

	local grid = scroll:Add("EditablePanel")
	grid:Dock(TOP)

	local cols, cardH, gap = 3, Ss(248), Ss(16)
	local cards = {}

	for i = 1, #order do
		local def = order[i]
		local card = grid:Add("ixGratuaAbilCard")
		card:SetAbility(def, def.accent)
		card.OnCall = function()
			netstream.Start("ixCrewOrbitalRequest", def.id)

			if (IsValid(ix.gui.menu)) then
				ix.gui.menu:Remove()
			end
		end

		cards[i] = card
	end

	grid:SetTall(math.ceil(#cards / cols) * (cardH + gap) - gap)
	grid.PerformLayout = function(_, w)
		local cw = (w - gap * (cols - 1)) / cols

		for i = 1, #cards do
			local r, col = math.floor((i - 1) / cols), (i - 1) % cols
			cards[i]:SetPos(col * (cw + gap), r * (cardH + gap))
			cards[i]:SetSize(cw, cardH)
		end
	end

	local function StateFor(def)
		local lc = LiveCrew()
		local cd = lc and ix.crew:GetOrbitalCooldown(lc, def.id) or 0
		local can, reason = ix.crew:CanCallOrbital(char, def.id)

		local kind, text
		if (can) then
			kind, text = "ready", L("gcReady")
		elseif (reason == "crewNoPermission") then
			kind, text = "lock", L("gcNoPermission")
		elseif (reason == "orbitalCooldown" and cd > 0) then
			kind, text = "cool", L("gcCooldownShort", FmtCooldown(cd))
		elseif (reason == "orbitalLevelLocked") then
			kind, text = "lock", L("gcLevelReq", def.minLevel or 1)
		elseif (reason == "orbitalLeaderOnly") then
			kind, text = "lock", L("gcLeader")
		elseif (reason == "orbitalNoPoints") then
			kind, text = "lock", L("gcNoPoints")
		else
			kind, text = "lock", L("gcUnavailable")
		end

		local cta = can and L("gcCall") or (kind == "cool" and L("gcRecharging") or text)

		return {
			kind = kind,
			text = text,
			cta = cta,
			enabled = can and true or false,
			readyTime = lc and lc.orbitalCooldowns and tonumber(lc.orbitalCooldowns[def.id]) or 0,
			cooldownTotal = def.cooldown or 1
		}
	end

	local function RefreshAll()
		for i = 1, #cards do
			cards[i]:SetState(StateFor(order[i]))
		end
	end

	RefreshAll()

	parent.nextRefresh = RealTime() + 0.25
	parent.Think = function(s)
		if (RealTime() < s.nextRefresh) then return end

		s.nextRefresh = RealTime() + 0.25
		RefreshAll()
	end
end

local function CrewQuests(parent, crew, depot)
	local GC = ix.gratua
	Label(parent, "label", 22, L("gcCrewQuests"), TOP):DockMargin(0, 0, 0, Ss(14))

	local client = LocalPlayer()
	local char = client and client.GetCharacter and client:GetCharacter()
	if (!char or !isfunction(char.GetActiveQuests) or !ix.quest or !istable(ix.quest.clientDefs) or !isfunction(ix.quest.BuildQuestView)) then
		Label(parent, "body", 18, L("gcQuestsUnavailable"), TOP, GC.colors.txDim)

		return
	end

	local ids = {}
	for id in pairs(char:GetActiveQuests()) do
		local def = ix.quest.clientDefs[id]

		if (def and def.bCrewQuest) then
			ids[#ids + 1] = id
		end
	end

	table.sort(ids)

	if (#ids == 0) then
		Label(parent, "body", 18, L("gcNoCrewQuests"), TOP, GC.colors.txDim)

		return
	end

	for _, id in ipairs(ids) do
		local view = ix.quest:BuildQuestView(char, id, false)
		if (view) then
			local accent = (istable(view.info) and view.info.color) or GC.colors.red
			local row = parent:Add("EditablePanel")
			row:Dock(TOP)
			row:SetTall(Ss(58))
			row:DockMargin(0, 0, 0, Ss(8))
			row.Paint = function(_, w, h)
				GC.DrawSurfacePanel(0, 0, w, h, {alpha = 235, border = GC.WithAlpha(accent, 170)})

				surface.SetDrawColor(accent)
				surface.DrawRect(0, 0, GC.Scale(5), h)

				GC.DrawText(
					tostring(view.name or id),
					GC.GetFont("label", 18),
					GC.Scale(16),
					GC.Scale(16),
					GC.colors.tx,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_CENTER
				)
				GC.DrawText(
					GC.editor.Ellipsize(tostring(view.stageLabel or view.currentTitle or ""), GC.GetFont("cond", 14), w - GC.Scale(150)),
					GC.GetFont("cond", 14),
					GC.Scale(16),
					GC.Scale(40),
					GC.colors.txDim,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_CENTER
				)

				local pct = math.Clamp(tonumber(view.pct) or 0, 0, 100)
				GC.DrawText(
					pct.."%",
					GC.GetFont("disp", 20),
					w - GC.Scale(16),
					GC.Scale(16),
					accent,
					TEXT_ALIGN_RIGHT,
					TEXT_ALIGN_CENTER
				)

				local barW = GC.Scale(96)
				local bx, by = w - GC.Scale(16) - barW, GC.Scale(42)
				surface.SetDrawColor(GC.WithAlpha(accent, 50))
				surface.DrawRect(bx, by, barW, GC.Scale(5))

				surface.SetDrawColor(accent)
				surface.DrawRect(bx, by, barW * pct / 100, GC.Scale(5))
			end
		end
	end
end

local RANK_ORDER = {
	leader = 1,
	officer = 2,
	member = 3,
	none = 4
}

local RANK_ACCENT = {leader = "amber", officer = "cyan"}

local PERMISSION_PHRASES = {
	manageMembers = "gcCrewPermManageMembers",
	manageItems = "gcCrewPermManageItems",
	callSupport = "gcCrewPermCallSupport",
	useResources = "gcCrewPermUseResources",
	manageCrew = "gcCrewPermManageCrew"
}
local CREW_POLICY_REFRESH = 0.25

local function GetCrewView(crewID, characterID)
	local client = LocalPlayer()
	local character = IsValid(client) and client:GetCharacter()
	if (!character or character:GetID() != characterID or character:GetCrew() != crewID) then return end

	local crew = ix.crew.list[crewID]
	if (!crew or crew.id != crewID) then return end

	return crew, client
end

local function CanEditCrewRanks(crew, client, characterID, permission)
	local members = crew.members or {}
	if (!(members[characterID] or members[tostring(characterID)])) then return false end

	if (crew.id == ix.crew.defaultID) then
		return client:IsAdmin()
	end

	return ix.crew:DataMemberHasPermission(crew, characterID, permission)
end

local function CrewMemberName(member)
	if (member.steamID) then
		local ply = player.GetBySteamID64(member.steamID)

		if (IsValid(ply) and ply.GetCharacter and ply:GetCharacter()) then
			return ply:GetCharacter():GetName()
		end
	end

	if (isstring(member.name) and member.name != "") then
		return member.name
	end

	return L("gcMemberUnknown")
end

local function CrewRankName(crew, rank)
	local ranks = istable(crew.ranks) and crew.ranks or {}
	rank = ix.crew:NormalizeRank(rank)
	local def = ranks[rank]
	local phrase = ix.crew.RANK_PHRASES[rank]

	return phrase and L(phrase) or (def and def.name) or L("gcRankUnranked")
end

local function CrewMembers(parent, crew)
	local GC = ix.gratua
	local ED = GC.editor
	local c = GC.colors
	local maxMembers = (ix.config and ix.config.Get and ix.config.Get("crewMaxMembers", 8)) or 8

	local client = LocalPlayer()
	local char = client.GetCharacter and client:GetCharacter()
	local myID = char and char.GetID and char:GetID()
	local crewID = crew.id
	local bDefault = crewID == ix.crew.defaultID

	local head = parent:Add("EditablePanel")
	head:Dock(TOP)
	head:SetTall(Ss(28))
	head:DockMargin(0, 0, 0, Ss(14))
	Label(head, "label", 22, L("gcCrewRoster"), LEFT)
	local countLabel = Label(head, "sub", 13, "", RIGHT)

	local list = parent:Add("ixGratuaScroll")
	list:Dock(FILL)

	local rows = {}

	local function CanManage()
		local current, viewer = GetCrewView(crewID, myID)

		return current != nil and CanEditCrewRanks(current, viewer, myID, "manageMembers")
	end

	local function MemberMenu(member)
		if (!CanManage() or (!bDefault and member.characterID == myID)) then
			return
		end

		local current = ix.crew.list[crewID]
		local targetID = member.characterID
		local members = current.members or {}
		member = members[targetID] or members[tostring(targetID)]
		if (!member) then return end

		local me = members[myID] or members[tostring(myID)]
		local bLeader = me != nil and me.rank == "leader"
		local items = {}

		if (!bDefault and bLeader and member.rank != "leader") then
			items[#items + 1] = {
				text = L("gcCrewPromote"),
				accent = c.amber,
				fn = function()
					netstream.Start("ixCrewMemberPromote", member.characterID)
				end
			}
		end

		if (member.rank != "leader") then
			for rankID in SortedPairs(current.ranks or ix.crew:DefaultRanks()) do
				if (rankID != "leader" and rankID != ix.crew:NormalizeRank(member.rank)) then
					items[#items + 1] = {
						text = L("gcCrewSetRankTo", CrewRankName(current, rankID)),
						fn = function()
							if (CanManage()) then
								netstream.Start("ixCrewMemberRank", targetID, rankID, crewID, myID)
							end
						end
					}
				end
			end
		end

		if (!bDefault and member.rank != "leader") then
			items[#items + 1] = {
				text = L("gcCrewKick"),
				accent = c.red,
				fn = function()
					ED.Confirm(L("gcCrewKickConfirm", CrewMemberName(member)), function()
						netstream.Start("ixCrewMemberKick", member.characterID)
					end)
				end
			}
		end

		if (#items == 0) then
			return
		end

		ED.Menu(gui.MouseX(), gui.MouseY(), items)
	end

	local function Signature()
		local parts = {}

		for id, member in SortedPairs(istable(crew.members) and crew.members or {}) do
			parts[#parts + 1] = tostring(id)..tostring(member.rank)..tostring(member.name)
		end

		return table.concat(parts, "|")
	end

	local function RefreshOnline()
		for i = 1, #rows do
			local row = rows[i]
			if (IsValid(row)) then
				row.bOnline = row.steamID != nil and IsValid(player.GetBySteamID64(row.steamID))
			end
		end
	end

	local function Build()
		for i = 1, #rows do
			if (IsValid(rows[i])) then
				rows[i]:Remove()
			end
		end

		rows = {}

		local count = CrewMemberCount(crew)
		countLabel:SetText(bDefault and L("gcCrewMemberCount", count) or L("gcMembersOf", count, maxMembers))
		countLabel:SizeToContents()

		local members = {}
		for _, member in pairs(crew.members or {}) do
			members[#members + 1] = member
		end

		table.sort(members, function(a, b)
			local ra, rb = RANK_ORDER[a.rank] or 5, RANK_ORDER[b.rank] or 5
			if (ra != rb) then return ra < rb end

			return string.lower(CrewMemberName(a)) < string.lower(CrewMemberName(b))
		end)

		if (#members == 0) then
			rows[1] = Label(list, "body", 22, L("gcRosterEmpty"), TOP, c.txDim)

			return
		end

		for i = 1, #members do
			local member = members[i]
			local accent = c[RANK_ACCENT[member.rank] or "green"] or c.green
			local name = CrewMemberName(member)
			local rankText = string.utf8upper(CrewRankName(crew, member.rank))
			local bSelf = member.characterID == myID

			local row = list:Add("EditablePanel")
			row:Dock(TOP)
			row:SetTall(Ss(58))
			row:DockMargin(0, 0, Ss(6), Ss(8))
			row:SetMouseInputEnabled(true)
			row.Paint = function(s, w, h)
				GC.DrawSurfacePanel(0, 0, w, h, {alpha = 235, border = GC.WithAlpha(accent, s.Hovered and 255 or 170)})

				surface.SetDrawColor(accent)
				surface.DrawRect(0, 0, GC.Scale(5), h)

				GC.DrawText(name, GC.GetFont("label", 18), GC.Scale(16), GC.Scale(16), c.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
				GC.DrawText(
					rankText,
					GC.GetFont("cond", 14),
					GC.Scale(16),
					GC.Scale(40),
					accent,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_CENTER
				)

				GC.DrawText(
					L(s.bOnline and "gcOnline" or "gcOffline"),
					GC.GetFont("cond", 14),
					w - GC.Scale(16),
					GC.Scale(16),
					s.bOnline and c.green or c.txDim,
					TEXT_ALIGN_RIGHT,
					TEXT_ALIGN_CENTER
				)

				if (s.Hovered and (bDefault or !bSelf) and member.rank != "leader" and CanManage()) then
					GC.DrawText(
						L("gcCrewManageHint"),
						GC.GetFont("cond", 13),
						w - GC.Scale(16),
						GC.Scale(40),
						c.txDim,
						TEXT_ALIGN_RIGHT,
						TEXT_ALIGN_CENTER
					)
				end
			end
			row.OnMousePressed = function(_, code)
				if (code == MOUSE_LEFT) then
					MemberMenu(member)
				end
			end

			row.steamID = member.steamID
			rows[#rows + 1] = row
		end

		RefreshOnline()
	end

	Build()

	local lastSignature = Signature()
	parent.nextRefresh = RealTime() + 1
	parent.Think = function(s)
		if (RealTime() < s.nextRefresh) then return end

		s.nextRefresh = RealTime() + 1

		local current = GetCrewView(crewID, myID)
		if (current) then crew = current end

		local now = Signature()
		if (now != lastSignature) then
			lastSignature = now
			Build()

			return
		end

		RefreshOnline()
	end
end

local function CrewStructures(parent, crew, depot)
	local GC = ix.gratua
	local ED = GC.editor
	local c = GC.colors

	local client = LocalPlayer()
	local char = client.GetCharacter and client:GetCharacter()
	local myID = char and char.GetID and char:GetID()

	local head = parent:Add("EditablePanel")
	head:Dock(TOP)
	head:SetTall(Ss(28))
	head:DockMargin(0, 0, 0, Ss(14))
	Label(head, "label", 22, L("gcStructuresAvail"), LEFT)
	local placedLabel = Label(head, "sub", 13, "", RIGHT)

	local scroll = parent:Add("ixGratuaScroll")
	scroll:Dock(FILL)

	local body
	local cards = {}

	local function CostText(def)
		local parts = {}

		for _, key in ipairs(ix.crew.STRUCTURE_COSTS) do
			local amount = def.cost and def.cost[key]
			if (amount and amount > 0) then
				parts[#parts + 1] = amount.." "..L("gcCost"..key)
			end
		end

		return (#parts > 0) and table.concat(parts, "  ·  ") or L("gcCostFree")
	end

	local function RefreshVerdicts()
		for i = 1, #cards do
			local card = cards[i]
			if (IsValid(card)) then
				local bAllowed, reason = ix.crew:CanPlaceStructure(crew, depot, myID, card.structureID)

				card.bAllowed = bAllowed and true or false
				card.reason = reason
				card.owned = ix.crew:CountStructures(crew, card.structureID)

				if (IsValid(card.deploy)) then
					card.deploy:SetEnabled(card.bAllowed)
					card.deploy:SetActiveText(L(card.owned > 0 and "gcStructureRelocate" or "gcStructureDeploy"))
				end
			end
		end
	end

	local function Build()
		if (IsValid(body)) then
			body:Remove()
		end

		body = scroll:Add("EditablePanel")
		body:Dock(TOP)
		cards = {}

		local placedCount = 0

		for _ in pairs(ix.crew:GetPlacedStructures(crew)) do
			placedCount = placedCount + 1
		end

		placedLabel:SetText(L("gcStructuresPlacedOf", placedCount))
		placedLabel:SizeToContents()

		local tall = 0
		local ids = {}

		for id in pairs(ix.crew.structures or {}) do
			ids[#ids + 1] = id
		end

		table.sort(ids)

		for _, id in ipairs(ids) do
			local def = ix.crew.structures[id]

			local card = body:Add("EditablePanel")
			card:Dock(TOP)
			card:SetTall(Ss(96))
			card:DockMargin(0, 0, Ss(6), Ss(10))
			card.structureID = id
			card.bAllowed = false
			card.owned = 0
			card.Paint = function(s, w, h)
				local accent = s.bAllowed and c.green or c.redMid

				GC.DrawSurfacePanel(0, 0, w, h, {alpha = 235, border = GC.WithAlpha(accent, 170)})

				surface.SetDrawColor(accent)
				surface.DrawRect(0, 0, GC.Scale(5), h)

				GC.DrawText(
					L(def.name or id),
					GC.GetFont("label", 19),
					GC.Scale(16),
					GC.Scale(14),
					c.tx,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_TOP
				)
				GC.DrawText(
					ED.Ellipsize(L(def.description or ""), GC.GetFont("cond", 14), w - GC.Scale(220)),
					GC.GetFont("cond", 14),
					GC.Scale(16),
					GC.Scale(40),
					c.txDim,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_TOP
				)

				GC.DrawText(
					CostText(def),
					GC.GetFont("cond", 13),
					GC.Scale(16),
					GC.Scale(64),
					c.amber,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_TOP
				)

				local right
				if (s.bAllowed) then
					right = L("gcStructureOwned", s.owned, def.limit)
				elseif (s.reason == "structureLevelLocked") then
					right = L("gcLevelReq", def.minLevel)
				elseif (s.reason == "crewNoPermission") then
					right = L("gcNoPermission")
				else
					right = L("gcCannotAfford")
				end

				GC.DrawText(
					right,
					GC.GetFont("cond", 14),
					w - GC.Scale(16),
					GC.Scale(14),
					accent,
					TEXT_ALIGN_RIGHT,
					TEXT_ALIGN_TOP
				)
			end

			local deploy = card:Add("ixGratuaButton")
			deploy:SetActiveText(L("gcStructureDeploy"))
			deploy:SetEnabled(false)
			deploy.DoClick = function()
				netstream.Start("ixCrewStructureBegin", id)

				if (IsValid(ix.gui.menu)) then
					ix.gui.menu:Remove()
				end
			end

			card.deploy = deploy
			card.PerformLayout = function(_, w, h)
				deploy:SetSize(GC.Scale(150), GC.Scale(30))
				deploy:SetPos(w - GC.Scale(166), h - GC.Scale(42))
			end

			cards[#cards + 1] = card
			tall = tall + card:GetTall() + Ss(10)
		end

		if (#ids == 0) then
			Label(body, "body", 20, L("gcStructuresNone"), TOP, c.txDim)
			tall = Ss(40)
		end

		local placedIDs = {}

		for uid in pairs(ix.crew:GetPlacedStructures(crew)) do
			placedIDs[#placedIDs + 1] = uid
		end

		table.sort(placedIDs)

		if (#placedIDs > 0) then
			local sub = Label(body, "label", 18, L("gcStructuresPlaced"), TOP, c.red)
			sub:DockMargin(0, Ss(14), 0, Ss(10))
			tall = tall + sub:GetTall() + Ss(24)

			for _, uid in ipairs(placedIDs) do
				local placed = ix.crew:GetPlacedStructures(crew)[uid]
				local def = ix.crew:GetStructure(placed.id)
				local structureName = L((def and def.name) or placed.id)

				local row = body:Add("EditablePanel")
				row:Dock(TOP)
				row:SetTall(Ss(46))
				row:DockMargin(0, 0, Ss(6), Ss(6))
				row.Paint = function(_, w, h)
					GC.DrawSurfacePanel(0, 0, w, h, {alpha = 220, border = GC.WithAlpha(c.redLine, 140)})

					GC.DrawText(structureName, GC.GetFont("cond", 16), GC.Scale(14), h * 0.5,
						c.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
				end

				local remove = row:Add("ixGratuaButton")
				remove:SetActiveText(L("gcStructureDismantle"))
				remove:SetAccent(c.red)
				remove:SetEnabled(ix.crew:DataMemberHasPermission(crew, myID, (def and def.permission) or "manageCrew"))
				remove.DoClick = function()
					ED.Confirm(L("gcStructureDismantleConfirm", structureName), function()
						netstream.Start("ixCrewStructureRemove", uid)
					end)
				end
				row.PerformLayout = function(_, w, h)
					remove:SetSize(GC.Scale(150), GC.Scale(26))
					remove:SetPos(w - GC.Scale(162), (h - GC.Scale(26)) * 0.5)
				end

				tall = tall + row:GetTall() + Ss(6)
			end
		end

		body:SetTall(tall)
		RefreshVerdicts()
	end

	Build()

	local function Signature()
		local parts = {}
		for uid, placed in SortedPairs(ix.crew:GetPlacedStructures(crew)) do
			parts[#parts + 1] = uid..tostring(placed.id)
		end

		return table.concat(parts, "|")
	end

	local last = Signature()
	parent.nextRefresh = RealTime() + 0.5
	parent.Think = function(s)
		if (RealTime() < s.nextRefresh) then return end

		s.nextRefresh = RealTime() + 0.5

		local now = Signature()
		if (now != last) then
			last = now
			Build()

			return
		end

		RefreshVerdicts()
	end
end

local function CrewPermissions(parent, crew)
	local crewID = crew.id
	local characterID = LocalPlayer():GetCharacter():GetID()
	local GC = ix.gratua
	local colors = GC.colors
	local head = parent:Add("EditablePanel")
	head:Dock(TOP)
	head:SetTall(Ss(44))
	head:DockMargin(0, 0, 0, Ss(8))

	local rankPicker = head:Add("ixGratuaSelect")
	rankPicker:Dock(LEFT)
	rankPicker:SetWide(Ss(260))
	rankPicker:SetPlaceholder(L("gcCrewPermChooseRank"))

	local hint = Label(parent, "cond", 16, "", TOP, colors.txDim)
	hint:SetTall(Ss(28))
	hint:DockMargin(0, 0, 0, Ss(8))

	local list = parent:Add("ixGratuaScroll")
	list:Dock(FILL)

	local buttons = {}
	local function AddPermission(perm)
		local row = list:Add("EditablePanel")
		row:Dock(TOP)
		row:SetTall(Ss(46))
		row:DockPadding(Ss(12), Ss(4), Ss(8), Ss(4))
		row:DockMargin(0, 0, Ss(6), Ss(6))
		row.Paint = function(_, w, h)
			GC.DrawSurfacePanel(0, 0, w, h, {alpha = 220})
		end

		local button = row:Add("ixGratuaButton")
		button:Dock(RIGHT)
		button:SetWide(Ss(164))
		button.DoClick = function(s)
			local current, client = GetCrewView(crewID, characterID)
			local rank = rankPicker:GetValue()
			if (!current or current.ranksReady == false or !rank or rank == "leader"
				or !CanEditCrewRanks(current, client, characterID, "manageCrew")) then return end

			local allowed = ix.crew:DataRankHasPermission(current, rank, perm)
			if (rank != s.ixRenderedRank or allowed != s.ixRenderedPermission) then return end

			netstream.Start("ixCrewRankPermission", crewID, characterID, rank, perm, !allowed)
		end
		buttons[perm] = button
		Label(row, "label", 18, L(PERMISSION_PHRASES[perm]), FILL)
	end

	for _, perm in ipairs(ix.crew.PERMISSIONS) do
		if (ix.crew:IsEditableRankPermission(crewID, perm)) then
			AddPermission(perm)
		end
	end

	local defaultRanks = ix.crew:DefaultRanks()
	local lastRanks
	local function Refresh()
		local current, client = GetCrewView(crewID, characterID)
		list:SetVisible(current != nil)
		rankPicker:SetVisible(current != nil)
		if (!current) then
			hint:SetText(L("gcNotInCrew"))
			return
		end

		local ranks = current.ranks or defaultRanks
		if (!rawequal(ranks, lastRanks)) then
			lastRanks = ranks
			local options = {}
			for rank in SortedPairs(ranks) do
				options[#options + 1] = {value = rank, text = CrewRankName(current, rank)}
			end

			rankPicker:SetOptions(options)
			if (!ranks[rankPicker:GetValue()]) then
				rankPicker:SetValue(ranks.member and "member" or (options[1] and options[1].value))
			end
		end

		local rank = rankPicker:GetValue()
		local bManage = CanEditCrewRanks(current, client, characterID, "manageCrew")
		local bReady = current.ranksReady != false
		local bEdit = bReady and bManage and rank != nil and rank != "leader"
		local status = crewID == ix.crew.defaultID and "gcCrewPermStaffOnly" or "gcCrewPermReadOnly"
		if (!bReady) then
			status = "crewRanksLoading"
		elseif (rank == "leader") then
			status = "gcCrewPermLeaderLocked"
		elseif (bEdit) then
			status = "gcCrewPermEditHint"
		end
		hint:SetText(L(status))

		for perm, button in pairs(buttons) do
			local allowed = ix.crew:DataRankHasPermission(current, rank, perm)
			button.ixRenderedRank = rank
			button.ixRenderedPermission = allowed
			button:SetActiveText(L(allowed and "gcCrewPermAllowed" or "gcCrewPermBlocked"))
			button:SetAccent(allowed and colors.green or colors.red)
			button:SetEnabled(bEdit)
		end
	end

	rankPicker.OnSelected = Refresh
	local nextRefresh = 0
	parent.Think = function()
		local now = RealTime()
		if (now < nextRefresh) then return end
		nextRefresh = now + CREW_POLICY_REFRESH
		Refresh()
	end
	Refresh()
end

local CREW_TABS = {
	{"gcCrewTabOverview", CrewOverview},
	{"gcCrewTabResources", CrewResources},
	{"gcCrewTabMembers", CrewMembers},
	{"gcCrewTabPermissions", CrewPermissions},
	{"gcCrewTabCart", CrewCart},
	{"gcCrewTabQuests", CrewQuests},
	{"gcCrewTabSupport", CrewSupport, function() return ix.crew:IsSupportAvailable() end}
}

local function BuildCrew(info, container)
	local GC = ix.gratua
	local box = MakeBox(container)

	local client = LocalPlayer()
	local char = client and client.GetCharacter and client:GetCharacter()
	local crewID = char and char.GetCrew and char:GetCrew()
	local crew = crewID and ix.crew and ix.crew.list and ix.crew.list[crewID]
	local depot = crewID and ix.crew and ix.crew.depotList and ix.crew.depotList[crewID]

	MakeHead(box, L("ЭКИПАЖ"), "CREW · INFO & FUNCTIONS", crew and L("gcCrewRight", crew.level) or "")

	if (!(crew and depot)) then
		Label(box, "body", 22, L("gcNotInCrew"), TOP, GC.colors.txDim)
		return
	end

	local subtabs = box:Add("ixGratuaSubTabs")
	subtabs:Dock(TOP)
	subtabs:SetTall(Ss(48))
	subtabs:DockMargin(0, 0, 0, Ss(24))

	local stage = box:Add("EditablePanel")
	stage:Dock(FILL)

	local bodies = {}
	subtabs.OnChanged = function(_, index)
		for i, b in ipairs(bodies) do
			b:SetVisible(i == index)
		end
	end

	for i = 1, #CREW_TABS do
		local tab = subtabs:AddTab(L(CREW_TABS[i][1]))
		local gate = CREW_TABS[i][3]

		if (gate and !gate()) then
			tab:SetDisabled(true)
		end

		local body = stage:Add("EditablePanel")
		body:Dock(FILL)
		body:SetVisible(i == 1)
		bodies[i] = body
		CREW_TABS[i][2](body, crew, depot)
	end

	subtabs:Select(1)
end

local function SetGroup(parent, text)
	local GC = ix.gratua
	local g = parent:Add("ixGratuaLabel")
	g:SetPreset("label")
	g:SetTextSize(15)
	g:SetText(text)
	g:SizeToContents()
	g:Dock(TOP)
	g:DockMargin(0, Ss(28), 0, Ss(8))
	g.PaintOver = function(_, w, h)
		surface.SetDrawColor(GC.colors.redLine)
		surface.DrawRect(0, h, w, math.max(1, GC.Scale(1)))
	end

	return g
end

local function SetRow(parent)
	local GC = ix.gratua
	local row = parent:Add("EditablePanel")
	row:Dock(TOP)
	row:SetTall(Ss(56))
	row:DockMargin(0, 0, Ss(8), 0)
	row.Paint = function(_, w, h)
		surface.SetDrawColor(GC.colors.redGhost)
		surface.DrawRect(0, h - 1, w, 1)
	end

	return row
end

local function SetLabel(row, text)
	local l = Label(row, "body", 22, text, FILL, ix.gratua.colors.tx)
	l:SetAlignY(TEXT_ALIGN_CENTER)

	return l
end

local function OptionRow(parent, labelText, valueType, value, data, onSet)
	local GC = ix.gratua
	local row = SetRow(parent)
	local d = data or {}
	local sd = d.data or d

	if (sd.bKeybind) then
		local bind = row:Add("ixGratuaKeybind")
		bind:Dock(RIGHT)
		bind:SetWide(Ss(240))
		bind:DockMargin(0, Ss(12), 0, Ss(12))
		bind:SetValue(tonumber(value) or 0)
		bind.OnChanged = function(_, code) onSet(code) end
	elseif ((ix.type != nil and valueType == ix.type.array) or isfunction(sd.populate) or istable(sd.options)) then
		local select = row:Add("ixGratuaSelect")
		select:Dock(RIGHT)
		select:SetWide(Ss(360))
		select:DockMargin(0, Ss(12), 0, Ss(12))
		select:SetTextSizeRef(20)

		local source = istable(sd.options) and sd.options or (isfunction(sd.populate) and sd.populate() or {})
		local options = {}

		for optValue, text in SortedPairs(source) do
			options[#options + 1] = {value = optValue, text = tostring(text)}
		end

		select:SetOptions(options)
		select:SetValue(value)
		select.OnSelected = function(_, v) onSet(v) end
	elseif (valueType == ix.type.bool) then
		local toggle = row:Add("ixGratuaToggle")
		toggle:Dock(RIGHT)
		toggle:SetWide(Ss(90))
		toggle:DockMargin(0, Ss(13), 0, Ss(13))
		toggle:SetState(value and true or false)
		toggle.OnChanged = function(_, state) onSet(state) end
	elseif (valueType == ix.type.number) then
		local slider = row:Add("ixGratuaNumberSlider")
		slider:Dock(RIGHT)
		slider:SetWide(Ss(360))
		slider:DockMargin(0, Ss(8), 0, Ss(8))
		slider:SetRange(sd.min or 0, sd.max or 100, sd.decimals or 0)
		slider:SetUnbounded(sd.max == nil)
		slider:SetAllowEmpty(false)
		slider:SetValue(tonumber(value) or sd.min or 0, true)

		slider.OnValueFinal = function(_, v)
			if (v != nil) then
				onSet(v)
			end
		end
	elseif (valueType == ix.type.color) then
		local cur = istable(value) and Color(value.r, value.g, value.b, value.a or 255) or color_white
		local swatch = row:Add("ixGratuaButton")
		swatch:Dock(RIGHT)
		swatch:SetWide(Ss(96))
		swatch:DockMargin(0, Ss(16), 0, Ss(16))
		swatch:SetActiveText("")
		swatch.Paint = function(_, w, h)
			GC.DrawNotchedRect(0, 0, w, h, cur)
			GC.DrawNotchedBorder(
				0,
				0,
				w,
				h,
				swatch:IsHovered() and GC.colors.lineHover or GC.colors.lineRest,
				math.max(1, GC.Scale(1))
			)
		end

		swatch.DoClick = function()
			GC.editor.Color(labelText, cur, function(col)
				cur = col
				onSet(Color(col.r, col.g, col.b))
			end)
		end
	else
		local entry = row:Add("ixGratuaEntry")
		entry:Dock(RIGHT)
		entry:SetWide(Ss(360))
		entry:DockMargin(0, Ss(16), 0, Ss(16))
		entry:SetText(tostring(value == nil and "" or value))
		entry:SetUpdateOnType(false)

		local lastCommitted = tostring(value == nil and "" or value)

		local function CommitText(s)
			local text = s:GetText()
			if (text == lastCommitted) then return end

			lastCommitted = text
			onSet(text)
		end

		entry.OnEnter = CommitText
		entry.OnLoseFocus = function(s)
			local base = vgui.GetControlTable and vgui.GetControlTable("DTextEntry")
			if (base and base.OnLoseFocus) then
				base.OnLoseFocus(s)
			end

			CommitText(s)
		end
	end

	SetLabel(row, labelText)

	return row
end

local function MakeSearchableList(parent)
	local search = parent:Add("ixGratuaEntry")
	search:Dock(TOP)
	search:SetTall(Ss(42))
	search:DockMargin(0, Ss(2), Ss(8), Ss(12))
	search:SetPlaceholderText(L("gcSearch"))
	search:SetUpdateOnType(true)

	local scroll = parent:Add("ixGratuaScroll")
	scroll:Dock(FILL)

	local groups, curGroup = {}, nil

	local function AddGroup(text)
		local g = SetGroup(scroll, text)
		curGroup = {
			panel = g,
			rows = {},
			search = tostring(text or ""):utf8lower()
		}
		groups[#groups + 1] = curGroup

		return g
	end

	local function Register(row, text)
		if (!IsValid(row)) then return row end
		row._search = tostring(text or ""):utf8lower()

		if (curGroup) then
			curGroup.rows[#curGroup.rows + 1] = row
		end

		return row
	end

	local function AddRow(labelText, valueType, value, data, onSet)
		local terms = labelText

		if (istable(data)) then
			terms = terms.." "..tostring(data.key or "").." "..tostring(data.phrase or "")

			if (data.phrase and L("d"..data.phrase) != "d"..data.phrase) then
				terms = terms.." "..L("d"..data.phrase)
			end
		end

		return Register(OptionRow(scroll, labelText, valueType, value, data, onSet), terms)
	end

	local function ApplyFilter(query)
		query = tostring(query or ""):utf8lower()

		local tokens = {}
		for word in query:gmatch("%S+") do
			tokens[#tokens + 1] = word
		end

		local function Matches(text)
			for _, tok in ipairs(tokens) do
				if (!text:find(tok, 1, true)) then return false end
			end

			return true
		end

		for _, g in ipairs(groups) do
			local groupMatch = (#tokens == 0) or Matches(g.search or "")
			local anyVisible = false

			for _, r in ipairs(g.rows) do
				if (IsValid(r)) then
					local vis = (#tokens == 0) or groupMatch or Matches(r._search or "")
					r:SetVisible(vis)
					if (vis) then
						anyVisible = true
					end
				end
			end

			if (IsValid(g.panel)) then
				g.panel:SetVisible(anyVisible)
			end
		end

		scroll:InvalidateLayout(true)
		local canvas = scroll.GetCanvas and scroll:GetCanvas()

		if (IsValid(canvas)) then
			canvas:InvalidateLayout(true)
		end

		local bar = scroll.GetVBar and scroll:GetVBar()

		if (IsValid(bar)) then
			bar:SetScroll(0)
		end
	end

	search.OnValueChange = function(_, value) ApplyFilter(value) end

	return scroll, AddGroup, AddRow, Register
end

local function BuildSettings(info, container)
	local box = MakeBox(container)
	MakeHead(box, L("НАСТРОЙКИ"), "PREFERENCES", "")
	local GC = ix.gratua

	if (!(ix.option and ix.option.GetAllByCategories)) then
		local scroll = box:Add("ixGratuaScroll")
		scroll:Dock(FILL)
		SetLabel(SetRow(scroll), L("gcSettingsUnavailable"))
		return
	end

	local scroll, addGroup, addRow = MakeSearchableList(box)

	for category, options in SortedPairs(ix.option.GetAllByCategories(true)) do
		addGroup(L(category))
		table.sort(options, function(a, b) return L(a.phrase) < L(b.phrase) end)

		for _, data in ipairs(options) do
			local key = data.key
			local value = ix.util.SanitizeType(data.type, ix.option.Get(key))
			addRow(L(data.phrase), data.type, value, data, function(nv) ix.option.Set(key, nv) end)
		end
	end
end

local function BuildConfig(info, container)
	local GC = ix.gratua
	local box = MakeBox(container)
	MakeHead(box, L("КОНФИГ"), "SYSTEM · SERVER", L("gcConfigRight", tostring(Schema and Schema.ver or "")))

	local body = box:Add("EditablePanel")
	body:Dock(FILL)

	local brand = body:Add("ixGratuaPanel")
	brand:SetVariant("panel")
	brand:SetBrackets("tlbr")
	brand:Dock(RIGHT)
	brand:SetWide(Ss(420))
	brand:DockMargin(Ss(34), 0, 0, 0)
	brand:DockPadding(Ss(30), Ss(28), Ss(30), Ss(28))

	local tally = brand:Add("ixGratuaTally")
	tally:SetFlicker(true)
	tally:Dock(TOP)
	tally:SetTall(Ss(120))
	Label(brand, "dispGlow", 30, L("gcBrandName"), TOP):DockMargin(0, Ss(20), 0, 0)
	Label(brand, "aur", 13, "VENGEANCE PROTOCOL", TOP):DockMargin(0, Ss(4), 0, Ss(22))

	local btnRow = brand:Add("EditablePanel")
	btnRow:Dock(TOP)
	btnRow:SetTall(Ss(48))

	local reload = btnRow:Add("ixGratuaButton")
	reload:SetActiveText(L("gcReloadUI"))
	reload:Dock(LEFT)
	reload:SetWide(Ss(190))
	reload.DoClick = function()
		if (IsValid(ix.gui.menu)) then
			ix.gui.menu:Remove()
		end

		timer.Simple(0.15, function() vgui.Create("ixMenu") end)
	end

	local exit = btnRow:Add("ixGratuaButton")
	exit:SetButtonStyle("solid")
	exit:SetActiveText(L("gcExit"))
	exit:Dock(RIGHT)
	exit:SetWide(Ss(170))
	exit.DoClick = function()
		if (IsValid(ix.gui.menu)) then
			ix.gui.menu:Remove()
		end
	end

	local left = body:Add("EditablePanel")
	left:Dock(FILL)

	local scroll, addGroup, addRow, register = MakeSearchableList(left)

	addGroup(L("gcServerGroup"))

	local function InfoRow(name, getValue)
		local row = SetRow(scroll)
		local v = Label(row, "val", 22, "", RIGHT, GC.colors.tx)
		SetLabel(row, name)

		row.Think = function()
			local ok, val = pcall(getValue)
			v:SetText(ok and tostring(val) or "—")
			v:SizeToContents()
		end

		row.Think()
		register(row, name)
	end

	InfoRow(L("gcSrvName"), function() return GetHostName() end)
	InfoRow(L("gcSrvMap"), function() return game.GetMap() end)
	InfoRow(L("gcSrvPlayers"), function() return #player.GetAll().." / "..game.MaxPlayers() end)
	InfoRow(L("gcSrvPing"), function()
		local p = LocalPlayer()

		return (IsValid(p) and p:Ping() or 0).." ms"
	end)
	InfoRow(L("gcSrvVersion"), function() return (Schema and Schema.ver or "—") end)

	local canManage = CAMI and CAMI.PlayerHasAccess and CAMI.PlayerHasAccess(LocalPlayer(), "Helix - Manage Config", nil)
	if (!(canManage and ix.config and ix.config.stored)) then return end

	local cats = {}
	for k, v in pairs(ix.config.stored) do
		local cat = (v.data and v.data.category) or "misc"
		cats[cat] = cats[cat] or {}
		cats[cat][k] = v
	end

	local function RowName(key, data)
		if (data and data.nameKey) then return L(data.nameKey) end

		return ix.util.ExpandCamelCase and ix.util.ExpandCamelCase(key) or key
	end

	local function Commit(key, value)
		net.Start("ixConfigSet")
			net.WriteString(key)
			net.WriteType(value)
		net.SendToServer()
	end

	for cat, opts in SortedPairs(cats) do
		addGroup(L(cat))

		for key, v in SortedPairs(opts) do
			addRow(RowName(key, v.data), v.type, ix.config.Get(key), v.data, function(nv) Commit(key, nv) end)
		end
	end
end

local function BuildCodex(info, container)
	local box = MakeBox(container)
	local head = MakeHead(box, L("КОДЕКС"), "LORE ARCHIVE · UNLOCKED LOGS", "")

	if (ix.codex and ix.codex.PopulateTab) then
		ix.codex.PopulateTab(box, head)
	else
		Label(box, "body", 22, L("gcCodexUnavailable"), TOP, ix.gratua.colors.txDim)
	end
end

local function BuildLogs(info, container)
	local box = MakeBox(container)
	MakeHead(box, L("Logs"), "AUDIT TRAIL", L("gcLogRight", game.GetMap()))

	local logs = box:Add("ixGratuaLogs")
	logs:Dock(FILL)
end

local function CanSeeLogs()
	return CAMI and CAMI.PlayerHasAccess(LocalPlayer(), "Helix - Manage Logs", nil) or false
end

local PAGES = {
	{
		name = "ПЕРСОНАЖ",
		code = "CHAR",
		row = 1,
		default = true,
		build = BuildCharacter
	},
	{
		name = "ИГРОКИ",
		code = "PLYR",
		row = 3,
		build = BuildPlayers
	},
	{
		name = "ПОМОЩЬ",
		code = "HELP",
		row = 4,
		build = BuildHelp
	},
	{
		name = "ЭКИПАЖ",
		code = "CREW",
		row = 5,
		build = BuildCrew
	},
	{
		name = "КОДЕКС",
		code = "LORE",
		row = 6,
		build = BuildCodex
	},
	{
		name = "НАСТРОЙКИ",
		code = "CONF",
		row = 7,
		build = BuildSettings
	},
	{
		name = "КОНФИГ",
		code = "SYS",
		row = 8,
		build = BuildConfig
	},
	{
		name = "Logs",
		code = "LOGS",
		row = 9,
		build = BuildLogs,
		access = CanSeeLogs
	}
}

ix.gratua.PAGE_CHAR = PAGES[1].name

local SUPERSEDED = {
	"ИНВЕНТАРЬ",
	"you",
	"inv",
	"help",
	"settings",
	"scoreboard",
	"config",
	"classes",
	"commands",
	"flags",
	"credits",
	"plugins",
	"business"
}

function ix.gratua.ApplyTabPages(tabs)
	for name, info in pairs(tabs) do
		if (isfunction(info)) then
			tabs[name] = {Create = info}
		end
	end

	for i = 1, #PAGES do
		local p = PAGES[i]
		local existing = tabs[p.name]

		if (p.access and !p.access()) then
			tabs[p.name] = nil
		elseif (p.real) then
			if (istable(existing) and isfunction(existing.Create)) then
				existing.gratuaCuun = true
				existing.code = p.code
				existing.RowNumber = p.row
				existing.bDefault = p.default or false
			end
		else
			tabs[p.name] = {
				gratuaCuun = true,
				code = p.code,
				RowNumber = p.row,
				bDefault = p.default or false,
				Create = p.build
			}
		end
	end

	for i = 1, #SUPERSEDED do
		tabs[ SUPERSEDED[i] ] = nil
	end
end
