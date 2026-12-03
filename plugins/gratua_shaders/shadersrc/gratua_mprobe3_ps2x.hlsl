// Dev instrument, not a pack unit: paints one matrix constant page flat over
// the whole surface so any pixel of a DrawShell sphere reads it back.
// Constants0.x (rimPower via DrawShell overrides) selects the page:
// < 0.5 = AuxParams[0] ($invviewprojmat), else ExtraParams[0] ($viewprojmat).

const float4 Constants0 : register(c0);
const float4x4 ExtraParams : register(c11);
const float4x4 AuxParams   : register(c15);

struct PS_INPUT_V
{
	float2 uv    : TEXCOORD0;
	float4 color : TEXCOORD1;
	float3 mpos  : TEXCOORD2;
};

float4 main(PS_INPUT_V i) : COLOR
{
	float4 v = Constants0.x < 0.5 ? AuxParams[0] : ExtraParams[0];

	return float4(saturate(abs(v.xyz)), 1.0);
}
