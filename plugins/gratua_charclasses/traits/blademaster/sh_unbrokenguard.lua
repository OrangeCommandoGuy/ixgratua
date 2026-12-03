TRAIT.nameKey = "traitUnbrokenGuard"
TRAIT.descriptionKey = "traitUnbrokenGuardDesc"
TRAIT.cost = 0
TRAIT.bCreation = false
TRAIT.requirements = {
	classes = {"blademaster"}
}

TRAIT.staminaCost = 35

function TRAIT:ResistsPostureBreak(character, client)
	if (!SERVER or !ix.stamina) then return false end

	return client:ConsumeStamina(self.staminaCost) == true
end
