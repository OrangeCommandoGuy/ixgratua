local SINECODE = ix.meta.sinecode or {}
SINECODE.amplitude = 0
SINECODE.frequency = 0
SINECODE.phase = 0
SINECODE.__index = SINECODE

function SINECODE:New(amplitude, frequency, phase)
	return setmetatable({
		amplitude = tonumber(amplitude) or 0,
		frequency = tonumber(frequency) or 0,
		phase = tonumber(phase) or 0
	}, SINECODE)
end

function SINECODE:__tostring()
	return "sinecode[amplitude: "..self.amplitude..", frequency: "..self.frequency..", phase: "..self.phase.."]"
end

function SINECODE:__eq(other)
	return self.amplitude == other.amplitude
		and self.frequency == other.frequency
		and self.phase == other.phase
end

function SINECODE:Randomize(level)
	local data = ix.sinecode.GetComplexity(level)

	self:SetAmplitude(math.Rand(data.amplitude[1], data.amplitude[2]))
	self:SetFrequency(math.Rand(data.frequency[1], data.frequency[2]))
	self:SetPhase(math.Rand(data.phase[1], data.phase[2]))
end

function SINECODE:SetAmplitude(amplitude)
	self.amplitude = amplitude
end

function SINECODE:GetAmplitude()
	return self.amplitude
end

function SINECODE:SetFrequency(frequency)
	self.frequency = frequency
end

function SINECODE:GetFrequency()
	return self.frequency
end

function SINECODE:SetPhase(phase)
	self.phase = phase
end

function SINECODE:GetPhase()
	return self.phase
end

function SINECODE:Copy()
	return ix.sinecode.New(self.amplitude, self.frequency, self.phase)
end

function SINECODE:RelationTo(other)
	local ampDiff = math.abs(self.amplitude - other.amplitude)
	local freqDiff = math.abs(self.frequency - other.frequency)
	local phaseDiff = math.abs(self.phase - other.phase)

	return ampDiff + freqDiff + phaseDiff
end

function SINECODE:DifferenceTo(other, complexity)
	complexity = complexity or ix.sinecode.GetComplexity()

	local function NormDiff(a, b, range)
		local span = range[2] - range[1]

		if (span <= 0) then
			return 0
		end

		return math.Clamp(math.abs(a - b) / span, 0, 1)
	end

	local difference = NormDiff(self.amplitude, other.amplitude, complexity.amplitude)
		+ NormDiff(self.frequency, other.frequency, complexity.frequency)
		+ NormDiff(self.phase, other.phase, complexity.phase)

	return difference / 3
end

ix.meta.sinecode = SINECODE
