function ENT:IsInDialogue()
	return self.nbInDialogue == true
end

function ENT:NbEnterDialogue(session)
	self.nbInDialogue = true

	local initiator = session and session.initiator
	self:NbSetHold("dialogue", IsValid(initiator) and initiator or nil)
end

function ENT:NbExitDialogue()
	self.nbInDialogue = nil
	self:NbClearHold("dialogue")
end
