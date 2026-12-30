// CrystalKit: clear, glossy glass for SwiftUI. Refraction, dispersion, rim light, depth.
#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Must match CrystalLens.packed(in:) in Crystal.swift.
constant int STRIDE = 25;
enum { X, Y, W, H, RADIUS, BEVEL, DEPTH, IOR, DISPERSION, ZOOM, FROST, LIFT,
       TINT_R, TINT_G, TINT_B, TINT_A, INK_R, INK_G, INK_B, INK_A, GLOW, RIM, SHADOW, SHEEN, OPACITY };

// Seven wavelengths, red to violet. Each column adds up to 1, so white stays white.
constant float3 SPECTRUM[7] = {
    float3(.377, .000, .000), float3(.340, .107, .000), float3(.189, .286, .000), float3(.038, .357, .040),
    float3(.000, .214, .240), float3(.000, .036, .400), float3(.056, .000, .320)
};

static float4 roundedRect(float2 p, float2 half_, float r) {      // xy: outward normal, z: distance
    r = min(r, min(half_.x, half_.y));
    float2 q = abs(p) - half_ + r;
    float2 s = select(float2(-1), float2(1), p >= 0);
    float d = min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
    float2 n = (q.x > 0 && q.y > 0) ? normalize(q) : (q.x > q.y ? float2(1, 0) : float2(0, 1));
    return float4(n * s, d, 0);
}

static half4 over(half4 top, half4 bottom) { return top + bottom * (1 - top.a); }
static half4 veil(float3 rgb, float a) { a = saturate(a); return half4(half3(rgb * a), half(a)); }

// How far light lands from where it entered: Snell's law through a rounded shoulder.
static float travel(float t, float ior) {
    float u = 1 - t;
    float slope = u / sqrt(max(1 - u * u, 1e-4));
    float in_ = atan(slope);
    return tan(in_ - asin(sin(in_) / ior));
}

[[ stitchable ]] half4 crystal(float2 p, SwiftUI::Layer layer, float4 bounds,
                               device const float *lens, int count, float merge, float2 light, float contrast) {
    // 1. One field from every lens. `merge` lets neighbours run together like drops.
    float m[25];
    float2 n = 0;
    float d = 1e5, lit = 1;                        // lit: what is left of the light after every shadow
    int total = count / STRIDE;
    for (int i = 0; i < total; i++) {
        device const float *l = lens + i * STRIDE;
        if (l[W] < 0.5 || l[H] < 0.5 || l[OPACITY] < 0.004) continue;
        float4 s = roundedRect(p - float2(l[X], l[Y]) - float2(l[W], l[H]) * .5, float2(l[W], l[H]) * .5, l[RADIUS]);
        float out = max(s.z, 0.0);
        lit *= 1 - saturate(l[SHADOW] * l[OPACITY] * (.34 * exp(-out / 9) * (.55 - .45 * dot(s.xy, light)) + .16 * exp(-out / 1.6)));
        if (d > 9e4) {
            d = s.z; n = s.xy;
            for (int k = 0; k < STRIDE; k++) m[k] = l[k];
            continue;
        }
        float h = merge > .01 ? saturate(.5 + .5 * (d - s.z) / merge) : (s.z < d ? 1.0 : 0.0);
        d = mix(d, s.z, h) - (merge > .01 ? merge * h * (1 - h) : 0);
        n = mix(n, s.xy, h);
        for (int k = 0; k < STRIDE; k++) m[k] = mix(m[k], l[k], h);
    }
    half4 page = layer.sample(p);
    if (d > 48) return page;
    float len = length(n);
    n = len > 1e-3 ? n / len : float2(0, -1);
    float opacity = saturate(m[OPACITY]);

    // 2. Outside: soft shadows that fall away from the light.
    half4 under = over(veil(float3(0), 1 - lit), page);
    if (d > .5) return under;

    // 3. Inside: bend the page.
    float2 lo = bounds.xy + .5, hi = bounds.xy + bounds.zw - .5;
    float2 center = float2(m[X], m[Y]) + float2(m[W], m[H]) * .5;
    float reach = max(1.0, min(m[BEVEL], min(m[W], m[H]) * .48));
    float t = saturate(-d / reach);
    float amount = reach * m[DEPTH];
    float2 base = center + (p - center) / max(m[ZOOM], .1);
    half4 glass;
    float spread = m[DISPERSION] * .22;
    float bend = travel(t, m[IOR]) * amount;
    if (m[FROST] > .25) {
        glass = 0;
        for (int i = 0; i < 16; i++) {
            float a = float(i) * 2.39996, r = sqrt((float(i) + .5) / 16) * m[FROST];
            glass += layer.sample(clamp(base + n * bend + float2(cos(a), sin(a)) * r, lo, hi)) / 16;
        }
    } else if (spread * bend < .15) {
        glass = layer.sample(clamp(base + n * bend, lo, hi));
    } else {
        float3 rgb = 0, cover = 0;
        for (int i = 0; i < 7; i++) {
            float ior = m[IOR] + spread * (float(i) - 3) / 3;
            half4 c = layer.sample(clamp(base + n * travel(t, ior) * amount, lo, hi));
            rgb += float3(c.rgb) * SPECTRUM[i];
            cover += float(c.a) * SPECTRUM[i];
        }
        glass = half4(half3(rgb), half(max(cover.r, max(cover.g, cover.b))));
    }

    // 4. Ink: whatever is nearly opaque under the lens takes the accent. Glyphs do; the clear track doesn't.
    float glyph = saturate((float(glass.a) - .45) / .5) * m[INK_A];
    glass.rgb = mix(glass.rgb, half3(m[INK_R], m[INK_G], m[INK_B]) * glass.a, half(glyph));

    // 5. Body: a little lift, tint, the press flash.
    float facing = dot(n, light);                 // 1 on the lit side, -1 on the far side
    float edge = 1 - t;
    glass = over(veil(float3(1), m[LIFT] * (.75 + .25 * (1 - t))), glass);
    glass = over(veil(float3(m[TINT_R], m[TINT_G], m[TINT_B]), m[TINT_A]), glass);
    glass = over(veil(mix(float3(.80, .94, 1), float3(1), smoothstep(.1, .6, t)), m[GLOW] * (.25 + .75 * smoothstep(.0, .5, t))), glass);

    // 6. Reflections: broad Fresnel, light gathered on the far side, a sweep.
    float fresnel = pow(edge, 4.0);
    float strong = m[RIM] * (1 + contrast);
    glass = over(veil(float3(1), strong * fresnel * (.05 + .26 * pow(max(facing, 0.0), 2.0))), glass);
    glass = over(veil(float3(1, .985, .95), strong * fresnel * .30 * pow(max(-facing, 0.0), 3.0)), glass);
    if (m[SHEEN] > 0 && m[SHEEN] < 1) {
        float2 q = (p - float2(m[X], m[Y])) / float2(m[W], m[H]);
        float at = (q.x + (1 - q.y) * m[H] / m[W] * .6) - mix(-.35, 1.7, m[SHEEN]);
        glass = over(veil(float3(1), .30 * exp(-at * at / .010) * smoothstep(0, .15, t)), glass);
    }

    // 7. Rim: a dark hairline that separates, then a bright one that follows the light.
    float dark = exp(-pow((d + .1) / .55, 2.0));
    glass = over(veil(float3(0), dark * .34 * saturate(m[RIM])), glass);
    float line = exp(-pow((d + 1.15) / .62, 2.0));
    float shine = .20 + .80 * pow(abs(facing), 1.6) * (facing > 0 ? 1.0 : .78);
    float3 film = 1 + min(m[DISPERSION], 1.0) * .38 * cos(6.283 * (facing * .7 + t + float3(0, .33, .67)));
    glass = over(veil(saturate(film * .92), line * saturate(shine * strong + contrast * .4)), glass);

    float inside = smoothstep(.5, -.5, d) * opacity;
    return mix(under, glass, half(inside));
}

// Splits what it is applied to into its spectrum. Zero amount leaves it untouched.
[[ stitchable ]] half4 crystalPrism(float2 p, SwiftUI::Layer layer, float4 bounds, float2 shift, float swell) {
    float2 uv = clamp((p - bounds.xy) / bounds.zw - .5, -.5, .5);
    float2 lo = bounds.xy + 1, hi = bounds.xy + bounds.zw - 1;
    float3 rgb = 0, cover = 0;
    for (int i = 0; i <= 24; i++) {               // between the seven bands too, so the colours run together
        float at = float(i) / 4, k = (at - 3) / 3;
        int band = min(int(at), 5);
        float3 w = mix(SPECTRUM[band], SPECTRUM[band + 1], at - float(band)) * (i == 0 || i == 24 ? .5 : 1.0);
        half4 c = layer.sample(clamp(p - shift * k - uv * swell * (1 + k * .6) * dot(uv, uv) * 4, lo, hi));
        rgb += float3(c.rgb) * w;
        cover += float(c.a) * w;
    }
    float3 whole = 4 * float3(1) - 2 * (SPECTRUM[0] + SPECTRUM[6]);
    rgb /= whole; cover /= whole;
    return half4(half3(rgb), half(max(cover.r, max(cover.g, cover.b))));
}

// A glass sphere, dark above and clear below, with a band of split light that moves with `level`.
[[ stitchable ]] half4 crystalOrb(float2 p, half4 color, float4 bounds, float time, float level) {
    float2 c = bounds.xy + bounds.zw * .5;
    float R = min(bounds.z, bounds.w) * .5 - 2;
    float2 q = (p - c) / R;
    float r = length(q);
    if (r > 1 + 1.5 / R) return half4(0);
    float z = sqrt(max(1 - r * r, 0.0));
    float pinch = pow(max(1 - q.x * q.x, 0.0), 1.3);
    float swell = .05 + level * .30;
    float3 light = 0;
    for (int i = 0; i < 7; i++) {
        float k = float(i) - 3;
        float wave = sin(q.x * 2.6 + time * 1.3 + k * .34) * .6 + sin(q.x * 4.3 - time * 1.9 + k * .52) * .4;
        float y = q.y - wave * swell * pinch;
        float width = .012 + .05 * pinch * (.35 + level);
        float body = exp(-y * y / (width * width * 4)) + .30 * exp(-abs(y) / (.05 + .10 * level));
        light += SPECTRUM[i] * body;
    }
    light *= (.35 + .65 * pinch) * (1.1 + level * 1.4);
    float divide = sin(q.x * 2.6 + time * 1.3) * swell * .5 * pinch;
    float lower = smoothstep(-.06, .10, q.y - divide);
    float alpha = mix(.96, .42, lower);
    float3 rgb = mix(float3(.012, .014, .02), float3(.10, .11, .13), lower) * alpha;
    // The floor of the sphere gathers light.
    float pool = exp(-pow(length((q - float2(.12, .62)) / float2(.42, .16)), 2.0));
    rgb += .16 * pool * (.6 + level);
    float a = max(alpha, .5 * pool);
    float facing = dot(q / max(r, .001), normalize(float2(-.7, -.7)));
    float rim = pow(1 - z, 3.0);
    rgb += rim * (.10 + .30 * abs(facing)) * (1 + .5 * cos(6.283 * (q.y * .6 + time * .05 + float3(0, .33, .67))));
    float line = exp(-pow((r - 1 + 1.4 / R) * R / .8, 2.0));
    rgb += line * (.30 + .60 * abs(facing));
    float glint = exp(-pow(length((q - float2(-.38, -.62)) / float2(.26, .09)), 2.0));
    rgb += glint * .28;
    rgb += light;
    a = saturate(max(a, max(rgb.r, max(rgb.g, rgb.b))));
    float cut = smoothstep(1 + .6 / R, 1 - .6 / R, r);
    return half4(half3(min(rgb, float3(a))), half(a)) * half(cut) * color.a;
}
