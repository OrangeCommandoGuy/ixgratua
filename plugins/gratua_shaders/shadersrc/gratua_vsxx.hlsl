// Gra'tua library vertex shader - the same passthrough MVP transform MGFX and
// RNDX ship. The stock screenspace_general vertex path only handles screen
// overlays; world geometry (quads, beams, cones, shells) rasterizes as
// garbage without this (measured live: shredded triangles).
//
// Output layout is the library's PS_INPUT_V: uv on TEXCOORD0, vertex colour
// on TEXCOORD1, untransformed (model-space) position on TEXCOORD2 - for a
// unit-sphere mesh that position IS the outward normal, which is how the
// shell gets per-pixel Fresnel with no normal in the vertex format.

const float4x4 cModelViewProj : register(c4);
const float4x4 cViewProj : register(c8);

struct VS_INPUT
{
	float3 pos   : POSITION;
	float4 color : COLOR0;
	float2 uv    : TEXCOORD0;
};

struct VS_OUTPUT
{
	float4 projPos : POSITION;
	float2 uv      : TEXCOORD0;
	float4 color   : TEXCOORD1;
	float3 mpos    : TEXCOORD2;
};

VS_OUTPUT main(const VS_INPUT v)
{
	VS_OUTPUT o = (VS_OUTPUT)0;
	o.projPos = mul(float4(v.pos.xyz, 1.0f), cModelViewProj);
	o.uv = v.uv;
	o.color = v.color;
	o.mpos = v.pos.xyz;

	return o;
}
