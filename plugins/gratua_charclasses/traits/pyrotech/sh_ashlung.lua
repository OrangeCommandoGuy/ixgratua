TRAIT.nameKey = "traitAshLung"
TRAIT.descriptionKey = "traitAshLungDesc"
TRAIT.cost = 0
TRAIT.bCreation = false
TRAIT.requirements = {
	classes = {"pyrotech"}
}

TRAIT.immuneTo = {fire = true, gas = true}

function TRAIT:IsImmuneToStatus(character, client, effectID, inflictor)
	if (!self.immuneTo[effectID]) then return false end

	return IsValid(inflictor) and inflictor == client
end
