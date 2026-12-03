local PLAYER = FindMetaTable("Player")
local PLUGIN = PLUGIN

function PLAYER:UpdateFlashlight()
	local proj = self.ixFlashlightProj

	if (!IsValid(proj)) then return end

	proj:SetLocalPos(self:WorldToLocal(self:EyePos()) + PLUGIN.HEAD_OFFSET)
	proj:SetLocalAngles(self:WorldToLocalAngles(self:EyeAngles()))
end

function PLAYER:CreateFlashlight()
	self:RemoveFlashlight(true)

	local proj = ents.Create("env_projectedtexture")

	if (!IsValid(proj)) then return end

	proj:SetParent(self)
	proj:SetKeyValue("enableshadows", 1)
	proj:SetKeyValue("nearz", PLUGIN.LIGHT_NEARZ)
	proj:SetKeyValue("farz", PLUGIN.LIGHT_FARZ)
	proj:SetKeyValue("lightfov", PLUGIN.LIGHT_FOV)
	proj:SetKeyValue("lightcolor", PLUGIN.LIGHT_COLOR)
	proj:Spawn()
	proj:Input("SpotlightTexture", NULL, NULL, PLUGIN.LIGHT_TEXTURE)

	self.ixFlashlightProj = proj
	self:UpdateFlashlight()

	PLUGIN.flashlights[self] = proj

	self:EmitSound("everfall/republiccommando/int_gen_headlighton_01.wav")

	self.bIxFlashlightOn = true
end

function PLAYER:RemoveFlashlight(bForced)
	if (IsValid(self.ixFlashlightProj)) then
		self.ixFlashlightProj:Remove()
	end

	self.ixFlashlightProj = nil
	self.ixFlashlightPos = nil
	self.ixFlashlightAng = nil
	PLUGIN.flashlights[self] = nil

	if (!bForced and self.bIxFlashlightOn) then
		self:EmitSound("everfall/republiccommando/int_gen_headlightoff_01.wav")
	end

	self.bIxFlashlightOn = false
end
