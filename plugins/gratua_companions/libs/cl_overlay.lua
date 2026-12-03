ix.companion = ix.companion or {}

local GC = ix.gratua

local ROW_HEIGHT = 34
local PANEL_WIDTH = 300
local CROSS_GAP = 120
local SCROLL_INTERVAL = 0.11

ix.companion.overlay = ix.companion.overlay or {open = false, index = 1}

local ABILITY_KEYS = {
	heal = "cmpAbilityHeal",
	stabilise = "cmpAbilityStabilise",
	revive = "cmpAbilityRevive",
	drag = "cmpAbilityDrag",
	recharge = "cmpAbilityRecharge",
	bubble = "cmpAbilityBubble",
	barrier = "cmpAbilityBarrier",
	shock = "cmpAbilityShock"
}

local nextScan = 0

local function Deployed()
	local client = LocalPlayer()

	if (!IsValid(client)) then return nil end

	local tracked = client.ixCompanionEnt

	if (IsValid(tracked)) then return tracked end

	if (CurTime() < nextScan) then return nil end

	nextScan = CurTime() + 0.5

	for _, ent in ipairs(ents.FindByClass("gc_companion*")) do
		if (ent.isCompanion and ent.GetCompanionOwner and ent:GetCompanionOwner() == client) then
			client.ixCompanionEnt = ent

			return ent
		end
	end
end

ix.companion.GetDeployedClient = Deployed

function ix.companion.BuildEntries(item, chassis)
	local droid = Deployed()
	local entries = {}

	entries[#entries + 1] = {
		id = "toggle",
		kind = "toggle",
		sub = "DEPLOY",
		text = L("cmpToggle"),
		Status = function()
			if (droid) then
				return L("cmpStatusOut"), GC.colors.green, true
			end

			local remaining = chassis:GetRebuildRemaining(item, os.time())

			if (remaining > 0) then
				return ix.companion.FormatRemaining(remaining), GC.colors.redDim, false
			end

			return L("cmpStatusStowed"), GC.colors.amber, true
		end
	}

	for _, order in ipairs(ix.companion.orderList) do
		entries[#entries + 1] = {
			id = order.id,
			kind = "order",
			sub = order.sub,
			text = order:GetName(),
			Status = function()
				if (!droid) then
					return L("cmpStatusStowed"), GC.colors.txFaint, false
				end

				local bActive = droid:GetOrderType() == order.id

				return bActive and L("cmpStatusActive") or "",
					bActive and GC.colors.green or GC.colors.txDim, true
			end
		}
	end

	local abilityIDs = {}

	for abilityID in pairs(chassis.abilities or {}) do
		abilityIDs[#abilityIDs + 1] = abilityID
	end

	table.sort(abilityIDs)

	for _, abilityID in ipairs(abilityIDs) do
		local ability = chassis.abilities[abilityID]

		entries[#entries + 1] = {
			id = abilityID,
			kind = "ability",
			sub = "ROUTINE",
			text = L(ABILITY_KEYS[abilityID] or abilityID),
			Status = function()
				if (!droid) then
					return L("cmpStatusStowed"), GC.colors.txFaint, false
				end

				local bAllowed, reason = chassis:CanUseAbility(item, abilityID)

				if (!bAllowed) then
					return L(reason), GC.colors.redDim, false
				end

				return L("cmpPowerCost", ability.power or 0), GC.colors.amber, true
			end
		}
	end

	return entries
end

function ix.companion.RunEntry(entry)
	if (entry.kind == "toggle") then
		netstream.Start("ixCmpToggle")
	elseif (entry.kind == "order") then
		netstream.Start("ixCmpOrder", entry.id)
	elseif (entry.kind == "ability") then
		netstream.Start("ixCmpAbility", entry.id)
	end
end

local function Entries()
	local item, chassis = ix.companion.FindEquipped(LocalPlayer():GetCharacter())

	if (!item or !chassis) then return nil end

	return ix.companion.BuildEntries(item, chassis), chassis
end

function ix.companion.CloseOverlay()
	ix.companion.overlay.open = false
end

local function Toggle()
	if (ix.companion.overlay.open) then
		ix.companion.overlay.open = false
		ix.companion.overlay.entries = nil

		return
	end

	local entries = Entries()

	if (!entries) then return end

	ix.companion.overlay.entries = entries
	ix.companion.overlay.open = true
	ix.companion.overlay.index = math.Clamp(ix.companion.overlay.index, 1, 1)
end

concommand.Add("ix_companion_menu", function()
	Toggle()
end)

hook.Add("PlayerButtonDown", "ixCompanionOverlay", function(client, button)
	if (!IsFirstTimePredicted() or client != LocalPlayer()) then return end
	if (button != ix.companion.MenuKey()) then return end
	if (IsValid(ix.gui.menu) or vgui.CursorVisible()) then return end

	Toggle()
end)

hook.Add("CreateMove", "ixCompanionOverlayInput", function(cmd)
	if (!ix.companion.overlay.open) then return end

	local client = LocalPlayer()
	local entries = ix.companion.overlay.entries

	local wheel = cmd:GetMouseWheel()

	if (wheel != 0 and entries and #entries > 0) then
		if (CurTime() >= (ix.companion.overlay.nextScroll or 0)) then
			ix.companion.overlay.nextScroll = CurTime() + SCROLL_INTERVAL
			ix.companion.overlay.index = (ix.companion.overlay.index - 1 - (wheel > 0 and 1 or -1)) % #entries + 1
		end

		cmd:SetMouseWheel(0)
	end

	cmd:RemoveKey(IN_ATTACK)
	cmd:RemoveKey(IN_ATTACK2)

	local weapon = IsValid(client) and client:GetActiveWeapon()

	if (IsValid(weapon)) then
		cmd:SelectWeapon(weapon)
	end
end)

hook.Add("PlayerBindPress", "ixCompanionOverlay", function(client, bind, pressed)
	if (!ix.companion.overlay.open) then return end

	if (bind == "invnext" or bind == "invprev" or bind:find("slot")) then
		return true
	end

	if (bind == "+attack") then
		if (pressed) then
			local entries = ix.companion.overlay.entries

			if (entries and entries[ix.companion.overlay.index]) then
				local entry = entries[ix.companion.overlay.index]
				local _, _, bEnabled = entry.Status()

				if (bEnabled == false) then
					surface.PlaySound("buttons/button11.wav")
				else
					surface.PlaySound("buttons/button24.wav")
					ix.companion.RunEntry(entry)
				end
			end
		end

		return true
	end

	if (bind == "+attack2") then
		if (pressed) then
			ix.companion.overlay.open = false
		end

		return true
	end
end)

local function Shadowed(text, font, x, y, color, alignX, alignY)
	GC.DrawText(text, font, x + 1, y + 1, GC.WithAlpha(color_black, 215), alignX, alignY)
	GC.DrawText(text, font, x, y, color, alignX, alignY)
end

local function Rule(x, y, width, color, alpha)
	surface.SetDrawColor(0, 0, 0, 160)
	surface.DrawRect(x + 1, y + 1, width, 1)

	surface.SetDrawColor(color.r, color.g, color.b, alpha)
	surface.DrawRect(x, y, width, 1)
end

hook.Add("HUDPaint", "ixCompanionOverlay", function()
	if (!ix.companion.overlay.open) then return end

	local entries, chassis = Entries()

	if (!entries or #entries == 0) then
		ix.companion.overlay.open = false

		return
	end

	ix.companion.overlay.entries = entries
	ix.companion.overlay.index = math.Clamp(ix.companion.overlay.index, 1, #entries)

	local scale = GC.Scale(1)
	local rowHeight = ROW_HEIGHT * scale
	local statusX = 208 * scale
	local x = ScrW() * 0.5 + CROSS_GAP * scale
	local y = ScrH() * 0.5 - (#entries * rowHeight) * 0.5
	local accent = chassis.glowColor or GC.colors.cyan
	local selected = entries[ix.companion.overlay.index]

	Shadowed(chassis:GetName():utf8upper(), GC.GetFont("label", 17), x, y - 44 * scale,
		accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	GC.DrawTickRail(x, y - 22 * scale, statusX + 60 * scale, 8 * scale,
		GC.WithAlpha(accent, 110))

	if (selected and selected.sub) then
		GC.DrawAurText(selected.sub, GC.GetFont("aur", 10), x + statusX + 60 * scale,
			y - 44 * scale, GC.WithAlpha(accent, 170), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
	end

	local lastKind

	for i, entry in ipairs(entries) do
		local rowY = y + (i - 1) * rowHeight
		local midY = rowY + rowHeight * 0.5
		local bSelected = i == ix.companion.overlay.index
		local status, statusColor, bEnabled = entry.Status()

		if (lastKind and lastKind != entry.kind) then
			Rule(x, rowY - 1, statusX + 60 * scale, GC.colors.lineRest, 70)
		end

		lastKind = entry.kind

		if (bSelected) then
			surface.SetDrawColor(accent.r, accent.g, accent.b, 26)
			surface.DrawRect(x, rowY + 2, statusX + 60 * scale, rowHeight - 4)

			surface.SetDrawColor(0, 0, 0, 210)
			surface.DrawRect(x + 1, rowY + 3, 3 * scale, rowHeight - 6)

			surface.SetDrawColor(accent.r, accent.g, accent.b, 255)
			surface.DrawRect(x, rowY + 2, 3 * scale, rowHeight - 4)
		end

		local textColor = (bEnabled == false) and GC.colors.txFaint
			or (bSelected and GC.colors.tx or GC.colors.txDim)

		Shadowed(entry.text:utf8upper(), GC.GetFont("cond", bSelected and 16 or 15),
			x + 14 * scale, midY, textColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		if (status and status != "") then
			Shadowed(status, GC.GetFont("cond", 12), x + statusX + 56 * scale, midY,
				statusColor or GC.colors.txDim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		end
	end

	local footY = y + #entries * rowHeight + 8 * scale

	Rule(x, footY, 110 * scale, accent, 80)
	Shadowed(L("cmpOverlayHint"), GC.GetFont("cond", 11), x, footY + 6 * scale,
		GC.colors.txFaint, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	local trace = LocalPlayer():GetEyeTrace()
	local hit = trace.Entity
	local target = ix.companion.ResolveBody(hit)
	local label, labelColor = L("cmpHudNoTarget"), GC.colors.txFaint

	if (IsValid(target) and (target:IsPlayer() or target:IsNPC() or target:IsNextBot())) then
		label = target:IsPlayer() and (hook.Run("GetCharacterName", target) or target:Nick())
			or (target.PrintName or target:GetClass())
		labelColor = accent

		if (target != hit) then
			label = label.." "..L("cmpOverlayBody")
		end
	end

	Shadowed(L("cmpOverlayAt", tostring(label):utf8upper()), GC.GetFont("cond", 13),
		ScrW() * 0.5, ScrH() * 0.5 + 44 * scale, labelColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
end)

hook.Add("PlayerDeath", "ixCompanionOverlay", function()
	ix.companion.overlay.open = false
end)
