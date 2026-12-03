util.AddNetworkString("ixGratuaGrandNotify")

ix.gratua = ix.gratua or {}

function ix.gratua.SendGrandNotify(targets, data)
	data = data or {}

	net.Start("ixGratuaGrandNotify")
	net.WriteString(data.type or "")
	net.WriteString(data.accent or "")
	net.WriteString(data.label or "")
	net.WriteString(data.aurebesh or "")
	net.WriteString(data.title or "")
	net.WriteString(data.sub or "")
	net.WriteString(data.dotLabel or "")
	net.WriteFloat(data.duration or 0)

	if (!targets) then
		net.Broadcast()
	else
		net.Send(targets)
	end
end
