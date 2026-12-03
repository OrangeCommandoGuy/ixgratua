local GC = ix.gratua

local function Ss(px) return GC.Scale(px) end

local PANEL = {}

function PANEL:Init()
	if (IsValid(ix.gui.dossier)) then
		ix.gui.dossier:Remove()
	end

	ix.gui.dossier = self

	self.anim = 0
	self.accent = ix.gratua.colors.red

	self:SetSize(Ss(760), Ss(560))
	self:Center()
	self:MakePopup()
	self:SetKeyboardInputEnabled(true)

	self.head = self:Add("ixGratuaSectionHead")
	self.head:Dock(TOP)
	self.head:SetTall(Ss(58))
	ix.gratua.DockMargin(self.head, 24, 22, 24, 14)

	self.close = self:Add("ixGratuaButton")
	self.close:SetActiveText(L("gcClose"))
	self.close:Dock(BOTTOM)
	self.close:SetTall(Ss(46))
	ix.gratua.DockMargin(self.close, 24, 12, 24, 20)
	self.close.DoClick = function() self:Remove() end

	self.body = self:Add("ixGratuaScroll")
	self.body:Dock(FILL)
	ix.gratua.DockMargin(self.body, 24, 0, 20, 0)
end

function PANEL:SetCharacter(character, client)
	if (!character) then return end

	self.character = character

	local faction = ix.faction.indices[character:GetFaction() or 0]
	self.accent = faction and faction.color or ix.gratua.colors.red

	local name = tostring(character:GetName() or "")
	self.head:SetData(string.utf8upper(name), ix.gratua.Codeify(name, 18), faction and L(faction.name) or "")

	local parts = Schema.genetics and Schema.genetics.Describe(
		character,
		faction or {},
		IsValid(client) and client:GetNetVar("ixMaskEquipped")
	) or {}

	if (#parts > 0) then
		local gen = self.body:Add("ixGratuaLabel")
		gen:SetPreset("sub")
		gen:SetTextSize(15)
		gen:SetText(string.utf8upper(table.concat(parts, " · ")))
		gen:Dock(TOP)
		gen:SetTall(Ss(26))
		ix.gratua.DockMargin(gen, 0, 0, 8, 14)
	end

	local text = string.Trim(character:GetDescription() or "")

	if (text == "") then
		text = L("gcDossierEmpty")
	end

	local font = ix.gratua.GetFont("body", 19)
	local body = self.body:Add("EditablePanel")
	body:Dock(TOP)
	ix.gratua.DockMargin(body, 0, 0, 8, 8)

	body.PerformLayout = function(s, w)
		s.lines = ix.gratua.WrapText(text, font, w - Ss(28))
		s:SetTall(#s.lines * Ss(26) + Ss(28))
	end

	body.Paint = function(s, w, h)
		local c = GC.colors

		GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(c.ink, 150), GC.Notch(Ss(10), "tr bl"))

		surface.SetDrawColor(GC.WithAlpha(self.accent, 190))
		surface.DrawRect(0, 0, math.max(1, Ss(2)), h)

		local y = Ss(14)

		for i = 1, #(s.lines or {}) do
			GC.DrawText(s.lines[i], font, Ss(16), y, c.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
			y = y + Ss(26)
		end
	end

	body:InvalidateLayout(true)
end

function PANEL:Paint(w, h)
	self.anim = GC.Approach(self.anim, 1, 9)

	local a = self.anim
	local c = GC.colors
	local notch = GC.Notch(Ss(18), "tr bl")

	Derma_DrawBackgroundBlur(self, self.blurStart or CurTime())

	GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(c.bg1, 246 * a), notch)
	GC.DrawNotchedGradient(0, 0, w, h, GC.WithAlpha(c.ink, 120 * a), notch)
	GC.DrawNotchedScanlines(0, 0, w, h, notch, 10)

	surface.SetDrawColor(GC.WithAlpha(self.accent, 235 * a))
	surface.DrawRect(0, 0, w * a, math.max(1, Ss(3)))

	GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(c.redLine, 255 * a), math.max(1, Ss(1)), notch)
	GC.DrawBrackets(0, 0, w, h, Ss(26), math.max(1, Ss(2)), GC.WithAlpha(self.accent, 220 * a), "all", Ss(-2))
end

function PANEL:OnKeyCodePressed(key)
	if (key == KEY_ESCAPE) then
		self:Remove()
		return true
	end
end

function PANEL:OnRemove()
	if (ix.gui.dossier == self) then
		ix.gui.dossier = nil
	end
end

vgui.Register("ixGratuaDossier", PANEL, "EditablePanel")

local DOSSIER_KEY = KEY_E

local function CanOpenDossier(client)
	if (!IsValid(client) or !client:GetCharacter()) then return false end

	if (client:GetLocalVar("ixReviveProgress") or client:GetLocalVar("ixRevivedProgress")
		or client:GetLocalVar("ixSelfReviveProgress") or client:GetNetVar("ixDownAnim")) then
		return false
	end

	if (vgui.CursorVisible() or IsValid(ix.gui.menu) or IsValid(ix.gui.characterMenu)) then
		return false
	end

	return true
end

hook.Add("PlayerButtonDown", "ixGratuaDossierKey", function(_, button)
	if (!IsFirstTimePredicted() or button != DOSSIER_KEY) then return end

	if (IsValid(ix.gui.dossier)) then
		ix.gui.dossier:Remove()

		return
	end

	local client = LocalPlayer()

	if (!CanOpenDossier(client)) then return end

	local target = ix.gratua.GetWorldTipTarget and ix.gratua.GetWorldTipTarget()

	if (!IsValid(target)) then
		local info = ix.gui.entityInfo
		target = IsValid(info) and info:GetEntity()
	end

	if (!IsValid(target) or !target.GetCharacter) then return end

	local character = target:GetCharacter()

	if (character) then
		ix.gratua.OpenDossier(character, target)
	end
end)

function ix.gratua.OpenDossier(character, client)
	if (!character) then return end

	local panel = vgui.Create("ixGratuaDossier")
	panel.blurStart = CurTime()
	panel:SetCharacter(character, client)

	return panel
end
