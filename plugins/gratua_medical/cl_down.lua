local PLUGIN = PLUGIN

local GC = ix.gratua

local pulse = 0

local function DrawBar(x, y, w, h, frac, color)
	GC.DrawNotchedRect(x, y, w, h, GC.colors.well, GC.Notch(GC.Scale(4)))

	if (frac > 0) then
		GC.DrawNotchedRect(x + GC.Scale(3), y + GC.Scale(3),
			math.max((w - GC.Scale(6)) * math.Clamp(frac, 0, 1), 1), h - GC.Scale(6),
			color, GC.Notch(GC.Scale(3)))
	end

	GC.DrawNotchedBorder(x, y, w, h, GC.colors.redLine, GC.Scale(1), GC.Notch(GC.Scale(4)))
end

local function KeyFor(bind, fallback)
	local key = input.LookupBinding(bind)

	return key and key:upper() or fallback
end

local SELF_REVIVE_RESCAN = 0.5

local function GetSelfReviveName()
	if (CurTime() < (ix.medical.selfReviveNext or 0)) then
		return ix.medical.selfReviveItem
	end

	ix.medical.selfReviveNext = CurTime() + SELF_REVIVE_RESCAN
	ix.medical.selfReviveItem = nil

	local character = LocalPlayer():GetCharacter()
	local inventory = character and character:GetInventory()
	if (!inventory) then
		return
	end

	for _, item in pairs(inventory:GetItems()) do
		if (item.selfRevive) then
			ix.medical.selfReviveItem = item:GetName()

			break
		end
	end

	return ix.medical.selfReviveItem
end

local function DrawDownedSelf(client, character)
	local cfg = ix.medical.GetDownConfig()
	local w, h = ScrW(), ScrH()
	local frac = ix.medical.GetDownFraction(character:GetDowned(), CurTime(), cfg)
	local glow = 0.55 + 0.45 * math.sin(pulse * math.pi)

	local barW, barH = GC.Scale(420), GC.Scale(22)
	local bx = (w - barW) * 0.5
	local by = h - GC.Scale(150)

	GC.DrawText(L("downTitle"), GC.GetFont("disp", 30), w * 0.5, by - GC.Scale(52),
		GC.WithAlpha(GC.colors.redHot, 170 + 85 * glow), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

	GC.DrawText(L("downSubtitle"), GC.GetFont("body", 15), w * 0.5, by - GC.Scale(20),
		GC.colors.txDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

	DrawBar(bx, by, barW, barH, frac, GC.colors.red)

	local y = by + barH + GC.Scale(12)
	local revived = client:GetLocalVar("ixRevivedProgress")
	local selfProgress = client:GetLocalVar("ixSelfReviveProgress")

	if (revived) then
		DrawBar(bx, y, barW, GC.Scale(14), revived, GC.colors.green)

		y = y + GC.Scale(26)
	end

	if (selfProgress) then
		GC.DrawText(L("downSelfReviving"), GC.GetFont("body", 15), w * 0.5, y,
			GC.colors.amber, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

		y = y + GC.Scale(20)
		DrawBar(bx, y, barW, GC.Scale(14), selfProgress, GC.colors.amber)

		return
	end

	local itemName = GetSelfReviveName()
	if (itemName) then
		GC.DrawText(L("downSelfRevivePrompt", KeyFor("+reload", "R"), itemName),
			GC.GetFont("body", 15), w * 0.5, y, GC.colors.txDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
	end
end

local function DrawReviveTarget(client)
	local target = client:GetEyeTrace().Entity
	if (!IsValid(target) or !target:IsPlayer() or target == client) then
		return
	end

	local character = target:GetCharacter()
	if (!character or character:GetDowned() <= ix.medical.DOWN_NONE) then
		return
	end

	local cfg = ix.medical.GetDownConfig()
	if (!ix.medical.IsInReviveRange(client:GetPos():DistToSqr(target:GetPos()), cfg)) then
		return
	end

	local w, h = ScrW(), ScrH()
	local progress = client:GetLocalVar("ixReviveProgress")
	local barW = GC.Scale(320)
	local bx = (w - barW) * 0.5
	local y = h * 0.58

	if (progress) then
		GC.DrawText(L("downReviveProgress", character:GetName()), GC.GetFont("body", 16),
			w * 0.5, y, GC.colors.green, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

		DrawBar(bx, y + GC.Scale(22), barW, GC.Scale(16), progress, GC.colors.green)

		return
	end

	GC.DrawText(L("downRevivePrompt", KeyFor("+use", "E"), character:GetName()),
		GC.GetFont("body", 16), w * 0.5, y, GC.colors.txDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
end

function PLUGIN:HUDPaint()
	local client = LocalPlayer()
	if (!IsValid(client) or !client:Alive()) then
		return
	end

	local character = client:GetCharacter()
	if (!character) then
		return
	end

	pulse = (pulse + FrameTime()) % 2

	if (character:GetDowned() > ix.medical.DOWN_NONE) then
		return DrawDownedSelf(client, character)
	end

	DrawReviveTarget(client)
end

function PLUGIN:PlayerBindPress(client, bind, bPressed)
	if (!bind:find("+reload")) then
		return
	end

	local character = client:GetCharacter()
	if (!character or character:GetDowned() <= ix.medical.DOWN_NONE) then
		return
	end

	netstream.Start("ixMedicalSelfRevive", bPressed)

	return true
end

netstream.Hook("ixMedicalDown", function(deadline)
	ix.medical.selfReviveItem = nil
	ix.medical.selfReviveNext = 0
end)
