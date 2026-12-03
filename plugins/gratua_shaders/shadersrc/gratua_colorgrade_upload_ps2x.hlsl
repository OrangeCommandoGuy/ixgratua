struct PS_INPUT
{
	float4 value : TEXCOORD0;
};

float4 main(PS_INPUT i) : COLOR
{
	return i.value;
}
