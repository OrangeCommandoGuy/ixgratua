local ix = ix
local surface = surface
local math = math
local table = table
local ents = ents
local util = util
local IsValid = IsValid
local EyePos = EyePos
local LocalPlayer = LocalPlayer
local CurTime = CurTime
local isfunction = isfunction
local isvector = isvector
local isstring = isstring
local istable = istable
local pcall = pcall
local ipairs = ipairs
local pairs = pairs
local vgui = vgui
local hook = hook
local ScrW = ScrW
local ScrH = ScrH

ix.esp = ix.esp or {}
ix.esp.types = ix.esp.types or {}

ix.esp.convar = ix.esp.convar or CreateClientConVar(
	"ix_esp",
	"1",
	true,
	false,
	"Draw screen-space markers for technical and config entities."
)

local REFRESH = 0.25
local FADE_BAND = 0.3
local OCCLUDED_ALPHA = 0.4
local INACTIVE_ALPHA = 0.55
local MAX_PUSH = 8
local HOVER_PAD = 6
local HOVER_GRAB = 10
local HOVER_TTL = 0.25

local candidates = {}
local nextRefresh = 0
local hovered = nil
local hoveredAt = 0

function ix.esp.Register(class, data)
	if (!isstring(class) or !istable(data)) then return end

	data.class = class
	data.range = math.max(64, tonumber(data.range) or 4096)
	data.rangeSqr = data.range * data.range
	data.offset = isvector(data.offset) and data.offset or Vector(0, 0, 20)
	data.accent = data.accent or "amber"

	if (!isfunction(data.OnUse)) then
		data.OnUse = nil
	end

	ix.esp.types[class] = data
	nextRefresh = 0

	return data
end

function ix.esp.Unregister(class)
	ix.esp.types[class] = nil
	nextRefresh = 0
end

function ix.esp.DefaultFilter(client)
	return client:IsAdmin() and client:GetMoveType() == MOVETYPE_NOCLIP and !client:InVehicle()
end

function ix.esp.BuildBlock(entry, lineH, gap, pad, grab)
	local label = entry.label or ""
	local half = math.max(entry.labelW or 0, entry.detailW or 0) * 0.5 + pad
	local bottom = entry.y - gap + pad

	entry.hx1, entry.hx2 = entry.ax - half, entry.ax + half
	entry.hy1 = bottom - lineH * (label != "" and 2 or 1) - pad * 2
	entry.hy2 = bottom
	entry.grab = grab

	return entry
end

function ix.esp.InBlock(entry, x, y)
	if (!istable(entry) or !entry.hx1) then return false end

	if (x >= entry.hx1 and x <= entry.hx2 and y >= entry.hy1 and y <= entry.hy2) then
		return true
	end

	local grab = entry.grab or 0

	return math.abs(x - entry.ax) <= grab and math.abs(y - entry.ay) <= grab
end

local function Resolve(value, entity)
	if (!isfunction(value)) then return value end

	local bOk, result = pcall(value, entity)

	return bOk and result or nil
end

local function IsEligible(entity, def)
	return IsValid(entity) and (def.Eligible == nil or Resolve(def.Eligible, entity) == true)
end

function ix.esp.GetHovered()
	if (!hovered or CurTime() - hoveredAt > HOVER_TTL) then return nil end
	if (!IsEligible(hovered.entity, hovered.def)) then return nil end
	if (!ix.esp.DefaultFilter(LocalPlayer())) then return nil end

	return hovered
end

local traceData = {mask = MASK_OPAQUE}

local function IsOccluded(pos, client)
	traceData.start = EyePos()
	traceData.endpos = pos
	traceData.filter = client

	local trace = util.TraceLine(traceData)
	if (!trace) then return false end

	return trace.Hit and trace.Fraction < 0.99
end

local function Refresh(client)
	local list = {}

	for class, def in pairs(ix.esp.types) do
		local filter = def.Filter or ix.esp.DefaultFilter
		local bOk, bPass = pcall(filter, client)

		if (!bOk or !bPass) then continue end

		for _, entity in ipairs(ents.FindByClass(class)) do
			if (!IsEligible(entity, def) or entity:IsDormant()) then continue end

			list[#list + 1] = {
				entity = entity,
				def = def,
				occluded = IsOccluded(entity:GetPos() + def.offset, client)
			}
		end
	end

	candidates = list
end

local function ByDepth(a, b)
	return a.dist > b.dist
end

local function DrawDiamond(x, y, r, color)
	surface.SetDrawColor(color.r, color.g, color.b, color.a)
	surface.DrawLine(x - r, y, x, y - r)
	surface.DrawLine(x, y - r, x + r, y)
	surface.DrawLine(x + r, y, x, y + r)
	surface.DrawLine(x, y + r, x - r, y)
end

local function Paint()
	hovered = nil

	if (!ix.esp.convar:GetBool()) then return end

	local GC = ix.gratua
	if (!GC) then return end

	local client = LocalPlayer()
	if (!IsValid(client)) then return end

	local now = CurTime()

	if (now >= nextRefresh) then
		nextRefresh = now + REFRESH
		Refresh(client)
	end

	if (#candidates == 0) then return end

	local eye = EyePos()
	local visible = {}

	for _, entry in ipairs(candidates) do
		local entity, def = entry.entity, entry.def
		if (!IsEligible(entity, def)) then continue end

		local pos = entity:GetPos() + def.offset
		local distSqr = eye:DistToSqr(pos)

		if (distSqr > def.rangeSqr) then continue end

		local screen = pos:ToScreen()
		if (!screen.visible) then continue end

		entry.dist = math.sqrt(distSqr)
		entry.ax = screen.x
		entry.ay = screen.y
		entry.y = screen.y
		visible[#visible + 1] = entry
	end

	if (#visible == 0) then return end

	table.sort(visible, ByDepth)

	local lineH = GC.Scale(15)
	local blockH = lineH * 2
	local colW = GC.Scale(140)
	local rows = {}

	for _, entry in ipairs(visible) do
		local col = math.floor(entry.ax / colW)
		local used = rows[col]

		if (!used) then
			used = {}
			rows[col] = used
		end

		local slot = math.Round(entry.y / blockH)

		for _ = 1, MAX_PUSH do
			if (!used[slot]) then break end

			slot = slot + 1
			entry.y = entry.y + blockH
		end

		used[slot] = true
	end

	local labelFont = GC.GetFont("disp", 15)
	local subFont = GC.GetFont("sub", 11)
	local radius = GC.Scale(4)
	local gap = GC.Scale(9)
	local pad = GC.Scale(HOVER_PAD)
	local grab = GC.Scale(HOVER_GRAB)

	surface.SetFont(labelFont)

	for _, entry in ipairs(visible) do
		local label = Resolve(entry.def.label, entry.entity)

		entry.label = isstring(label) and label or ""
		entry.labelW = entry.label != "" and surface.GetTextSize(entry.label) or 0
	end

	surface.SetFont(subFont)

	for _, entry in ipairs(visible) do
		local sub = Resolve(entry.def.sub, entry.entity)

		if (!isstring(sub) or sub == "") then
			sub = entry.entity.PrintName
		end

		local detail = math.Round(entry.dist).."u"
		if (isstring(sub) and sub != "") then
			detail = sub.." · "..detail
		end

		entry.detail = detail
		entry.detailW = surface.GetTextSize(detail)

		ix.esp.BuildBlock(entry, lineH, gap, pad, grab)
	end

	if (!vgui.CursorVisible() and ix.esp.DefaultFilter(client)) then
		local aimX, aimY = ScrW() * 0.5, ScrH() * 0.5

		for _, entry in ipairs(visible) do
			if (!entry.def.OnUse or !ix.esp.InBlock(entry, aimX, aimY)) then continue end
			if (hovered and hovered.dist <= entry.dist) then continue end

			hovered = entry
		end
	end

	hoveredAt = now

	for _, entry in ipairs(visible) do
		local def = entry.def
		local entity = entry.entity
		local bPicked = entry == hovered
		local accent = GC.accents[Resolve(def.accent, entity)] or GC.accents.amber
		local frac = entry.dist / def.range
		local alpha = 255

		if (frac > 1 - FADE_BAND) then
			alpha = 255 * math.max(0, 1 - frac) / FADE_BAND
		end

		if (entry.occluded) then
			alpha = alpha * OCCLUDED_ALPHA
		end

		local bActive = def.Active == nil or Resolve(def.Active, entity) != false
		if (!bActive) then
			alpha = alpha * INACTIVE_ALPHA
		end

		if (alpha < 4) then continue end

		local bHot = def.Highlight != nil and Resolve(def.Highlight, entity) == true
		if (bHot) then
			alpha = 255
		end

		local main = bActive and accent.main or GC.colors.txDim
		local x, y = entry.ax, entry.y - gap

		if (entry.y != entry.ay) then
			surface.SetDrawColor(main.r, main.g, main.b, alpha * 0.4)
			surface.DrawLine(entry.ax, entry.ay, x, y + gap * 0.5)
		end

		DrawDiamond(entry.ax, entry.ay, radius * (bHot and 1.8 or 1), Color(main.r, main.g, main.b, alpha))

		if (bHot or bPicked) then
			local bw, bh, t = GC.Scale(60), GC.Scale(30), math.max(1, GC.Scale(2))
			local bx, by = entry.ax, entry.y - gap - GC.Scale(6)

			surface.SetDrawColor(main.r, main.g, main.b, 235)
			surface.DrawRect(bx - bw, by - bh, GC.Scale(10), t)
			surface.DrawRect(bx - bw, by - bh, t, GC.Scale(10))

			surface.DrawRect(bx + bw - GC.Scale(10), by - bh, GC.Scale(10), t)
			surface.DrawRect(bx + bw - t, by - bh, t, GC.Scale(10))
		end

		if (entry.label != "") then
			GC.DrawText(
				entry.label,
				labelFont,
				x,
				y,
				Color(main.r, main.g, main.b, alpha),
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_BOTTOM
			)
			y = y - lineH
		end

		local dim = GC.colors.txDim
		GC.DrawText(
			entry.detail,
			subFont,
			x,
			y,
			Color(dim.r, dim.g, dim.b, alpha),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_BOTTOM
		)
	end
end

hook.Add("HUDPaint", "ixESP", Paint)

hook.Add("PlayerBindPress", "ixESPUse", function(_, bind, bPressed)
	if (!bPressed or !bind:find("+use", 1, true)) then return end

	local entry = ix.esp.GetHovered()
	if (!entry) then return end

	entry.def.OnUse(entry.entity)

	return true
end)
