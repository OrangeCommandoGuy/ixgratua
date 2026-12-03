ix.ambient = ix.ambient or {}
ix.ambient.channel = ix.ambient.channel or {}

local math = math
local string = string
local IsValid = IsValid
local isfunction = isfunction

function ix.ambient.channel.ResolvePath(path)
	if (string.sub(path, 1, 6) != "sound/") then return "sound/"..path end

	return path
end

function ix.ambient.channel.GamePath(path)
	return (string.gsub(path, "^sound/", ""))
end

function ix.ambient.channel.Flags(cfg)
	if (cfg.spatial == "3d") then return "3d mono noblock" end

	return "noblock"
end

function ix.ambient.channel.Play(path, cfg, bLoop, onReady)
	sound.PlayFile(ix.ambient.channel.ResolvePath(path), ix.ambient.channel.Flags(cfg), function(handle, errID, errName)
		if (!IsValid(handle)) then
			ErrorNoHalt("[ambient] failed to load '"..path.."': "..tostring(errName)..
				" ("..tostring(errID)..")\n")
			onReady(nil)

			return
		end

		handle:SetVolume(0)

		if (bLoop and isfunction(handle.EnableLooping)) then
			handle:EnableLooping(true)
		end

		onReady(handle)
	end)
end

function ix.ambient.channel.Place(handle, cfg, pos)
	if (!IsValid(handle) or cfg.spatial != "3d") then return end

	if (isfunction(handle.Set3DEnabled)) then
		handle:Set3DEnabled(true)
	end

	if (isfunction(handle.SetPos)) then
		handle:SetPos(pos)
	end

	if (isfunction(handle.Set3DFadeDistance)) then
		local falloff = cfg.falloff or {}

		if (cfg.region and cfg.region != "") then
			handle:Set3DFadeDistance(32768, 65536)
		else
			handle:Set3DFadeDistance(falloff.inner or 256, falloff.outer or 1024)
		end
	end
end

function ix.ambient.channel.Tune(handle, pitch)
	if (!IsValid(handle) or !isfunction(handle.SetPlaybackRate)) then return end

	handle:SetPlaybackRate(math.Clamp((tonumber(pitch) or 100) / 100, 0.01, 2.55))
end

function ix.ambient.channel.Stop(handle)
	if (IsValid(handle)) then
		handle:Stop()
	end
end
