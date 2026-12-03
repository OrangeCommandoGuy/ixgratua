local IsValid = IsValid
local ClientsideModel = ClientsideModel
local ipairs = ipairs
local ix = ix
local Color = Color
local pairs = pairs

ix.cinematic = ix.cinematic or {}

ix.cinematic.onion = ix.cinematic.onion or {}

function ix.cinematic.onion.NewGhosts()
	return {
		models = {},
		bones = {},
		poses = {}
	}
end

local function GhostFor(ghosts, id, index, model)
	local key = id.."#"..index
	local entry = ghosts.models[key]

	if (IsValid(entry) and entry._cineModel == model) then return entry, key end

	if (IsValid(entry)) then
		entry:Remove()
	end

	local m = ClientsideModel(model, RENDERGROUP_TRANSLUCENT)
	if (!IsValid(m)) then
		ghosts.models[key] = nil

		return nil, key
	end

	m:SetNoDraw(false)
	m._cineModel = model
	m:SetRenderMode(RENDERMODE_TRANSALPHA)
	m:SetupBones()

	ghosts.models[key] = m

	return m, key
end

function ix.cinematic.onion.Targets(tl, selectedID, all)
	local out = {}

	for _, obj in ipairs((tl and tl.objects) or {}) do
		if (obj.kind == "camera") then continue end

		if (all or !selectedID or obj.id == selectedID) then
			out[#out + 1] = obj
		end
	end

	return out
end

function ix.cinematic.onion.Sync(ghosts, state, tl, t, duration, selectedID)
	if (!ghosts) then return 0 end

	local times = ix.cinematic.onion.Times(state, t, duration)
	local live = {}

	if (#times > 0 and tl) then
		local targets = ix.cinematic.onion.Targets(tl, selectedID, state.allActors)

		for _, obj in ipairs(targets) do
			local model = (obj.model and obj.model != "") and obj.model
				or ix.cinematic.previews.PLACEHOLDER

			for index, ghost in ipairs(times) do
				local m, key = GhostFor(ghosts, obj.id, index, model)
				if (!IsValid(m)) then continue end

				live[key] = true
				m:SetupBones()
				ix.cinematic.previews.ResetTouched(ghosts, key, m)

				local data = ix.cinematic.runtime.EvalActor(tl, obj.id, ghost.t)

				if (data and !data.pos and obj.pos) then
					data.pos = ix.cinematic.util.ToVector(obj.pos)
				end

				if (data and !data.ang and obj.ang) then
					data.ang = ix.cinematic.util.ToAngle(obj.ang)
				end

				ix.cinematic.previews.Apply(ghosts, m, key, data)

				local c = ghost.colour
				m:SetColor(Color(c.r, c.g, c.b, ghost.alpha))
			end
		end
	end

	local n = 0

	for key, m in pairs(ghosts.models) do
		if (live[key]) then
			n = n + 1
		else
			if (IsValid(m)) then
				m:Remove()
			end

			ghosts.models[key], ghosts.bones[key], ghosts.poses[key] = nil, nil, nil
		end
	end

	return n
end

function ix.cinematic.onion.ClearGhosts(ghosts)
	for key, m in pairs((ghosts and ghosts.models) or {}) do
		if (IsValid(m)) then
			m:Remove()
		end

		ghosts.models[key] = nil
	end

	if (ghosts) then
		ghosts.bones, ghosts.poses = {}, {}
	end
end

function ix.cinematic.onion.CountGhosts(ghosts)
	local n = 0

	for _, m in pairs((ghosts and ghosts.models) or {}) do
		if (IsValid(m)) then
			n = n + 1
		end
	end

	return n
end
