local smoke = {
	"particle/smokesprites_0001",
	"particle/smokesprites_0002",
	"particle/smokesprites_0003",
	"particle/smokesprites_0004",
	"particle/smokesprites_0005",
	"particle/smokesprites_0006",
	"particle/smokesprites_0007",
	"particle/smokesprites_0008",
	"particle/smokesprites_0009",
	"particle/smokesprites_0010",
	"particle/smokesprites_0011",
	"particle/smokesprites_0012",
	"particle/smokesprites_0013",
	"particle/smokesprites_0014",
	"particle/smokesprites_0015",
	"particle/smokesprites_0016"
}

function EFFECT:Init(data)
	local pos = data:GetOrigin()
	local ent = data:GetEntity()
	if (IsValid(ent)) then
		pos = ent:WorldSpaceCenter()
	end

	local emitter = ParticleEmitter(pos, false)

	for _ = 1, 26 do
		local off = Vector(math.random(-40, 40), math.random(-40, 40), math.random(-5, 15))
		local particle = emitter:Add(smoke[math.random(1, #smoke)], pos + off * 2)
		if (particle) then
			particle:SetVelocity(off * 5 + Vector(0, 0, math.Rand(10, 40)))
			particle:SetLifeTime(0)
			particle:SetDieTime(math.Rand(1.6, 2.8))
			particle:SetStartAlpha(math.random(40, 70))
			particle:SetEndAlpha(0)
			particle:SetColor(229, 23, 19)
			particle:SetRoll(math.Rand(-1, 1))
			particle:SetRollDelta(math.Rand(-0.6, 0.6))

			local size = math.random(34, 72)
			particle:SetStartSize(size)
			particle:SetEndSize(size * 1.6)
			particle:SetAirResistance(220)
			particle:SetGravity(Vector(math.Rand(-1, 1) * 12, math.Rand(-1, 1) * 16, 22))
		end
	end

	for _ = 1, 24 do
		local particle = emitter:Add("effects/spark", pos + VectorRand() * 6)
		if (particle) then
			particle:SetVelocity(VectorRand() * math.Rand(120, 340) + Vector(0, 0, 90))
			particle:SetGravity(Vector(0, 0, -300))
			particle:SetAirResistance(60)
			particle:SetDieTime(math.Rand(0.3, 0.7))
			particle:SetStartAlpha(255)
			particle:SetEndAlpha(0)
			particle:SetStartSize(math.Rand(2, 4))
			particle:SetEndSize(0)
			particle:SetColor(255, 180, 90)
			particle:SetCollide(true)
			particle:SetBounce(0.4)
		end
	end

	ent:EmitSound("gratua/bank/warframe/MenuScrapDrone.wav")

	emitter:Finish()
end

function EFFECT:Think()
	return false
end

function EFFECT:Render()
end
