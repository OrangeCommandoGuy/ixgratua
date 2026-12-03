const float4x4 ModelViewProj : register(c4);

struct VS_INPUT
{
	float3 pos : POSITION;
	float4 value : TEXCOORD0;
};

struct VS_OUTPUT
{
	float4 pos : POSITION;
	float4 value : TEXCOORD0;
};

VS_OUTPUT main(VS_INPUT i)
{
	VS_OUTPUT o;
	o.pos = mul(float4(i.pos, 1.0), ModelViewProj);
	o.value = i.value;
	return o;
}
