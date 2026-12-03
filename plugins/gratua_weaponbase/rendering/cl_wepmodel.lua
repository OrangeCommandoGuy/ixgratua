ix.wepModel = ix.wepModel or {}

local MAX_ELEMENT_DEPTH = 64
local EMPTY_TABLE = {}

local function OffsetTransform(pos, ang, offset, rotation)
	pos = pos + ang:Forward() * offset.x + ang:Right() * offset.y + ang:Up() * offset.z
	ang = Angle(ang.p, ang.y, ang.r)
	ang:RotateAroundAxis(ang:Up(), rotation.y)
	ang:RotateAroundAxis(ang:Right(), rotation.p)
	ang:RotateAroundAxis(ang:Forward(), rotation.r)

	return pos, ang
end

function ix.wepModel.GetBoneOrientation(wep, basetab, tab, ent, boneOverride, depth)
	if (!IsValid(ent) or ent:IsDormant()) then return end
	if ((depth or 0) >= MAX_ELEMENT_DEPTH) then return end

	local pos, ang, bone, localPos, localAng

	if (tab.rel and tab.rel != "") then
		local relativeElement = basetab[tab.rel]
		if (!relativeElement) then return end

		pos, ang, bone, localPos, localAng = ix.wepModel.GetBoneOrientation(
			wep,
			basetab,
			relativeElement,
			ent,
			nil,
			(depth or 0) + 1
		)
		if (!pos) then return end

		pos, ang = OffsetTransform(pos, ang, relativeElement.pos, relativeElement.angle)
		localPos, localAng = OffsetTransform(localPos, localAng, relativeElement.pos, relativeElement.angle)
	else
		local boneName = boneOverride or tab.bone or "ValveBiped.Bip01_R_Hand"
		bone = ent:LookupBone(boneName)

		if (!bone or bone < 0 or ent:GetBoneName(bone) != boneName) then
			ent:SetupBones()
			bone = ent:LookupBone(boneName)
		end

		if (!bone or bone < 0 or ent:GetBoneName(bone) != boneName) then
			if (ent != wep) then return end

			return ent:GetPos(), ent:GetAngles(), nil, Vector(), Angle()
		end

		local m = ent:GetBoneMatrix(bone)

		if (!m) then
			ent:SetupBones()
			m = ent:GetBoneMatrix(bone)
		end

		if (!m) then return end

		pos, ang = m:GetTranslation(), m:GetAngles()

		local owner = wep:GetOwner()

		if (IsValid(owner) and owner:IsPlayer()
			and ent == owner:GetViewModel() and wep.ViewModelFlip) then
			ang.r = -ang.r
		end

		localPos, localAng = Vector(), Angle()
	end

	return pos, ang, bone, localPos, localAng
end

function ix.wepModel.DrawWorldModel(wep)
	if (wep.ShowWorldModel == nil or wep.ShowWorldModel) then
		wep:DrawModel()
	end

	wep:CreateModels(wep.WElements)

	if (!wep.WElements) then
		wep:OnDrawWM()

		return
	end

	if (!wep.wRenderOrder) then
		wep.wRenderOrder = {}

		for elementName, element in pairs(wep.WElements) do
			if (element.type == "Model") then
				table.insert(wep.wRenderOrder, 1, elementName)
			elseif (element.type == "Sprite" or element.type == "Quad") then
				table.insert(wep.wRenderOrder, elementName)
			end
		end
	end

	local owner = wep:GetOwner()
	local boneEnt = IsValid(owner) and owner or wep
	local renderedModel

	for _, elementName in pairs(wep.wRenderOrder) do
		local element = wep.WElements[elementName]
		if (!element) then
			wep.wRenderOrder = nil
			break
		end

		if (element.hide) then continue end

		local pos, ang, bone, localPos, localAng = ix.wepModel.GetBoneOrientation(
			wep,
			wep.WElements,
			element,
			boneEnt
		)

		local model = element.modelEnt
		local sprite = element.spriteMaterial

		if (!pos) then
			if (IsValid(model)) then
				model.ixWElementReady = nil
			end

			continue
		end

		if (element.type != "Model" or !IsValid(model)) then
			if (element.type == "Sprite" and sprite) then
				local drawpos = pos + ang:Forward() * element.pos.x + ang:Right() * element.pos.y + ang:Up() * element.pos.z
				render.SetMaterial(sprite)
				render.DrawSprite(drawpos, element.size.x, element.size.y, element.color)
			elseif (element.type == "Quad" and element.draw_func) then
				local drawpos = pos + ang:Forward() * element.pos.x + ang:Right() * element.pos.y + ang:Up() * element.pos.z
				ang:RotateAroundAxis(ang:Up(), element.angle.y)
				ang:RotateAroundAxis(ang:Right(), element.angle.p)
				ang:RotateAroundAxis(ang:Forward(), element.angle.r)

				cam.Start3D2D(drawpos, ang, element.size)
				element.draw_func(wep)
				cam.End3D2D()
			end

			continue
		end

		local parentModel = boneEnt:GetModel()
		local following = model:IsEffectActive(EF_FOLLOWBONE)

		if (!model.ixWElementReady
			or !model:GetPredictable()
			or model:GetParent() != boneEnt
			or model.ixWElementParentModel != parentModel
			or following != (bone != nil)
			or model:GetParentAttachment() != (bone or 0)
			or model:IsEffectActive(EF_BONEMERGE)
			or model:IsEffectActive(EF_BONEMERGE_FASTCULL)
			or model:GetMoveType() != MOVETYPE_NONE) then
			model:RemoveEffects(EF_BONEMERGE + EF_BONEMERGE_FASTCULL)
			model:SetMoveType(MOVETYPE_NONE)

			if (bone) then
				model:FollowBone(boneEnt, bone)
			else
				model:RemoveEffects(EF_FOLLOWBONE)
				model:SetParent(boneEnt, -1)
			end

			model:SetPredictable(true)
			model.ixWElementReady = true
			model.ixWElementParentModel = parentModel
		end

		localPos, localAng = OffsetTransform(localPos, localAng, element.pos, element.angle)
		model:SetLocalPos(localPos)
		model:SetLocalAngles(localAng)

		local matrix = Matrix()
		matrix:Scale(element.size)
		model:EnableMatrix("RenderMultiply", matrix)

		if (element.material == "") then
			model:SetMaterial("")
		elseif (model:GetMaterial() != element.material) then
			model:SetMaterial(element.material)
		end

		if (element.skin and element.skin != model:GetSkin()) then
			model:SetSkin(element.skin)
		end

		for id, value in pairs(element.bodygroup or EMPTY_TABLE) do
			if (model:GetBodygroup(id) != value) then
				model:SetBodygroup(id, value)
			end
		end

		if (element.surpresslightning) then
			render.SuppressEngineLighting(true)
		end

		render.SetColorModulation(element.color.r / 255, element.color.g / 255, element.color.b / 255)
		render.SetBlend(element.color.a / 255)
		model:DrawModel()

		if (elementName == wep.trailElement) then
			renderedModel = model
		end

		render.SetBlend(1)
		render.SetColorModulation(1, 1, 1)

		if (element.surpresslightning) then
			render.SuppressEngineLighting(false)
		end
	end

	wep:OnDrawWM(renderedModel)
end

function ix.wepModel.EnsureOffhand(wep)
	local model = wep.ixOffhandModel

	if (IsValid(model) and wep.ixOffhandPath == wep.WorldModel) then return model end

	if (IsValid(model)) then
		model:Remove()
	end

	if (!wep.WorldModel or wep.WorldModel == "") then return end

	util.PrecacheModel(wep.WorldModel)

	model = ClientsideModel(wep.WorldModel, RENDER_GROUP_OPAQUE_ENTITY)

	if (!IsValid(model)) then return end

	model:SetNoDraw(true)
	wep.ixOffhandModel = model
	wep.ixOffhandPath = wep.WorldModel
	wep.ixOffhandRootInv = nil

	return model
end

function ix.wepModel.GetOffhandMuzzle(wep)
	local model = wep.ixOffhandModel

	if (!IsValid(model)) then return end

	local id = model:LookupAttachment(wep.muzzleAttachmentName or "muzzle_flash")

	if (!id or id < 1) then return end

	local att = model:GetAttachment(id)

	if (!att or !isvector(att.Pos) or att.Pos == vector_origin) then return end

	return att.Pos
end

function ix.wepModel.RemoveOffhand(wep)
	if (IsValid(wep.ixOffhandModel)) then
		wep.ixOffhandModel:Remove()
	end

	wep.ixOffhandModel, wep.ixOffhandPath, wep.ixOffhandRootInv = nil, nil, nil
end

function ix.wepModel.OffhandRootInverse(wep, model)
	if (wep.ixOffhandRootInv) then return wep.ixOffhandRootInv end

	local index = model:LookupBone(wep.DualRootBone or "ValveBiped.Bip01_R_Hand") or 0

	model:SetPos(vector_origin)
	model:SetAngles(angle_zero)
	model:SetupBones()

	local root = model:GetBoneMatrix(index)

	if (!root) then return end

	wep.ixOffhandRootInv = root:GetInverse()

	return wep.ixOffhandRootInv
end

function ix.wepModel.DrawDual(wep)
	local guns = wep.guns

	if (!guns or #guns < 2) then return end

	local owner = wep:GetOwner()

	if (!IsValid(owner) or !owner.LookupBone) then return end

	local boneName = guns[2].bone or wep.dualHandBones[2]
	local boneIndex = owner:LookupBone(boneName)

	if (!boneIndex) then return end

	local hand = owner:GetBoneMatrix(boneIndex)

	if (!hand) then return end

	local model = ix.wepModel.EnsureOffhand(wep)

	if (!IsValid(model)) then return end

	local inverse = ix.wepModel.OffhandRootInverse(wep, model)

	if (!inverse) then return end

	local target = hand

	if (wep.dualMirrorRoll) then
		local flip = Matrix()
		flip:SetAngles(Angle(0, 0, 180))
		target = target * flip

		local body = inverse:GetTranslation()
		local restore = Matrix()
		restore:SetTranslation(Vector(0, -2 * body.y, -2 * body.z))
		target = target * restore
	end

	local tune = wep.DualAngleOffset

	if (tune) then
		local rot = Matrix()
		rot:SetAngles(tune)
		target = target * rot
	end

	local offset = wep.dualOffset

	if (offset and offset != vector_origin) then
		local shift = Matrix()
		shift:SetTranslation(offset)
		target = target * shift
	end

	target = target * inverse

	model:SetPos(target:GetTranslation())
	model:SetAngles(target:GetAngles())
	model:SetSkin(wep:GetSkin())
	model:DrawModel()
end

function ix.wepModel.CreateModels(wep, tab)
	local models = wep.ixWElementModels

	for elementName, entry in pairs(models or EMPTY_TABLE) do
		local element, model = entry.element, entry.model
		local current = tab and tab[elementName]

		if (!current
			or current != element
			or current.type != "Model"
			or current.modelEnt != model
			or !IsValid(model)
			or current.model != model:GetModel()) then
			if (IsValid(model)) then
				model:Remove()
			end

			if (element.modelEnt == model) then
				element.modelEnt, element.createdModel = nil, nil
			end

			models[elementName] = nil
			wep.wRenderOrder = nil
		end
	end

	if (!tab) then
		wep.ixWElementModels = nil
		wep.wRenderOrder = nil

		return
	end

	if (!models) then
		models = {}
		wep.ixWElementModels = models
		wep:CallOnRemove("ixWElementModels", wep.CreateModels)
	end

	local count = 0

	for elementName, element in pairs(tab) do
		if (element.type == "Model" or element.type == "Sprite" or element.type == "Quad") then
			count = count + 1
		end

		if (element.type == "Model"
			and element.model
			and element.model != ""
			and string.find(element.model, ".mdl", 1, true)) then
			if (IsValid(element.modelEnt) and element.modelEnt:GetModel() != element.model) then
				element.modelEnt:Remove()
			end

			if (!IsValid(element.modelEnt)) then
				util.PrecacheModel(element.model)
				element.modelEnt = ClientsideModel(element.model, RENDER_GROUP_VIEW_MODEL_OPAQUE)
				wep.wRenderOrder = nil
			end

			local model = element.modelEnt

			if (!IsValid(model)) then
				element.modelEnt, element.createdModel = nil, nil

				continue
			end

			model:SetNoDraw(true)
			element.createdModel = element.model

			if (!models[elementName]) then
				models[elementName] = {element = element, model = model}
			end
		elseif (element.type == "Sprite"
			and element.sprite
			and element.sprite != ""
			and (!element.spriteMaterial or element.createdSprite != element.sprite)) then
			local spriteName = element.sprite.."-"
			local params = {["$basetexture"] = element.sprite}

			for _, option in ipairs({"nocull", "additive", "vertexalpha", "vertexcolor", "ignorez"}) do
				local enabled = element[option]
				params["$"..option] = enabled and 1 or nil
				spriteName = spriteName..(enabled and "1" or "0")
			end

			element.createdSprite = element.sprite
			element.spriteMaterial = CreateMaterial(spriteName, "UnlitGeneric", params)
			wep.wRenderOrder = nil
		end
	end

	if (!wep.wRenderOrder) then return end

	if (#wep.wRenderOrder != count) then
		wep.wRenderOrder = nil

		return
	end

	for _, elementName in ipairs(wep.wRenderOrder) do
		if (!tab[elementName]) then
			wep.wRenderOrder = nil

			break
		end
	end
end

function ix.wepModel.UpdateBonePositions(wep, vm)
	if (!wep.ViewModelBoneMods) then
		ix.wepModel.ResetBonePositions(vm)

		return
	end

	if (!vm:GetBoneCount()) then return end

	local allbones = {}
	for i = 0, vm:GetBoneCount() do
		local bonename = vm:GetBoneName(i)
		allbones[bonename] = wep.ViewModelBoneMods[bonename] or {
			scale = Vector(1, 1, 1),
			pos = Vector(0, 0, 0),
			angle = Angle(0, 0, 0)
		}
	end

	for k, v in pairs(allbones) do
		local bone = vm:LookupBone(k)
		if (!bone) then continue end

		local s = Vector(v.scale.x, v.scale.y, v.scale.z)
		local p = Vector(v.pos.x, v.pos.y, v.pos.z)
		local ms = Vector(1, 1, 1)

		local cur = vm:GetBoneParent(bone)
		while (cur >= 0) do
			local pscale = allbones[vm:GetBoneName(cur)].scale
			ms = ms * pscale
			cur = vm:GetBoneParent(cur)
		end

		s = s * ms

		if (vm:GetManipulateBoneScale(bone) != s) then
			vm:ManipulateBoneScale(bone, s)
		end

		if (vm:GetManipulateBoneAngles(bone) != v.angle) then
			vm:ManipulateBoneAngles(bone, v.angle)
		end

		if (vm:GetManipulateBonePosition(bone) != p) then
			vm:ManipulateBonePosition(bone, p)
		end
	end
end

function ix.wepModel.ResetBonePositions(vm)
	if (!vm:GetBoneCount()) then return end

	for i = 0, vm:GetBoneCount() do
		vm:ManipulateBoneScale(i, Vector(1, 1, 1))
		vm:ManipulateBoneAngles(i, Angle(0, 0, 0))
		vm:ManipulateBonePosition(i, Vector(0, 0, 0))
	end
end

function table.FullCopy(tab)
	if (!tab) then return nil end

	local res = {}
	for k, v in pairs(tab) do
		if (type(v) == "table") then
			res[k] = table.FullCopy(v)
		elseif (type(v) == "Vector") then
			res[k] = Vector(v.x, v.y, v.z)
		elseif (type(v) == "Angle") then
			res[k] = Angle(v.p, v.y, v.r)
		else
			res[k] = v
		end
	end

	return res
end
