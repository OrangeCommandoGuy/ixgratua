local PLUGIN = PLUGIN

netstream.Hook("ixCSceneStart", function(id)
	PLUGIN:CSceneStart(id)
end)

netstream.Hook("ixCSceneEnd", function(id)
	PLUGIN:CSceneEnd(id)
end)
