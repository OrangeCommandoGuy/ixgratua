local WS = ix.gratua.workspace
local TL = ix.cinematic.timeline
local R = ix.cinematic.runtime
local U = ix.cinematic.util
local S = WS.Scale
local TRANSFORM_LIMIT = 1000000
local ATTACH_MODES = {
	{"attach", "cineWAttach"},
	{"merge", "cineWBonemerge"},
	{"detach", "cineWDetach"}
}
local ATTACH_FIELDS = {
	{"pos", {{"x", "cineWPosX"}, {"y", "cineWPosY"}, {"z", "cineWPosZ"}}},
	{"ang", {{"p", "cineWPitch"}, {"y", "cineWYaw"}, {"r", "cineWRoll"}}}
}
local CAST_MODES = {
	{"model", "cineWCastModel"},
	{"viewer", "cineWCastViewer"},
	{"other", "cineWCastOtherViewer"}
}
local CLASS_LABEL = {
	ix_gc_scenic_character = "cineWClassScenicCharacter",
	prop_physics = "cineWClassProp"
}

local function Choice(scope, key, value, populate, commit, hint)
	local caption = L(key)..": "..value
	local tooltip = hint and caption.."\n"..hint
	scope.owner:InspectorChoice(scope.canvas, caption, populate, commit, scope.current, tooltip)
end

local function ClassLabel(class)
	local key = CLASS_LABEL[class]
	return key and L(key) or class
end

local function InspectCasting(scope, object)
	local owner = scope.owner
	local selected = object.bindPlayer and CAST_MODES[2] or (object.bindOther and CAST_MODES[3] or CAST_MODES[1])
	local hint
	if (object.bindPlayer) then
		hint = L("cineWCastViewerHint")
	elseif (object.bindOther) then
		hint = L("cineWCastOtherViewerHint", ix.cinematic.casting.NeedsViewers(scope.document))
	end

	local function CastOptions(add)
		for _, mode in ipairs(CAST_MODES) do add(L(mode[2]), mode[1]) end
	end

	local function SetCastMode(mode)
		local bindPlayer, bindOther = mode == "viewer", mode == "other"
		if ((object.bindPlayer == true) == bindPlayer and (object.bindOther == true) == bindOther) then return end

		object.bindPlayer, object.bindOther = bindPlayer or nil, bindOther or nil
		owner:Change()
	end

	local classes = ix.cinematic.classes
	local class = object.class or "prop_physics"
	local function ClassOptions(add)
		for _, candidate in ipairs(classes.List()) do add(ClassLabel(candidate), candidate) end
	end

	local function SetClass(candidate)
		if (class == candidate or !classes.IsAllowed(candidate)) then return end

		object.class = candidate
		owner:Change()
	end

	local classHint = !classes.CanAnimate(class) and L("cineWClassCannotAnimate") or nil
	WS.Section(scope.canvas, L("cineWCasting"))
	Choice(scope, "cineWCastSource", L(selected[2]), CastOptions, SetCastMode, hint)
	Choice(scope, "cineWSpawnClass", ClassLabel(class), ClassOptions, SetClass, classHint)
end

local function ObjectLabel(object)
	if (!object.label or object.label == object.id) then return object.id end
	return object.label.." · "..object.id
end

local function LinkLabel(document, id)
	local object = TL.GetObject(document, id)
	if (object) then return ObjectLabel(object) end
	if (id and id != "") then return L("cineWMissingTarget").." ("..id..")" end
	return L("cineWNoParent")
end

local function ObjectOptions(document, add, eligible)
	for _, candidate in ipairs(document.objects) do
		if (eligible(candidate)) then add(ObjectLabel(candidate), candidate) end
	end
end

local function RebaseAngle(value, oldFrame, newFrame)
	local ang = U.ToAngle(value)
	local origin = Vector()
	local _
	if (oldFrame) then _, ang = LocalToWorld(origin, ang, origin, oldFrame.ang) end
	if (newFrame) then _, ang = WorldToLocal(origin, ang, origin, newFrame.ang) end
	return U.FromAngle(ang)
end

local function RebaseSparseAngles(document, object, oldFrame, newFrame)
	if (!oldFrame and !newFrame) then return end
	if (!object.pos and object.ang) then
		object.ang = RebaseAngle(object.ang, oldFrame, newFrame)
	end

	for _, track in ipairs(document.tracks) do
		if (track.object != object.id) then continue end
		local root = track.kind == "xform" and !track.channel
		local facing = track.channel == "motion" and track.name == "moveang"
		if (!root and !facing) then continue end

		for _, key in ipairs(track.keys or {}) do
			if (key.ang and (facing or !key.pos)) then
				key.ang = RebaseAngle(key.ang, oldFrame, newFrame)
			end
		end
	end
end

local function SetParent(scope, object, candidate)
	local document, owner = scope.document, scope.owner
	local id = candidate and candidate.id or ""
	if (id == (object.parent or "")) then return end
	if (candidate and TL.GetObject(document, id) != candidate) then return end
	if (TL.WouldCycle(document, object.id, id)) then return end

	local context = owner:ViewContext()
	local time = owner.time
	local oldParent = TL.GetObject(document, object.parent)
	local oldFrame = oldParent and R.ParentSpace(document, oldParent, time, context)
	local newFrame = candidate and R.ParentSpace(document, candidate, time, context)
	if (candidate and !newFrame) then
		owner:SetStatus("cineWParentNeedsTransform")
		return
	end

	local ok = TL.Reparent(document, object.id, id, function(parentID)
		if (parentID == id) then return newFrame end
		return oldFrame
	end)
	if (!ok) then return end

	RebaseSparseAngles(document, object, oldFrame, newFrame)
	owner:Change()
end

local function InspectParent(scope, object)
	local document = scope.document
	local function Populate(add)
		add(L("cineWNoParent"), false)
		ObjectOptions(document, add, function(candidate)
			return !TL.WouldCycle(document, object.id, candidate.id)
		end)
	end

	local function Apply(candidate)
		SetParent(scope, object, candidate)
	end

	WS.Section(scope.canvas, L("cineWParenting"))
	Choice(scope, "cineWParent", LinkLabel(document, object.parent), Populate, Apply, L("cineWParentHint"))
end

function ix.cinematic.workspace.methods:InspectObjectLinks(canvas, object)
	local document = self.timeline
	local scope = {
		owner = self,
		canvas = canvas,
		document = document,
		current = function()
			return IsValid(self) and self.timeline == document and self.objectID == object.id and !self.item
				and TL.GetObject(document, object.id) == object
		end
	}

	if (object.kind != "camera") then InspectCasting(scope, object) end
	InspectParent(scope, object)
end

local function IsCastMember(document, object)
	return object and object.kind != "camera" and TL.GetObject(document, object.id) == object
end

local function CanAttachTo(document, targetID, object)
	return IsCastMember(document, object) and !TL.WouldCycle(document, targetID, object.id)
end

local function InspectAttachmentTarget(scope, track, params, apply)
	local document = scope.document
	local target = TL.GetObject(document, params.target)
	if (IsCastMember(document, target) and track.object == target.id) then return end

	local label = params.target == "" and L("cineWNone") or LinkLabel(document, params.target)
	Choice(scope, "cineWActor", label, function(add)
		ObjectOptions(document, add, function(candidate) return candidate.kind != "camera" end)
	end, function(candidate)
		if (!IsCastMember(document, candidate) or candidate == target) then return end

		local fields = {target = candidate.id}
		local parent = TL.GetObject(document, params.parent)
		if (parent and !CanAttachTo(document, candidate.id, parent)) then
			fields.parent, fields.bone = "", ""
		end

		apply(fields)
	end)
end

local function InspectAttachmentBone(scope, parent, name, apply)
	local owner = scope.owner
	local function SelectBone(candidate)
		if (candidate == name or !IsCastMember(scope.document, parent)) then return end
		apply({bone = candidate})
	end

	Choice(scope, "cineWParentBone", name != "" and name or L("cineWParentOrigin"), function(add)
		add(L("cineWParentOrigin"), "")
		local preview = ix.cinematic.previews.Get(owner.previewSet, parent.id)
		local bones, names = {}, {}
		for _, entry in ipairs(ix.cinematic.pick.Entries(preview)) do
			if (bones[entry.name]) then continue end
			bones[entry.name] = true
			names[#names + 1] = entry.name
		end

		table.sort(names)
		for _, bone in ipairs(names) do add(bone, bone) end
	end, SelectBone)
	owner:Field(scope.canvas, "cineWParentBoneName", name, function(text)
		local candidate = string.Trim(text)
		if (#candidate > ix.cinematic.event.MAX_STRING or candidate:find("%c")) then return false end
		SelectBone(candidate)
	end)
end

local function InspectAttachmentOffset(scope, params, apply)
	for _, group in ipairs(ATTACH_FIELDS) do
		local field, axes = group[1], group[2]
		for _, axis in ipairs(axes) do
			local component, key = axis[1], axis[2]
			local current = params[field][component]
			scope.owner:NumberField(scope.canvas, key, current, -TRANSFORM_LIMIT, TRANSFORM_LIMIT, function(value)
				if (value == current) then return end
				local updated = table.Copy(params[field])
				updated[component] = value
				apply({[field] = updated})
			end)
		end
	end
end

function ix.cinematic.workspace.methods:InspectAttachmentCue(canvas, track, item)
	local document = self.timeline
	local revision = self.snapshot
	local params = ix.cinematic.event.CleanParams(item.action, item.params)
	local scope = {
		owner = self,
		canvas = canvas,
		document = document,
		current = function()
			return IsValid(self) and self.timeline == document and self.track == track and self.item == item
				and TL.GetTrack(document, track.id) == track and table.HasValue(track.clips, item)
				and item.action == "char_parent"
		end
	}
	local function Apply(fields)
		if (!scope.current() or self.snapshot != revision) then return end
		item.params = istable(item.params) and item.params or {}
		for field, value in pairs(fields) do item.params[field] = value end
		self:Change()
	end

	InspectAttachmentTarget(scope, track, params, Apply)
	local mode = params.detach and ATTACH_MODES[3] or (params.bonemerge and ATTACH_MODES[2] or ATTACH_MODES[1])
	Choice(scope, "cineWAttachmentMode", L(mode[2]), function(add)
		for _, entry in ipairs(ATTACH_MODES) do add(L(entry[2]), entry[1]) end
	end, function(candidate)
		if (candidate == mode[1]) then return end
		Apply({detach = candidate == "detach", bonemerge = candidate == "merge"})
	end)
	if (params.detach) then return end

	local function Eligible(candidate)
		return CanAttachTo(document, params.target, candidate)
	end
	Choice(scope, "cineWParent", LinkLabel(document, params.parent), function(add)
		add(L("cineWNoParent"), false)
		ObjectOptions(document, add, Eligible)
	end, function(candidate)
		local id = candidate and candidate.id or ""
		if (id == params.parent or (candidate and !Eligible(candidate))) then return end
		Apply({parent = id, bone = ""})
	end)

	local parent = TL.GetObject(document, params.parent)
	if (!parent or !Eligible(parent) or params.bonemerge) then return end

	InspectAttachmentBone(scope, parent, params.bone, Apply)
	InspectAttachmentOffset(scope, params, Apply)
end
