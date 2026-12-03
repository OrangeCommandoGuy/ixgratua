ENT.statements = {
	[1] = "idle",
	[2] = "tense",
	[3] = "engaged"
}

function ENT:ResetStatement()
	self:SetStatement(1)
end

function ENT:OnStatementUpdate(statement)
end

function ENT:SetStatement(statement)
	if (!self.statements[statement]) then
		return
	end

	if (self:GetStatement() == statement) then
		return
	end

	self.statement = statement

	if (self.currentLocoActivity) then
		self:SetLocoActivity(self.currentLocoActivity, statement)
	end

	if (statement == 1) then
		if (self.ClearTargets) then
			self:ClearTargets()
		end

		if (self.SetEnemy) then
			self:SetEnemy(nil)
		end
	end

	self:OnStatementUpdate(statement)
end

function ENT:GetStatement()
	return self.statement
end
