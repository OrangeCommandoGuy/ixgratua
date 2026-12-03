local PLUGIN = PLUGIN

ix.pose = ix.pose or {}

local GHOST_RADIUS = 48
local GHOST_FLOOR = -8
local GHOST_CEILING = 88
local CHECK_RATE = 0.05

function ix.pose.ModelClass(client)
	client = client or LocalPlayer()

	return IsValid(client) and ix.anim.GetModelClass(client:GetModel()) or nil
end

function ix.pose.GetActLabel(act)
	return L2("poseAct"..act) or ix.pose.Label(act)
end

function ix.pose.EntryLabel(entry)
	local label = ix.pose.GetActLabel(entry.act)

	if (entry.count > 1) then
		return label.." "..entry.variant
	end

	return label
end

function ix.pose.DressLikePlayer(entity, client)
	if (!IsValid(entity) or !IsValid(client)) then
		return
	end

	entity:SetSkin(client:GetSkin())

	for i = 0, entity:GetNumBodyGroups() - 1 do
		entity:SetBodygroup(i, client:GetBodygroup(i))
	end

	local materials = entity:GetMaterials() or {}

	for i = 1, #materials do
		local sub = client:GetSubMaterial(i - 1)

		if (sub and sub != "") then
			entity:SetSubMaterial(i - 1, sub)
		end
	end

	entity:SetMaterial(client:GetMaterial())
	entity:SetModelScale(client:GetModelScale())
end

function ix.pose.SequenceFor(context, client)
	local modelClass = ix.pose.ModelClass(client)
	if (!modelClass or !istable(context)) then
		return nil
	end

	local stored = ix.act.stored[context.act]

	return ix.pose.SequenceName(stored and stored[modelClass], context.variant)
end

local definition = ix.pose.BaseDefinition()

definition.GetModel = function()
	local client = LocalPlayer()

	return IsValid(client) and client:GetModel() or nil
end

definition.OnGhostCreated = function(ghost, context)
	local client = LocalPlayer()

	ix.pose.DressLikePlayer(ghost, client)
	ghost:SetIK(false)
	ghost:SetRenderBounds(
		Vector(-GHOST_RADIUS, -GHOST_RADIUS, GHOST_FLOOR),
		Vector(GHOST_RADIUS, GHOST_RADIUS, GHOST_CEILING)
	)

	local name = ix.pose.SequenceFor(context, client)
	local sequence = name and ghost:LookupSequence(name)

	ghost.poseSequence = (sequence and sequence > 0) and sequence or nil
	ghost.poseCycle = 0
	ghost.poseCheckAt = 0

	if (ghost.poseSequence) then
		ghost:ResetSequence(ghost.poseSequence)
		ghost:SetCycle(0)
		ghost:SetPlaybackRate(0)
	end
end

definition.OnGhostThink = function(ghost, state)
	if (CurTime() >= (ghost.poseCheckAt or 0)) then
		local client = LocalPlayer()
		local pos = ghost:GetPos()

		ghost.poseCheckAt = CurTime() + CHECK_RATE
		ghost.poseContact = ix.pose.HasContact(client, pos)
		ghost.poseRoom = ix.pose.IsRoomEnough(client, pos)
	end

	if (!ghost.poseContact) then
		state.bValid = false
		state.invalidReason = "poseNoContact"
	elseif (!ghost.poseRoom) then
		state.bValid = false
		state.invalidReason = "poseBuried"
	end

	if (!ghost.poseSequence) then
		return
	end

	local duration = ghost:SequenceDuration(ghost.poseSequence)

	if (duration > 0) then
		ghost.poseCycle = (ghost.poseCycle + FrameTime() / duration) % 1
		ghost:SetCycle(ghost.poseCycle)
	end
end

ix.placement.Register(ix.pose.PLACEMENT_ID, definition)

function ix.pose.Request(act, variant, bInstant)
	netstream.Start("ixPoseBegin", act, variant, bInstant == true)
end

function ix.pose.OpenBrowser(categoryID)
	if (IsValid(ix.pose.browser)) then
		ix.pose.browser:Remove()
	end

	local browser = vgui.Create("ixPoseBrowser")
	if (!IsValid(browser)) then
		return
	end

	browser:SetCategory(categoryID)
	ix.pose.browser = browser

	return browser
end

local function ReleaseActCamera()
	local act = ix.plugin.Get("act")
	local cache = HOOKS_CACHE and HOOKS_CACHE["CalcView"]

	if (!act or !istable(cache)) then
		return
	end

	for i = 1, #cache do
		if (cache[i][1] == act) then
			cache[i][2] = function() end
		end
	end
end

hook.Add("InitializedPlugins", "ixPoseActCamera", ReleaseActCamera)

ReleaseActCamera()

function PLUGIN:CameraReleaseLock(client)
	if (!client:GetNetVar("actEnterAngle") or ix.gratua.IsInputBlocked()) then
		return
	end

	if (input.IsMouseDown(MOUSE_RIGHT)) then
		return true
	end
end

hook.Add("CreateWheelOptions", "ixPoseWheel", function(wheel)
	local client = LocalPlayer()
	if (!IsValid(client) or !client:GetCharacter()) then
		return
	end

	local categories = ix.pose.Build(ix.pose.ModelClass(client) or "")
	if (#categories == 0) then
		return
	end

	local colors = ix.gratua.colors
	local items = {}

	for i = 1, #categories do
		local category = categories[i]

		items[i] = {
			id = category.id,
			text = L(category.name),
			sub = category.aur,
			accent = colors.red,
			status = tostring(#category.entries),
			statusColor = colors.txDim,
			clickFunc = function(item)
				ix.pose.OpenBrowser(category.id)
				item.parent:Close()
			end
		}
	end

	wheel.options[#wheel.options + 1] = {
		id = "pose",
		text = L("poseWheel"),
		accent = colors.red,
		items = items,
		clickFunc = function(segment)
			ix.pose.OpenBrowser(categories[1].id)
			segment.parent:Close()
		end
	}
end)
