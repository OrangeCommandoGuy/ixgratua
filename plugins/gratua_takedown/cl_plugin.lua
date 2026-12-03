local nextChange = CurTime()
local changeTime = 0.75
local iterator = 1
local offsets = {
	{65, 65},
	{20, -65},
	{45, -25}
}
local curOffsets = offsets[math.random(1, #offsets)]

function PLUGIN:CalcView(client, pos, angles, fov)
	if (!client:GetLocalVar("ixTakedown")) then return end
	local traceMin = Vector(-10, -10, -10)
	local traceMax = Vector(10, 10, 10)
	local curAng = angle_zero
	if (nextChange < CurTime()) then
		curOffsets = offsets[iterator]
		iterator = iterator + 1
		nextChange = CurTime() + changeTime
		if (iterator > #offsets) then
			iterator = 1
		end
	end
	traceData = {}
	traceData.start = client:GetPos() + curAng:Up() * curOffsets[1] + curAng:Right() * curOffsets[2]
	traceData.endpos = traceData.start - curAng:Forward() * 50
	traceData.filter = {client, client:GetLocalVar("ixTakedown")}
	traceData.ignoreworld = false
	traceData.mins = traceMin
	traceData.maxs = traceMax
	local traceLine = util.TraceLine(traceData)
	local view = {
		origin = traceLine.HitPos,
		angles = (client:GetBonePosition(client:LookupBone("ValveBiped.Bip01_Neck1")) - traceLine.HitPos):Angle(),
		fov = 60,
		drawviewer = true
	}

	return view
end

netstream.Hook("ixCreateQTE", function(button, time)
	if (!IsValid(ix.gui.qte)) then
		local qte = vgui.Create("ixQTEPanel")
		qte:SetQTEButton(button)
		qte:SetTime(time)
		qte:UpdateLabels()
	end
end)

netstream.Hook("ixRemoveQTE", function()
	if (IsValid(ix.gui.qte) and !ix.gui.qte.bClosing) then
		ix.gui.qte.bClosing = true
		surface.PlaySound("hfg/interface/shieldcon_empty.mp3")
	end
end)
