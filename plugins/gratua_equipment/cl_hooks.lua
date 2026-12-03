local SYSTEMS = {
	ix.shield.PARTICLE_IMPACT,
	ix.shield.PARTICLE_DISPERSE,
	ix.shield.PARTICLE_RECHARGED
}

hook.Add("InitPostEntity", "ixShieldPrecacheParticles", function()
	for i = 1, #SYSTEMS do
		PrecacheParticleSystem(SYSTEMS[i])
	end
end)
