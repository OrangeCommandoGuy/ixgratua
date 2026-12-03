ix.gratua = ix.gratua or {}

if (CLIENT) then
	function ix.gratua.IsInputBlocked()
		if (vgui.CursorVisible() or gui.IsGameUIVisible() or gui.IsConsoleVisible()) then
			return true
		end

		if (IsValid(vgui.GetKeyboardFocus())) then
			return true
		end

		local chat = ix.gui and ix.gui.chat
		if (IsValid(chat) and chat:GetActive()) then
			return true
		end

		return false
	end
else
	function ix.gratua.IsInputBlocked()
		return false
	end
end
