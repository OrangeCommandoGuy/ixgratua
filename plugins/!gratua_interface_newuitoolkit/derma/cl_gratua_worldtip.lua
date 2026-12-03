local GC = ix.gratua

local SCALE = 0.06
local CANVAS_W = 520
local PAD_X, PAD_Y = 26, 18
local LINE_H = 40
local MAX_DIST = 640
local ENTITY_DIST = 200
local FADE_DIST = 180
local LIFT = 10
local TIP_GAP = 5
local UNITS_TO_M = 0.01905

local tipLift = 0
local NAME_GAP = 18
local RULE_T = 3

local FONT_NAME = "ixGratuaWorldTipName"
local FONT_SUB = "ixGratuaWorldTipSub"
local FONT_AUR = "ixGratuaWorldTipAur"

local function EnsureFonts()
	if (ixWorldTipFonts) then return end
	ixWorldTipFonts = true

	surface.CreateFont(FONT_NAME, {
		font = "Sofia Sans",
		size = 44,
		weight = 900,
		extended = true,
		antialias = true
	})

	surface.CreateFont(FONT_SUB, {
		font = "Sofia Sans",
		size = 26,
		weight = 600,
		extended = true,
		antialias = true
	})

	surface.CreateFont(FONT_AUR, {
		font = "Sofia Sans",
		size = 20,
		weight = 500,
		extended = true,
		antialias = true
	})
end

local function ShadowText(text, font, x, y, color, ax)
	draw.SimpleText(text, font, x + 2, y + 2, Color(0, 0, 0, (color.a or 255) * 0.85), ax, TEXT_ALIGN_TOP)
	draw.SimpleText(text, font, x, y, color, ax, TEXT_ALIGN_TOP)
end

local function WrapMarkup(text, font, maxW)
	return GC.WrapRuns(GC.ParseMarkup(text), font, maxW)
end

local FIELD_H = 26
local FIELD_GAP = 18

local function FieldLayout(fields)
	local count = #fields

	if (count == 0) then return 0, 1, 0 end

	local columns = (count > 4) and 2 or 1
	local rows = math.ceil(count / columns)

	return rows * FIELD_H, columns, rows
end

local function DottedLeader(x, y, w, color)
	if (w <= 4) then return end

	surface.SetDrawColor(color.r, color.g, color.b, color.a or 255)

	local step = 7

	for px = x, x + w - 2, step do
		surface.DrawRect(px, y, 2, 2)
	end
end

local function ShadowRuns(runs, font, x, y, color, alpha, bCenter)
	local w = GC.RunsWidth(runs, font)

	GC.DrawRuns(runs, font, bCenter and (x - w * 0.5) or x, y, color, nil, {alpha = alpha, shadow = 2})
end

local ROW = {}
ROW.__index = ROW

function ROW:SetText(text)
	self.text = tostring(text or "")

	return self
end

function ROW:GetText() return rawget(self, "text") or "" end
function ROW:SetValue(value)
	self.text = tostring(value or "")

	return self
end

function ROW:SetImportant()
	self.important = true

	return self
end

function ROW:SetBackgroundColor(color)
	self.color = color

	return self
end

function ROW:Remove() self.removed = true end
function ROW:GetTall() return 0 end
function ROW:IsMinimal() return true end
function ROW:GetLabel() return self end
function ROW:Add() return setmetatable({}, ROW) end

local ROW_IGNORED = {
	"SizeToContents",
	"SetExpensiveShadow",
	"SetFont",
	"Dock",
	"DockMargin",
	"DockPadding",
	"SetTall",
	"SetWide",
	"SetSize",
	"SetContentAlignment",
	"SetTextColor",
	"SetTextInset",
	"SetMouseInputEnabled",
	"SetCursor",
	"SetImage",
	"SetRight",
	"SetShowReset",
	"SetMinimal",
	"InvalidateLayout",
	"SetZPos",
	"SetVisible",
	"SetAlpha",
	"SetPaintBackground"
}

for _, name in ipairs(ROW_IGNORED) do
	ROW[name] = function(self) return self end
end

function ROW:GetBackgroundColor() return rawget(self, "color") end

local function Inert() return nil end

local function Absorb(tbl)
	setmetatable(tbl, {
		__index = function(t, key)
			rawset(t, key, Inert)

			return Inert
		end
	})
end

Absorb(ROW)

local COLLECTOR = {}
COLLECTOR.__index = COLLECTOR

function COLLECTOR:AddRow(id)
	local row = setmetatable({id = id}, ROW)

	self.rows[#self.rows + 1] = row
	self.byID[id] = row

	return row
end

function COLLECTOR:AddRowAfter(after, id)
	local row = setmetatable({id = id}, ROW)
	local at = #self.rows + 1

	for i = 1, #self.rows do
		if (rawget(self.rows[i], "id") == after) then
			at = i + 1
			break
		end
	end

	table.insert(self.rows, at, row)
	self.byID[id] = row

	return row
end

function COLLECTOR:GetRow(id) return self.byID[id] end
function COLLECTOR:GetEntity() return self.entity end
function COLLECTOR:GetChildren() return self.rows end
function COLLECTOR:IsMinimal() return true end
function COLLECTOR:SizeToContents() end
function COLLECTOR:SetDrawArrow() end
function COLLECTOR:Remove() end
function COLLECTOR:Add() return setmetatable({}, ROW) end

function COLLECTOR:AddHeader(item)
	local title = (item.GetName and item:GetName()) or (item.name and L(item.name)) or "—"

	self:AddRow("name"):SetText(tostring(title)):SetImportant()

	return self:GetRow("name")
end

function COLLECTOR:AddSubtitle(text)
	return self:AddRow("subtitle"):SetText(text)
end

function COLLECTOR:AddDescription(text)
	return self:AddRow("description"):SetText(text)
end

function COLLECTOR:AddKeyValue(key, value)
	local row = self:AddRow("kv_"..tostring(key))

	row.key = tostring(key or ""):utf8upper()
	row.value = tostring(value or "")

	return row
end

function COLLECTOR:AddGroupLabel()
	return setmetatable({}, ROW)
end

function COLLECTOR:AddArmorPiece(name, cur, maxd)
	local row = self:AddRow("armor_"..tostring(name))

	row.key = tostring(name or ""):utf8upper()
	row.value = string.format("%s/%s", tostring(math.Round(tonumber(cur) or 0)),
		tostring(math.Round(tonumber(maxd) or 0)))

	return row
end

function COLLECTOR:AddCardRow(id)
	return self:AddRow(id or "card")
end

function COLLECTOR:AddFooter()
	return setmetatable({}, ROW)
end

function COLLECTOR:GetWide() return CANVAS_W end
function COLLECTOR:GetTall() return 0 end

Absorb(COLLECTOR)

local target, shown, frac, closing, acquired = nil, nil, 0, 0, 0
local lines = {}

local bSuppress = true

local function OthersAllow(entity)
	bSuppress = false
	local allowed = hook.Run("ShouldPopulateEntityInfo", entity)
	bSuppress = true

	return allowed != false
end

local function IsCharacter(entity)
	return entity.GetCharacter and entity:GetCharacter() != nil
end

local HasTooltip

local function Resolve(client)
	local trace = util.TraceHull({
		start = client:GetShootPos(),
		endpos = client:GetShootPos() + client:GetAimVector() * MAX_DIST,
		filter = client,
		mask = MASK_SHOT_HULL,
		mins = Vector(-4, -4, -4),
		maxs = Vector(4, 4, 4)
	})

	local entity = trace.Entity
	if (!IsValid(entity)) then return nil end

	local owner = entity:GetNetVar("player")
	if (IsValid(owner)) then
		entity = owner
	end

	if (IsCharacter(entity)) then return entity end

	if (client:GetShootPos():Distance(entity:GetPos()) > ENTITY_DIST) then return nil end

	if (!OthersAllow(entity)) then return nil end

	return HasTooltip(entity) and entity or nil
end

local function BuildEntity(entity)
	local collector = setmetatable({rows = {}, byID = {}, entity = entity}, COLLECTOR)

	local ok, err = pcall(function()
		if (entity.OnPopulateEntityInfo) then
			entity:OnPopulateEntityInfo(collector)
		else
			hook.Run("PopulateEntityInfo", entity, collector)
		end
	end)

	if (!ok) then
		ErrorNoHalt("[gratua] tooltip populator failed for "..entity:GetClass()..": "..tostring(err))
	end

	local built = {accent = ix.gratua.colors.red, fields = {}}
	local body = {}

	for _, row in ipairs(collector.rows) do
		local text = string.Trim(rawget(row, "text") or "")
		local key = rawget(row, "key")

		if (rawget(row, "removed")) then
		elseif (key and key != "") then
			built.fields[#built.fields + 1] = {key = key, value = rawget(row, "value") or ""}
		elseif (text != "") then
			if (!built.name and (rawget(row, "important") or rawget(row, "id") == "name")) then
				built.name = string.utf8upper(text)
				built.accent = rawget(row, "color") or built.accent
			else
				body[#body + 1] = text
			end
		end
	end

	if (!built.name and #body > 0) then
		built.name = string.utf8upper(table.remove(body, 1))
	end

	if (!built.name) then return nil end

	EnsureFonts()
	surface.SetFont(FONT_NAME)
	built.nameW, built.nameH = surface.GetTextSize(built.name)

	if (#body > 0) then
		built.desc = WrapMarkup(table.concat(body, " · "), FONT_AUR, CANVAS_W - 40)

		while (#built.desc > 4) do
			table.remove(built.desc)
		end
	end

	return built
end

local memoEntity, memoResult

function HasTooltip(entity)
	if (entity == memoEntity) then return memoResult end

	memoEntity = entity
	memoResult = BuildEntity(entity) != nil

	return memoResult
end

local function Build(entity)
	lines = {}
	lines.accent = ix.gratua.colors.red

	local character = entity.GetCharacter and entity:GetCharacter()
	if (!character) then
		lines = BuildEntity(entity) or {}
		return
	end

	local faction = ix.faction.Get(entity:Team())
	local accent = faction and faction.color or ix.gratua.colors.red

	lines.accent = accent

	lines.name = string.utf8upper(tostring(hook.Run("GetCharacterName", entity) or character:GetName() or ""))
	EnsureFonts()
	surface.SetFont(FONT_NAME)
	lines.nameW, lines.nameH = surface.GetTextSize(lines.name)

	local desc = string.Trim(tostring(hook.Run("GetCharacterDescription", entity)
		or character:GetDescription() or ""))

	if (desc != "") then
		surface.SetFont(FONT_SUB)
		lines.desc = WrapMarkup(desc, FONT_AUR, CANVAS_W - 40)

		while (#lines.desc > 3) do
			table.remove(lines.desc)
		end

		if (#lines.desc == 3) then
			local line = lines.desc[3]
			local last = line[#line]

			if (last and last.text) then
				last.text = last.text.."..."
			else
				line[#line + 1] = {text = "..."}
			end
		end
	end

	if (faction and !faction.noGenDesc and Schema.genetics) then
		local parts = Schema.genetics.Describe(character, faction, entity:GetNetVar("ixMaskEquipped"))

		if (#parts > 0) then
			lines.gen = string.utf8upper(table.concat(parts, " · "))
		end
	end
end

hook.Add("CharacterRecognized", "ixGratuaWorldTip", function()
	if (IsValid(shown)) then
		Build(shown)
	end
end)

hook.Add("Think", "ixGratuaWorldTip", function()
	local client = LocalPlayer()

	if (!IsValid(client) or !client:GetCharacter()) then
		target, frac = nil, 0
		return
	end

	target = Resolve(client)

	if (shown != target) then
		closing = 1
		frac = GC.Approach(frac, 0, 13)

		if (frac <= 0.02) then
			frac, closing = 0, 0
			shown = target

			if (IsValid(shown)) then
				acquired = CurTime()
				Build(shown)
			end
		end
	else
		closing = 0
		frac = GC.Approach(frac, IsValid(shown) and 1 or 0, 9)
	end
end)

local SPEAK_DIST = 900

local function IsTalking(client)
	return client.IsSpeaking and client:IsSpeaking() or false
end

local function SignalBars(accent, alpha, size, speed, frac)
	frac = frac or 1
	speed = speed or 9

	surface.SetDrawColor(accent.r, accent.g, accent.b, alpha)

	for i = -1, 1 do
		local bh = size * (0.3 + 0.7 * math.abs(math.sin(CurTime() * speed + i * 0.7))) * frac
		surface.DrawRect(i * size * 0.52 - size * 0.13, -bh * 0.5, size * 0.26, bh)
	end
end

ix.gratua.DrawSignalBars = SignalBars

local function RecordBarsMask(pos, ang, scale, size)
	local halfW, halfH = size * 0.65, size * 0.5

	ix.shadermask.Record(pos, ang, scale, -halfW, -halfH, halfW * 2, halfH * 2, true)
end

local function DrawSpeaking(client, ang)
	for _, other in ipairs(player.GetAll()) do
		if (other != client and IsValid(other) and other != shown and IsTalking(other)
			and other:GetCharacter()) then

			local pos = other:GetPos() + Vector(0, 0, other:OBBMaxs().z + LIFT)
			local dist = client:GetShootPos():Distance(pos)

			if (dist <= SPEAK_DIST) then
				local a = math.Clamp((SPEAK_DIST - dist) / 250, 0, 1)
				local faction = ix.faction.Get(other:Team())
				local accent = faction and faction.color or GC.colors.red

				cam.Start3D2D(pos, ang, SCALE)
				cam.IgnoreZ(true)
				SignalBars(accent, 235 * a, 24, 9)
				cam.IgnoreZ(false)
				cam.End3D2D()

				RecordBarsMask(pos, ang, SCALE, 24)
			end
		end
	end
end

hook.Add("PostDrawTranslucentRenderables", "ixGratuaWorldTip", function(bSkybox)
	if (bSkybox) then return end

	local client = LocalPlayer()

	if (!IsValid(client) or !client:GetCharacter()) then return end

	EnsureFonts()

	local speakAng = client:EyeAngles()
	speakAng:RotateAroundAxis(speakAng:Forward(), 90)
	speakAng:RotateAroundAxis(speakAng:Right(), 90)

	DrawSpeaking(client, speakAng)

	if (frac <= 0.01 or !IsValid(shown)) then return end

	local pos = shown:GetPos() + Vector(0, 0, shown:OBBMaxs().z + LIFT)

	local msgTop = GC.GetHeadMessageTop and GC.GetHeadMessageTop(shown)
	local want = msgTop and math.max(0, msgTop + TIP_GAP - pos.z) or 0

	tipLift = math.Approach(tipLift, want, FrameTime() * math.max(60, math.abs(want - tipLift) * 6))
	pos.z = pos.z + tipLift

	local dist = client:GetShootPos():Distance(pos)
	local reach = IsCharacter(shown) and MAX_DIST or ENTITY_DIST

	if (dist > reach) then return end

	local a = frac * math.Clamp((reach - dist) / math.min(FADE_DIST, reach * 0.5), 0, 1)

	if (a <= 0.01) then return end

	local bPlayer = shown:IsPlayer()
	local bDown = bPlayer and shown:GetNetVar("ixDownAnim") != nil
	local bTalking = bPlayer and IsTalking(shown)
	local accent = bDown and GC.colors.red or (lines.accent or GC.colors.red)

	local ang = client:EyeAngles()
	ang:RotateAroundAxis(ang:Forward(), 90)
	ang:RotateAroundAxis(ang:Right(), 90)

	local ease = 1 - (1 - frac) ^ 3
	local rise = (closing > 0) and ((1 - frac) * -26) or ((1 - ease) * 40)
	local rate = bDown and 7 or 2.4
	local pulse = 0.72 + 0.28 * math.abs(math.sin(CurTime() * rate))

	local flash = math.Clamp(1 - (CurTime() - acquired) / 0.35, 0, 1)

	cam.Start3D2D(pos, ang, SCALE)
	cam.IgnoreZ(true)

	local w = CANVAS_W
	local half = w * 0.5
	local nameH = lines.nameH or LINE_H
	local body = nameH + NAME_GAP + (lines.gen and 28 or 0)
	local y = -PAD_Y - rise - body
	local boxTop = y - 4
	local ruleY = boxTop - RULE_T - NAME_GAP
	local ruleW = half * ((closing > 0) and frac * frac or ease)

	surface.SetDrawColor(accent.r, accent.g, accent.b, 235 * a)
	surface.DrawRect(-ruleW, ruleY, ruleW * 2, RULE_T)

	surface.SetDrawColor(accent.r, accent.g, accent.b, 90 * a)
	for i = 1, 5 do
		local tx = (i / 5) * ruleW
		local th = 5 + (i % 2) * 4
		surface.DrawRect(tx - 1, ruleY - th, 2, th)
		surface.DrawRect(-tx - 1, ruleY - th, 2, th)
	end

	local capA = math.min(255, 200 * pulse + 255 * flash)
	surface.SetDrawColor(255, 255, 255, capA * a)
	surface.DrawRect(-ruleW, ruleY - 4, 3, 18)
	surface.DrawRect(ruleW - 3, ruleY - 4, 3, 18)

	if (closing <= 0 and ruleW > 4) then
		local sweep = ((CurTime() * 0.6) % 1) * 2 - 1
		surface.SetDrawColor(255, 255, 255, 110 * a)
		surface.DrawRect(sweep * ruleW - 12, ruleY, 24, RULE_T)
	end

	ShadowText(lines.name or "", FONT_NAME, 0, y,
		Color(accent.r, accent.g, accent.b, 255 * a), TEXT_ALIGN_CENTER)

	local nameW = math.min(half - 10, (lines.nameW or 120) * 0.5 + 26)
	local bx = nameW + (1 - ease) * 70
	local by0, by1 = boxTop, y + nameH + 4
	local bl = 12

	surface.SetDrawColor(accent.r, accent.g, accent.b, 200 * a)
	for _, sx in ipairs({-1, 1}) do
		surface.DrawRect(sx * bx - (sx < 0 and 0 or 2), by0, 2, by1 - by0)
		surface.DrawRect(sx < 0 and sx * bx or sx * bx - bl, by0, bl, 2)
		surface.DrawRect(sx < 0 and sx * bx or sx * bx - bl, by1 - 2, bl, 2)
	end

	if (lines.gen) then
		ShadowText(lines.gen, FONT_SUB, 0, y + nameH + NAME_GAP,
			Color(GC.colors.txDim.r, GC.colors.txDim.g, GC.colors.txDim.b, 235 * a), TEXT_ALIGN_CENTER)
	end

	if (lines.desc) then
		local dy = y + body + 6
		local descColor = Color(GC.colors.txFaint.r, GC.colors.txFaint.g, GC.colors.txFaint.b)

		for i = 1, #lines.desc do
			ShadowRuns(lines.desc[i], FONT_AUR, 0, dy, descColor, 215 * a, true)
			dy = dy + 24
		end

		body = body + #lines.desc * 24 + 6
	end

	if (lines.fields and #lines.fields > 0) then
		local fieldsH, columns, rowCount = FieldLayout(lines.fields)
		local colW = (columns == 2) and (CANVAS_W * 0.5 - FIELD_GAP) or (CANVAS_W - FIELD_GAP * 2)
		local originX = -(columns * colW + (columns - 1) * FIELD_GAP) * 0.5
		local top = y + body + 8

		local keyColor = GC.WithAlpha(GC.colors.txDim, 235 * a)
		local valColor = GC.WithAlpha(GC.colors.amber, 245 * a)
		local dotColor = GC.WithAlpha(GC.colors.txFaint, 150 * a)

		for i, field in ipairs(lines.fields) do
			local col = math.floor((i - 1) / rowCount)
			local row = (i - 1) % rowCount
			local fx = originX + col * (colW + FIELD_GAP)
			local fy = top + row * FIELD_H

			ShadowText(field.key, FONT_AUR, fx, fy, keyColor, TEXT_ALIGN_LEFT)
			ShadowText(field.value, FONT_AUR, fx + colW, fy, valColor, TEXT_ALIGN_RIGHT)

			surface.SetFont(FONT_AUR)
			local kw = surface.GetTextSize(field.key)
			local vw = surface.GetTextSize(field.value)

			DottedLeader(fx + kw + 8, fy + 14, colW - kw - vw - 16, dotColor)
		end

		body = body + fieldsH + 8
	end

	if (bTalking) then
		surface.SetDrawColor(accent.r, accent.g, accent.b, 235 * a)
		for i = 0, 2 do
			local bh = 6 + 12 * math.abs(math.sin(CurTime() * 9 + i * 0.7))
			surface.DrawRect(-half + 14 + i * 9, y + 20 - bh * 0.5, 5, bh)
		end
	end

	ShadowText(string.format("%.1f", dist * UNITS_TO_M)..L("gcMetreSuffix"), FONT_AUR,
		half - 8, ruleY - 30, Color(accent.r, accent.g, accent.b, 120 * a), TEXT_ALIGN_RIGHT)

	if (bDown) then
		ShadowText(L("gcWorldTipDown"), FONT_SUB, 0, y + body + 16,
			Color(255, 90, 80, 255 * a * pulse), TEXT_ALIGN_CENTER)
	end

	local stemH = 20 * ease
	surface.SetDrawColor(accent.r, accent.g, accent.b, 150 * a)
	surface.DrawRect(-1, y + body + 12, 2, stemH)

	if (stemH > 6) then
		local ty = y + body + 12 + stemH
		surface.SetDrawColor(accent.r, accent.g, accent.b, 220 * a)
		for i = 0, 5 do
			surface.DrawRect(-6 + i, ty + i, 2, 2)
			surface.DrawRect(5 - i, ty + i, 2, 2)
		end
	end

	cam.IgnoreZ(false)
	cam.End3D2D()

	local maskX = -math.max(half, bx + 2)
	local maskTop = ruleY - 34
	local maskBottom = y + body + 22 + stemH

	if (bDown) then
		maskBottom = math.max(maskBottom, y + body + 52)
	end

	ix.shadermask.Record(pos, ang, SCALE, maskX, maskTop, maskX * -2, maskBottom - maskTop, true)
end)

hook.Add("ShouldPopulateEntityInfo", "ixGratuaWorldTip", function(entity)
	if (!bSuppress or !IsValid(entity)) then return end

	return false
end)

function ix.gratua.BuildWorldTipFor(entity)
	if (!IsValid(entity)) then return nil end

	local saved = lines
	Build(entity)
	local built = lines
	lines = saved

	return built
end

function ix.gratua.GetWorldTipTarget()
	return IsValid(target) and target or nil
end

hook.Add("LoadFonts", "ixGratuaHeadMessageFont", function()
	surface.CreateFont("ixTypingIndicator", {
		font = "Sofia Sans",
		size = 42,
		weight = 900,
		extended = true,
		antialias = true
	})
end)

local function InstallTypingOverride()
	local typing = ix.plugin.list["typing"]
	if (!typing or !isfunction(typing.GetTypingIndicatorPosition)) then return false end

	function typing:PostDrawTranslucentRenderables()
		local client = LocalPlayer()

		if (!IsValid(client)) then return end

		local position = client:GetPos()

		for _, v in ipairs(player.GetAll()) do
			if (v != client and IsValid(v) and v:Alive() and v.ixChatClassText and v.ixChatClassRange) then
				local moveType = v:GetMoveType()
				local distance = v:GetPos():DistToSqr(position)

				if ((moveType == MOVETYPE_WALK or moveType == MOVETYPE_NONE) and distance < v.ixChatClassRange) then
					local range = v.ixChatClassRange
					local bAnimation = !ix.option.Get("disableAnimations", false)
					local fraction = 1
					local bSkip = false

					if (bAnimation and v.ixChatClassTween) then
						local bComplete = v.ixChatClassTween:update(FrameTime())

						if (bComplete and !v.ixChatStarted) then
							v.ixChatClassText = nil
							v.ixChatClassRange = nil
							bSkip = true
						end

						fraction = v.ixChatClassAnimation or 1
					end

					if (!bSkip) then
						local faction = ix.faction.Get(v:Team())
						local accent = faction and faction.color or GC.colors.red
						local alpha = bAnimation and ((1 - math.min(distance, range) / range) * 255 * fraction) or 255

						local angle = EyeAngles()
						angle:RotateAroundAxis(angle:Forward(), 90)
						angle:RotateAroundAxis(angle:Right(), 90)

						local barsPos, barsAng = self:GetTypingIndicatorPosition(v), Angle(0, angle.y, 90)

						cam.Start3D2D(barsPos, barsAng, 0.05)
						cam.IgnoreZ(true)
						SignalBars(accent, alpha, 20, 7, fraction)
						cam.IgnoreZ(false)
						cam.End3D2D()

						RecordBarsMask(barsPos, barsAng, 0.05, 20)
					end
				end
			end
		end
	end

	local cache = HOOKS_CACHE and HOOKS_CACHE["PostDrawTranslucentRenderables"]
	if (istable(cache)) then
		for i = 1, #cache do
			if (cache[i][1] == typing) then
				cache[i][2] = typing.PostDrawTranslucentRenderables
			end
		end
	end

	return true
end

hook.Add("InitializedPlugins", "ixGratuaHeadMessages", InstallTypingOverride)

InstallTypingOverride()
