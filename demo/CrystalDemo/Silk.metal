#include <metal_stdlib>
using namespace metal;

// Demo backdrop: folded silk with bright creases, so the glass has something to bend.
[[ stitchable ]] half4 silk(float2 p, half4 c, float4 bounds, float time, float dark) {
    float2 q = (p - bounds.xy) / bounds.w;
    float t = time * .06;
    q += .16 * float2(sin(q.y * 4.1 + t * 3), cos(q.x * 3.7 - t * 2));
    q += .07 * float2(sin(q.y * 9.3 - t * 4), cos(q.x * 8.1 + t * 3));
    float f = q.x * 2.1 + q.y * 1.5;
    float fold = fract(f), crease = pow(fold, 7.0);
    float body = smoothstep(0, 1, fold);
    float3 night = mix(float3(.02, .03, .10), float3(.10, .26, .80), body * body) + crease * float3(.75, .62, 1);
    float3 day = mix(float3(.58, .70, .90), float3(.98, .90, .84), body) + crease * float3(.10, .08, .06);
    float hue = .5 + .5 * sin(q.y * 2.2 + 1);
    night = mix(night, night.zxy * float3(1.1, .55, 1), hue * .45);
    return half4(half3(mix(day, night, dark)), 1);
}
