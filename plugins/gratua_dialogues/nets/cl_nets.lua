netstream.Hook("ixDialogueStart", function(payload)
	if (!istable(payload)) then return end

	local dialogue = ix.dialogues:CreateFromPackage(payload)
	if (!dialogue) then return end

	LocalPlayer().ixCurrentDialogue = payload.uid
	ix.dialogues:OpenClientView(payload)
end)

netstream.Hook("ixDialogueUpdate", function(snapshot)
	ix.dialogues:ApplyClientUpdate(snapshot)
end)

netstream.Hook("ixDialogueResolve", function(data)
	ix.dialogues:ApplyResolve(data)
end)

netstream.Hook("ixDialogueRollResult", function(data)
	ix.dialogues:ApplyRollResult(data)
end)

netstream.Hook("ixDialogueRemoved", function(uid, bForce)
	local dialogue = ix.dialogues:GetClient(uid)
	if (!dialogue) then return end

	dialogue.closed = true
	ix.dialogues.clientActive[uid] = nil

	if (LocalPlayer().ixCurrentDialogue == uid) then
		LocalPlayer().ixCurrentDialogue = nil
	end

	local window = ix.gui.dialogueWindow
	if (IsValid(window) and window.currentDialogue == uid) then
		window.bFinished = true

		local def = ix.dialogues:Get(dialogue.id)
		if (!(def and def.presentation == "comlink")) then
			surface.PlaySound("gratua/bank/katanazero/sound_tv_thump.wav")
		end

		if (bForce) then
			window:Remove()
		end
	end
end)

netstream.Hook("ixDlgAssignMenu", function(entIndex, ids, current)
	if (!isnumber(entIndex) or !istable(ids)) then return end

	local ED = ix.gratua and ix.gratua.editor
	if (!ED) then return end

	local items = {
		{
			text = L("dlgxUnassignMenu"),
			accent = ix.gratua.colors.red,
			fn = function()
			netstream.Start("ixDlgAssignSet", entIndex, "")
		end
		}
	}

	for _, id in ipairs(ids) do
		items[#items + 1] = {
			text = (id == current and "● " or "")..id,
			fn = function()
				netstream.Start("ixDlgAssignSet", entIndex, id)
			end
		}
	end

	ED.Menu(gui.MouseX(), gui.MouseY(), items)
end)
