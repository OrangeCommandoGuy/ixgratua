TRAIT.nameKey = "traitClosingStep"
TRAIT.descriptionKey = "traitClosingStepDesc"
TRAIT.cost = 0
TRAIT.bCreation = false
TRAIT.requirements = {
	classes = {"blademaster"},
	traits = {"battletempo"}
}

TRAIT.speedBonus = 0.12
TRAIT.duration = 2

function TRAIT:OnMeleeHit(character, client)
	if (!SERVER) then return end

	ix.charstat.AddTimed(character, "closingstep", "moveSpeed", {mult = self.speedBonus}, self.duration)
end
