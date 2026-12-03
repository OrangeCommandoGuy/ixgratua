ix.subtitles = ix.subtitles or {}

ix.subtitles.RANGE = 1024

function ix.subtitles.Broadcast(data, recipients)
	if (isstring(data)) then
		data = {text = data}
	end

	if (!istable(data)) then return 0 end

	local targets = recipients

	if (!targets) then
		targets = player.GetAll()
	elseif (!istable(targets)) then
		targets = {targets}
	end

	if (#targets == 0) then return ix.subtitles.Estimate(data) end

	netstream.Start(targets, "ixSubtitle", data)

	return ix.subtitles.Estimate(data)
end

function ix.subtitles.ClearFor(recipients, source)
	local targets = recipients or player.GetAll()
	if (!istable(targets)) then
		targets = {targets}
	end

	if (#targets == 0) then return end

	netstream.Start(targets, "ixSubtitleClear", source)
end

function ix.subtitles.Audience(pos, range)
	range = range or ix.subtitles.RANGE

	local out, limit = {}, range * range

	for _, client in ipairs(player.GetAll()) do
		if (client:GetPos():DistToSqr(pos) <= limit) then
			out[#out + 1] = client
		end
	end

	return out
end
