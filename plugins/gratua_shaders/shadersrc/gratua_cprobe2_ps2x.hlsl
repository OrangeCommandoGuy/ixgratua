// TEMPORARY coverage/coordinate/framebuffer probe - not part of the pack.
// Constants0.x selects what to paint. (cprobe2: cprobe plus the framebuffer
// channel dumps. New name because Source caches shader lookups by name, so a
// rebuilt probe under the old name is served from the old load.)
//
//   0: flat green      - coverage. Any green pixel was rasterized.
//   1: VPOS / 4096     - r = pos.x, g = pos.y (decode: read^2.2 * 4096)
//   2: TexBaseSize*1e3 - r = 1000/width, g = 1000/height of $basetexture
//   3: i.uv            - the TEXCOORD0 interpolant
//   4: framebuffer ALPHA as greyscale (the depth channel, if it carries one)
//   5: framebuffer LUMA as greyscale
//
// Build:  build-shader.sh --ver 30 --deploy <this file>

#define GRATUA_SM30 1

#include "gratua_common.hlsl"

float4 main(PS_INPUT i) : COLOR
{
	float mode = floor(Constants0.x + 0.5);
	float2 uv = (i.pos + 0.5) * TexBaseSize;
	float4 fb = tex2D(TexBase, uv);

	if (mode < 0.5) { return float4(0.0, 1.0, 0.0, 1.0); }
	if (mode < 1.5) { return float4(i.pos.x / 4096.0, i.pos.y / 4096.0, 0.0, 1.0); }
	if (mode < 2.5) { return float4(TexBaseSize.x * 1000.0, TexBaseSize.y * 1000.0, 0.0, 1.0); }
	if (mode < 3.5) { return float4(i.uv, 0.0, 1.0); }
	if (mode < 4.5) { return float4(fb.a, fb.a, fb.a, 1.0); }
	if (mode < 5.5)
	{
		float l = dot(fb.rgb, float3(0.3, 0.59, 0.11));
		return float4(l, l, l, 1.0);
	}

	return float4(1.0, 0.0, 1.0, 1.0);
}
