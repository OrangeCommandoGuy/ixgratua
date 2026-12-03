// Dev instrument, not a pack unit: paints whatever the paired nprobe VS
// packed into the colour interpolant - the studio vertex normal, 0.5-biased.
// Flat 128,128,128 everywhere = normals are NOT arriving; directional colour
// (top face blue-ish, +x face pink-ish) = they are.

struct PS_INPUT_V
{
	float2 uv    : TEXCOORD0;
	float4 color : TEXCOORD1;
	float3 mpos  : TEXCOORD2;
};

float4 main(PS_INPUT_V i) : COLOR
{
	return float4(i.color.rgb, 1.0);
}
