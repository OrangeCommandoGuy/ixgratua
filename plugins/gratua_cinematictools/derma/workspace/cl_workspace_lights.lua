local WS = ix.gratua.workspace
local TL = ix.cinematic.timeline
local S = WS.Scale
local STYLE_LABEL = {
	steady = "cineWLightSteady",
	pulse = "cineWLightPulse",
	flicker = "cineWLightFlicker",
	strobe = "cineWLightStrobe",
	["fade in"] = "cineWLightFadeIn",
	["fade out"] = "cineWLightFadeOut"
}
local RATE_STYLE = {pulse = true, flicker = true, strobe = true}
local CHANNELS = {{"r", "cineWRed"}, {"g", "cineWGreen"}, {"b", "cineWBlue"}}
local AXES = {"x", "y", "z"}
local MAX_CHANNEL, MAX_DECAY = 255, 2000
local MIN_RADIUS, MIN_RATE, MAX_RATE = 8, 0.05, 30
local COORD_LIMIT, BONE_NAME_LIMIT = 1000000, 128
local TRACE_DISTANCE, PLACEMENT_DISTANCE, SURFACE_GAP = 300, 200, 16

local function Button(canvas, caption, action)
	local button = WS.Button(canvas, caption, action)
	button:Dock(TOP)
	button:DockMargin(S(8), S(4), S(8), S(3))
	button:SetTall(S(27))
	button:SetTooltip(caption)
	return button
end

local function Appearance(scope, params)
	local light = ix.cinematic.light
	local editor, canvas = scope.editor, scope.canvas
	local label = STYLE_LABEL[params.style]
	local caption = L("cineWLightStyle")..": "..(label and L(label) or tostring(params.style))
	local function Populate(add)
		for _, style in ipairs(light.STYLES) do add(L(STYLE_LABEL[style]), style) end
	end

	local function Commit(style)
		if (style != params.style) then scope.apply("style", style) end
	end

	editor:InspectorChoice(canvas, caption, Populate, Commit, scope.current)

	if (RATE_STYLE[params.style]) then
		editor:NumberField(canvas, "cineWLightRate", params.rate, MIN_RATE, MAX_RATE, function(value)
			scope.apply("rate", value)
		end)
	end

	for _, spec in ipairs(CHANNELS) do
		local channel = spec[1]
		editor:NumberField(canvas, spec[2], params.colour[channel], 0, MAX_CHANNEL, function(value)
			local colour = light.Params(scope.item).colour
			colour[channel] = math.floor(value)
			scope.apply("colour", colour)
		end)
	end

	editor:NumberField(canvas, "cineWLightBrightness", params.brightness, 0, light.MAX_BRIGHTNESS, function(value)
		scope.apply("brightness", value)
	end)
	editor:NumberField(canvas, "cineWLightRadius", params.size, MIN_RADIUS, light.MAX_SIZE, function(value)
		scope.apply("size", math.floor(value))
	end)
	editor:NumberField(canvas, "cineWLightDecay", params.decay, 0, MAX_DECAY, function(value)
		scope.apply("decay", math.floor(value))
	end)
end

local function ObjectLabel(object)
	return object.label and object.label != object.id and object.label.." · "..object.id or object.id
end

local function Target(scope, target)
	local object = TL.GetObject(scope.document, target)
	local label = object and ObjectLabel(object) or target or L("cineWLightWorld")
	local function Populate(add)
		add(L("cineWLightWorld"))
		for _, candidate in ipairs(scope.document.objects) do
			if (candidate.kind == "camera") then continue end
			add(ObjectLabel(candidate), candidate)
		end
	end

	local function Commit(candidate)
		if (candidate and TL.GetObject(scope.document, candidate.id) != candidate) then return end
		scope.apply("target", candidate and candidate.id or nil)
	end

	scope.editor:InspectorChoice(scope.canvas, L("cineWLightTarget")..": "..label, Populate, Commit, scope.current)
end

local function Bone(scope, target, bone)
	local caption = L("cineWLightBone")..": "..(bone or L("cineWBoneCenter"))
	local function Populate(add)
		local model = ix.cinematic.previews.Get(scope.editor.previewSet, target)
		local names = {}
		for _, entry in ipairs(ix.cinematic.pick.Entries(model)) do names[entry.name] = true end

		add(L("cineWBoneCenter"))
		for name in SortedPairs(names) do add(name, name) end
	end

	local function Commit(name)
		scope.apply("bone", name)
	end

	scope.editor:InspectorChoice(scope.canvas, caption, Populate, Commit, scope.current)

	scope.editor:Field(scope.canvas, "cineWLightBoneName", bone, function(value)
		value = string.Trim(value)
		if (#value > BONE_NAME_LIMIT or value:find("%c")) then return false end
		return scope.apply("bone", value != "" and value or nil)
	end)
end

local function VectorFields(scope, field, caption, hint)
	local utilCine = ix.cinematic.util
	local pos = utilCine.ToVector(scope.item[field])
	for _, axis in ipairs(AXES) do
		local function Update(value)
			local position = utilCine.FromVector(utilCine.ToVector(scope.item[field]))
			position[axis] = value
			scope.apply(field, position)
		end

		local entry = scope.editor:NumberField(scope.canvas, caption..axis:upper(), pos[axis], -COORD_LIMIT, COORD_LIMIT, Update)
		if (hint) then entry:SetTooltip(L(hint)) end
	end
end

local function PlaceFromWork(scope)
	local button = Button(scope.canvas, L("cineWLightPlace"), function()
		local viewport = scope.editor.viewport
		if (!scope.current() or !IsValid(viewport)) then return end

		local origin, direction = viewport.workPos, viewport.workAng:Forward()
		local trace = util.TraceLine({start = origin, endpos = origin + direction * TRACE_DISTANCE, filter = LocalPlayer()})
		local point = trace.Hit and trace.HitPos - direction * SURFACE_GAP or origin + direction * PLACEMENT_DISTANCE
		scope.apply("pos", ix.cinematic.util.FromVector(point))
	end)
	button:SetTooltip(L("cineWLightPlaceHint"))
end

function ix.cinematic.workspace.methods:InspectLightClip(canvas, track, item)
	local document = self.timeline
	local scope = {editor = self, canvas = canvas, document = document, item = item}
	scope.current = function()
		return IsValid(self) and self.timeline == document and self.track == track and self.item == item
	end
	scope.apply = function(field, value)
		if (!scope.current()) then return false end
		if (item[field] == value) then return end

		item[field] = value
		self:Change()
	end
	local params = ix.cinematic.light.Params(item)
	Appearance(scope, params)
	Target(scope, params.target)
	if (params.target) then
		Bone(scope, params.target, params.bone)
	else
		VectorFields(scope, "pos", "cineWPos")
		PlaceFromWork(scope)
	end

	VectorFields(scope, "offset", "cineWLightOffset", "cineWLightOffsetHint")
end
