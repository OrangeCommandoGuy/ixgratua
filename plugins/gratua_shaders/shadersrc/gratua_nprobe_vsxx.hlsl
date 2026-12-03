// Dev instrument, not a pack unit: the model-normal probe's vertex half.
// Reads the studio vertex NORMAL and packs it into the colour interpolant
// (n * 0.5 + 0.5) so the paired PS can paint it. Answers the phase-4 gate:
// do $model / $softwareskin deliver normals and skinned positions to a
// custom screenspace_general vertex shader?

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
	float4 color   : TEXCOORD1;
	float3 mpos    : TEXCOORD2;
};

VS_OUTPUT main(const VS_INPUT v)
{
	VS_OUTPUT o = (VS_OUTPUT)0;
	o.projPos = mul(float4(v.pos.xyz, 1.0f), cModelViewProj);
	o.uv = v.uv;
	o.color = float4(v.normal * 0.5 + 0.5, 1.0);
	o.mpos = v.pos.xyz;

	return o;
}
