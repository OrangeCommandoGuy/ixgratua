local LocalPlayer = LocalPlayer
local IsValid = IsValid
local ipairs = ipairs
local player_GetAll = player.GetAll
local ClientsideModel = ClientsideModel
local hook_Add = hook.Add
local pairs = pairs
local ix = ix

ix.cinematic = ix.cinematic or {}

ix.cinematic.previews = ix.cinematic.previews or {}

ix.cinematic.previews.PLACEHOLDER = "models/hunter/blocks/cube025x025x025.mdl"

function ix.cinematic.previews.New()
	return {
		models = {},
		bones = {},
		poses = {}
	}
end

function ix.cinematic.previews.WantedModel(obj)
	if (obj.bindPlayer) then
		local ply = LocalPlayer()
		if (IsValid(ply) and ply:GetModel()) then return ply:GetModel(), ply end
	end

	if (obj.bindOther) then
		local me = LocalPlayer()

		for _, ply in ipairs(player_GetAll()) do
			if (ply != me and IsValid(ply)) then
				local model = ply:GetModel()
				if (model and model != "") then return model, ply end
			end
		end
	end

	return (obj.model and obj.model != "") and obj.model or ix.cinematic.previews.PLACEHOLDER
end

function ix.cinematic.previews.Model(set, obj)
	local wanted, source = ix.cinematic.previews.WantedModel(obj)
	local entry = set.models[obj.id]
	if (IsValid(entry) and entry._cineModel == wanted and entry._cineSource == source) then return entry end

	if (IsValid(entry)) then
		entry:Remove()
	end

	local model = ClientsideModel(wanted, RENDERGROUP_BOTH)
	if (!IsValid(model)) then
		set.models[obj.id] = nil

		return nil
	end

	model:SetNoDraw(false)
	model._cineModel = wanted
	model._cineSource = source
	model:SetupBones()

	ix.cinematic.runtime.SeedActorAppearance(model, source)
	if (IsValid(source)) then
		model:SetMaterial(source:GetMaterial())
	end

	set.models[obj.id] = model

	return model
end

function ix.cinematic.previews.ApplyAppearance(model, obj)
	ix.cinematic.runtime.ApplyActorVisual(model, obj, nil, 0)
end

hook_Add("PrePlayerDraw", "ixCinePreviewHidePlayer", function(ply)
	if (ply != LocalPlayer()) then return end

	local ed = ix.cinematic.editor
	if (!IsValid(ed) or !ed.timeline) then return end

	for _, obj in ipairs(ed.timeline.objects or {}) do
		if (obj.bindPlayer) then return true end
	end
end)

function ix.cinematic.previews.BoneIndex(model, name)
	local cache = model._cineBoneIndex
	if (!cache) then
		cache = {}
		model._cineBoneIndex = cache
	end

	local index = cache[name]
	if (index == nil) then
		index = model:LookupBone(name)
		if (index == nil or index < 0) then
			index = false
		end

		cache[name] = index
	end

	return index or nil
end

function ix.cinematic.previews.ResetTouched(set, id, model)
	for name in pairs(set.bones[id] or {}) do
		local index = ix.cinematic.previews.BoneIndex(model, name)
		if (index) then
			model:ManipulateBoneAngles(index, angle_zero)
			model:ManipulateBonePosition(index, vector_origin)
		end
	end

	for name in pairs(set.poses[id] or {}) do
		model:SetPoseParameter(name, 0)
	end

	set.bones[id], set.poses[id] = {}, {}
end

function ix.cinematic.previews.Apply(set, model, id, data, bSkipTransform)
	if (!IsValid(model) or !data) then return end

	if (!bSkipTransform) then
		if (data.pos) then
			model:SetPos(data.pos)
		end

		if (data.ang) then
			model:SetAngles(data.ang)
		end
	end

	for name, value in pairs(data.pose) do
		model:SetPoseParameter(name, value or 0)
		set.poses[id][name] = true
	end

	for name, value in pairs(data.locomotion or {}) do
		model:SetPoseParameter(name, value)
	end

	for name, value in pairs(data.bonerot) do
		local index = ix.cinematic.previews.BoneIndex(model, name)
		if (index) then
			model:ManipulateBoneAngles(index, value)
			set.bones[id][name] = true
		end
	end

	for name, value in pairs(data.bonepos) do
		local index = ix.cinematic.previews.BoneIndex(model, name)
		if (index) then
			model:ManipulateBonePosition(index, value)
			set.bones[id][name] = true
		end
	end

	if (model.SetFlexWeight and model.GetFlexIDByName) then
		for name, value in pairs(data.flex) do
			local flex = model:GetFlexIDByName(name)
			if (flex) then
				model:SetFlexWeight(flex, value or 0)
			end
		end
	end
end

function ix.cinematic.previews.ApplySequence(model, id, tl, t)
	local obj = ix.cinematic.timeline.GetObject(tl, id)
	if (!obj) then return end

	local source, index, cycle, _, _, _, authored = ix.cinematic.runtime.SampleActorSequence(tl, obj, t, model)
	if (obj.kind != "actor" and !source.duration and !authored and !model._cineAuthoredSequence) then return end

	index = index or 0
	if (model:GetSequence() != index) then
		model:ResetSequence(index)
	end

	model._cineAuthoredSequence = authored
	model:SetPlaybackRate(0)
	model:SetCycle(cycle)
end

function ix.cinematic.previews.SetVisible(set, bVisible)
	if (!set) then return end

	for _, model in pairs(set.models or {}) do
		if (IsValid(model)) then
			model:SetNoDraw(!bVisible or model._cineRemoved == true)
		end
	end

	set.hidden = !bVisible
end

function ix.cinematic.previews.RootBone(set, objectID)
	local model = set and set.models[objectID]
	if (!IsValid(model)) then return nil end
	if (model._cineRootBone != nil) then return model._cineRootBone or nil end

	local entries = ix.cinematic.pick.Entries(model)

	for _, entry in ipairs(entries) do
		if (!entry.parent) then
			model._cineRootBone = entry.name

			return entry.name
		end
	end

	model._cineRootBone = false

	return nil
end

function ix.cinematic.previews.Sync(set, tl, t, ctx)
	if (!set or !tl) then return end

	ctx = ctx or {}

	if (!ctx.RootBone) then
		ctx.RootBone = function(objectID) return ix.cinematic.previews.RootBone(set, objectID) end
	end

	local seen = {}
	local runtime = ix.cinematic.runtime
	local states = runtime.EvalAllActors(tl, t, ctx)
	local visualEvents, removed = runtime.ActorVisualEvents(tl, t, true)
	set.removed = removed

	for _, obj in ipairs(tl.objects or {}) do
		if (obj.kind == "camera") then continue end

		seen[obj.id] = true

		local model = ix.cinematic.previews.Model(set, obj)
		if (!IsValid(model)) then continue end

		model._cineRemoved = removed[obj.id]
		model:SetNoDraw(set.hidden == true or model._cineRemoved == true)
		model:SetupBones()
		ix.cinematic.previews.ResetTouched(set, obj.id, model)
		ix.cinematic.previews.ApplySequence(model, obj.id, tl, t)
		runtime.ApplyActorVisual(model, obj, visualEvents[obj.id], t)
		ix.cinematic.previews.Apply(set, model, obj.id, states[obj.id])
		model:InvalidateBoneCache()
	end

	for id, model in pairs(set.models) do
		if (!seen[id]) then
			if (IsValid(model)) then
				model:Remove()
			end

			set.models[id], set.bones[id], set.poses[id] = nil, nil, nil
		end
	end
end

function ix.cinematic.previews.Get(set, id)
	local model = set and set.models[id]

	return IsValid(model) and model or nil
end

function ix.cinematic.previews.Clear(set)
	for id, model in pairs((set and set.models) or {}) do
		if (IsValid(model)) then
			model:Remove()
		end

		set.models[id] = nil
	end

	if (set) then
		set.bones, set.poses = {}, {}
		set.removed = nil
	end
end

function ix.cinematic.previews.Count(set)
	local n = 0

	for _, model in pairs((set and set.models) or {}) do
		if (IsValid(model)) then
			n = n + 1
		end
	end

	return n
end
