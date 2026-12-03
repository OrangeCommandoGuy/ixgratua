// TEMPORARY coverage/coordinate probe - not part of the shipped pack.
// Constants0.x selects what to paint, so one build answers every question
// about where a screen quad lands and what coordinates it hands the shader.
//
//   0: flat green      - coverage. Any pixel that is green was rasterized.
//   1: VPOS / 4096     - r = pos.x, g = pos.y (decode: read^2.2 * 4096)
//   2: TexBaseSize*1e3 - r = 1000/width, g = 1000/height of $basetexture
//   3: i.uv            - the TEXCOORD0 interpolant
//
// Build:  build-shader.sh --ver 30 --deploy <this file>

#define GRATUA_SM30 1

#include "gratua_common.hlsl"

float4 main(PS_INPUT i) : COLOR
{
	float mode = floor(Constants0.x + 0.5);

	if (mode < 0.5)  { return float4(0.0, 1.0, 0.0, 1.0); }
	if (mode < 1.5)  { return float4(i.pos.x / 4096.0, i.pos.y / 4096.0, 0.0, 1.0); }
	if (mode < 2.5)  { return float4(TexBaseSize.x * 1000.0, TexBaseSize.y * 1000.0, 0.0, 1.0); }
	if (mode < 3.5)  { return float4(i.uv, 0.0, 1.0); }

	return float4(1.0, 0.0, 1.0, 1.0);
}
