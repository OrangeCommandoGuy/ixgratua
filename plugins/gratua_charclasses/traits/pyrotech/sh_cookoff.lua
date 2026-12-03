TRAIT.nameKey = "traitCookOff"
TRAIT.descriptionKey = "traitCookOffDesc"
TRAIT.cost = 0
TRAIT.bCreation = false
TRAIT.requirements = {
	classes = {"pyrotech"}
}

TRAIT.refund = 4

function TRAIT:OnDealtDamage(character, client, target, damage)
	if (!SERVER or !IsValid(target) or !damage) then return end
	if (!damage:IsDamageType(DMG_BURN)) then return end
	if (target == client or target:Health() > 0) then return end

	ix.charclass.ReduceCooldowns(client, self.refund)
end
