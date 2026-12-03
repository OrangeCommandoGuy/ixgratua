local ENTITY = FindMetaTable("Entity")

function ENTITY:GetSineCodeLevel(level)
	if (level == nil and self.GetSecurityLevel) then
		level = self:GetSecurityLevel()
	end

	local _, resolved = ix.sinecode.GetComplexity(level)

	return resolved
end

function ENTITY:GenerateSineCode(level)
	return ix.sinecode.Generate(self:GetSineCodeLevel(level))
end

function ENTITY:AssignSineCode(level)
	local sinecode = self:GenerateSineCode(level)

	self:SetSineCode(sinecode)

	return sinecode
end

function ENTITY:SetSineCode(sinecode)
	self.ixSineCode = sinecode
end

function ENTITY:GetSineCode()
	return self.ixSineCode
end

function ENTITY:TestSineCode(transmitted)
	return ix.sinecode.Matches(self:GetSineCode(), transmitted, self:GetSineCodeLevel())
end
