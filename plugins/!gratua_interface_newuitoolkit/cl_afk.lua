local function PaintAFK(plugin)
	local client = LocalPlayer()
	local panel = ix.gui.afk
	local active = IsValid(client) and client:IsAFK() and client:GetAimVector()
		and plugin.stopDraw < CurTime()

	if (!active) then
		if (IsValid(panel)) then
			panel:Close()
		end

		return
	end

	if (!IsValid(panel)) then
		panel = vgui.Create("ixGratuaAFK")
		ix.gui.afk = panel
	end

	panel:Activate()
	panel:UpdateState(client:GetNetVar("afkTime", 0))
end

local function InstallAFKOverlay()
	local plugin = ix.plugin.Get("willardantiafk")

	if (!plugin) then return end

	plugin.HUDPaint = PaintAFK

	for _, entry in ipairs(HOOKS_CACHE.HUDPaint or {}) do
		if (entry[1] == plugin) then
			entry[2] = PaintAFK
		end
	end
end

hook.Add("InitializedPlugins", "ixGratuaAFK", InstallAFKOverlay)
InstallAFKOverlay()
