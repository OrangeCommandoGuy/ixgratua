local WS = ix.gratua.workspace
local S = WS.Scale
local TL = ix.cinematic.timeline
local ANCHOR_LABEL = {world = "cineWWorldAnchor", player = "cineWPlayerAnchor", object = "cineWNamedAnchor"}
local ATTACH_LABEL = {follow = "cineWParticleFollow", origin = "cineWParticleAtEmitter"}
local COLOUR_FIELDS = {{"r", "cineWRed"}, {"g", "cineWGreen"}, {"b", "cineWBlue"}}
local MAX_TIME = 36000
local MAX_TARGET_NAME = 128
local MAX_CHANNEL = 255
local MAX_RAMP = 10
local MAX_PITCH = 255
local MAX_FALLOFF = 180

local function Button(canvas, key, value, action)
	local caption = value and L(key)..": "..value or L(key)
	local button = WS.Button(canvas, caption, action)
	button:Dock(TOP)
	button:DockMargin(S(8), S(4), S(8), S(3))
	button:SetTall(S(27))
	button:SetTooltip(caption)

	return button
end

function ix.cinematic.workspace.methods:InspectorChoice(canvas, caption, populate, commit, eligible, hint)
	local document, track, item, objectID = self.timeline, self.track, self.item, self.objectID
	local function Current()
		return IsValid(self) and self.timeline == document and self.track == track and self.item == item
			and self.objectID == objectID and (!eligible or eligible())
	end

	local function Capture()
		if (!Current()) then return end

		local revision = self.snapshot
		return function() return Current() and self.snapshot == revision end
	end

	return WS.Choice(canvas, caption, populate, commit, Capture, hint)
end

local function Toggle(canvas, key, enabled, commit)
	local button = Button(canvas, key, L(enabled and "cineWOn" or "cineWOff"), function()
		commit(!enabled)
	end)
	button.selected = enabled
end

function ix.cinematic.workspace.methods:InspectSceneDetails(canvas)
	local document = self.timeline
	local cap = self:Field(canvas, "cineWSceneLengthCap", document.sceneLength and self:SceneDuration(), function(text)
		text = string.Trim(text)
		local value = tonumber(text)
		if (text != "" and !value) then return false end
		if (!TL.SetSceneLength(document, value)) then return false end

		self:Change()
	end)
	cap:SetPlaceholderText(L("cineWSceneLengthAuto"))
	cap:SetTooltip(L("cineWSceneLengthCapHint"))

	local duration = self:NumberField(canvas, "cineWMinimumDuration", document.duration or 0, 0, MAX_TIME, function(value)
		document.duration = value
		self:Change()
	end)
	duration:SetTooltip(L("cineWMinimumDurationHint"))

	WS.Section(canvas, L("cineWSceneSetup"))
	Toggle(canvas, "cineWLetterbox", document.bars == true, function(enabled)
		document.bars = enabled or nil
		self:Change()
	end)

	local currentMap = game.GetMap()
	local map = document.map
	local anyMap = !map or map == "" or map == "nomap"
	self:InspectorChoice(canvas, L("cineWSceneMap")..": "..(anyMap and L("cineWAnyMap") or map), function(add)
		add(currentMap, currentMap)
		add(L("cineWAnyMap"), "nomap")
	end, function(value)
		document.map = value
		self:Change()
	end)

	local anchor = document.anchor or "world"
	local anchorLabel = L(ANCHOR_LABEL[anchor] or ANCHOR_LABEL.world)
	self:InspectorChoice(canvas, L("cineWSceneAnchor")..": "..anchorLabel, function(add)
		for _, mode in ipairs(ix.cinematic.runtime.ANCHOR_MODES) do add(L(ANCHOR_LABEL[mode]), mode) end
	end, function(value)
		document.anchor = value != "world" and value or nil
		self:Change()
	end)

	if (anchor == "object") then
		self:Field(canvas, "cineWAnchorTarget", document.anchorObject, function(value)
			value = string.Trim(value)
			if (#value > MAX_TARGET_NAME or value:find("%c")) then return false end

			document.anchorObject = value != "" and value or nil
			self:Change()
		end):SetTooltip(L("cineWAnchorTargetHint"))
	end
end

local function EditClip(editor, track, item)
	local document = editor.timeline
	return function(field, value)
		if (!IsValid(editor) or editor.timeline != document or editor.track != track or editor.item != item) then
			return false
		end

		item[field] = value
		editor:Change()
	end
end

local function Emitter(editor, canvas, item, unsetKey, apply)
	local unset = L(unsetKey)
	local options = {{"", unset}}
	local caption = item.target and item.target != "" and item.target or unset
	for _, object in ipairs(editor.timeline.objects) do
		if (object.kind == "camera") then continue end
		local label = object.label and object.label != object.id and object.label.." · "..object.id or object.id
		options[#options + 1] = {object.id, label}
		if (object.id == item.target) then caption = label end
	end

	editor:InspectorChoice(canvas, L("cineWEmitter")..": "..caption, function(add)
		for _, option in ipairs(options) do add(option[2], option[1]) end
	end, function(id)
		if (id != "" and !TL.GetObject(editor.timeline, id)) then return end
		apply("target", id != "" and id or nil)
	end)
end

local function Audio(editor, canvas, item, apply)
	local audio = ix.cinematic.audio
	local path = audio.Sanitise(item.sound)
	Button(canvas, "cineWSound", path or L("cineWNone"), function()
		editor:OpenAssetBrowser("sound", {
			current = path,
			onConfirm = function(value)
				local confirmed = audio.Sanitise(value)
				if (confirmed) then apply("sound", confirmed) end
			end
		})
	end)

	if (item.sound and item.sound != "") then
		Button(canvas, "cineWClearSound", nil, function() apply("sound", nil) end)
	end

	local params = audio.Params(item)
	editor:NumberField(canvas, "cineWVolume", params.volume, 0, 1, function(value)
		apply("volume", value)
	end)
	editor:NumberField(canvas, "cineWPitch", params.pitch, 1, MAX_PITCH, function(value)
		apply("pitch", math.floor(value))
	end)
	Emitter(editor, canvas, item, "cineWFlatAudio", apply)
	if (params.target) then
		editor:NumberField(canvas, "cineWFalloff", params.level, 0, MAX_FALLOFF, function(value)
			apply("level", math.floor(value))
		end):SetTooltip(L("cineWFalloffHint"))
	end
end

local function Overlay(editor, canvas, item, apply, subtitle)
	if (subtitle) then
		editor:Field(canvas, "cineWText", item.text or item.label, function(value)
			return apply("text", value)
		end)
		editor:Field(canvas, "cineWSpeaker", item.speaker, function(value)
			return apply("speaker", value != "" and value or nil)
		end)
	else
		editor:NumberField(canvas, "cineWOpacity", item.opacity or 1, 0, 1, function(value)
			apply("opacity", value)
		end)
	end

	local default = subtitle and MAX_CHANNEL or 0
	local colour = istable(item.colour) and item.colour or {}
	for _, channel in ipairs(COLOUR_FIELDS) do
		local key, caption = channel[1], channel[2]
		editor:NumberField(canvas, caption, colour[key] or default, 0, MAX_CHANNEL, function(value)
			local updated = table.Copy(colour)
			for _, component in ipairs(COLOUR_FIELDS) do
				local name = component[1]
				updated[name] = updated[name] or default
			end

			updated[key] = math.floor(value)
			apply("colour", updated)
		end)
	end

	local ramp = ix.cinematic.overlay.DEFAULT_FADE
	editor:NumberField(canvas, "cineWFadeIn", item.fadeIn or ramp, 0, MAX_RAMP, function(value)
		apply("fadeIn", value)
	end)
	editor:NumberField(canvas, "cineWFadeOut", item.fadeOut or ramp, 0, MAX_RAMP, function(value)
		apply("fadeOut", value)
	end)
end

local function Particle(editor, canvas, item, apply)
	local particle = ix.cinematic.particle
	editor:Field(canvas, "cineWParticleEffect", item.effect, function(value)
		value = string.Trim(value)
		local effect = particle.Sanitise(value)
		if (value != "" and !effect) then return false end

		return apply("effect", effect)
	end):SetTooltip(L("cineWParticleEffectHint"))

	Emitter(editor, canvas, item, "cineWSceneOrigin", apply)
	local params = particle.Params(item)
	if (!params.target) then return end

	local caption = L("cineWParticleAttachment")..": "..L(ATTACH_LABEL[params.mode] or ATTACH_LABEL.follow)
	editor:InspectorChoice(canvas, caption, function(add)
		for _, mode in ipairs(particle.ATTACH_MODES) do
			if (ATTACH_LABEL[mode]) then add(L(ATTACH_LABEL[mode]), mode) end
		end
	end, function(mode) apply("attach", mode) end)
	Toggle(canvas, "cineWParticleLoop", params.loops, function(enabled)
		apply("loops", enabled or nil)
	end)
end

local function Subscene(editor, canvas, item, apply)
	editor:Field(canvas, "cineWSubsceneID", item.scene, function(value)
		value = string.Trim(value)
		if (value == editor.timeline.uniqueID or (value != "" and !value:match("^[a-z0-9_]+$"))) then return false end

		return apply("scene", value != "" and value or nil)
	end):SetTooltip(L("cineWSubsceneIDHint"))
end

local CLIP_FIELDS = {audio = Audio, subtitle = Overlay, fade = Overlay, particle = Particle, subscene = Subscene}

function ix.cinematic.workspace.methods:InspectClipDetails(canvas, track, item)
	local inspect = CLIP_FIELDS[track.kind]
	if (!inspect) then return false end

	inspect(self, canvas, item, EditClip(self, track, item), track.kind == "subtitle")
	return true
end
