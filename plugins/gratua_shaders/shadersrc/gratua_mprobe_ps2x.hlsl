// Dev instrument, not a pack unit: paints the two matrix constant pages so
// render.ReadPixel can prove numerically what reaches c11/c15 on a given
// draw path. Left half = AuxParams[0] ($invviewprojmat), right half =
// ExtraParams[0] ($viewprojmat). Build standalone with build-shader.sh
// --deploy; never add to build_pack.py.

const float4x4 ExtraParams : register(c11);
const float4x4 AuxParams   : register(c15);

struct PS_INPUT
{
	float2 uv : TEXCOORD0;
};

float4 main(PS_INPUT i) : COLOR
{
	float4 v = i.uv.x < 0.5 ? AuxParams[0] : ExtraParams[0];

	return float4(saturate(v.xyz), 1.0);
}
