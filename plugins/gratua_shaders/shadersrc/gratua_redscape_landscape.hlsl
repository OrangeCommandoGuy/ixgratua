#ifndef GRATUA_REDSCAPE_LANDSCAPE
#define GRATUA_REDSCAPE_LANDSCAPE

static const float3 kVoid  = float3(0.035, 0.006, 0.012);
static const float3 kDeep  = float3(0.180, 0.020, 0.030);
static const float3 kBlood = float3(0.480, 0.045, 0.055);
static const float3 kRed   = float3(0.875, 0.243, 0.196);
static const float3 kBone  = float3(0.949, 0.867, 0.839);
float RedscapeSqr(float a) { return a * a; }
float3 RedscapeSkyBand(float elev, float az, float t, float cloudAmount, float heat)
{
	float h = saturate(elev / 1.25);
	float3 col = lerp(kBlood, kDeep, saturate(h * 1.4));
	col = lerp(col, kVoid, saturate((h - 0.45) * 1.8));
	col = lerp(col, kRed, exp(-h * 5.0) * 0.85);
	col = lerp(col, kBone, exp(-h * 26.0) * heat);
	float cl = gFbm2(float2(az * 9.0 + t * 0.035, h * 5.5 - t * 0.012));
	cl = smoothstep(0.44, 0.86, cl) * smoothstep(0.0, 0.22, h);
	col = lerp(col, col * 0.32 + kBlood * 0.55, cl * cloudAmount);
	return col;
}

float3 RedscapeLandscape(float3 direction, float3 sunDirection, float t, float4 atmosphere, float3 appearance)
{
	float3 dir = normalize(direction);
	float3 sunDir = normalize(sunDirection);
	float elev = asin(clamp(dir.z, -1.0, 1.0));
	float az = atan2(dir.y, dir.x) * 0.15915494;
	float facing = dot(dir, sunDir);
	float sd = acos(clamp(facing, -1.0, 1.0));
	float corona = exp(-max(sd - appearance.x, 0.0) * 7.0);
	float rw = appearance.x * 0.30;
	float ring = exp(-RedscapeSqr((sd - appearance.x * 1.60) / rw))
		+ 0.55 * exp(-RedscapeSqr((sd - appearance.x * 2.50) / (rw * 1.3)));
	float3 su = normalize(cross(float3(0.0, 0.0, 1.0), sunDir) + float3(1e-4, 0.0, 0.0));
	float3 sv = cross(sunDir, su);
	float2 sp = float2(dot(dir, su), dot(dir, sv)) / max(sin(appearance.x), 1e-4);
	float r = length(sp);
	float sphereZ = sqrt(saturate(1.0 - r * r));
	float gran = gFbm2(sp / max(sphereZ, 0.22) * 2.6 + float2(t * 0.05, 0.0));
	float limb = pow(sphereZ, 0.45);
	float surface = limb * (0.86 + 0.30 * (gran - 0.5)) + smoothstep(0.80, 0.99, r) * 0.22;
	float disc = (1.0 - smoothstep(0.985, 1.0, r)) * step(0.0, facing);
	float3 sunCol = lerp(kRed, kBone, saturate(surface * 1.15));
	float3 col;
	if (elev >= 0.0)
	{
		col = RedscapeSkyBand(elev, az, t, atmosphere.z, atmosphere.w);
		col = lerp(col, sunCol, disc * 0.96);
		col += kRed * corona * 0.55;
		col += lerp(kRed, kBone, 0.4) * ring * appearance.z;
	}
	else
	{
		float below = -elev;
		float swell = (gVnoise(float2(az * 26.0 + t * 0.25, below * 26.0 * appearance.y - t * 0.9)) - 0.5)
			* 0.06 * appearance.y * smoothstep(0.0, 0.5, below);
		col = RedscapeSkyBand(max(below + swell, 0.0), az, t, atmosphere.z, atmosphere.w) * 0.46;
		float2 dh = normalize(dir.xy + 1e-5);
		float2 sh = normalize(sunDir.xy + 1e-5);
		float bearing = saturate(dot(dh, sh));
		float column = pow(bearing, 48.0) * exp(-below * 3.0);
		float glint = 0.65 + 0.35 * gVnoise(float2(az * 90.0, below * 60.0 - t * 2.2));
		col += lerp(kRed, kBone, saturate(atmosphere.w)) * column * 1.35 * glint;
		float band = sin(pow(max(below, 0.0001), 0.55) * 90.0 * appearance.y - t * 1.4);
		col *= 1.0 + 0.34 * band * smoothstep(0.0, 0.5, below);
	}
	float3 fogCol = lerp(kBlood, kBone, 0.30 + 0.35 * atmosphere.w);
	float depth = elev >= 0.0 ? elev * 6.5 : -elev * 15.0;
	col = lerp(col, fogCol, saturate(exp(-depth) * atmosphere.x));
	float bankN = gFbm2(float2(az * 7.0 + t * 0.05, elev * 9.0 + t * 0.02));
	float bank = exp(-RedscapeSqr((elev - 0.030) / 0.052)) * smoothstep(0.30, 0.78, bankN);
	col = lerp(col, fogCol * 1.12, saturate(bank * atmosphere.y));
	return col;
}

#endif
