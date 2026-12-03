TRAIT.nameKey = "traitSlamArtist"
TRAIT.descriptionKey = "traitSlamArtistDesc"
TRAIT.cost = 0
TRAIT.bCreation = false
TRAIT.requirements = {
	classes = {"blademaster"},
	traits = {"closingstep"}
}

TRAIT.stunRadius = 200

function TRAIT:OnMeleeSlam(character, client, owner, weapon, pos)
	if (!SERVER or !ix.statusEffect or !pos) then return end

	for _, ent in ipairs(ents.FindInSphere(pos, self.stunRadius)) do
		if (ent == client or !ent.ApplyStatusEffect) then continue end

		if (ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot()) then
			ent:ApplyStatusEffect("stun", client)
		end
	end
end
