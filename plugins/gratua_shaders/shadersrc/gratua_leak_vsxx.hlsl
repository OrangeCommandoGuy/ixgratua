// Gra'tua hexleak vertex shader - the geometry itself glitching.
// Skinned world-space vertices ($softwareskin, measured) pass through a
// STATIC deformation field before projection: world-z slabs shear laterally,
// a smooth bulge rolls along the normals, and rare slabs spike outward.
//
// Why static: measured on this pipeline, a custom VS receives ONLY
// cModelViewProj and cViewProj - material $c* constants and the material
// matrix params ($viewprojmat/$invviewprojmat) never reach any VS register
// bank (probed c0-c3 and c12..c27 with sentinels; zero displacement). So
// there is no time and no parameter here. The field is a pure function of
// world position, and the ANIMATION comes from the Lua half: DrawHexLeak
// sways the render origin on smooth curves (scaled by the vglitch param),
// which slides every vertex through the field - slabs reshuffle, bulges
// roll, spikes travel. A parked entity holds a frozen deformation.
//
// Output layout is PS_INPUT_M: uv, outward normal ($softwareskin delivers
// inward - negated here like gratua_model_vsxx), displaced world pos.

const float4x4 cModelViewProj : register(c4);

struct VS_INPUT
{
	float3 pos    : POSITION;
	float3 normal : NORMAL;
	float2 uv     : TEXCOORD0;
};

struct VS_OUTPUT
{
	float4 projPos : POSITION;
	float2 uv      : TEXCOORD0;
	float4 normal  : TEXCOORD1;
	float3 mpos    : TEXCOORD2;
};

float VHash(float n)
{
	return frac(sin(n * 12.9898) * 43758.5453);
}

float VNoise(float x)
{
	float i = floor(x);
	float f = frac(x);
	f = f * f * (3.0 - 2.0 * f);

	return lerp(VHash(i), VHash(i + 1.0), f);
}

VS_OUTPUT main(const VS_INPUT v)
{
	VS_OUTPUT o = (VS_OUTPUT)0;

	float3 p = v.pos.xyz;
	float3 outN = -v.normal;

	// world-z slabs shear sideways; the envelope keeps most slabs near
	// true so the shape stays readable between the broken ones
	float slab = floor(p.z * 0.22);
	float senv = VHash(slab * 11.7);
	senv = senv * senv;

	p.x += (VHash(slab * 7.13) - 0.5) * 2.0 * senv * 6.0;
	p.y += (VHash(slab * 3.71) - 0.5) * 2.0 * senv * 6.0;

	// smooth bulge rolling along the normals
	float b = VNoise(p.z * 0.21) + VNoise((p.x + p.y) * 0.13) - 1.0;
	p += outN * b * 2.2;

	// rare slabs extrude hard
	float spike = step(0.93, VHash(slab * 5.77 + 1.3));
	p += outN * spike * senv * 5.0;

	o.projPos = mul(float4(p, 1.0), cModelViewProj);
	o.uv = v.uv;
	o.normal = float4(outN, 0.0);
	o.mpos = p;

	return o;
}
