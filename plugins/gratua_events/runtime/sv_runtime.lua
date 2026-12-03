ix.event = ix.event or {}

function ix.event.EvalRuntime(event, node, vars)
	return ix.meta.event.EvalRuntime(event, node, vars)
end

function ix.event.RunGraph(event, startNode)
	return ix.meta.event.RunGraph(event, startNode)
end

function ix.event.Step(event, nodeId)
	return ix.meta.event.Step(event, nodeId)
end

function ix.event.CheckCleared(event)
	return ix.meta.event.CheckCleared(event)
end

function ix.event.EmitSignal(event, signal)
	if (event) then
		ix.meta.event.EmitSignal(event, signal)
	end
end
