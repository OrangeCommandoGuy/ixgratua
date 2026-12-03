ix.gratua = ix.gratua or {}

local SOURCES = {
	ic = [[<svg viewBox="0 0 24 24"><path fill="#fff"
		d="M3 4 h18 a1 1 0 0 1 1 1 v11 a1 1 0 0 1 -1 1 h-9 l-5 4 v-4 h-4 a1 1 0 0 1 -1 -1 v-11 a1 1 0 0 1 1 -1 z"/></svg>]],

	ooc = [[<svg viewBox="0 0 24 24"><g fill="none" stroke="#fff" stroke-width="2">
		<circle cx="12" cy="12" r="9"/><ellipse cx="12" cy="12" rx="4.2" ry="9"/><path d="M3 12 H21"/></g></svg>]],

	looc = [[<svg viewBox="0 0 24 24"><g fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round">
		<path d="M7.5 4 L4.5 7 V17 L7.5 20"/><path d="M16.5 4 L19.5 7 V17 L16.5 20"/></g>
		<circle cx="12" cy="12" r="2" fill="#fff"/></svg>]],

	me = [[<svg viewBox="0 0 24 24"><g fill="#fff"><circle cx="12" cy="6.5" r="3.6"/>
		<path d="M12 11.5 C7.6 11.5 4.6 14.5 4.6 18.6 V21 H19.4 V18.6 C19.4 14.5 16.4 11.5 12 11.5 Z"/></g></svg>]],

	it = [[<svg viewBox="0 0 24 24"><g fill="none" stroke="#fff" stroke-width="2">
		<path d="M2 12 C5 6.5 8.6 4 12 4 C15.4 4 19 6.5 22 12 C19 17.5 15.4 20 12 20 C8.6 20 5 17.5 2 12 Z"/></g>
		<circle cx="12" cy="12" r="3.3" fill="#fff"/></svg>]],

	yell = [[<svg viewBox="0 0 24 24"><path fill="#fff" d="M3 9 H7 L15 4 V20 L7 15 H3 Z"/>
		<g fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round">
		<path d="M18 8.4 C19.7 10 19.7 14 18 15.6"/><path d="M20.6 5.8 C23.3 9 23.3 15 20.6 18.2"/></g></svg>]],

	whisper = [[<svg viewBox="0 0 24 24"><path fill="none" stroke="#fff" stroke-width="2" stroke-linejoin="round"
		d="M4 5 h16 a1 1 0 0 1 1 1 v9 a1 1 0 0 1 -1 1 h-8 l-4 3.5 v-3.5 h-4 a1 1 0 0 1 -1 -1 v-9 a1 1 0 0 1 1 -1 z"/>
		<g fill="#fff"><circle cx="8.4" cy="10.6" r="1.3"/><circle cx="12" cy="10.6" r="1.3"/>
		<circle cx="15.6" cy="10.6" r="1.3"/></g></svg>]],

	pm = [[<svg viewBox="0 0 24 24"><g fill="none" stroke="#fff" stroke-width="2" stroke-linejoin="round">
		<rect x="2.5" y="5" width="19" height="14" rx="2"/><path d="M3.2 7 L12 13.6 L20.8 7"/></g></svg>]],

	clan = [[<svg viewBox="0 0 24 24"><path fill="#fff"
		d="M12 2 L21 5.5 V12 C21 17 17 20.8 12 22 C7 20.8 3 17 3 12 V5.5 Z"/></svg>]],

	radio = [[<svg viewBox="0 0 24 24"><g fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round">
		<path d="M6.4 6.4 C3.4 9.4 3.4 14.6 6.4 17.6"/><path d="M17.6 6.4 C20.6 9.4 20.6 14.6 17.6 17.6"/>
		<path d="M9.6 9.6 C8.1 11.1 8.1 12.9 9.6 14.4"/><path d="M14.4 9.6 C15.9 11.1 15.9 12.9 14.4 14.4"/></g>
		<circle cx="12" cy="12" r="2.2" fill="#fff"/></svg>]],

	broadcast = [[<svg viewBox="0 0 24 24"><g fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round">
		<path d="M5 3.6 C1.9 7 1.9 13 5 16.4"/><path d="M19 3.6 C22.1 7 22.1 13 19 16.4"/>
		<path d="M8.6 6.6 C6.9 8.7 6.9 11.3 8.6 13.4"/><path d="M15.4 6.6 C17.1 8.7 17.1 11.3 15.4 13.4"/></g>
		<circle cx="12" cy="10" r="2" fill="#fff"/>
		<path fill="#fff" d="M10.7 12 h2.6 L15 21.5 h-2.3 L12 17.8 L11.3 21.5 H9 Z"/></svg>]],

	system = [[<svg viewBox="0 0 24 24"><g fill="none" stroke="#fff" stroke-width="2" stroke-linejoin="round">
		<path d="M12 1.8 L22.2 12 L12 22.2 L1.8 12 Z"/><path d="M12 7 V13.2" stroke-linecap="round"/></g>
		<circle cx="12" cy="16.9" r="1.4" fill="#fff"/></svg>]],

	roll = [[<svg viewBox="0 0 24 24"><rect x="3" y="3" width="18" height="18" rx="3.5"
		fill="none" stroke="#fff" stroke-width="2"/><g fill="#fff"><circle cx="8.4" cy="8.4" r="1.6"/>
		<circle cx="15.6" cy="8.4" r="1.6"/><circle cx="12" cy="12" r="1.6"/>
		<circle cx="8.4" cy="15.6" r="1.6"/><circle cx="15.6" cy="15.6" r="1.6"/></g></svg>]],

	request = [[<svg viewBox="0 0 24 24"><path fill="#fff"
		d="M12 2.4 A2 2 0 0 1 14 4.4 V5.1 C16.9 6.1 18.4 8.7 18.4 12 V16.2 L20.8 18.6 V19.6 H3.2 V18.6 L5.6 16.2
		V12 C5.6 8.7 7.1 6.1 10 5.1 V4.4 A2 2 0 0 1 12 2.4 Z"/>
		<path fill="#fff" d="M9.7 20.7 H14.3 C14.3 22 13.3 23 12 23 C10.7 23 9.7 22 9.7 20.7 Z"/></svg>]],

	connect = [[<svg viewBox="0 0 24 24"><g fill="none" stroke="#fff" stroke-width="2"
		stroke-linecap="round" stroke-linejoin="round"><path d="M14 4 H19 A1 1 0 0 1 20 5 V19 A1 1 0 0 1 19 20 H14"/>
		<path d="M4 12 H14.5"/><path d="M11 8.5 L14.5 12 L11 15.5"/></g></svg>]],

	disconnect = [[<svg viewBox="0 0 24 24"><g fill="none" stroke="#fff" stroke-width="2"
		stroke-linecap="round" stroke-linejoin="round"><path d="M10 4 H5 A1 1 0 0 0 4 5 V19 A1 1 0 0 0 5 20 H10"/>
		<path d="M20 12 H9.5"/><path d="M16.5 8.5 L20 12 L16.5 15.5"/></g></svg>]],

	info = [[<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9.2" fill="none" stroke="#fff" stroke-width="2"/>
		<circle cx="12" cy="7.6" r="1.4" fill="#fff"/>
		<path d="M12 10.8 V17" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round"/></svg>]],

	medal = [[<svg viewBox="0 0 24 24"><path fill="#fff" d="M7 2 H10 L13 9 H10 Z"/>
		<path fill="#fff" d="M17 2 H14 L11 9 H14 Z"/>
		<circle cx="12" cy="15.5" r="6.2" fill="none" stroke="#fff" stroke-width="2"/>
		<circle cx="12" cy="15.5" r="2.4" fill="#fff"/></svg>]],

	staff = [[<svg viewBox="0 0 24 24"><g fill="#fff"><circle cx="12" cy="6.2" r="3.4"/>
		<path d="M12 11 C8 11 5 13.8 5 17.8 V21 H19 V17.8 C19 13.8 16 11 12 11 Z"/></g>
</svg>]],

	dot = [[<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="4.5" fill="#fff"/></svg>]]
}

local FROM_MATERIAL = {
	["willardnetworks/chat/pm_icon"] = "pm",
	["willardnetworks/chat/broadcast_icon"] = "broadcast",
	["willardnetworks/chat/connected_icon"] = "connect",
	["willardnetworks/chat/disconnected_icon"] = "disconnect",
	["icon16/information"] = "info",
	["icon16/medal_gold_3"] = "medal",
	["icon16/rosette"] = "medal",
	["icon16/user_suit"] = "staff",
	["icon16/user_red"] = "staff",
	["icon16/user"] = "me",
	["icon16/comment"] = "ic",
	["icon16/sound"] = "radio"
}

local set

function ix.gratua.Icons()
	if (set) then return set end
	if (!tinysvg or !tinysvg.NewIconSet) then return nil end

	set = tinysvg.NewIconSet("gratua", SOURCES)

	return set
end

function ix.gratua.IconKeyForMaterial(material)
	if (!material) then return nil end

	local name = isstring(material) and material or material:GetName()
	if (!name) then return nil end

	return FROM_MATERIAL[name] or FROM_MATERIAL[string.StripExtension(name)]
end

function ix.gratua.HasIcon(key)
	return key != nil and SOURCES[key] != nil
end

local OVERSAMPLE = 2
local RASTER_OPTS = {supersample = 4}

local warmedSizes, pendingSizes = {}, {}

function ix.gratua.DrawIcon(key, x, y, size, color, alpha)
	local icons = ix.gratua.Icons()
	if (!icons or !SOURCES[key]) then return false end

	local doc = icons:Doc(key)
	if (!doc) then return false end

	color = color or color_white
	alpha = alpha or 1

	local raster = math.max(16, math.floor(size * OVERSAMPLE))

	if (!warmedSizes[raster]) then
		pendingSizes[raster] = true
		doc:Render(x, y, size, size, {tint = color, alpha = alpha})

		return true
	end

	local mat = doc:Prewarm(raster, raster, RASTER_OPTS)
	if (!mat) then
		doc:Render(x, y, size, size, {tint = color, alpha = alpha})
		return true
	end

	local a = alpha * (color.a or 255) / 255
		* (surface.GetAlphaMultiplier and surface.GetAlphaMultiplier() or 1)
	if (a <= 0) then return true end

	surface.SetMaterial(mat)
	surface.SetDrawColor(color.r * a, color.g * a, color.b * a, 255 * a)
	render.OverrideBlend(true, BLEND_ONE, BLEND_ONE_MINUS_SRC_ALPHA, BLENDFUNC_ADD)
	surface.DrawTexturedRect(x, y, size, size)
	render.OverrideBlend(false)

	return true
end

local WARM_SIZES = {32, 48, 64}
local warmed = false

function ix.gratua.WarmIcons()
	local icons = ix.gratua.Icons()
	if (!icons) then return 0 end

	local sizes = {}

	for _, size in ipairs(WARM_SIZES) do
		sizes[size] = true
	end
	for size in pairs(pendingSizes) do
		sizes[size] = true
	end

	local count = 0

	for key in pairs(SOURCES) do
		local doc = icons:Doc(key)
		if (doc) then
			for size in pairs(sizes) do
				if (doc:Prewarm(size, size, RASTER_OPTS)) then
					count = count + 1
				end
			end
		end
	end

	if (count > 0) then
		for size in pairs(sizes) do
			warmedSizes[size] = true
		end
		pendingSizes = {}
	end

	return count
end

hook.Add("Think", "ixGratuaIconsWarm", function()
	local icons = ix.gratua.Icons()
	if (!icons) then return end

	local probe = icons:Doc("dot")
	if (!probe or !probe:Prewarm(32, 32, RASTER_OPTS)) then return end

	ix.gratua.WarmIcons()

	warmed = true
	hook.Remove("Think", "ixGratuaIconsWarm")

	timer.Create("ixGratuaIconsKeepWarm", 3, 0, ix.gratua.WarmIcons)
end)

function ix.gratua.IconsWarmed()
	return warmed
end

hook.Add("OnScreenSizeChanged", "ixGratuaIconsInvalidate", function()
	if (set) then
		set:Invalidate()
	end
end)
