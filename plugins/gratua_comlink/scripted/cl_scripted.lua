ix.comlink = ix.comlink or {}

function ix.comlink:OpenMenu()
	if (IsValid(ix.gui.comlink)) then
		LocalPlayer():NotifyLocalized("comlinkBusySelf")
		return
	end

	netstream.Start("ixComlinkRequestContacts")
end

function ix.comlink:PlayMonologue(call)
	local pnl = self:OpenCodec()
	pnl:SetMode("monologue")
	pnl:SetContact({name = call.name, model = call.model})
	pnl:SetStatus(L("comlinkDecrypt"), true)

	local lines = istable(call.lines) and call.lines or {}

	local function Step(i)
		if (!IsValid(pnl) or ix.gui.comlink != pnl) then return end

		local line = lines[i]
		if (!istable(line)) then
			pnl:Close()
			return
		end

		pnl:SetLine(line.text, call.name)

		local dur = 0
		if (line.soundPath and line.soundPath != "") then
			surface.PlaySound(line.soundPath)
			dur = SoundDuration(line.soundPath) or 0
		end

		if (dur <= 0) then
			dur = math.max(2.5, (utf8.len(tostring(line.text)) or 0) / 14)
		end

		timer.Simple(dur + 0.6, function() Step(i + 1) end)
	end

	Step(1)
end

hook.Add("CreateDialogueView", "ixComlink", function(payload)
	if (!istable(payload)) then return end

	local def = ix.dialogues and ix.dialogues:Get(payload.defID)
	if (!def or def.presentation != "comlink") then return end

	return ix.comlink:OpenCodec()
end)

netstream.Hook("ixStartComlinkCall", function(uniqueID)
	local call = ix.comlink:GetCall(uniqueID)
	if (!call) then return end

	ix.comlink:PlayMonologue(call)
end)

netstream.Hook("ixComlinkContacts", function(data)
	if (!istable(data)) then return end

	if (IsValid(ix.gui.comlinkContacts)) then
		ix.gui.comlinkContacts:Remove()
	end

	local menu = vgui.Create("ixComlinkContacts")
	menu:Setup(data)
end)

concommand.Add("ix_comlink", function()
	ix.comlink:OpenMenu()
end)
