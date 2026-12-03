local PLUGIN = PLUGIN

ix.lvs.hudHooks = ix.lvs.hudHooks or {}
ix.lvs.hudHookOrder = ix.lvs.hudHookOrder or {}

local function SetConVarValue(cvar, value)
	local convar = GetConVar(cvar)

	if (!convar) then return end

	convar:SetString(ix.lvs.FormatConVarValue(value))
end

local function GetConVarValue(item)
	local convar = GetConVar(item.cvar)

	if (!convar) then return item.default end

	if (item.kind == "bool") then
		return convar:GetBool()
	elseif (item.kind == "number") then
		return convar:GetFloat()
	end

	return convar:GetString()
end

local PHRASE_LANGUAGES = {"english", "russian"}

local function EnsurePhrase(phrase, text)
	for _, language in ipairs(PHRASE_LANGUAGES) do
		local stored = ix.lang.stored[language]

		if (istable(stored) and stored[phrase] == nil) then
			ix.lang.AddTable(language, {[phrase] = text})
		end
	end
end

local function EnsureFormattedPhrase(phrase, formatKey, ...)
	for _, language in ipairs(PHRASE_LANGUAGES) do
		local stored = ix.lang.stored[language]

		if (!istable(stored) or stored[phrase] != nil) then continue end

		local format = stored[formatKey]

		if (!isstring(format)) then continue end

		ix.lang.AddTable(language, {[phrase] = string.format(format, ...)})
	end
end

local function RebuildControls()
	local client = LocalPlayer()

	if (IsValid(client) and isfunction(client.lvsBuildControls)) then
		client:lvsBuildControls()
	end
end

function ix.lvs.OpenSettings()
	if (IsValid(ix.gui.menu)) then
		ix.gui.menu:Remove()
	end

	local menu = vgui.Create("ixMenu")

	if (!IsValid(menu)) then return end

	local function TrySelect(attempts)
		if (!IsValid(menu)) then return end

		local nav = menu.nav
		local buttons = IsValid(nav) and nav.buttons or nil

		if (istable(buttons) and #buttons > 0) then
			for _, button in ipairs(buttons) do
				if (IsValid(button) and isfunction(button.GetCode) and button:GetCode() == "CONF") then
					if (isfunction(nav.Select)) then
						nav:Select(button)
					end

					if (isfunction(button.OnSelected)) then
						button:OnSelected()
					end

					break
				end
			end

			return
		end

		if (attempts > 0) then
			timer.Simple(0.1, function()
				TrySelect(attempts - 1)
			end)
		end
	end

	TrySelect(10)
end

function PLUGIN:RegisterPreferenceOptions()
	for _, item in ipairs(ix.lvs.clientOptions) do
		local data = {category = "lvsGeneral"}
		local optionType = ix.type.bool

		if (item.kind == "number") then
			optionType = ix.type.number
			data.min = item.min
			data.max = item.max
			data.decimals = item.decimals
		elseif (item.kind == "speedunit") then
			optionType = ix.type.array
			data.populate = ix.lvs.GetSpeedUnits
		end

		data.OnChanged = function(_, value)
			SetConVarValue(item.cvar, value)
		end

		ix.option.Add(item.key, optionType, GetConVarValue(item), data)
	end
end

function PLUGIN:ForceFxConVars()
	for _, cvar in ipairs(ix.lvs.forcedClientCvars) do
		local convar = GetConVar(cvar)

		if (convar and convar:GetInt() != 1) then
			convar:SetInt(1)
		end

		cvars.AddChangeCallback(cvar, function(_, _, newValue)
			if (tonumber(newValue) != 1) then
				local forced = GetConVar(cvar)

				if (forced) then
					forced:SetInt(1)
				end
			end
		end, "ixLvsForceFx")
	end
end

function PLUGIN:RegisterBindOptions()
	local entries = ix.lvs.CollectBindEntries(LVS.KEYS_REGISTERED)

	for _, entry in ipairs(entries) do
		local convar = GetConVar(entry.cmd)

		entry.seed = convar and convar:GetInt() or entry.default

		ix.option.Add(entry.key, ix.type.number, entry.seed, {
			category = entry.category,
			min = 0,
			max = 200,
			OnChanged = function(_, value)
				local bindVar = GetConVar(entry.cmd)

				if (bindVar) then
					bindVar:SetInt(math.floor(tonumber(value) or 0))
				end

				RebuildControls()
			end
		})

		local stored = ix.option.stored[entry.key]

		if (stored) then
			stored.bKeybind = true

			EnsurePhrase(stored.phrase, entry.printname)
		end

		EnsurePhrase(entry.category, "LVS — "..entry.rawCategory)
	end

	ix.lvs.bindEntries = entries
end

function PLUGIN:RegisterMouseAimTypeOptions()
	if (!isfunction(LVS.GetVehicleTypes)) then return end

	for _, vehicleType in ipairs(LVS:GetVehicleTypes()) do
		local suffix = string.gsub(tostring(vehicleType), "%W", "")

		if (suffix == "") then continue end

		local key = "lvsMouseAimType"..string.upper(string.sub(suffix, 1, 1))..string.sub(suffix, 2)

		if (ix.option.stored[key]) then continue end

		local cvar = "lvs_mouseaim_type_"..vehicleType
		local convar = GetConVar(cvar)

		ix.option.Add(key, ix.type.bool, convar and convar:GetBool() or false, {
			category = "lvsGeneral",
			hidden = function()
				return !ix.option.Get("lvsMouseAimPerType", true)
			end,
			OnChanged = function(_, value)
				SetConVarValue(cvar, value)
			end
		})

		local stored = ix.option.stored[key]

		if (stored) then
			EnsureFormattedPhrase(stored.phrase, "lvsMouseAimFor", vehicleType)
		end
	end
end

function PLUGIN:SyncOptionsToConVars()
	for _, item in ipairs(ix.lvs.clientOptions) do
		SetConVarValue(item.cvar, ix.option.Get(item.key, GetConVarValue(item)))
	end

	for _, entry in ipairs(ix.lvs.bindEntries or {}) do
		local code = math.floor(tonumber(ix.option.Get(entry.key, entry.seed or entry.default)) or 0)
		local convar = GetConVar(entry.cmd)

		if (convar and convar:GetInt() != code) then
			convar:SetInt(code)
		end
	end

	RebuildControls()
end

function PLUGIN:CaptureHudHooks()
	if (!ix.lvs.IsAvailable()) then return end

	local captured = ix.lvs.CaptureHudHooks(hook.GetTable()["HUDPaint"])

	if (#captured == 0) then return end

	for _, entry in ipairs(captured) do
		hook.Remove("HUDPaint", entry.name)

		if (ix.lvs.hudHooks[entry.name] == nil) then
			ix.lvs.hudHookOrder[#ix.lvs.hudHookOrder + 1] = entry.name
		end

		ix.lvs.hudHooks[entry.name] = entry.callback
	end

	table.sort(ix.lvs.hudHookOrder)
end

function PLUGIN:HUDPaint()
	local order = ix.lvs.hudHookOrder

	for i = 1, #order do
		local callback = ix.lvs.hudHooks[ order[i] ]

		if (callback) then
			callback()
		end
	end
end

function PLUGIN:PostDrawTranslucentRenderables(bDrawingDepth, bDrawingSkybox)
	if (bDrawingDepth or bDrawingSkybox) then return end

	local lib = ix.lvs.hud3d2d

	if (!lib.HasAny()) then return end

	for vehicle in pairs(lib.vehicles) do
		if (IsValid(vehicle) and isfunction(vehicle.DrawPanels)) then
			vehicle:DrawPanels()
		else
			lib.vehicles[vehicle] = nil
		end
	end
end

function PLUGIN:EntityRemoved(entity)
	ix.lvs.hud3d2d.Remove(entity)
end

function PLUGIN:ShouldDrawWeaponHUD(client)
	if (!isfunction(client.lvsGetVehicle)) then return end

	if (IsValid(client:lvsGetVehicle())) then
		return false
	end
end

function PLUGIN:SetupQuietClient()
	function LVS:OpenMenu()
		ix.lvs.OpenSettings()
	end

	function LVS:CloseMenu()
	end

	concommand.Add("lvs_openmenu", function()
		ix.lvs.OpenSettings()
	end)

	concommand.Add("lvs_mouseaim_toggle", function()
		local bEnable = !ix.option.Get("lvsMouseAim", false)

		ix.option.Set("lvsMouseAim", bEnable)
		ix.util.NotifyLocalized(bEnable and "lvsMouseAimEnabled" or "lvsMouseAimDisabled")
	end)

	local desktop = list.GetForEdit("DesktopWindows")

	if (istable(desktop)) then
		desktop["LVSMenu"] = nil
	end
end

function PLUGIN:InitPostEntity()
	if (!ix.lvs.IsAvailable()) then return end

	timer.Simple(0, function()
		self:CaptureHudHooks()
		self:RegisterMouseAimTypeOptions()
		self:SyncOptionsToConVars()
		self:ForceFxConVars()
		ix.lvs.RestyleFonts()
		ix.lvs.RestyleHudEditors()
	end)

	timer.Create("ixLvsHudCapture", 5, 0, function()
		self:CaptureHudHooks()
		ix.lvs.RestyleHudEditors()
	end)
end

function PLUGIN:OnReloaded()
	if (!ix.lvs.IsAvailable()) then return end

	self:CaptureHudHooks()
	self:ForceFxConVars()
	ix.lvs.RestyleFonts()
	ix.lvs.RestyleHudEditors()
end

if (ix.lvs.IsAvailable()) then
	PLUGIN:RegisterPreferenceOptions()
	PLUGIN:RegisterBindOptions()
	PLUGIN:SetupQuietClient()
end
