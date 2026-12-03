if (!ix.cinematic or !ix.cinematic.RegisterAction) then return end

ix.cinematic.RegisterAction("ambient_toggle", {
	name = "Ambient · Toggle",
	description = "Switches placed soundscape or particle emitters on or off, by name or by tag.",
	params = {
		{key = "target", type = "string", default = "", label = "Name or tag"},
		{key = "scope", type = "string", default = "name", label = "Scope (name/tag)"},
		{key = "state", type = "string", default = "on", label = "State (on/off/toggle)"},
		{key = "fade", type = "number", default = 0, label = "Fade (s)"}
	},
	OnRun = function(scene, cinemaster, p)
		if (!SERVER) then return end

		ix.ambient.Dispatch(p.target or "", p.scope or "name", p.state or "on",
			tonumber(p.fade) or 0)
	end
})
