local PLUGIN = PLUGIN
local PARLEY_HOOK_PRIORITY = 2999

function PLUGIN:GetHookCallPriority(name)
	if (name == "CalcView" or name == "PreDrawHUD"
		or name == "PreDrawViewModel" or name == "PreDrawPlayerHands") then
		return PARLEY_HOOK_PRIORITY
	end
end

local function GetSpeakerModel(entity)
	local body = ix.ragdoll and ix.ragdoll.GetBody and ix.ragdoll.GetBody(entity)
	if (IsValid(body)) then return body end

	if (entity:GetClass() == "ix_gc_propagandor") then
		local projection = entity:GetProjection()
		if (IsValid(projection)) then return projection end
	end

	return entity
end

function PLUGIN:GetObservableEntity(dialogue)
	local rootEntity = dialogue.rootEntity
	local participants = dialogue.participants

	if (!IsValid(rootEntity) or !istable(participants)) then
		return
	end

	local speaker = dialogue.currentSpeaker

	return GetSpeakerModel(IsValid(speaker) and speaker or rootEntity)
end

local traceMin = Vector(-10, -10, -10)
local traceMax = Vector(10, 10, 10)

function PLUGIN:GetObservableTransform(entity, distance)
	local headBone = entity:LookupBone("ValveBiped.Bip01_Head1")
	local eyesIdx = entity:LookupAttachment("eyes")
	local eyesAtt = (eyesIdx and eyesIdx > 0) and entity:GetAttachment(eyesIdx) or nil

	local focus, ang, fov

	if (headBone or eyesAtt) then
		focus = (headBone and entity:GetBonePosition(headBone)) or (eyesAtt and eyesAtt.Pos)
			or entity:LocalToWorld(entity:OBBCenter())
		ang = (eyesAtt and LerpAngle(0.1, entity:EyeAngles(), eyesAtt.Ang))
			or LerpAngle(0.1, entity:EyeAngles(), entity:GetBoneMatrix(headBone):GetAngles())
		fov = 15
		distance = distance or 128
	else
		local scale = entity:GetModelScale()
		local mins, maxs = entity:GetModelRenderBounds()
		local radius = math.max((maxs - mins):Length() * 0.5 * scale, 8)
		focus = entity:LocalToWorld(Vector((mins.x + maxs.x) * 0.5, (mins.y + maxs.y) * 0.5, Lerp(0.62, mins.z, maxs.z)) * scale)
		fov = 34
		distance = distance or (radius / math.sin(math.rad(fov) * 0.5) * 1.1)
		ang = Angle(-6, entity:GetAngles().y + 28, 0)
	end

	local camPos = focus + ang:Forward() * distance

	local trace = util.TraceHull({
		start = focus,
		endpos = camPos,
		filter = {entity, LocalPlayer()},
		mins = traceMin,
		maxs = traceMax,
		mask = MASK_SOLID_BRUSHONLY
	})

	local pos = trace.Hit and trace.HitPos or camPos
	local camAng = (focus - pos):Angle()

	return pos, camAng, fov, focus
end

local LN001 = math.log(0.01)

local function DampFrac(settle, dt)
	if (ix.camera and ix.camera.DampFrac) then return ix.camera.DampFrac(settle, dt) end
	if (settle <= 0 or dt <= 0) then return 1 end
	return 1 - math.exp(LN001 * dt / settle)
end

local function Deadzone(held, live, dz, sz)
	local delta = live - held
	local d = delta:Length()
	if (d <= dz) then return held end
	delta = delta / d
	local excess = d - dz
	if (sz > 0 and excess < sz) then
		excess = excess * (excess / sz)
	end

	return held + delta * excess
end

local SETTLE_POS = 0.12
local SETTLE_AIM = 0.10
local DEAD_ZONE  = 2
local SOFT_ZONE  = 4

local CHARACTER_CLASSES = {
	gc_actor = true,
	gc_vendor = true,
	ix_gc_scenic_character = true
}

local framePos, frameAng, frameFOV, heldPos, heldFocus, lastSpeaker
local renderScope

local function IsCharacter(entity)
	return entity:IsPlayer() or entity:IsNPC() or entity:IsNextBot() or entity:IsRagdoll()
		or entity.isCompanion or CHARACTER_CLASSES[entity:GetClass()]
end

local function HideEntity(scope, entity)
	if (!IsValid(entity) or entity:IsWorld() or entity == scope.focusEntity or scope.hidden[entity]) then return end

	scope.hidden[entity] = true

	if (!entity:GetNoDraw()) then
		scope.changed[entity] = true
		entity:SetNoDraw(true)
	end

	for _, child in ipairs(entity:GetChildren()) do
		HideEntity(scope, child)
	end

	local weapon = entity.GetActiveWeapon and entity:GetActiveWeapon()
	if (IsValid(weapon) and weapon:GetOwner() == entity) then
		HideEntity(scope, weapon)
	end
end

local function RenderTargetName()
	local target = render.GetRenderTarget()

	return target and target:GetName()
end

local function BeginCameraRender(view, bInset)
	local scope = {
		focusEntity = view.focusEntity,
		frame = view.frame,
		bInset = bInset,
		target = RenderTargetName(),
		hidden = {},
		changed = {}
	}
	renderScope = scope

	for _, entity in ents.Iterator() do
		if (IsValid(entity) and IsCharacter(entity)) then
			HideEntity(scope, entity)
		end
	end
end

local function EndCameraRender()
	local scope = renderScope
	if (!scope) then return end

	renderScope = nil

	for entity in pairs(scope.changed) do
		if (IsValid(entity)) then
			entity:SetNoDraw(false)
		end
	end
end

local function GetCameraRender()
	local scope = renderScope
	if (scope and RenderTargetName() == scope.target) then
		return scope
	end
end

function ix.dialogues:GetCameraView()
	local view = self.camView
	if (!view or view.frame != FrameNumber() or !IsValid(view.focusEntity)) then return end

	local client = LocalPlayer()
	if (!IsValid(client)) then return end

	local dialogue = self:GetClient(client.ixCurrentDialogue)
	if (!dialogue or dialogue != view.dialogue or dialogue:IsClosed() or !IsValid(dialogue.rootEntity)) then return end

	return view
end

function ix.dialogues:IsCameraEntityHidden(entity)
	return renderScope and renderScope.hidden[entity]
end

function ix.dialogues:IsCameraSpeaker(entity)
	local scope = GetCameraRender()

	return scope and scope.focusEntity == entity
end

local function DrawInset(view, w, h)
	BeginCameraRender(view, true)

	render.RenderView({
		origin = view.origin,
		angles = view.angles,
		fov = view.fov,
		x = 0,
		y = 0,
		w = w,
		h = h,
		drawviewer = view.drawviewer,
		drawhud = false,
		drawmonitors = false,
		drawviewmodel = false,
		dopostprocess = false
	})
end

function ix.dialogues:RenderCameraInset(w, h)
	local view = self:GetCameraView()
	if (!view or renderScope) then return false end

	local ok, err = pcall(DrawInset, view, w, h)

	EndCameraRender()

	if (!ok) then
		ErrorNoHalt("[ixDialogue] inset render failed: "..tostring(err).."\n")
	end

	return ok
end

function PLUGIN:RenderScene(origin, angles)
	if (renderScope or render.GetRenderTarget()) then return end

	local view = ix.dialogues:GetCameraView()
	if (view and view.origin == origin and view.angles == angles) then
		BeginCameraRender(view, false)
	end
end

function PLUGIN:PreDrawHUD()
	local scope = GetCameraRender()
	if (scope and !scope.bInset) then
		EndCameraRender()
	end
end

function PLUGIN:PreRender()
	local scope = renderScope
	if (scope and scope.frame != FrameNumber()) then
		EndCameraRender()
	end
end

function PLUGIN:PostRender()
	local scope = renderScope
	if (scope and !scope.bInset) then
		EndCameraRender()
	end
end

function PLUGIN:PreDrawViewModel(_, client)
	if (client == LocalPlayer() and GetCameraRender()) then
		return true
	end
end

function PLUGIN:PreDrawPlayerHands(_, _, client)
	if (client == LocalPlayer() and GetCameraRender()) then
		return true
	end
end

function PLUGIN:CalcView(client, pos, angles, fov)
	local ft = FrameTime()
	local dialogue = ix.dialogues:PlayerInDialogue(client) and ix.dialogues.clientActive[client.ixCurrentDialogue]

	if (dialogue) then
		local def = ix.dialogues:Get(dialogue.id)
		if (dialogue:IsClosed() or (def and def.presentation == "comlink")) then
			framePos, frameAng, frameFOV, heldPos, heldFocus, lastSpeaker = nil, nil, nil, nil, nil, nil
			ix.dialogues.camView = nil

			return
		end
	end

	local speaker = dialogue and self:GetObservableEntity(dialogue)
	speaker = IsValid(speaker) and speaker or nil

	if (!speaker) then
		framePos, frameAng, frameFOV, heldPos, heldFocus, lastSpeaker = nil, nil, nil, nil, nil, nil
		ix.dialogues.camView = nil

		return
	end

	local bCut = (lastSpeaker and lastSpeaker != speaker) and true or false
	lastSpeaker = speaker

	local targetPos, targetAng, targetFOV, focus = self:GetObservableTransform(speaker)
	focus = focus or targetPos

	if (bCut or !framePos) then
		framePos, frameAng, frameFOV = targetPos, targetAng, targetFOV
		heldPos, heldFocus = targetPos, focus
	else
		heldPos = Deadzone(heldPos, targetPos, DEAD_ZONE, SOFT_ZONE)
		heldFocus = Deadzone(heldFocus, focus, DEAD_ZONE, SOFT_ZONE)
		framePos = LerpVector(DampFrac(SETTLE_POS, ft), framePos, heldPos)
		frameAng = LerpAngle(DampFrac(SETTLE_AIM, ft), frameAng, (heldFocus - framePos):Angle())
		frameFOV = Lerp(DampFrac(SETTLE_POS, ft), frameFOV, targetFOV)
	end

	local drawViewer = speaker == client
	ix.dialogues.camView = {
		origin = framePos,
		angles = frameAng,
		fov = frameFOV,
		frame = FrameNumber(),
		dialogue = dialogue,
		focusEntity = speaker,
		drawviewer = drawViewer
	}

	return {
		origin = framePos,
		angles = frameAng,
		fov = frameFOV,
		drawviewer = drawViewer
	}
end
