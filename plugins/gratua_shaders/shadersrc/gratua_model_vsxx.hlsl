// Gra'tua library model vertex shader - studio meshes (players, props,
// clientside models) drawn through a material-override redraw. Requires
// $model 1 + $vertexnormal 1 + $softwareskin 1 on the material: measured
// live, $softwareskin is what makes the engine hand a custom VS skinned
// positions and real per-vertex normals; without it NORMAL reads garbage.
//
// Output layout is the library's PS_INPUT_M: uv on TEXCOORD0, the vertex
// normal on TEXCOORD1, position on TEXCOORD2. Measured: with $softwareskin
// the engine hands the VS WORLD-space skinned vertices (a chest pixel
// matched the world prediction, not entity-local), so mpos is world space,
// eye math uses raw EyePos, and the entity origin ships via ExtraParams
// for anything that must anchor to the model.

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

VS_OUTPUT main(const VS_INPUT v)
{
	VS_OUTPUT o = (VS_OUTPUT)0;
	o.projPos = mul(float4(v.pos.xyz, 1.0f), cModelViewProj);
	o.uv = v.uv;
	// $softwareskin delivers INWARD normals (measured: a camera-facing chest
	// read dot(N, V) = -1); negate once here so every model PS gets outward
	o.normal = float4(-v.normal, 0.0);
	o.mpos = v.pos.xyz;

	return o;
}
