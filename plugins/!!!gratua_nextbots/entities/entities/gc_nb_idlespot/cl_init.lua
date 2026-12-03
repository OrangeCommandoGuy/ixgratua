include("shared.lua")

function ENT:Draw()
	local client = LocalPlayer()
	if (!IsValid(client) or client:GetMoveType() != MOVETYPE_NOCLIP) then return end

	render.SetColorModulation(0.2, 1, 0.4)
	self:DrawModel()
	render.SetColorModulation(1, 1, 1)

	local pos = self:GetPos()
	render.SetColorMaterial()
	render.DrawLine(pos, pos + self:GetForward() * 32, Color(120, 255, 160), false)
end

ix.esp.Register("gc_nb_idlespot", {
	accent = "green",
	offset = Vector(0, 0, 18),
	range = 3072,
	Filter = function(client)
		return client:GetMoveType() == MOVETYPE_NOCLIP
	end,
	label = function(entity)
		local tag = entity:GetSpotTag()

		return tag != "" and tag or "—"
	end
})
