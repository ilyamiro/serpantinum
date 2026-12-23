#version 440
// After editing, rebuild the .qsb next to it (qsb comes with qt6-shadertools):
// qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o christmas_bauble.frag.qsb christmas_bauble.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    float diameter;
    float fillRatio;
    float strokeWidth;
    float sparkle;
    vec4 warmColor;
    vec4 stripeColor;
    vec4 snowColor;
};

const float PI = 3.141592653589793;
const float SEGMENTS = 14.0;

vec4 over(vec4 top, vec4 bottom) {
    return top + bottom * (1.0 - top.a);
}

vec4 premul(vec3 rgb, float a) {
    return vec4(rgb * a, a);
}

void main() {
    vec2 p = qt_TexCoord0 * itemSize;
    vec2 center = itemSize * 0.5;
    vec2 d = p - center;
    float dist = length(d);
    float v = clamp(fillRatio, 0.0, 1.0);

    float sw = max(strokeWidth, 1.0);
    float r = diameter * 0.5 - sw * 0.5;
    float ir = r - sw * 0.5;
    if (r <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    vec4 col = vec4(0.0);

    float haloR = diameter * 0.58;
    float halo = clamp(0.5 - (dist - haloR), 0.0, 1.0) * (0.02 + 0.05 * v);
    col = premul(warmColor.rgb, halo);

    float inBody = clamp(0.5 - (dist - ir), 0.0, 1.0);
    if (inBody > 0.0) {
        vec2 hl = center + vec2(-ir * 0.35, -ir * 0.4);
        float t = clamp(length(p - hl) / (ir * 1.25), 0.0, 1.0);
        float bodyA = mix(0.34, 0.1 + 0.14 * v, t);
        vec4 body = premul(warmColor.rgb, bodyA * inBody);

        float bandW = max(0.7, sw * 0.28) * 0.5;
        float band = 0.0;
        band = max(band, clamp(0.5 - (abs(d.y + ir * 0.5) - bandW), 0.0, 1.0));
        band = max(band, clamp(0.5 - (abs(d.y - ir * 0.5) - bandW), 0.0, 1.0));
        body = over(premul(vec3(1.0), 0.2 * band * inBody), body);

        float gloss = 0.0;
        float a = atan(d.y, d.x);
        if (a < 0.0) a += 2.0 * PI;
        if (a > PI * 1.08 && a < PI * 1.42) {
            float gw = max(0.8, sw * 0.4) * 0.5;
            gloss = clamp(0.5 - (abs(dist - ir) - gw), 0.0, 1.0);
        }
        body = over(premul(vec3(1.0), 0.55 * gloss), body);
        col = over(body, col);
    }

    float ringCov = clamp(0.5 - (abs(dist - r) - sw * 0.5), 0.0, 1.0);
    if (ringCov > 0.0) {
        float ang = atan(d.y, d.x) + PI * 0.5;
        ang = mod(ang + 2.0 * PI, 2.0 * PI);
        float segF = ang / (2.0 * PI) * SEGMENTS;
        float seg = floor(segF);
        float segEdge = min(fract(segF), 1.0 - fract(segF)) * (2.0 * PI * r / SEGMENTS);
        float even = 1.0 - mod(seg, 2.0);
        float stripeSoft = clamp(segEdge + 0.5, 0.0, 1.0);
        float redness = mix(1.0 - even, even, stripeSoft);

        vec4 track = mix(premul(vec3(1.0), 0.16), premul(stripeColor.rgb, 0.3), redness);

        float sweep = v * 2.0 * PI;
        float arcEdge = (sweep - ang) * r;
        float inArc = v >= 0.999 ? 1.0 : clamp(arcEdge + 0.5, 0.0, 1.0) * step(0.001, v);
        vec4 fill = mix(premul(snowColor.rgb, 1.0), premul(stripeColor.rgb, 1.0), redness);

        vec4 ring = mix(track, fill, inArc);
        col = over(ring * ringCov, col);
    }

    if (sparkle > 0.001) {
        vec2 sc = vec2(diameter * 0.3, diameter * 0.3) + (itemSize - vec2(diameter)) * 0.5;
        float size = diameter * 0.16 * (0.4 + 0.6 * sparkle);
        vec2 q = abs(p - sc) / max(size, 0.001);
        float star = sqrt(q.x) + sqrt(q.y);
        float starA = clamp((1.0 - star) * size * 0.6 + 0.5, 0.0, 1.0);
        float glowA = clamp(1.0 - length(p - sc) / (size * 0.9), 0.0, 1.0) * 0.08;
        col = over(premul(vec3(1.0), max(starA * 0.95, glowA) * sparkle), col);
    }

    fragColor = col * qt_Opacity;
}
