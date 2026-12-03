VFX.veil = "cloak"
VFX.order = 20
VFX.bMasked = true
VFX.maskMode = "inside"
VFX.blend = "alpha"
VFX.atlas = "effects/dodge_overlay"

local CLONE_COUNT = 5
local CLONE_ALPHA = 0.25
local CLONE_SPREAD = 0
local CLONE_FOLLOW = 15

local drawColor = Color(255, 255, 255, 255)

function VFX:OnStart(ent, state)
	self:CreateClones(ent, state, CLONE_COUNT, true)
end

function VFX:DrawWorld(ent, state)
	self:DrawClones(ent, state, CLONE_ALPHA, CLONE_SPREAD, CLONE_FOLLOW)
end

function VFX:DrawMasked(ent, state)
	local scale = self:GetScale(ent)

	ix.vfx.atlas.AddQuad(self.atlas,
		ent:GetPos(),
		self:GetBillboardNormal(ent),
		64 * scale, 256 * scale, drawColor, 0)
end

function VFX:OnEnd(ent, state)
	self:RemoveClones(state)
end
