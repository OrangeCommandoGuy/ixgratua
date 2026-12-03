TRAIT.nameKey = "traitBattleTempo"
TRAIT.descriptionKey = "traitBattleTempoDesc"
TRAIT.cost = 0
TRAIT.bCreation = false
TRAIT.requirements = {
	classes = {"blademaster"}
}

TRAIT.staminaOnHit = 12

function TRAIT:OnMeleeHit(character, client)
	if (!SERVER or !ix.stamina) then return end

	client:RestoreStamina(self.staminaOnHit)
end
