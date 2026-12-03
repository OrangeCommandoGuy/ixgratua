function Schema:AllowMessage(panel)
	panel.OnKeyCodePressed = function(this, keyCode)
		if (input.LookupKeyBinding(keyCode) == "messagemode") then
			hook.Run("PlayerBindPress", LocalPlayer(), "messagemode", true, keyCode)
		end
	end
end

function Schema:InitPostEntity()
	if (BRANCH != "x86-64") then
		RunConsoleCommand("disconnect")
	end
end

netstream.Hook("PlaySound", function(sound)
	surface.PlaySound(sound)
end)

netstream.Hook("ixGratuaDossier", function(target)
	if (!IsValid(target) or !target.GetCharacter) then return end

	local character = target:GetCharacter()

	if (character and ix.gratua and ix.gratua.OpenDossier) then
		ix.gratua.OpenDossier(character, target)
	end
end)
