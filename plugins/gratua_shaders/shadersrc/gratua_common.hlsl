// Gra'tua shader library - shared register map for screenspace_general.
// Mirrors the SDK's common.hlsl, minus the L4D2-only fifth constant and minus
// VPOS: ps_2_b has no screen-position semantic, so a ps30 source defines
// GRATUA_SM30 before including this to get it.

sampler TexBase : register(s0); // $basetexture
sampler Tex1    : register(s1); // $texture1 - ramp LUT by library convention
sampler Tex2    : register(s2); // $texture2
sampler Tex3    : register(s3); // $texture3

float2 TexBaseSize : register(c4); // x = 1/width, y = 1/height
float2 Tex1Size    : register(c5);
float2 Tex2Size    : register(c6);
float2 Tex3Size    : register(c7);

const float4 Constants0 : register(c0); // $c0_x .. $c0_w
const float4 Constants1 : register(c1);
const float4 Constants2 : register(c2);
const float4 Constants3 : register(c3);

// 16 extra floats each, shipped from Lua via SetMatrix (transposed on write):
// $viewprojmat -> ExtraParams, $invviewprojmat -> AuxParams.
const float4x4 ExtraParams : register(c11);
const float4x4 AuxParams   : register(c15);

const float4 EyePosition : register(c10); // near-zero on screen overlays
const float4 FogColor    : register(c29); // xyz zero when the mesh has no fog
#define DepthRange         FogColor.w     // usually 1/192

const float4 HDRParams   : register(c30);
#define TonemapScale       HDRParams.x

// Library convention: every unit reserves these two slots, so one Lua path can
// feed the clock and dim any effect uniformly.
#define GTime      Constants3.z
#define GIntensity Constants3.w

// Stock vertex path: screen overlays only (grade and friends). World
// geometry through this path rasterizes as garbage - measured live.
struct PS_INPUT
{
	float2 uv        : TEXCOORD0; // 0..1, origin top-left
	float2 zeros     : TEXCOORD1; // always (0,0) on the stock vertex path
	float2 texcoord2 : TEXCOORD2;
	float4 color     : TEXCOORD3; // vertex colour when the mesh carries one
#if defined(GRATUA_SM30)
	float2 pos       : VPOS;      // screen pixels - shader model 3 only
#endif
};

// The library's own vertex shader (gratua_vsxx.hlsl): world quads, beams,
// cones, shells. Matches its VS_OUTPUT - colour rides TEXCOORD1 here, not
// TEXCOORD3, and the untransformed model-space position rides TEXCOORD2
// (on the library unit sphere that position is the outward normal).
struct PS_INPUT_V
{
	float2 uv    : TEXCOORD0;
	float4 color : TEXCOORD1;
	float3 mpos  : TEXCOORD2;
#if defined(GRATUA_SM30)
	float2 pos   : VPOS;
#endif
};

// The library model vertex shader (gratua_model_vsxx.hlsl): studio meshes
// via material-override redraws. The vertex normal rides TEXCOORD1 and the
// WORLD-space skinned position rides TEXCOORD2 (measured - $softwareskin
// pre-skins into world space). The draw helper ships raw EyePos on
// AuxParams[0] and the entity origin on ExtraParams[0].
struct PS_INPUT_M
{
	float2 uv     : TEXCOORD0;
	float4 normal : TEXCOORD1;
	float3 mpos   : TEXCOORD2;
#if defined(GRATUA_SM30)
	float2 pos    : VPOS;
#endif
};
