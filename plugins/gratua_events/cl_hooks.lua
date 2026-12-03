netstream.Hook("ixEventCinematic", function(text)
	if (!isstring(text) or text == "") then return end

	chat.AddText(ix.gratua and ix.gratua.colors.red or Color(232, 54, 42), L("eventEvent"), color_white, text)
end)
