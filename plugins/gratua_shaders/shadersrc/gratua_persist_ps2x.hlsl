// L10 gratua_persist - phosphor feedback.
// The previous frame decays under the current one: the ghosting that sells
// an old display harder than scanlines do, and a general motion-trail
// primitive for anything rendered to a target. The panel plumbing feeds the
// fresh capture on $basetexture and the history on $texture2, and writes
// the result back as the new history.
//
// Constant map:
//   c0: decay, boost, -, -
//   c3: -, -, time, intensity

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PDecay Constants0.x
#define PBoost Constants0.y

float4 main(PS_INPUT i) : COLOR
{
	float4 cur = tex2D(TexBase, i.uv);
	float4 prev = tex2D(Tex2, i.uv);

	return max(cur * PBoost, prev * PDecay) * GIntensity;
}
