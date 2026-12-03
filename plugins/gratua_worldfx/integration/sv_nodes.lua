if (!ix.event or !ix.event.nodeTypes or !ix.event.nodeTypes.ambientToggle) then return end

ix.event.nodeTypes.ambientToggle.Run = function(event, node, vars)
	ix.ambient.Dispatch(node.target or "", node.scope or "name", node.state or "on",
		tonumber(node.fade) or 0)
end
