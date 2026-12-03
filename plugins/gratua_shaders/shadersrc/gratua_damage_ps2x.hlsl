#define GRATUA_SM30 1
#include "gratua_common.hlsl"

#define PDepth Constants0.x
#define PRimWidth Constants0.y
#define PScorch Constants0.z
#define PScorchSpread Constants0.w
#define PHeat Constants1.x
#define PCooling Constants1.y
#define PEmission Constants1.z
#define PColdStrength Constants1.w
#define PNow Constants2.x
#define PRetention Constants2.y
#define PKind Constants2.z
#define PSize Constants2.w
#define PEye ExtraParams[0].xyz
#define PSeed ExtraParams[0].w
#define PGlow ExtraParams[1].w
#define PColdPath ExtraParams[2].w
#define PRadius AuxParams[0].w
#define PDepthReady AuxParams[3].w

static const float DAMAGE_EMPTY_DISTANCE = 8.0;

struct PS_INPUT_DAMAGE
{
	float2 uv : TEXCOORD0;
	float4 color : TEXCOORD1;
	float3 mpos : TEXCOORD2;
	float viewDepth : TEXCOORD3;
	float2 pos : VPOS;
};

// Mesh UVs and bounded trace hits are in-tile; normal taps use depression's bounds.
float4 readDamage(float2 uv)
{
	float2 inset = TexBaseSize * 0.5;
	float2 first = Constants3.xy + inset;
	float2 last = Constants3.xy + Constants3.zw - inset;
	float2 address = clamp(Constants3.xy + uv * Constants3.zw, first, last);
	return tex2Dlod(TexBase, float4(address, 0.0, 0.0));
}

float depression(float2 uv, float depth)
{
	float4 field = readDamage(uv);
	float bowl = 1.0 - smoothstep(0.48, 1.0, field.r);
	float inside = step(0.0, uv.x) * step(0.0, uv.y) * step(uv.x, 1.0) * step(uv.y, 1.0);

	return bowl * depth * (0.96 + field.b * 0.04) * inside;
}

float traceDamage(float2 uv, float2 travel, float depth)
{
	float2 pixels = Constants3.zw / TexBaseSize;
	float2 ray = travel * pixels;
	float2 origin = uv * pixels - 0.5;
	float2 cell = floor(origin);
	float2 positive = step(0.0, ray);
	float2 stride = 1.0 / max(abs(ray), 0.0000001);
	float2 next = lerp(frac(origin), 1.0 - frac(origin), positive) * stride;
	float2 edge = lerp(uv, 1.0 - uv, positive) / max(abs(travel), 0.0000001);
	float end = min(depth, min(edge.x, edge.y));
	float start = 0.0;
	float tolerance = max(depth / 65536.0, 0.000001);

	// At most 514 cells of the 256-square tile; each SM3 rep must stay below 256.
	[loop]
	for (int batchIndex = 0; batchIndex < 3; batchIndex++)
	{
		[loop]
		for (int cellIndex = 0; cellIndex < 172; cellIndex++)
		{
			float stop = min(end, min(next.x, next.y));
			float width = max(stop - start, 0.0);
			float2 local = origin + ray * start - cell;
			float2 delta = ray * width;
			float4 address = Constants3.xyxy + (clamp(cell.xyxy + float4(0.0, 0.0, 1.0, 1.0),
				0.0, pixels.xyxy - 1.0) + 0.5) * TexBaseSize.xyxy;
			float2 f00 = tex2Dlod(TexBase, float4(address.xy, 0.0, 0.0)).rb;
			float2 fx = tex2Dlod(TexBase, float4(address.zy, 0.0, 0.0)).rb - f00;
			float2 fy = tex2Dlod(TexBase, float4(address.xw, 0.0, 0.0)).rb - f00;
			float2 cross = tex2Dlod(TexBase, float4(address.zw, 0.0, 0.0)).rb - f00 - fx - fy;
			float2 a = f00 + fx * local.x + fy * local.y + cross * local.x * local.y;
			float2 b = fx * delta.x + fy * delta.y + cross * (local.x * delta.y + local.y * delta.x);
			float2 c = cross * delta.x * delta.y;
			float2 bend = float2(max(-c.x, 0.0), max(c.y, 0.0));
			float cursor = 0.0;
			float span = 1.0;

			// The bilinear field is quadratic on this ray. Its chord error is
			// bounded by abs(c) * span^2 / 4, including interior exit/re-entry.
			[loop]
			for (int intervalIndex = 0; intervalIndex < 255; intervalIndex++)
			{
				float right = cursor + span;
				float2 leftField = a + (b + c * cursor) * cursor;
				float2 rightField = a + (b + c * right) * right;
				float2 error = bend * span * span * 0.25;
				float upperQ = max(leftField.x, rightField.x) + error.x;
				float lowerNoise = saturate(min(leftField.y, rightField.y) - error.y);
				float lowerHeight = (1.0 - smoothstep(0.48, 1.0, upperQ)) * depth * (0.96 + lowerNoise * 0.04);
				float rightDepth = start + right * width;

				if (rightDepth >= lowerHeight)
				{
					float rightHeight = (1.0 - smoothstep(0.48, 1.0, rightField.x))
						* depth * (0.96 + rightField.y * 0.04);

					if (span * width <= tolerance && rightDepth >= rightHeight)
					{
						return start + (cursor + span * 0.5) * width;
					}

					span *= 0.5;
				}
				else
				{
					cursor = right;

					if (cursor >= 1.0)
					{
						break;
					}

					span = min(span * 2.0, 1.0 - cursor);
				}
			}

			if (cursor < 1.0)
			{
				// Keep the earliest unresolved interval on budget exhaustion, not a later root.
				return start + cursor * width;
			}

			if (stop >= end)
			{
				return end;
			}

			float2 crossed = step(next, stop);
			cell += crossed * (positive * 2.0 - 1.0);
			next += crossed * stride;
			start = stop;
		}
	}

	return start;
}

float3 damageLighting(float3 n, float3 front)
{
	float3 xLight = n.x >= 0.0 ? AuxParams[0].rgb : AuxParams[1].rgb;
	float3 yLight = n.y >= 0.0 ? AuxParams[2].rgb : AuxParams[3].rgb;
	float3 frontLight = front * front;
	float3 light = frontLight * (0.12 + n.z * n.z * 0.88)
		+ xLight * xLight * n.x * n.x + yLight * yLight * n.y * n.y;
	float3 key = normalize(float3(AuxParams[1].w, AuxParams[2].w, 0.75));
	float sculpt = 0.40 + 0.60 * saturate(dot(n, key));

	return max(light, 0.0) * sculpt;
}

float4 main(PS_INPUT_DAMAGE i) : COLOR
{
	float2 p = (i.uv - 0.5) * PSize;
	float3 view = normalize(PEye - float3(p, 0.0));
	clip(view.z - 0.035);

	float2 screenUV = (i.pos + 0.5) * Tex2Size;
	float sceneDepth = tex2Dlod(Tex2, float4(screenUV, 0.0, 0.0)).r * 4000.0;
	float tolerance = max(0.65, i.viewDepth * 0.0018);
	float onSurface = step(abs(sceneDepth - i.viewDepth), tolerance);
	clip(lerp(1.0, onSurface, PDepthReady) - 0.5);

	float4 opening = readDamage(i.uv);
	float footprint = max(length(ddx(i.uv)), length(ddy(i.uv))) * PSize;
	float aa = clamp(footprint / max(PRadius, 0.05), 0.012, 0.20);
	clip(1.0 + PScorchSpread + aa - opening.r);
	clip(opening.a - 0.01);

	float depth = PDepth * smoothstep(0.08, 0.32, view.z);
	float2 travel = -view.xy / max(view.z, 0.035) / PSize;
	float hitDepth = traceDamage(i.uv, travel, depth);
	float2 hitUV = i.uv + travel * hitDepth;
	float4 field = readDamage(hitUV);
	float epsilon = max(PSize / 256.0, PRadius * 0.045);
	float2 du = float2(epsilon / PSize, 0.0);
	float2 dv = du.yx;
	float2 gradient = float2(0.0, 0.0);

	[loop]
	for (int normalIndex = 0; normalIndex < 4; normalIndex++)
	{
		float axis = step(2.0, float(normalIndex));
		float direction = 1.0 - 4.0 * frac(float(normalIndex) * 0.5);
		float2 offset = lerp(du, dv, axis) * direction;
		float h = depression(hitUV + offset, depth);
		gradient += float2(1.0 - axis, axis) * h * direction;
	}

	float dx = gradient.x;
	float dy = gradient.y;
	float3 n = normalize(float3(dx, dy, 2.0 * epsilon));
	float q = field.r;
	float openingQ = opening.r;
	float cavity = 1.0 - smoothstep(0.98 - aa, 1.03 + aa, openingQ);
	float bevel = smoothstep(0.65, 0.90, q) * (1.0 - smoothstep(1.0, 1.12, q));
	float lip = (1.0 - smoothstep(PRimWidth * 0.35, PRimWidth, abs(q - 0.99)));
	float outerLip = (1.0 - smoothstep(0.0, 0.12 + aa, abs(openingQ - 1.03)));
	float ao = lerp(0.24, 0.83, smoothstep(0.15, 0.95, q));
	float3 lighting = damageLighting(n, i.color.rgb);
	float3 scene = tex2Dlod(Tex1, float4((i.pos + 0.5) * Tex1Size, 0.0, 0.0)).rgb;
	float3 material = lerp(float3(0.10, 0.085, 0.07), float3(0.42, 0.38, 0.31), bevel);
	material *= 0.82 + field.b * 0.36;
	float3 cold = sqrt(max(material * lighting * ao, 0.0));
	float3 rim = lerp(float3(0.17, 0.15, 0.12), scene * 0.40 + 0.09, 0.50);
	cold = lerp(cold, sqrt(max(rim * rim * lighting, 0.0)), outerLip * 0.70);

	float age = max(0.0, PNow - field.g);
	float heat = saturate(PHeat * pow(saturate(1.0 - age / max(PCooling, 0.001)), 0.72));
	float grooveHeat = 1.0 - smoothstep(0.08, 0.88, q);
	float hotShape = lerp(lip, max(lip * 0.7, grooveHeat * 0.98), PKind);
	float temperature = heat * (0.52 + 0.48 * hotShape * hotShape * hotShape);
	float3 heatColor = lerp(ExtraParams[3].rgb, ExtraParams[2].rgb, smoothstep(0.08, 0.62, temperature));
	heatColor = lerp(heatColor, ExtraParams[1].rgb, smoothstep(0.78, 1.0, temperature));
	float emission = heat * heat * PEmission * hotShape;
	float halo = exp(-max(openingQ - 0.95, 0.0) * 5.5) * PGlow * heat * heat;
	float scorch = (1.0 - smoothstep(1.0, 1.0 + max(PScorchSpread, 0.02), openingQ));
	scorch *= PScorch * (0.70 + opening.b * 0.30);
	float coverage = max(cavity, outerLip * 0.86);
	float alpha = max(coverage * PColdStrength, max(scorch, halo * 0.35));
	float3 color = lerp(scene * float3(0.08, 0.06, 0.04), cold, saturate(coverage * 2.0));
	color += heatColor * (emission + halo * 0.12);
	float fadeTime = min(2.0, max(PRetention * 0.15, 0.05));
	float retention = 1.0 - smoothstep(PCooling + PRetention - fadeTime, PCooling + PRetention, age);
	alpha *= retention * smoothstep(0.035, 0.10, view.z);
	alpha *= saturate(PRadius / max(footprint, PRadius));

	return float4(color, saturate(alpha));
}
