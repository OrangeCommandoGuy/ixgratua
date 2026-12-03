local ENTITY = FindMetaTable("Entity")

function ix.subtitles.SpeakerName(ent)
	if (!IsValid(ent)) then return nil end
	if (ent:IsPlayer()) then return ent:Name() end

	return ent.PrintName or ent.printName or nil
end

function ENTITY:Subtitle(text, opts)
	opts = opts or {}

	local speaker = opts.speaker
	if (speaker == nil and !opts.speakerPhrase) then
		speaker = ix.subtitles.SpeakerName(self)
	end

	local data = {
		text = text,
		phrase = opts.phrase,
		speaker = speaker or nil,
		speakerPhrase = opts.speakerPhrase,
		sound = opts.sound,
		colour = opts.colour,
		at = opts.at,
		dur = opts.dur,
		bSplit = opts.bSplit,
		source = opts.source,
		key = opts.key
	}

	if (opts.bEmit and opts.sound) then
		self:EmitSound(opts.sound, opts.level, opts.pitch, opts.volume)
	end

	if (CLIENT) then
		return ix.subtitles.Add(data)
	end

	return ix.subtitles.Broadcast(
		data,
		ix.subtitles.Audience(self:GetPos(), opts.range or ix.subtitles.RANGE)
	)
end
