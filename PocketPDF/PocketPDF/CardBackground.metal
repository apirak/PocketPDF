#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// A tunnel of thin cables with pulses of light that travel toward its center.
// Ported from the LightTunnel WebGL component. The grain, the click surge, the
// intro and the tunnel body are left out.

constant float TAU = 6.2831853;
constant float COUNT = 40.0;      // cables
constant float WIDTH = 0.775;     // cable half-width in points
constant float SPACING = 0.4;     // pulses per unit of depth
constant float CHANCE = 0.5;      // share of pulse slots that are lit
constant float HEAD = 0.0712;
constant float TAIL = 0.309;
constant float FLOW = -1.0;       // inward

static float hash1(float n) {
    return fract(sin(n * 127.1) * 43758.5453);
}

// Darkens a color until it reads as ink on a light surface.
static float3 inkOf(float3 color, float depthOfInk) {
    float luma = dot(color, float3(0.2126, 0.7152, 0.0722));
    float peak = max(color.r, max(color.g, color.b));
    float chroma = (peak - min(color.r, min(color.g, color.b))) / max(peak, 0.001);
    return color * min(1.0, mix(depthOfInk, depthOfInk * 1.7, chroma) / max(luma, 0.001));
}

static float2 bendAt(float depth, float drift, float2 steer) {
    float reach = 1.0 - exp(-max(depth, 0.0) * 0.55);
    float2 wobble = float2(sin(drift * 0.37 + depth * 0.31), cos(drift * 0.29 + depth * 0.23)) * 0.18;
    return (wobble + steer) * reach;
}

[[ stitchable ]] half4 lightTunnel(float2 position, half4 current, float2 size, float time, float drift,
                                   float2 steer, half4 cableColor, half4 pulseColor, float light) {
    float3 cable = float3(cableColor.rgb);
    float3 pulseTint = float3(pulseColor.rgb);
    float scale = min(size.x, size.y) * 0.5;
    float2 p = (position - 0.5 * size) / scale;
    float depth = -log(max(length(p), 1e-5));
    float2 q = p;
    for (int n = 0; n < 4; n++) {
        q = p - bendAt(depth, drift, steer);
        depth = -log(max(length(q), 1e-5));
    }
    float r = length(q);
    float px = r * scale;
    float turn = atan2(q.y, q.x) / TAU;
    float s = turn - sin(drift * 0.9) * 0.25 / TAU - 0.045 * sin(depth * 1.2 + drift * 0.5);
    float cell = floor(s * COUNT);
    float spacing = TAU * px / COUNT;
    float near = smoothstep(0.55, 1.25, r);
    float width = WIDTH * (1.0 + near * 1.2);
    float soft = 0.55 + near * 0.9;
    float tight = 2.4 * (1.0 + near);
    float wide = tight * 4.5;

    float lines = 0.0;
    float3 glow = float3(0.0);
    float strokes = 0.0;
    for (int k = -3; k <= 3; k++) {
        float i = cell + float(k);
        float id = i - COUNT * floor(i / COUNT);
        float h1 = hash1(id);
        float h2 = hash1(id + 17.0);
        float h3 = hash1(id + 41.0);
        float h4 = hash1(id + 73.0);
        float center = (i + 0.5 + (h1 - 0.5) * 0.55) / COUNT;
        center += 0.12 * sin(depth * (0.8 + h2 * 0.9) + drift * (0.4 + h3 * 0.5) + h4 * TAU) / COUNT;
        float d = abs(s - center) * TAU * px;
        float shade = 1.0 + (h3 - 0.5) * 0.9;
        float reach = 1.0 - smoothstep(spacing * 1.4, spacing * 2.4, d);

        lines += (1.0 - smoothstep(width - soft, width + soft, d)) * shade;

        float x = depth * SPACING + time * 8.0 * (0.55 + h2 * 0.6) * FLOW + h4 * 7.0;
        float lead = (fract(x) - 0.5) / SPACING * FLOW;
        float lit = step(hash1(id * 3.7 + floor(x) * 13.1), CHANCE);
        float limit = 0.5 / SPACING;
        float head = exp(-pow(max(-lead, 0.0) / HEAD, 2.0)) * smoothstep(-limit, -limit * 0.8, lead);
        float tail = exp(-max(lead, 0.0) / TAIL) * (1.0 - smoothstep(limit * 0.55, limit, lead));
        float pulse = (lead < 0.0 ? head : tail) * lit;
        float hot = pulse * (lead < 0.0 ? 1.0 : exp(-max(lead, 0.0) / (TAIL * 0.35)));

        float core = 1.5 * width + 0.35;
        float stroke = 1.0 - smoothstep(core - soft, core + soft, d);
        float bloom = (exp(-d / tight) * 0.7 + exp(-d / wide) * 0.18) * reach;
        float3 tint = mix(pulseTint, float3(1.0), hot * 0.55 * (1.0 - light));
        glow += tint * pulse * (stroke * 1.5 + bloom) * shade;
        strokes += pulse * stroke * shade;
    }

    // Near the center the cables are closer than a pixel, so they blend into an even tone.
    float lod = 1.0 - smoothstep(1.2, 4.0, spacing);
    float average = min(2.0 * WIDTH / max(spacing, 0.001), 1.0);
    lines = mix(lines, average, lod);
    glow = mix(glow, pulseTint * average * 0.6 * CHANCE, lod);
    strokes = mix(strokes, average * 0.6 * CHANCE, lod);

    // Faint at the center, where the card's content is.
    float rr = r * 0.25;
    float fade = smoothstep(0.0, 0.5, rr) * (1.0 - smoothstep(1.1, 2.0, rr));

    if (light > 0.5) {
        float hairline = clamp(lines * 0.26, 0.0, 1.0);
        float stroke = clamp(strokes * 1.6, 0.0, 1.0);
        float haze = clamp(length(glow) * 0.12, 0.0, 0.25);
        float ink = clamp(hairline + stroke + haze, 0.0, 1.0) * fade;
        float3 tone = mix(inkOf(cable, 0.3), inkOf(pulseTint, 0.16), clamp(stroke + haze * 2.0, 0.0, 1.0));
        return half4(half3(tone * ink), half(ink));
    }

    float3 lightSum = (cable * lines * 0.12 + glow) * fade;
    float3 mapped = 1.0 - exp(-lightSum * 1.4);
    return half4(half3(mapped), half(max(mapped.r, max(mapped.g, mapped.b))));
}
