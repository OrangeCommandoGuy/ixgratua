local PLUGIN = PLUGIN

function PLUGIN:CreateClientsideRagdoll(entity, ragdoll)
	if (!entity:IsNextBot()) then return end

	entity.ixCSRagdoll = ragdoll
	ragdoll:SetOwner(entity)
end

netstream.Hook("ix.gratuaNB.WeakpointHit", function(entity, id, pos)
	local def

	if (IsValid(entity) and istable(entity.weakpoints)) then
		for i = 1, #entity.weakpoints do
			local wp = entity.weakpoints[i]

			if ((wp.id or (istable(wp.bone) and wp.bone[1] or wp.bone) or i) == id) then
				def = wp
				break
			end
		end
	end

	local client = LocalPlayer()

	if (IsValid(client)) then
		client:EmitSound(
			def and def.confirmSound or "buttons/lightswitch2.wav",
			60,
			def and def.confirmPitch or 160,
			0.35,
			CHAN_STATIC
		)
	end

	hook.Run("GratuaWeakpointHitConfirm", entity, id, pos, def)
end)

local healPulses = {}

netstream.Hook("ix.gratuaNB.Heal", function(target, medic)
	if (!IsValid(target)) then return end

	healPulses[target] = CurTime() + 0.9
end)

function PLUGIN:DrawHealPulses()
	for target, until_ in pairs(healPulses) do
		local left = until_ - CurTime()

		if (!IsValid(target) or left <= 0) then
			healPulses[target] = nil
		else
			local frac = 1 - left / 0.9
			local pos = target:WorldSpaceCenter()
			local col = Color(120, 255, 190, 255 * (1 - frac))

			ix.fx.PushAdd()
			ix.fx.WorldRing(pos, 12 + 46 * frac, 6 * (1 - frac) + 1, col)

			ix.fx.Glow(pos, 34 * (1 - frac) + 6, ColorAlpha(col, 200 * (1 - frac)))
			ix.fx.PopAdd()
		end
	end
end

function PLUGIN:PostDrawTranslucentRenderables(bDepth, bSky)
	if (ix.nbMeleeFX and ix.nbMeleeFX.DrawTrails) then
		ix.nbMeleeFX.DrawTrails(bDepth, bSky)
	end

	if (bDepth or bSky or !ix.fx) then return end

	self:DrawHealPulses()

	for _, ent in ipairs(ents.FindByClass("nb_*")) do
		if (!ent.DrawChargeFX) then continue end

		if (ent:GetNetVar("nbCharge")) then
			ent:DrawChargeFX()
		else
			ent:StopChargeWhine()
		end
	end
end

function PLUGIN:HUDPaint()
	if (!ix.gratuaNBHud) then return end
	if (hook.Run("HUDShouldDraw", "ixNextbotHUD") == false) then return end

	ix.gratuaNBHud.DrawOverlay()
end
