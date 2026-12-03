TRAIT.nameKey = "traitKindled"
TRAIT.descriptionKey = "traitKindledDesc"
TRAIT.cost = 0
TRAIT.bCreation = false
TRAIT.requirements = {
	classes = {"pyrotech"},
	traits = {"ashlung"}
}

TRAIT.damageBonus = 0.2
TRAIT.duration = 5

function TRAIT:OnTakeDamage(character, client, target, damage)
	if (!SERVER or !damage or !damage:IsDamageType(DMG_BURN)) then return end

	ix.charstat.AddTimed(character, "kindled", "damageScale", {mult = self.damageBonus}, self.duration)
end
