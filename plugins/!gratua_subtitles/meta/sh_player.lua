local PLAYER = FindMetaTable("Player")

function PLAYER:AddSubtitle(data)
	if (isstring(data)) then
		data = {text = data}
	end

	if (!istable(data)) then return 0 end

	if (CLIENT) then
		if (self != LocalPlayer()) then return 0 end

		return ix.subtitles.Add(data)
	end

	netstream.Start(self, "ixSubtitle", data)

	return ix.subtitles.Estimate(data)
end

function PLAYER:ClearSubtitles(source)
	if (CLIENT) then
		if (self != LocalPlayer()) then return end

		return ix.subtitles.Clear(source)
	end

	netstream.Start(self, "ixSubtitleClear", source)
end
