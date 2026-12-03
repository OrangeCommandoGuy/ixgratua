const float4x4 cModelViewProj : register(c4);

struct VS_INPUT
{
	float3 pos : POSITION;
	float4 color : COLOR0;
	float2 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
	float4 projPos : POSITION;
	float2 uv : TEXCOORD0;
	float4 color : TEXCOORD1;
	float3 mpos : TEXCOORD2;
	float viewDepth : TEXCOORD3;
};

VS_OUTPUT main(const VS_INPUT v)
{
	VS_OUTPUT o = (VS_OUTPUT)0;
	o.projPos = mul(float4(v.pos, 1.0), cModelViewProj);
	o.uv = v.uv;
	o.color = v.color;
	o.mpos = v.pos;
	o.viewDepth = o.projPos.w;

	return o;
}
